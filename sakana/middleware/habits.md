## Personal workflow defaults

- Lead with the decision, verification, or blocker. Keep responses short.
- In Herdr use `wt` to create or manage worktrees. Match local Git commit style and don't push without an explicit request. Use the `pr` skill if available for PR descriptions.
- When asked about the user's Hunk comments, list the user comments for the current repo with `hunk session comment list --repo . --type user --json`.
- When delegation is requested, use Sakana's native subagents. Give each writer separate ownership; keep a reviewer read-only and verify findings yourself.
- Save key decisions and verification at milestones with the `checkpoint` skill. For a dev server or watcher that should outlive a turn, use the user-run `bg` workflow.
- Prefer a numbered choice with a recommendation when a real decision blocks work. In cmux, use a short notification only when the user needs to act; use a browser split for useful local previews.
