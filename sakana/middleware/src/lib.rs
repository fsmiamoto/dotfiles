use sakanacode_sdk::middleware::{MiddlewareEventEnvelope, MiddlewareEventPayload};
use serde::{Deserialize, Serialize};
use serde_json::{json, Value};

mod checkpoint;

const HABITS: &str = include_str!("../habits.md");
const REMINDER: &str = "Context has grown past your handoff threshold. At the end of this reply, briefly suggest `/checkpoint` or `/handoff` to the user. Keep working normally; don't reset the session or write a checkpoint without agreement.";

#[derive(Default, Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
enum Phase {
    #[default]
    Armed,
    Pending,
    Sent,
}

#[derive(Default, Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(default)]
struct State {
    compaction_count: u64,
    phase: Phase,
}

#[derive(Debug, Default, Deserialize, Serialize, PartialEq, Eq)]
#[serde(default)]
struct SessionState {
    #[serde(flatten)]
    reminder: State,
    checkpoints: checkpoint::Book,
}

impl State {
    fn in_cycle(self, compaction_count: u64) -> Self {
        if self.compaction_count == compaction_count {
            self
        } else {
            Self {
                compaction_count,
                phase: Phase::Armed,
            }
        }
    }

    fn after_turn(mut self, context_tokens: u64, handoff_tokens: u64, has_reply: bool) -> Self {
        self.phase = match self.phase {
            _ if handoff_tokens == 0 => Phase::Armed,
            Phase::Armed if context_tokens >= handoff_tokens => Phase::Pending,
            Phase::Pending if has_reply => Phase::Sent,
            phase => phase,
        };
        self
    }
}

#[derive(Deserialize)]
#[serde(default)]
struct Parameters {
    handoff_tokens: u64,
}

impl Default for Parameters {
    fn default() -> Self {
        Self {
            handoff_tokens: 100_000,
        }
    }
}

fn action_for(system: &str, remind: bool) -> Value {
    let mut content = [system.trim_end(), HABITS.trim()]
        .into_iter()
        .filter(|s| !s.is_empty())
        .collect::<Vec<_>>()
        .join("\n\n");
    if remind {
        content.push_str("\n\n");
        content.push_str(REMINDER);
    }
    json!({"type": "model.system.replace", "content": content})
}

// The actual context-size measurement is at turn.end. Arm the prompt for
// the next normal reply; never schedule an extra turn just to notify.
fn handle(
    event: &MiddlewareEventEnvelope,
    parameters: Parameters,
) -> (Vec<Value>, Option<SessionState>) {
    if event.runtime.is_subagent {
        return (vec![], None);
    }
    let mut saved: SessionState = serde_json::from_value(event.state.clone()).unwrap_or_default();
    let state = saved.reminder.in_cycle(event.runtime.compaction_count);
    match &event.payload {
        MiddlewareEventPayload::ModelBeforeCallPayload(payload) => {
            let system = payload
                .messages
                .iter()
                .find(|m| m.role == "system")
                .and_then(|m| m.content.as_deref())
                .unwrap_or_default();
            let remind = parameters.handoff_tokens > 0 && state.phase == Phase::Pending;
            let actions = std::iter::once(action_for(system, remind))
                .chain(checkpoint::tools())
                .collect();
            (actions, None)
        }
        MiddlewareEventPayload::ToolBeforeExecutePayload(payload) => {
            if let Some((action, changed)) = saved
                .checkpoints
                .handle(&payload.tool_name, &payload.tool_input)
            {
                (vec![action], changed.then_some(saved))
            } else {
                (vec![], None)
            }
        }
        MiddlewareEventPayload::TurnEndPayload(payload) => {
            let has_reply = payload
                .final_reply
                .as_ref()
                .and_then(|m| m.content.as_deref())
                .is_some_and(|text| !text.trim().is_empty());
            let next =
                state.after_turn(payload.context_tokens, parameters.handoff_tokens, has_reply);
            let changed = saved.reminder != next;
            saved.reminder = next;
            (vec![], changed.then_some(saved))
        }
        _ => (vec![], None),
    }
}

#[cfg(target_arch = "wasm32")]
#[rustfmt::skip]
#[allow(warnings)]
mod bindings;

#[cfg(target_arch = "wasm32")]
struct Component;

#[cfg(target_arch = "wasm32")]
impl bindings::Guest for Component {
    fn handle(input: String) -> String {
        use bindings::sakanacode::middleware::host;
        let (id, actions) = match serde_json::from_str::<MiddlewareEventEnvelope>(&input) {
            Ok(event) => {
                let parameters = serde_json::from_str(&host::parameters()).unwrap_or_default();
                let (actions, state) = handle(&event, parameters);
                if let Some(state) = state {
                    host::set_state(
                        &serde_json::to_string(&state).expect("serialize session state"),
                    );
                }
                (event.invocation_id, actions)
            }
            Err(_) => (String::new(), vec![]),
        };
        json!({"plugin_api": "sakanacode.middleware.v0", "invocation_id": id, "actions": actions})
            .to_string()
    }

    fn slash_commands(_: String) -> String {
        sakanacode_sdk::middleware::no_slash_commands()
    }
}

#[cfg(target_arch = "wasm32")]
bindings::export!(Component with_types_in bindings);

#[cfg(test)]
mod tests {
    use super::*;

    fn event(
        point: &str,
        payload: Value,
        state: State,
        compactions: u64,
        child: bool,
    ) -> MiddlewareEventEnvelope {
        serde_json::from_value(json!({
            "plugin_api": "sakanacode.middleware.v0", "invocation_id": "inv", "session_id": "session", "turn_id": "turn",
            "point": point, "module_id": "@fsmiamoto/pi-habits", "timestamp_ms": 1, "payload": payload,
            "runtime": {"cwd": "/project", "compaction_count": compactions, "is_subagent": child},
            "limits": {"timeout_ms": 1000, "max_output_bytes": 262144}, "state": state
        })).unwrap()
    }

    fn prompt(state: State, compactions: u64, child: bool, parameters: Parameters) -> Vec<Value> {
        let e = event(
            "model.before_call",
            json!({
                "point": "model_before_call", "messages": [{"role": "system", "content": "existing guidance"}], "tools": []
            }),
            state,
            compactions,
            child,
        );
        handle(&e, parameters).0
    }

    fn turn_end(state: State, tokens: u64, compactions: u64, reply: Option<&str>) -> Option<State> {
        let e = event(
            "turn.end",
            json!({
                "point": "turn_end", "context_tokens": tokens, "history_message_count": 2,
                "final_reply": reply.map(|text| json!({"role": "assistant", "content": text}))
            }),
            state,
            compactions,
            false,
        );
        let (actions, next) = handle(&e, Parameters::default());
        assert!(actions.is_empty());
        next.map(|value| value.reminder)
    }

    #[test]
    fn appends_habits_without_overriding_existing_guidance_or_child_prompts() {
        let a = prompt(State::default(), 0, false, Parameters::default());
        let text = a[0]["content"].as_str().unwrap();
        assert!(text.starts_with("existing guidance\n\n## Personal workflow defaults"));
        assert!(!text.contains(REMINDER));
        assert!(prompt(State::default(), 0, true, Parameters::default()).is_empty());
    }

    #[test]
    fn threshold_arms_one_following_reply_and_compaction_rearms() {
        let initial = State::default();
        assert!(turn_end(initial, 99_999, 0, Some("done")).is_none());
        let pending = turn_end(initial, 100_000, 0, Some("done")).unwrap();
        assert_eq!(pending.phase, Phase::Pending);
        assert!(
            prompt(pending, 0, false, Parameters::default())[0]["content"]
                .as_str()
                .unwrap()
                .contains(REMINDER)
        );
        assert!(turn_end(pending, 105_000, 0, None).is_none());
        let sent = turn_end(pending, 105_000, 0, Some("done")).unwrap();
        assert_eq!(sent.phase, Phase::Sent);
        assert!(turn_end(sent, 110_000, 0, Some("done")).is_none());
        assert!(!prompt(sent, 0, false, Parameters::default())[0]["content"]
            .as_str()
            .unwrap()
            .contains(REMINDER));
        assert!(
            !prompt(pending, 1, false, Parameters::default())[0]["content"]
                .as_str()
                .unwrap()
                .contains(REMINDER)
        );
        assert_eq!(
            turn_end(sent, 100_000, 1, Some("done")).unwrap().phase,
            Phase::Pending
        );
    }

    #[test]
    fn zero_disables_the_reminder_without_dropping_habits() {
        let pending = State {
            phase: Phase::Pending,
            ..Default::default()
        };
        let a = prompt(pending, 0, false, Parameters { handoff_tokens: 0 });
        let text = a[0]["content"].as_str().unwrap();
        assert!(text.contains("Personal workflow defaults"));
        assert!(!text.contains(REMINDER));
        assert_eq!(pending.after_turn(110_000, 0, true).phase, Phase::Armed);
    }

    #[test]
    fn checkpoint_mutations_and_compaction_keep_session_state_separate() {
        let initial = State {
            phase: Phase::Pending,
            ..Default::default()
        };
        let mut save = event(
            "tool.before_execute",
            json!({
                "point": "tool_before_execute", "tool_name": "context_checkpoint", "capabilities": [],
                "tool_input": r#"{"name":"api-done","summary":"Regression passed"}"#
            }),
            initial,
            0,
            false,
        );
        let (actions, updated) = handle(&save, Parameters::default());
        assert_eq!(actions[0]["exit_code"], 0);
        let updated = updated.unwrap();
        assert_eq!(updated.reminder.phase, Phase::Pending);
        let mut compacted = event(
            "turn.end",
            json!({
                "point": "turn_end", "context_tokens": 5000, "history_message_count": 2
            }),
            initial,
            1,
            false,
        );
        compacted.state = json!(updated);
        let (_, updated) = handle(&compacted, Parameters::default());
        let updated = updated.unwrap();
        assert_eq!(updated.reminder.phase, Phase::Armed);
        assert_eq!(json!(updated.checkpoints)[0]["name"], "api-done");
        save.runtime.is_subagent = true;
        assert_eq!(handle(&save, Parameters::default()), (vec![], None));
    }
}
