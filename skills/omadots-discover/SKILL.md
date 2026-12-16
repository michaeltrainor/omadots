---
name: omadots-discover
description: Discover desktop dotfiles on an Omarchy machine, analyze their configuration options and defaults, and generate validated Omadots registry entries and visual control schemas in ~/.config/omarchy/dotfiles-manager.json and ~/.config/omarchy/dotfiles-schemas.json.
---

# Omadots Dotfile Discovery & Schema Authoring

Use this skill whenever the user wants to discover desktop dotfiles on their machine, add a new app to **Omadots** (`mtd3v.dotfiles`), or upgrade an existing dotfile into a polished visual settings panel.

## Core Principles

1. **Never edit the user's dotfiles during discovery or schema generation.** Only write to Omadots' own metadata files:
   - Registry: `~/.config/omarchy/dotfiles-manager.json`
   - Schemas: `~/.config/omarchy/dotfiles-schemas.json`
2. **Never read, scan, or register secrets or credentials.** Skip `~/.ssh`, `~/.gnupg`, `~/.aws`, `~/.kube`, `~/.config/gh`, password managers, keyrings, browser profiles, `.env` files, and any file containing `secret`, `token`, `auth`, `cred`, `password`, `oauth`, `private`, or `.pem`/`.key`.
3. **Curate ruthlessly (`curatedOnly: true`).** Only surface clean, high-value, scalar user settings (appearance, typography, layout, behavior, performance). Keep keybindings, plugin lists, scripts, `include` directives, and credential helpers out of curated schemas so Omadots never damages structural config lines.
4. **Honest defaults.** Only set `"defaultSource": "omarchy"` when the default genuinely comes from Omarchy's shipped defaults. Otherwise omit `defaultSource` (or include `default` without `defaultSource`).
5. **Transparent reload commands.** Only set `"reload"` to a safe, standard reload command for that app (e.g. `hyprctl reload`, `pkill -SIGUSR1 kitty`, `tmux source-file ~/.config/tmux/tmux.conf`). Always tell the user what reload commands you configured.

---

## Workflow

### Step 1: Locate the Omadots Engine

Find `dotfiles_engine.py` in the installed plugin directory (usually `~/.config/omarchy/plugins/mtd3v.dotfiles/dotfiles_engine.py` or `~/Work/omadots/dotfiles_engine.py`).

### Step 2: Discover Candidates (When Discovering)

Run Omadots' built-in safe scanner first:

```bash
python3 ~/.config/omarchy/plugins/mtd3v.dotfiles/dotfiles_engine.py discover
```

Review the returned candidates alongside any apps the user explicitly named. If doing a broad desktop scan, present the top 3–6 high-value unregistered apps (e.g., `yazi`, `zellij`, `lazygit`, `wezterm`, `mpv`, `fastfetch`, `mako`, `waybar`, `bat`, `cava`, `neovide`) and confirm which ones the user wants to add unless they already asked for specific apps.

### Step 3: Analyze Each Target Config

For each target app:
1. Read the user's actual config file (read-only) to understand its format, structure, and existing overrides.
2. Check the app's documentation, `--help`, man page, or shipped default config (e.g. `/usr/share/<app>/`, `/usr/share/omarchy/default/`) to learn:
   - Exact supported key names (dotted paths for nested formats like TOML, INI, JSONC, Hyprland)
   - Real enum options for `select` / `segmented` / `dropdown` controls
   - Sensible numeric `min`, `max`, and `step` values for `slider` controls
   - Clean section groupings (`Appearance`, `Font`, `Layout`, `Behavior`, `Performance`, etc.)
   - Whether a local SVG/PNG icon exists (e.g. `/usr/share/icons/hicolor/...`, `/usr/share/pixmaps/...`) or choose a matching Nerd Font glyph and tasteful `brandColor` hex.
3. Match the right Omadots parser format:
   - `toml` — TOML files (`starship.toml`, `alacritty.toml`, `yazi.toml`, `helix/config.toml`)
   - `kv` — `key = value` files (`ghostty/config`, `btop.conf`, `mpv.conf`, `mako/config`)
   - `space-kv` — space-separated `key value` files (`kitty.conf`)
   - `ini` — `[section]` INI files (`foot.ini`, `gitconfig`, `plain/settings.conf`, `cava/config`)
   - `hyprlua` — Omarchy Hyprland `hl.config(...)` Lua files
   - `hyprconf` — Standard Hyprland `.conf` files
   - `tmux` — Tmux `set -g ...` files
   - `jsonc` — JSON / JSON-with-comments (`shell.json`, `zed/settings.json`, `fastfetch/config.jsonc`, `waybar/config.jsonc`)

### Step 4: Choose Controls Wisely

| Setting Kind | Schema Spec |
|---|---|
| Boolean on/off | `"type": "bool"` |
| Bounded number | `"type": "int"` or `"float"` with `"min"`, `"max"`, `"step"` (renders a slider) |
| 2–4 short choices | `"type": "select", "control": "segmented", "options": [{"value": "...", "label": "..."}]` |
| 5+ choices / longer names | `"type": "select", "options": ["...", "..."]` (renders a dropdown) |
| Screen edges (`top`/`bottom`/`left`/`right`) | `"type": "select", "control": "position", "options": [...]` |
| Free-form string (font family, format) | `"type": "string"` |

Aim for **6 to 14** of the highest-impact settings per app, grouped into 2–4 crisp sections with concise `label` and `description` strings.

### Step 5: Write Registry & Schema Entries (Non-Destructively)

1. Read existing `~/.config/omarchy/dotfiles-manager.json` (or initialize with `dotfiles_engine.py init-registry`).
2. Read existing `~/.config/omarchy/dotfiles-schemas.json` (or start with `{}`).
3. **Merge** — never wipe other user entries or schemas!
4. Add or update the app entry under `configs` in `dotfiles-manager.json`:

```json
{
  "id": "yazi",
  "name": "Yazi",
  "tagline": "Terminal file manager layout & previews",
  "category": "Tools",
  "brandColor": "#F59E0B",
  "icon": "\uf07c",
  "path": "~/.config/yazi/yazi.toml",
  "format": "toml",
  "reload": "",
  "curatedOnly": true
}
```

5. Add or update its schema under `schemas["yazi"]` in `~/.config/omarchy/dotfiles-schemas.json`:

```json
{
  "yazi": {
    "mgr.show_hidden": {
      "label": "Show Hidden Files",
      "section": "Manager",
      "type": "bool",
      "default": false,
      "description": "Display dotfiles in directory listings"
    },
    "mgr.sort_by": {
      "label": "Sort Order",
      "section": "Manager",
      "type": "select",
      "control": "segmented",
      "options": [
        { "value": "natural", "label": "Natural" },
        { "value": "alphabetical", "label": "A–Z" },
        { "value": "mtime", "label": "Modified" },
        { "value": "size", "label": "Size" }
      ],
      "default": "natural",
      "description": "Default file sorting method"
    }
  }
}
```

### Step 6: Validate & Verify Before Finishing (Required!)

Run BOTH validation and inspection on every added or modified config ID:

```bash
python3 ~/.config/omarchy/plugins/mtd3v.dotfiles/dotfiles_engine.py validate --dry-run --id <id>
python3 ~/.config/omarchy/plugins/mtd3v.dotfiles/dotfiles_engine.py inspect --id <id>
```

Confirm:
- `validate` exits `0` with `"valid": true` and `"errors": []`.
- `inspect` returns `"ok": true` with the expected sections and parsed values from the user's actual file.
- If there are any errors or warnings, fix them and re-run until clean.

Finally, summarize for the user:
- Which apps were added/updated (and their config paths)
- How many curated controls were generated per app
- Any `reload` commands configured
- Remind them to click Refresh in Omadots (or reopen the panel) to see the new settings immediately.
