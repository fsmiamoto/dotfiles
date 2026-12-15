---
name: handoff
description: Prepare a concise transfer note for a fresh Sakana Code session without closing or resetting the current one.
---

Read the current conversation and use `git status --short`, `git diff --stat`, and targeted read-only diffs as needed. Include the user's steering, if any. Draft a handoff in five short sections:

1. **Goal** — what we were trying to do.
2. **Done and verified** — changes, decisions, and checks actually run.
3. **Open** — blockers, unverified claims, and concrete next steps.
4. **Key files** — paths and why they matter.
5. **Constraints and context** — scope boundaries and non-obvious decisions.

Show the draft and wait for confirmation. Then provide copy-ready text or save to an agreed, ignored scratch path in the workspace. No credentials, raw transcripts, or unrelated diffs. Keep the current session open. For a clean context, have the user start `sakana` in the same workspace (optionally in a new pane) and paste the summary or ask it to read the file. `/resume` and `resume --fork` retain old history; they aren't fresh handoffs.
