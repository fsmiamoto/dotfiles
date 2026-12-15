---
name: bg
description: Manage named local dev servers or watchers with sakana-bg and inspect their logs. Use for a background job that should outlive a Sakana turn.
---

Use Sakana's shell tool for bounded checks. For a persistent job, give the user a command to run in their terminal from the workspace, e.g. `sakana-bg start dev-server -- npm run dev`. The helper uses a dedicated tmux server and prints a log path under the project's `.sakana/bg/`. Verify readiness from that log or a permitted local health check. Keep logs out of Git, use short log tails, and don't paste credentials.

The user runs `sakana-bg list` or `sakana-bg stop dev-server` in their own terminal; restart by stopping and re-running the known start command. Don't drive a terminal multiplexer from a sandboxed tool to run the job outside its sandbox. Don't adopt or stop unrelated processes.
