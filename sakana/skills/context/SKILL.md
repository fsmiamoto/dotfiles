---
name: context
description: List or retrieve saved checkpoint notes and orient the user before compaction or a fresh handoff.
---

Use `context_timeline` to list checkpoint names or retrieve the one requested. If the tool isn't available, report only the notes visible in this session or a known task journal. Don't promise a complete history timeline or infer exact context usage; use the host context counter for that. Recommend `/compact` for a smaller working context or `/handoff` for a fresh session, but don't run either without the user asking.
