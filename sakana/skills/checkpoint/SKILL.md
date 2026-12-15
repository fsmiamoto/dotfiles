---
name: checkpoint
description: Capture explicit, durable context before a milestone, compaction, pause, or fresh handoff.
---

Record a short snapshot of the current task: objective and exclusions, settled decisions, changed files, checks with outcomes, open risks, and the next concrete action. Confirm Git status and evidence where relevant. Do not include secrets or conversation dumps.

If `context_checkpoint` is available, give the snapshot a meaningful unique name (e.g. `parser-investigation-done`) and save a concise summary. Retrieve names or individual notes with `context_timeline`. These notes stay with the current session and are limited to the newest eight.

For notes that must survive a fresh session, use an existing task journal, an agreed ignored scratch file, or copy-ready Markdown. Append milestones instead of rewriting previous decisions. A checkpoint doesn't compact or reset the session. Use `/compact` to retain the session with less context, or `/handoff` for a fresh one.
