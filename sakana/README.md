# Sakana Code port for my Pi workflows

Ported after studying 298 local Pi sessions. Everything lives in this directory; the root `Makefile` only wires up the targets below.

## Install

Clone at `~/.dotfiles` with `sakana` already installed.

```sh
make cargo-tools     # mansk/Rust; skip if already present
make sync-skills     # shared + local skills, then bin/sakana-bg
SAKANA_RUST_TOOLCHAIN=1.94.0 make sakana-middleware
```

`make sync-sakana` alone only installs the local skills and `sakana-bg`; it does not install the middleware or the shared mansk skills. The middleware also needs `cargo-component` and the `wasm32-wasip1` target. The toolchain override is only needed when your default Rust is older than 1.88. Open a new `sakana` session after installing.

## Use

- `/discuss`, `/debug`, `/handoff`, `/checkpoint`, `/context`, `/go`, `/rpb`: ported workflows.
- `/checkpoint <name> <summary>` and `/context` store up to eight session notes; they survive `resume`.
- The middleware adds personal defaults and nudges `/checkpoint` or `/handoff` once context crosses 100k tokens.
- `sakana-bg` manages user-run dev jobs:

```sh
sakana-bg start dev -- npm run dev
sakana-bg list
sakana-bg stop dev
```

Logs go to `.sakana/bg/`. Requires `tmux` and `git`.

## Layout

- `skills/`: versioned Sakana workflows.
- `middleware/`: `@fsmiamoto/pi-habits` Wasm source and manifest.
- `bin/sakana-bg`: background-job helper.
- `sync_skills.py`, `install-middleware.sh`: installers.
- `~/.sakana/skills/` and the user middleware directory are generated copies; edit this directory instead.

To change the reminder threshold, or disable only the reminder:

```toml
# ~/.sakana/config.toml
[runtime.component_parameters.components."@fsmiamoto/pi-habits"]
handoff_tokens = 100000 # 0 disables
```

## Feedback for the Sakana team

1. Discover trusted symlinked skills. A `mansk`-style link in `~/.agents/skills` is silently omitted today; materializing it works.
2. Add real history checkpoints: name, inspect, compact/branch from a point, and start a fresh session with selected context in one step.
3. Give dev jobs a sandboxed, named lifecycle that survives turns and can be listed and stopped by the agent.
4. Add host controls for `/go`-style pause/resume, fresh-session handoff, read-only review, and waiting for child results.
5. Add a structured question tool and support a global user `AGENTS.md`. Out-of-tree `module new/build` would also remove the need for a product checkout and vendored WIT.

## Rollback

- Middleware: delete `~/Library/Application Support/ai.sakana.sakanacode/wasm_middleware/pi-habits`, then restart Sakana.
- Skills: remove only the generated directories containing `.dotfiles-skill`; never delete all of `~/.sakana/skills`.
- Background jobs: run `sakana-bg stop <name>` before removing `~/.local/bin/sakana-bg`.
