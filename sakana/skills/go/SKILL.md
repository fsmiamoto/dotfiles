---
name: go
description: Carry an agreed change through a bounded plan, implementation, and independent review. Also use for /go status, pause, or resume against the run notes.
---

This is a user-steered workflow, not a background engine. Never silently start another turn or create a session.

- **Start:** turn the agreed scope into a short checklist with observable done criteria and exclusions. If scope isn't settled, confirm it before edits; don't ask the user to reapprove settled decisions. Use an agreed scratch directory for `PLAN.md`, `JOURNAL.md`, and `HANDOFF.md` if the run needs to persist; otherwise keep the checklist in the conversation.
- **Work:** complete one testable increment at a time. Record only milestones, decisions, failures, and evidence. Stop for a real blocker, changed scope, or a requested pause. Never treat `/go resume` alone as approval to broaden scope.
- **Review:** once all criteria are checked, ask a separate subagent for read-only review of the plan, scoped changes, and verification evidence. Reviewers report findings, not fixes. Allow at most two review rounds; if still failing or review isn't available, report that rather than claiming a pass.
- **Status, pause, resume:** read the existing checklist and journal, report progress and the next unchecked item, and ask for the run path if ambiguous. On pause, record a brief checkpoint and end the turn. On resume, verify the workspace, honor the existing plan and continue from evidence; don't start a new run.

Use `/handoff` when a fresh context is useful. Keep the plan and journal available to the next session; be explicit about what passed and what still needs work.
