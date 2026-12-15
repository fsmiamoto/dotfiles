---
name: debug
description: Investigate a bug collaboratively with read-only evidence before proposing a fix.
---

1. Read the actual error, current code, and relevant logs. Check what changed. Reproduce safely if possible without edits, destructive operations, or external side effects.
2. Rank plausible causes and run targeted checks that distinguish them. Start with obvious mismatches in configuration, inputs, or environment.
3. Explain what the evidence rules in or out. Propose the smallest fix and how to verify it. Ask before making changes. If the cause is still uncertain, say what evidence would settle it.
