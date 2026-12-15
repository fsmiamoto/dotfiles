use serde::{Deserialize, Serialize};
use serde_json::{json, Value};

const LIMIT: usize = 8;
const SUMMARY_BYTES: usize = 1_200;

#[derive(Debug, Deserialize, Serialize, PartialEq, Eq)]
#[serde(deny_unknown_fields)]
struct Checkpoint {
    name: String,
    summary: String,
}

impl Checkpoint {
    fn valid(&self) -> bool {
        (1..=48).contains(&self.name.len())
            && self.name.as_bytes()[0].is_ascii_alphanumeric()
            && self
                .name
                .bytes()
                .all(|b| b.is_ascii_alphanumeric() || b == b'-')
            && (1..=SUMMARY_BYTES).contains(&self.summary.len())
            && !self
                .summary
                .chars()
                .any(|c| c.is_control() && !matches!(c, '\n' | '\t'))
    }
}

#[derive(Debug, Default, Deserialize, Serialize, PartialEq, Eq)]
#[serde(transparent)]
pub(crate) struct Book(Vec<Checkpoint>);

pub(crate) fn tools() -> [Value; 2] {
    [
        json!({
            "type": "model.tool.inject", "name": "context_checkpoint",
            "description": "Save a short, named milestone to this Sakana session. This is a note, not a history branch, file write, or compaction. Never include secrets or raw transcripts.",
            "parameters": {"type": "object", "properties": {
                "name": {"type": "string", "description": "Unique label, e.g. parser-investigation-done (up to 48 ASCII letters, digits, or hyphens)."},
                "summary": {"type": "string", "description": "Goal, decisions, verification, and next step (up to 1,200 UTF-8 bytes)."}
            }, "required": ["name", "summary"], "additionalProperties": false}
        }),
        json!({
            "type": "model.tool.inject", "name": "context_timeline",
            "description": "List this session's saved checkpoint notes, newest first, or retrieve one by name. Does not inspect or change the conversation history.",
            "parameters": {"type": "object", "properties": {"name": {"type": "string", "description": "Name of one checkpoint to retrieve; omit to list names."}}, "additionalProperties": false}
        }),
    ]
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct TimelineQuery {
    name: Option<String>,
}

impl Book {
    pub(crate) fn handle(&mut self, tool: &str, input: &str) -> Option<(Value, bool)> {
        let (result, changed) = match tool {
            "context_checkpoint" => match serde_json::from_str::<Checkpoint>(input) {
                Ok(mut note) => {
                    note.summary = note.summary.trim().to_owned();
                    self.save(note)
                }
                Err(_) => (Err("Expected {name, summary}.".into()), false),
            },
            "context_timeline" => (
                match serde_json::from_str::<TimelineQuery>(input) {
                    Ok(query) => self.list(query.name.as_deref()),
                    Err(_) => Err("Expected {} or {name}.".into()),
                },
                false,
            ),
            _ => return None,
        };
        let (result, exit_code) = match result {
            Ok(result) => (result, 0),
            Err(error) => (format!("Checkpoint error: {error}"), 1),
        };
        Some((
            json!({"type": "tool.short_circuit", "result": result, "exit_code": exit_code}),
            changed,
        ))
    }

    fn save(&mut self, note: Checkpoint) -> (Result<String, String>, bool) {
        if !note.valid() {
            return (Err("Use a 1–48 character ASCII alphanumeric/hyphen name starting with a letter or digit, and a nonempty summary of up to 1,200 bytes without control characters.".into()), false);
        }
        if let Some(prev) = self.0.iter().find(|c| c.name == note.name) {
            return if prev == &note {
                (
                    Ok(format!("Checkpoint {} already saved.", note.name)),
                    false,
                )
            } else {
                (
                    Err("That name is already used. Choose a new milestone name.".into()),
                    false,
                )
            };
        }
        let mut message = format!("Saved checkpoint {}.", note.name);
        self.0.push(note);
        if self.0.len() > LIMIT {
            let expired = self.0.remove(0);
            message.push_str(&format!(
                " Dropped oldest checkpoint {} (limit: {LIMIT}).",
                expired.name
            ));
        }
        (Ok(message), true)
    }

    fn list(&self, name: Option<&str>) -> Result<String, String> {
        if let Some(name) = name {
            return self
                .0
                .iter()
                .find(|c| c.name == name)
                .map(|c| format!("Saved checkpoint {}:\n{}", c.name, c.summary))
                .ok_or_else(|| "No checkpoint with that name in this session.".into());
        }
        if self.0.is_empty() {
            return Ok("No saved checkpoints in this session.".into());
        }
        let names = self
            .0
            .iter()
            .rev()
            .map(|c| format!("- {}", c.name))
            .collect::<Vec<_>>();
        Ok(format!(
            "Saved checkpoints, newest first (retrieve by name):\n{}",
            names.join("\n")
        ))
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn both_tool_declarations_match_the_host_protocol() {
        for tool in tools() {
            assert!(
                serde_json::from_value::<sakanacode_sdk::middleware::ModelToolInject>(tool).is_ok()
            );
        }
    }

    #[test]
    fn bounds_the_book_and_preserves_note_order_after_serialization() {
        let mut book = Book::default();
        for n in 0..=LIMIT {
            let args = json!({"name": format!("phase-{n}"), "summary": format!("finished {n}")});
            let (output, changed) = book
                .handle("context_checkpoint", &args.to_string())
                .unwrap();
            assert_eq!(output["exit_code"], 0);
            assert!(changed);
            if n == LIMIT {
                assert!(output["result"]
                    .as_str()
                    .unwrap()
                    .contains("Dropped oldest checkpoint phase-0"));
            }
        }
        let mut resumed: Book = serde_json::from_value(json!(book)).unwrap();
        let (list, changed) = resumed.handle("context_timeline", "{}").unwrap();
        assert!(!changed);
        let list = list["result"].as_str().unwrap();
        assert!(list
            .lines()
            .nth(1)
            .unwrap()
            .ends_with(&format!("phase-{LIMIT}")));
        assert!(!list.contains("phase-0"));
        let (note, _) = resumed
            .handle("context_timeline", r#"{"name":"phase-2"}"#)
            .unwrap();
        assert_eq!(note["result"], "Saved checkpoint phase-2:\nfinished 2");
    }

    #[test]
    fn validation_and_retries_do_not_overwrite_notes() {
        let mut book = Book::default();
        let args = r#"{"name":"phase-start","summary":"working"}"#;
        assert!(book.handle("context_checkpoint", args).unwrap().1);
        assert!(!book.handle("context_checkpoint", args).unwrap().1);
        for invalid in [
            json!({"name": "phase-start", "summary": "changed"}),
            json!({"name": "outside\npath", "summary": "note"}),
            json!({"name": "empty", "summary": " "}),
            json!({"name": "large", "summary": "á".repeat(601)}),
        ] {
            let (result, changed) = book
                .handle("context_checkpoint", &invalid.to_string())
                .unwrap();
            assert!(!changed);
            assert_eq!(result["exit_code"], 1);
        }
        assert!(book.handle("bash", "{}").is_none());
        let (note, _) = book
            .handle("context_timeline", r#"{"name":"phase-start"}"#)
            .unwrap();
        assert_eq!(note["result"], "Saved checkpoint phase-start:\nworking");
    }
}
