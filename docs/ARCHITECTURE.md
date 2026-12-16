# Architecture

Omadots follows a strict **thin QML UI + stateless JSON Python engine** split designed for reliability, testability, and zero runtime background overhead.

---

## High-Level Flow

```mermaid
flowchart LR
    Bar["Omarchy Status Bar\n(WidgetButton)"] -->|Click / IPC toggle| Panel["BarWidget.qml\n(KeyboardPanel)"]
    Panel --> Lib["Apps Library View\n(BrandIcon + Search)"]
    Panel --> Cfg["Settings View\n(SettingRow + ChoiceField)"]
    Panel --> Drawers["Inline Drawers\n(Add / Backups / Git / Add Key)"]

    Panel -->|Queued Process stdout JSON| Engine["dotfiles_engine.py\n(Stateless CLI Engine)"]

    Engine --> Registry["Registry & Schemas\n(~/.config/omarchy/dotfiles-*.json)"]
    Engine --> Parsers["Line-Preserving Parsers & Writers\n(TOML, KV, INI, HyprLua, HyprConf, Tmux, JSONC)"]
    Engine --> Backups["Atomic Writes & Backups\n(~/.local/state/omarchy/dotfiles-manager/backups)"]
    Engine --> OmarchyCLI["Native Omarchy CLI\n(omarchy bar / omarchy dock)"]
    Engine --> GitCLI["Git CLI\n(status / add / commit)"]
    Panel -->|On-demand discovery / analyze| AgentCLI["Omarchy Agent\n(omarchy agent prompt + SKILL.md)"]
    AgentCLI -->|Writes & validates| Registry
```

---

## Component Breakdown

### 1. Frontend (Qt Quick / Quickshell QML)

| File | Responsibility |
|---|---|
| [`manifest.json`](../manifest.json) | Omarchy shell plugin manifest (`id: mtd3v.dotfiles`, `kinds: ["bar-widget"]`, entry point `BarWidget.qml`). |
| [`BarWidget.qml`](../BarWidget.qml) | Top-level `Panel` component: bar button, `KeyboardPanel` container, `PanelKeyCatcher` keyboard routing, queued `Process` runner (`engineQueue` / `pumpEngine()`), library & config views, inline drawers, and toast notifications. |
| [`SettingRow.qml`](../SettingRow.qml) | Renders a single setting row with brand accent styling, absence/default badge, editable numeric value field, and the appropriate control (`ChoiceField`, toggle switch, `ValueSlider`, dropdown, or text field). |
| [`ValueSlider.qml`](../ValueSlider.qml) | Scroll-safe custom slider track and animated knob that responds strictly to press-and-drag, letting wheel/trackpad gestures scroll the enclosing settings list cleanly. |
| [`ChoiceField.qml`](../ChoiceField.qml) | Custom visual pickers for `position` (4-edge screen pad), `swatch` (material preview chips), and `segmented` (short option strips). |
| [`BrandIcon.qml`](../BrandIcon.qml) | Renders an app's SVG/PNG icon inside a brand-tinted rounded tile, falling back cleanly to a brand-colored Nerd Font glyph. |
| [`Model.js`](../Model.js) | Pure JavaScript helpers for text sanitization, safe JSON parsing, filtering, category/section flattening, format badges, and numeric formatting. |
| [`i18n/en.json`](../i18n/en.json) | Localized strings with singular/plural rules loaded via `Commons.Translations`. |
| [`skills/omadots-discover/SKILL.md`](../skills/omadots-discover/SKILL.md) | Bundled Omarchy Agent skill defining safe dotfile discovery, schema curation rules, and self-verification with `dotfiles_engine.py validate --dry-run`. |

### 2. Backend (`dotfiles_engine.py`)

A self-contained Python 3.11+ script using **only the Python standard library** (`argparse`, `json`, `tomllib`, `pathlib`, `re`, `subprocess`, `tempfile`, `shutil`).

- **Zero persistent daemon**: Invoked on demand by `BarWidget.qml` via `Quickshell.Io.Process` and returns a single JSON document on stdout (`{"ok": true, ...}` or `{"ok": false, "error": "..."}`).
- **Serialized job queue**: `BarWidget.qml` queues engine calls sequentially (`engineQueue`) so rapid clicks or slider nudges never race or drop edits.
- **Line-preserving writers**: Every format updates the exact matching line/token in place, preserving comments, blank lines, includes, and neighboring keys.
- **Native CLI apply hooks**: When a preset defines an `apply` entry for a key (such as `bar.position` or `dock.visibility` in `omarchy-shell`), `cmd_set` executes the configured Omarchy command rather than mutating the JSON file directly.
- **Atomic writes & backup rotation**:
  1. Before overwriting an existing config file, a timestamped copy is saved under `~/.local/state/omarchy/dotfiles-manager/backups/<config-id>/`.
  2. Snapshots beyond `MAX_BACKUPS` (20) are pruned automatically.
  3. Updated text is written to a temporary file in the same directory and promoted with `os.replace()` for atomicity.
- **Per-repo git status deduplication**: During `list`, `get_git_info()` caches repository status per git root so multiple dotfiles in the same repository invoke `git` only once.

---

## Safety & Security Contracts

1. **Markup Sanitization**: External strings (file paths, raw config values, git branch names, error messages) pass through `Model.sanitizePlain()` before reaching Omarchy UI components (`Button`, `Dropdown`, tooltips) so `<` / `>` or control characters cannot inject Qt rich-text markup.
2. **Resource Bounds**: `dotfiles_engine.py` enforces safe upper limits (`MAX_FILE_BYTES = 512 KiB`, `MAX_ITEMS = 400`, `MAX_STRING_LEN = 2000`, `MAX_BACKUPS = 20`) to protect the shell UI from pathological or binary files.
3. **Destructive Action Guard**: Repository-wide `git commit` (`Commit all`) requires a two-step confirmation in the UI (`commitAllArmed`) so users cannot accidentally stage unrelated files.
4. **No Idle Timers**: The toast timer runs strictly while a toast is visible and stops when the panel closes—ensuring zero idle CPU/battery impact on the desktop shell.

---

## Testing Strategy

Unit tests live in [`tests/test_dotfiles_engine.py`](../tests/test_dotfiles_engine.py) and exercise:
- Round-trip comment and structure preservation across all 8 formats (`toml`, `kv`, `space-kv`, `ini`, `hyprlua`, `hyprconf`, `tmux`, `jsonc`)
- Curated vs. raw key filtering (`curatedOnly` / `--all`) and numeric schema type alignment
- Local dotfile discovery (`discover`), secret-path exclusion, registry/schema validation (`validate`), and Omarchy Agent prompt generation (`agent-prompt`)
- Full lifecycle flows: `add` → `set` → automatic backup creation → `restore` → `git-commit`
- Per-repository git status caching
- Omarchy shell/Hyprland default alignment
- Markup sanitization contracts
