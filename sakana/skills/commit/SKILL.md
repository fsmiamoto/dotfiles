---
name: commit
description: Create a local Git commit for the work agreed in this conversation.
---

- Check `git status --short`, staged and unstaged diffs for the intended paths, and recent commit subjects. Stage only the conversation's agreed changes, or the scope explicitly requested by the user.
- Leave unrelated edits and staging intact. If a file mixes changes or unrelated staged work makes the commit unsafe, ask before proceeding. Never stage secrets, credentials, or session data.
- Match repo conventions. Keep the message concise, without extra authorship trailers. Confirm the resulting commit and what's still outside it. Never push without explicit permission.
