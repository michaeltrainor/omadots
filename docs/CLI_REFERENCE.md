# CLI & IPC Reference

Omadots can be controlled both through **Omarchy shell IPC** (for toggling the panel via keybinds or scripts) and directly via **`dotfiles_engine.py`** (for scripting, debugging, or headless dotfile inspection and updates).

---

## Omarchy Shell IPC

| Command | Description |
|---|---|
| `omarchy-shell mtd3v.dotfiles toggle` | Toggle the Omadots settings panel open or closed |
| `omarchy plugin validate ~/.config/omarchy/plugins/mtd3v.dotfiles` | Validate the plugin manifest and structure |
| `omarchy bar put mtd3v.dotfiles --section right` | Place the Omadots widget in the right section of the bar |

---

## Engine CLI (`dotfiles_engine.py`)

Every subcommand emits a single UTF-8 JSON object to `stdout` and exits with code `0` on success (`"ok": true`) or `1` on error (`"ok": false, "error": "..."`).

```bash
python3 dotfiles_engine.py <command> [options]
```

### `list`
Discover all visible presets and custom registered configs along with existence, detected format, and repository git status.

```bash
python3 dotfiles_engine.py list
```

### `inspect`
Parse a config file, merge it with its schema, and return grouped sections, backups, and detailed git status.

```bash
python3 dotfiles_engine.py inspect --id hyprland-look
python3 dotfiles_engine.py inspect --id ghostty --all
python3 dotfiles_engine.py inspect --path ~/.config/starship.toml
```

| Flag | Description |
|---|---|
| `--id <id>` | Registered or built-in preset ID |
| `--path <path>` | Direct file path (alternative to `--id`) |
| `--all` | Include uncurated raw keys even when `curatedOnly` is enabled |

### `set`
Update (or create) a single key in a config file—creating a timestamped backup before writing—and return the refreshed `inspect` payload.

```bash
python3 dotfiles_engine.py set --id hyprland-look --key general.gaps_in --value 8 --type int
python3 dotfiles_engine.py set --id omarchy-shell --key bar.position --value bottom --type string
python3 dotfiles_engine.py set --id ghostty --key font-size --value 14 --type float --create
```

| Flag | Default | Description |
|---|---|---|
| `--id <id>` / `--path <path>` | — | Target config |
| `--key <key>` | *(required)* | Setting key (dotted path for nested formats) |
| `--value <val>` | *(required)* | New value as a string |
| `--type <type>` | `string` | Coercion type: `string`, `bool`, `int`, `float`, `select` |
| `--occurrence <n>` | `0` | Zero-based occurrence index for formats allowing repeated keys (`kv`, `space-kv`) |
| `--all` | `false` | Return all raw keys in the refreshed response |
| `--create` | `false` | Explicitly allow appending a new key not present in the file |

### `backups`
List available timestamped backups for a config.

```bash
python3 dotfiles_engine.py backups --id hyprland-look
```

### `restore`
Restore a specific backup (or the most recent snapshot if `--backup` is omitted) and return the refreshed `inspect` payload.

```bash
python3 dotfiles_engine.py restore --id hyprland-look
python3 dotfiles_engine.py restore --id hyprland-look --backup 20261215T193000Z.bak
```

### `reload`
Execute the config's configured `reload` command (e.g. `hyprctl reload`).

```bash
python3 dotfiles_engine.py reload --id hyprland-look
```

### `git-status`
Return branch name, dirty state, and changed file count for the config's containing Git repository.

```bash
python3 dotfiles_engine.py git-status --id ghostty
```

### `git-commit`
Stage and commit either the single config file (`--scope file`, default) or the entire repository (`--scope all`).

```bash
python3 dotfiles_engine.py git-commit --id ghostty --message "Increase Ghostty font size" --scope file
```

### `add`
Register a custom dotfile in `~/.config/omarchy/dotfiles-manager.json` (or unhide/update an existing ID).

```bash
python3 dotfiles_engine.py add \
  --path ~/.config/myapp/config.toml \
  --name "My App" \
  --format toml \
  --reload "pkill -USR1 myapp" \
  --color "#00D2FF"
```

### `remove`
Remove a custom dotfile from the registry, or hide a built-in preset by adding its ID to `hiddenPresets`.

```bash
python3 dotfiles_engine.py remove --id foot
```

### `init-registry`
Ensure `~/.config/omarchy/dotfiles-manager.json` exists with an empty template structure.

```bash
python3 dotfiles_engine.py init-registry
```

### `discover`
Scan `$XDG_CONFIG_HOME` (or `--root <dir>`) for safe, parseable, unregistered dotfiles—automatically skipping secret/credential directories, token files, caches, and binary files.

```bash
python3 dotfiles_engine.py discover
python3 dotfiles_engine.py discover --limit 20
```

### `validate`
Validate `~/.config/omarchy/dotfiles-manager.json` and `~/.config/omarchy/dotfiles-schemas.json` for schema correctness, valid control types/ranges, valid hex colors, and secret-path safety. Exits `0` when valid and `1` when errors are found.

```bash
python3 dotfiles_engine.py validate
python3 dotfiles_engine.py validate --dry-run --id yazi
```

### `agent-prompt`
Build a ready-to-run `omarchy agent prompt` command referencing Omadots' bundled discovery skill (`skills/omadots-discover/SKILL.md`).

```bash
python3 dotfiles_engine.py agent-prompt --mode discover
python3 dotfiles_engine.py agent-prompt --mode analyze --id yazi
python3 dotfiles_engine.py agent-prompt --mode analyze --path ~/.config/mako/config
```

---

## Environment Variables

| Variable | Default | Purpose |
|---|---|---|
| `XDG_CONFIG_HOME` | `~/.config` | Base directory for Omarchy registry and schema JSON files |
| `XDG_STATE_HOME` | `~/.local/state` | Base directory for automatic backup storage |
| `DOTFILES_MANAGER_REGISTRY` | `$XDG_CONFIG_HOME/omarchy/dotfiles-manager.json` | Override registry file path |
| `DOTFILES_MANAGER_SCHEMAS` | `$XDG_CONFIG_HOME/omarchy/dotfiles-schemas.json` | Override standalone schemas file path |
| `DOTFILES_MANAGER_STATE_DIR` | `$XDG_STATE_HOME/omarchy/dotfiles-manager` | Override backup state directory |
