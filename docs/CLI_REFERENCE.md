# CLI & IPC Reference (v2.0)

Omadots exposes three clean automation surfaces:
1. **`omadots` standalone desktop binary** (with single-instance IPC deep-linking)
2. **Omarchy Shell IPC** (toggling the thin companion bar quick menu)
3. **`dotfiles_engine.py`** (stateless JSON CLI + persistent `serve` JSON-Lines worker)

---

## Standalone Desktop App (`omadots`)

If `omadots` is already running, invoking it with any flag below routes directly to the open window via user-scoped `QLocalSocket` IPC and focuses it immediately.

| Command | Action |
|---|---|
| `omadots` | Launch or focus the Omadots Settings Hub |
| `omadots --page overview` | Open the System Efficiency & Overview dashboard |
| `omadots --page updates` | Open the Updates, Snapshots & Maintenance hub |
| `omadots --run-update` | Open Updates hub and run `omarchy update -y` live |
| `omadots --page discover` | Open local app/dotfile discovery |
| `omadots --page bundles` | Open Change Bundles & Rollback History |
| `omadots --config <id>` | Jump straight to a specific Omarchy module or app (e.g. `hyprland-look`, `omarchy-appearance`, `ghostty`) |
| `omadots --search "<query>"` | Open the global `Ctrl+K` command & settings palette pre-filled |
| `omadots --ask-agent` | Open with the built-in Omarchy Agent panel visible |
| `omadots --agent-prompt "<prompt>"` | Open the Omarchy Agent panel and send a prompt immediately |

---

## Omarchy Bar Plugin IPC

| Command | Description |
|---|---|
| `omarchy-shell mtd3v.dotfiles toggle` | Toggle the Omadots bar Quick Menu open or closed |
| `omarchy plugin validate ~/.config/omarchy/plugins/mtd3v.dotfiles` | Validate the plugin manifest and QML structure |
| `omarchy bar put mtd3v.dotfiles --section right` | Place the Omadots Quick Menu widget on the bar |

---

## Engine CLI (`dotfiles_engine.py`)

Every subcommand emits a single UTF-8 JSON object to `stdout` and exits `0` on success (`"ok": true`) or `1` on error (`"ok": false, "error": "..."`).

### Core Commands
- `list [--files-only]` — List Omarchy system modules and installed/registered dotfiles
- `inspect --id <id> [--all]` — Inspect a system module or dotfile with curated schema controls, backups, and git status
- `set --id <id> --key <key> --value <val> [--type string|bool|int|float]` — Apply a system setting or atomically patch a dotfile with automatic backup
- `backups --id <id>` / `restore --id <id> [--backup <name>]` — Manage per-file snapshots
- `reload --id <id>` — Run the configured app reload command
- `git-status --id <id>` / `git-commit --id <id> --message <msg> [--scope file|all]` — Git tracking and commits
- `add --path <path> [--name ...] [--format ...] [--reload ...]` / `remove --id <id>` — Registry management
- `discover [--root <dir>] [--limit 30]` — Safe local dotfile scan skipping secrets/credentials
- `validate [--id <id>] [--dry-run]` — Validate registry and schemas

### v2 Hub, Profiler, Bundles & Omarchy Agent Commands
- `search --query <q> [--limit 40]` — Global search across all Omarchy system modules, app settings, and maintenance actions
- `updates-overview` — Fetch Omarchy version, channel, update availability, snapshots, and maintenance actions
- `profile` — Collect read-only hardware/power profile + instant offline Efficiency Score and recommendations
- `pins` / `pin --id <id> --key <key>` / `unpin --id <id> --key <key>` — Manage settings pinned to the Omarchy Bar Quick Menu
- `validate-plan --json '<plan>'` — Validate a structured multi-setting plan against schemas and allowlists
- `apply-plan --json '<plan>' [--title ...] [--source agent|local|user]` — Snapshot all touched files into an atomic bundle and apply changes
- `bundles` / `rollback-bundle --id <bundle-id>` — List and one-click revert multi-file change bundles
- `agents-list` — Discover installed Omarchy agents, active/default agent, and signed-in subscription account status
- `agent-select --agent <default|grok|agy|claude|codex|opencode|pi|...>` — Choose preferred Omarchy agent for Omadots
- `prompt-tasks` — List all direct Prompt Library tasks and built-in desktop goal presets
- `prompt-build --task <locate_setting|audit_performance|tune_module|explain_setting|apply_goal|author_schema|diagnose_command> [--id ...] [--key ...] [--query ...] [--goal ...] [--log ...] [--resolve-agent]` — Build a minimal, PII-redacted task prompt with token estimate and optional resolved Omarchy agent argv
- `agent-exec-spec --agent <id> --prompt <text>` — Resolve safe headless and interactive argv for the chosen Omarchy agent
- `agent-context [--focus <id>]` — Build compact, PII-redacted context payload for Omarchy Agents
- `agent-schema-prompt --id <id> | --path <path>` — Build a schema-authoring prompt for any installed Omarchy agent
- `install-schema --json '<payload>'` — Validate and install an agent-authored config entry + schema (`--dry-run` gated)
- `serve` — Persistent newline-delimited JSON-RPC worker (`{"reqId": 1, "argv": ["list"]}`)

---

## Environment Variables

| Variable | Default | Purpose |
|---|---|---|
| `OMADOTS_AGENT_CONFIG` | `~/.config/omarchy/omadots-agent.json` | Preferred Omarchy agent selection (no secrets/keys) |
| `OMADOTS_PINS_PATH` | `~/.config/omarchy/omadots-pins.json` | Synced bar-menu pinned settings file |
| `DOTFILES_MANAGER_REGISTRY` | `~/.config/omarchy/dotfiles-manager.json` | Registry JSON override |
| `DOTFILES_MANAGER_SCHEMAS` | `~/.config/omarchy/dotfiles-schemas.json` | Standalone schemas JSON override |
| `DOTFILES_MANAGER_STATE_DIR` | `~/.local/state/omarchy/dotfiles-manager` | Backups & rollback bundles directory |
