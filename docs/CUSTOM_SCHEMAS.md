# Custom Registry & Schemas Guide

Omadots works out of the box for 13 curated Omarchy and desktop apps, and can be extended with **your own dotfiles, custom visual schemas, reload hooks, and preset overrides** using two JSON files in `~/.config/omarchy/`.

---

## Configuration Files

| File | Environment Override | Purpose |
|---|---|---|
| `~/.config/omarchy/dotfiles-manager.json` | `DOTFILES_MANAGER_REGISTRY` | Custom registered configs, hidden built-in presets, and inline schemas |
| `~/.config/omarchy/dotfiles-schemas.json` | `DOTFILES_MANAGER_SCHEMAS` | Standalone shareable schema definitions keyed by config ID |
| `~/.local/state/omarchy/dotfiles-manager/backups/` | `DOTFILES_MANAGER_STATE_DIR` | Automatic pre-save backups (`<state>/backups/<id>/`) |

> **Tip:** You can generate an empty registry file at any time with:
> ```bash
> python3 dotfiles_engine.py init-registry
> ```

---

## Registry Structure (`dotfiles-manager.json`)

```json
{
  "configs": [
    {
      "id": "wezterm-env",
      "name": "WezTerm Env",
      "tagline": "Custom terminal environment flags",
      "category": "Terminals",
      "brandColor": "#4E49EE",
      "icon": "\uf120",
      "path": "~/.config/wezterm/env.conf",
      "format": "kv",
      "reload": "",
      "curatedOnly": true,
      "schema": {
        "FONT_SIZE": {
          "label": "Font Size",
          "section": "Typography",
          "type": "float",
          "min": 8.0,
          "max": 28.0,
          "step": 0.5,
          "default": 13.0,
          "description": "Base terminal font size in points"
        }
      }
    }
  ],
  "hiddenPresets": [
    "foot"
  ],
  "schemas": {
    "ghostty": {
      "background-blur": {
        "label": "Background Blur",
        "section": "Appearance",
        "type": "int",
        "min": 0,
        "max": 40,
        "step": 2,
        "description": "Blur radius behind transparent background"
      }
    }
  }
}
```

### Registry Entry Fields

| Field | Type | Required | Description |
|---|---|---|---|
| `id` | `string` | Yes | Unique lowercase identifier (sanitized to `[a-z0-9._-]`). Matches a built-in preset ID to override its path, reload command, or schema. |
| `name` | `string` | No | Display title shown in the library and header. |
| `tagline` | `string` | No | Short subtitle shown underneath the app name. |
| `category` | `string` | No | Grouping bucket: `"Omarchy"`, `"Terminals"`, `"Editors & Dev"`, `"Tools"`, or `"Custom"`. |
| `brandColor` | `string` | No | Hex accent color (e.g. `"#7AA2F7"`) used for the icon tile and active controls. |
| `icon` | `string` | No | Nerd Font glyph fallback when no SVG/PNG icon is matched. |
| `iconCandidates` | `string[]` | No | Ordered list of absolute image paths or filenames inside `assets/icons/`. |
| `path` | `string` | Yes | Target config file path (supports `~` and environment variables). |
| `format` | `string` | No | Parser/writer format (defaults to `"auto"`). |
| `reload` | `string` | No | Shell command executed when pressing `r` or clicking Reload. |
| `curatedOnly` | `bool` | No | When `true`, hides uncurated keys until the user toggles Raw Mode (`{ }`). |
| `apply` | `object` | No | Map of `key -> [command, arg, ...]` to apply specific keys via a CLI command instead of direct file writes. |
| `schema` | `object` | No | Map of `config_key -> field_definition` (merged with `schemas[id]` and `dotfiles-schemas.json`). |

---

## Supported Config Formats

| Format Token | Syntax Example | Typical Apps | Notes |
|---|---|---|---|
| `auto` | *(inferred)* | Any | Infers format from filename, extension, and file contents |
| `toml` | `[font]\nsize = 12.0` | Alacritty, Starship | Preserves comments, section order, and inline tables |
| `kv` | `font-size = 13` | Ghostty, btop, `.env` | Preserves comments and repeated keys (`occurrence` indexed) |
| `space-kv` | `font_size 13.0` | Kitty | Space-separated `key value` lines |
| `ini` | `[main]\nfont=monospace` | Foot, Git, Plain, GTK | Preserves `[section]` headers and comments |
| `hyprlua` | `hl.config({ general = { gaps_in = 5 } })` | Omarchy Hyprland `.lua` | Patches active or commented blocks inside `hl.config` |
| `hyprconf` | `general {\n  gaps_in = 5\n}` | Standard Hyprland `.conf` | Block-aware nested `section.key` syntax |
| `tmux` | `set -g mouse on` | Tmux (`tmux.conf`) | Preserves keybinds, `on`/`off`, and last-assignment precedence |
| `jsonc` | `{ /* comment */ "ui_font_size": 15 }` | Omarchy Shell, Zed | Targeted in-place JSON/JSONC token patching; preserves comments and layout |

---

## Schema Field Reference

Each key under `schema` (using dotted paths for nested formats like `general.gaps_in` or `bar.position`) accepts the following properties:

```json
{
  "bar.background": {
    "label": "Bar Background",
    "section": "Bar",
    "type": "select",
    "control": "swatch",
    "options": [
      { "value": "none", "label": "Clear", "swatch": "none", "tooltip": "No strip behind the bar" },
      { "value": "glassy", "label": "Glassy", "swatch": "glassy", "tooltip": "Blur what is behind the bar" },
      { "value": "opaque", "label": "Solid", "swatch": "opaque", "tooltip": "Solid themed strip" }
    ],
    "default": "none",
    "defaultSource": "omarchy",
    "description": "How the bar sits on the desktop"
  }
}
```

### Field Properties

| Property | Type | Description |
|---|---|---|
| `label` | `string` | Human-readable display label (auto-humanized from key if omitted). |
| `section` | `string` | Visual grouping header inside the settings panel (defaults to `"General"`). |
| `type` | `string` | Value type: `"string"`, `"bool"`, `"int"`, `"float"`, or `"select"`. |
| `control` | `string` | Optional UI control override: `"position"`, `"swatch"`, `"segmented"`, `"toggle"`, `"slider"`, `"dropdown"`, or `"text"`. |
| `options` | `array` | Allowed values for `"select"` (strings or `{ value, label, swatch?, tooltip? }` objects). |
| `min` / `max` / `step` | `number` | Numeric range and increment. Providing `min` and `max` (`max > min`) enables the interactive slider control. |
| `default` | `any` | Fallback value shown when the key is absent from the file. |
| `defaultSource` | `string` | Set to `"omarchy"` only when the default is defined by Omarchy itself; otherwise absent keys display *"Not written in this file"*. |
| `description` | `string` | Short helper description displayed beneath the setting label. |

### Control Resolution Order

In [`SettingRow.qml`](../SettingRow.qml), controls are chosen in this order:
1. Explicit `control` of `"position"`, `"swatch"`, or `"segmented"` → `ChoiceField`
2. `control: "toggle"` or `type: "bool"` → Switch
3. `control: "slider"` or numeric (`int`/`float`) with `min < max` → Slider + `-`/`+` nudgers
4. `control: "dropdown"` or `type: "select"` with `options` → Dropdown
5. Everything else → Text field with `Save` button

---

## Standalone Schemas (`dotfiles-schemas.json`)

To keep schemas separate from personal paths or share them across machines, place them in `~/.config/omarchy/dotfiles-schemas.json` keyed by config ID:

```json
{
  "starship": {
    "add_newline": {
      "label": "Blank Line Before Prompt",
      "section": "Layout",
      "type": "bool",
      "default": true
    },
    "command_timeout": {
      "label": "Command Timeout (ms)",
      "section": "Performance",
      "type": "int",
      "min": 100,
      "max": 3000,
      "step": 100,
      "default": 500
    }
  }
}
```

Schemas merge cleanly in order of precedence:
1. Built-in preset schema (`BUILTIN_PRESETS`)
2. External schemas (`~/.config/omarchy/dotfiles-schemas.json`)
3. Registry schemas (`dotfiles-manager.json` → `schemas[id]` and `configs[].schema`)
