<p align="center">
  <img src="assets/brand/hero-banner.png" alt="Omadots — Visual dotfiles settings hub for Omarchy" width="100%">
</p>

<h1 align="center">Omadots</h1>

<p align="center">
  <strong>Native desktop settings for your <a href="https://omarchy.org">Omarchy</a> dotfiles.</strong><br>
  Tweak Omarchy Shell, Hyprland, terminals, editors, and custom configs right from your bar — without hunting through files or breaking a single comment.
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-7AA2F7?style=flat-square&labelColor=0B0F19" alt="MIT License"></a>
  <a href="manifest.json"><img src="https://img.shields.io/badge/plugin-mtd3v.dotfiles-00D2FF?style=flat-square&labelColor=0B0F19" alt="Plugin ID"></a>
  <a href="CHANGELOG.md"><img src="https://img.shields.io/badge/version-1.2.0-6366F1?style=flat-square&labelColor=0B0F19" alt="Version 1.2.0"></a>
  <a href=".github/workflows/ci.yml"><img src="https://img.shields.io/badge/tests-18%20passing-10B981?style=flat-square&labelColor=0B0F19" alt="Tests Passing"></a>
  <a href="docs/USER_GUIDE.md"><img src="https://img.shields.io/badge/stack-QML%20%2B%20Python%203.11%2B-8B9BB4?style=flat-square&labelColor=0B0F19" alt="QML + Python 3.11+"></a>
</p>

<p align="center">
  <a href="#features">Features</a> •
  <a href="#supported-apps--formats">Supported Apps</a> •
  <a href="#installation">Installation</a> •
  <a href="#using-omadots">Using Omadots</a> •
  <a href="#documentation">Docs</a> •
  <a href="docs/BRANDING.md">Brand Kit</a>
</p>

---

**Omadots** (`mtd3v.dotfiles`) puts a clean, native settings panel right in your Omarchy desktop bar. Instead of tracking down config paths and memorizing syntax across a dozen tools, Omadots detects the apps you actually have installed, gives every setting a control that fits it, preserves your comments and includes on save, and backs up every change automatically — complete with one-click reload and Git commits.

---

## Features

- **Curated, App-Branded Settings** — Automatically surfaces installed tools from 13 built-in presets across Omarchy, Terminals, Editors & Dev, and CLI Tools, complete with app icons and brand accent styling.
- **Purpose-Built Controls** — Every setting renders the control that matches its data: a 4-edge **position pad**, **material swatches** (`Clear`, `Glassy`, `Solid`, `Auto`), **segmented pickers**, **switches**, **bounded sliders**, **dropdowns**, or **text inputs**.
- **Native Omarchy Bar & Dock Commands** — Bar and dock placement, shelf materials, and visibility invoke `omarchy bar` and `omarchy dock` directly, while idle timers patch `shell.json` in place without disturbing your bar layout. Unset keys show an Omarchy default badge only when that default comes from Omarchy itself.
- **Line- & Comment-Preserving Atomic Saves** — Updates exactly the targeted value across `toml`, `kv`, `space-kv`, `ini`, `hyprlua`, `hyprconf`, `tmux`, and `jsonc` while preserving comments, includes, and neighboring keys.
- **Automatic Backups & Instant Restore** — Writes a timestamped snapshot to `~/.local/state/omarchy/dotfiles-manager/backups/` before every save (retaining up to 20 per config). Open the Backups drawer to inspect history or revert with one click.
- **Built-in Reload, Editor & Git Workflow** — Click to run an app's reload command, jump straight to `omarchy-launch-editor`, or commit the edited file. Repository-wide commits prompt for confirmation first.
- **Raw Escape Hatch (`{ }`)** — Inspect and edit every parsed key in a file—or add new keys—whenever you want to go beyond curated presets.
- **Local Discovery & Omarchy Agent Schema Authoring** — Scan `~/.config` locally for unregistered dotfiles (strictly excluding secrets and credentials), add any file with one click, or launch `omarchy agent` right from the panel to analyze an app's config and docs and build a validated visual settings schema automatically.
- **Effortless & Zero Idle Overhead** — Open from your desktop bar, tune what you want, and get right back to work. Backed by a serialized Python stdlib engine with zero background daemons or idle timers.

---

## Supported Apps & Formats

### Built-in Curated Presets

| Category | App | Config Path | Format | Reload / Apply |
|---|---|---|---|---|
| **Omarchy** | Omarchy Shell | `~/.config/omarchy/shell.json` | `jsonc` | `omarchy bar` / `omarchy dock` + `omarchy-shell` |
| **Omarchy** | Hyprland Look & Feel | `~/.config/hypr/looknfeel.lua` | `hyprlua` | `hyprctl reload` |
| **Omarchy** | Hyprland Input | `~/.config/hypr/input.lua` | `hyprlua` | `hyprctl reload` |
| **Terminals** | Ghostty | `~/.config/ghostty/config` | `kv` | `pkill -SIGUSR2 ghostty` |
| **Terminals** | Foot | `~/.config/foot/foot.ini` | `ini` | — |
| **Terminals** | Alacritty | `~/.config/alacritty/alacritty.toml` | `toml` | Live reload |
| **Terminals** | Kitty | `~/.config/kitty/kitty.conf` | `space-kv` | `pkill -SIGUSR1 kitty` |
| **Editors & Dev** | Zed | `~/.config/zed/settings.json` | `jsonc` | Live reload |
| **Editors & Dev** | Plain | `~/.config/plain/settings.conf` | `ini` | — |
| **Editors & Dev** | Git | `~/.config/git/config` | `ini` | — |
| **Tools** | Starship | `~/.config/starship.toml` | `toml` | Next prompt |
| **Tools** | Tmux | `~/.config/tmux/tmux.conf` | `tmux` | `tmux source-file` |
| **Tools** | btop | `~/.config/btop/btop.conf` | `kv` | `pkill -SIGUSR2 btop` |

### Custom Dotfiles, Discovery & Omarchy Agent

Click **Discover** in the panel to scan `~/.config` for unregistered dotfiles — add them instantly or hand any app to **Omarchy Agent** (`omarchy agent prompt`) to analyze its options, ranges, and defaults and generate a validated visual schema in `~/.config/omarchy/dotfiles-schemas.json`.

You can also link the bundled agent skill so any Omarchy coding agent knows how to add apps to Omadots on request:

```bash
mkdir -p ~/.agents/skills
ln -s ~/Work/omadots/skills/omadots-discover ~/.agents/skills/omadots-discover
```

Supported formats: `auto`, `toml`, `kv`, `space-kv`, `ini`, `hyprlua`, `hyprconf`, `tmux`, and `jsonc`. See [docs/CUSTOM_SCHEMAS.md](docs/CUSTOM_SCHEMAS.md) for the full schema reference.

---

## Installation

Clone the repository and symlink it into Omarchy's plugins directory for live hot-reload:

```bash
git clone https://github.com/michaeltrainor/omadots.git ~/Work/omadots
mkdir -p ~/.config/omarchy/plugins
ln -s ~/Work/omadots ~/.config/omarchy/plugins/mtd3v.dotfiles
```

Validate the plugin and place it on the Omarchy status bar:

```bash
omarchy plugin validate ~/.config/omarchy/plugins/mtd3v.dotfiles
omarchy bar put mtd3v.dotfiles --section right
```

### Toggle via IPC or Hyprland Keybind

```bash
omarchy-shell mtd3v.dotfiles toggle
```

Example Hyprland binding (`~/.config/hypr/bindings.conf`):

```ini
bindd = SUPER SHIFT, D, Dotfiles settings, exec, omarchy-shell mtd3v.dotfiles toggle
```

---

## Using Omadots

Omadots lives quietly in your Omarchy bar and stays out of your way until you want to tweak your setup:

- **Open from the bar** — Click the Omadots icon to browse installed apps grouped by category, with live search and branded app tiles.
- **Edit with real controls** — Adjust gaps, fonts, bar/dock positions, shelf materials, and switches directly, with instant atomic saves and toast confirmations.
- **One-click tools** — Reload the app, open the raw file in `omarchy-launch-editor`, browse or restore backups, commit changes to Git, or toggle Raw Mode (`{ }`) straight from the panel header.
- **Jump straight to raw configs** — Right-click the bar icon anytime to open the current config file (or your registry JSON) directly in your editor.

*(Optional keyboard shortcuts are also supported — see the [User Guide](docs/USER_GUIDE.md#optional-keyboard-shortcuts).)*

---

## Documentation

- **[User Guide](docs/USER_GUIDE.md)** — Installation, navigation, Omarchy shell integration, backups, Git workflow, and troubleshooting.
- **[Custom Schemas & Registry](docs/CUSTOM_SCHEMAS.md)** — Extending Omadots with custom dotfiles, controls, formats, and shared schemas.
- **[Architecture](docs/ARCHITECTURE.md)** — QML frontend + stateless Python engine design, atomic writes, and safety contracts.
- **[CLI & IPC Reference](docs/CLI_REFERENCE.md)** — Direct `dotfiles_engine.py` commands, environment variables, and `omarchy-shell` IPC.
- **[Brand Guidelines & Asset Kit](docs/BRANDING.md)** — Precision Dark palette, typography, SVG marks, wordmarks, and social preview assets.
- **[Changelog](CHANGELOG.md)** & **[Contributing](CONTRIBUTING.md)** — Release history and development guidelines.

---

## Development & Testing

`dotfiles_engine.py` uses only the Python 3.11+ standard library with zero external runtime dependencies.

```bash
# Run the full parser, writer, backup, git, and sanitization test suite
python3 -m unittest discover -s tests -v

# Validate Omarchy plugin manifest & structure
omarchy plugin validate ~/.config/omarchy/plugins/mtd3v.dotfiles
```

---

## License

Released under the [MIT License](LICENSE). Copyright © 2026 [Michael Trainor](https://github.com/michaeltrainor).
