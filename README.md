<p align="center">
  <img src="assets/brand/hero-banner.png" alt="Omadots — Native desktop settings for your Omarchy dotfiles" width="100%">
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
  <a href=".github/workflows/ci.yml"><img src="https://img.shields.io/badge/tests-18%20passing-10B981?style=flat-square&labelColor=0B0F19" alt="18 Tests Passing"></a>
  <a href="docs/ARCHITECTURE.md"><img src="https://img.shields.io/badge/stack-QML%20%2B%20Python%203.11%2B-8B9BB4?style=flat-square&labelColor=0B0F19" alt="QML + Python 3.11+"></a>
</p>

<p align="center">
  <a href="#features">Features</a> •
  <a href="#discover--omarchy-agent">Discover &amp; Agent</a> •
  <a href="#supported-apps--formats">Supported Apps</a> •
  <a href="#installation">Installation</a> •
  <a href="#using-omadots">Using Omadots</a> •
  <a href="#documentation">Docs</a> •
  <a href="docs/BRANDING.md">Brand Kit</a>
</p>

---

**Omadots** (`mtd3v.dotfiles`) puts a clean, native settings panel right in your Omarchy desktop bar. Instead of tracking down config paths and memorizing syntax across a dozen tools, Omadots detects the apps you actually have installed, pairs every setting with a tactile control built for it, preserves your comments and includes on save, and backs up every change automatically — complete with one-click reload, local discovery, Omarchy Agent schema authoring, and Git commits.

---

## Features

- **Curated, App-Branded Settings** — Automatically surfaces installed tools from 13 built-in presets across Omarchy, Terminals, Editors & Dev, and CLI Tools, complete with app icons and brand accent styling.
- **Tactile, Scroll-Safe Controls** — Every setting renders the control that fits its data: a 4-edge **position pad**, **material swatches** (`Clear`, `Glassy`, `Solid`, `Auto`), **segmented pickers**, **switches**, **scroll-safe sliders** (`ValueSlider`) with `-`/`+` nudgers and direct editable numeric inputs, **dropdowns**, and **text fields**. Scrolling the panel never accidentally changes a slider value.
- **Native Omarchy Bar & Dock Integration** — Bar and dock placement, shelf materials, and visibility invoke `omarchy bar` and `omarchy dock` directly, while idle timers patch `shell.json` in place without disturbing your bar layout. Unset keys show an Omarchy default badge only when that default comes from Omarchy itself.
- **Local Discovery & Omarchy Agent Authoring** — Scan `~/.config` locally for unregistered dotfiles (strictly skipping secrets, credentials, and caches), register any file in one click, or hand an app to **Omarchy Agent** to analyze its docs and generate a validated visual settings schema automatically.
- **Line- & Comment-Preserving Atomic Saves** — Updates exactly the targeted value across `toml`, `kv`, `space-kv`, `ini`, `hyprlua`, `hyprconf`, `tmux`, and `jsonc` while preserving comments, includes, and neighboring keys.
- **Automatic Backups & One-Click Restore** — Writes a timestamped snapshot to `~/.local/state/omarchy/dotfiles-manager/backups/` before every save (retaining up to 20 per config). Open the Backups drawer to inspect history or revert with one click.
- **Built-in Reload, Editor & Git Workflow** — Click to run an app's reload command, jump straight to `omarchy-launch-editor`, or commit the edited file. Repository-wide commits prompt for confirmation first.
- **Raw Escape Hatch (`{ }`)** — Inspect and edit every parsed key in a file — or add new keys — whenever you want to go beyond curated presets.
- **Effortless & Zero Idle Overhead** — Backed by a serialized Python 3.11+ standard-library engine invoked strictly on demand, with zero background daemons or idle timers.

---

## Discover & Omarchy Agent

Extend Omadots to any tool on your machine in seconds without writing schema JSON by hand:

1. **Local Safe Scan** — Click **Discover** in the panel (or run `dotfiles_engine.py discover`) to find unregistered, parseable dotfiles in `~/.config`. Secret and credential paths (`ssh`, `gnupg`, `aws`, `kube`, `gh`, keyrings, tokens, `.env`, `.pem`/`.key`) are excluded automatically.
2. **One-Click Register or Agent Analysis** — Click **`+`** to add a config immediately, or click **✨** to launch `omarchy agent prompt` with the bundled discovery skill ([`skills/omadots-discover/SKILL.md`](skills/omadots-discover/SKILL.md)).
3. **Validated Visual Schemas** — The agent inspects the app's config and docs (read-only), writes curated entries to `~/.config/omarchy/dotfiles-manager.json` and `~/.config/omarchy/dotfiles-schemas.json`, and self-verifies everything with `dotfiles_engine.py validate --dry-run`.

Link the bundled skill so any Omarchy coding agent can add apps to Omadots whenever you ask:

```bash
mkdir -p ~/.agents/skills
ln -s ~/Work/omadots/skills/omadots-discover ~/.agents/skills/omadots-discover
```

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

### Supported Formats

`auto` · `toml` · `kv` · `space-kv` · `ini` · `hyprlua` · `hyprconf` · `tmux` · `jsonc`

See [docs/CUSTOM_SCHEMAS.md](docs/CUSTOM_SCHEMAS.md) for the complete registry, schema, and control reference.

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

Omadots sits quietly in your Omarchy bar until you want to tune your desktop:

- **Open from the bar** — Click the Omadots icon to browse installed apps grouped by category, with live search and branded app tiles.
- **Edit with precision controls** — Drag scroll-safe sliders, type exact numeric values directly, nudge by step, pick screen edges or shelf swatches, and flip switches — with atomic saves and instant toast feedback.
- **One-click tools** — Reload the app, open the raw file in `omarchy-launch-editor`, browse or restore backups, commit changes to Git, analyze with Omarchy Agent (`✨`), or toggle Raw Mode (`{ }`) right from the panel header.
- **Jump straight to raw configs** — Right-click the bar icon anytime to open the current config file (or your registry JSON) directly in your editor.

*(Optional keyboard shortcuts are also supported — see the [User Guide](docs/USER_GUIDE.md#optional-keyboard-shortcuts).)*

---

## Documentation

- **[User Guide](docs/USER_GUIDE.md)** — Installation, panel workflow, Omarchy shell integration, discovery, backups, Git workflow, and troubleshooting.
- **[Custom Schemas & Registry](docs/CUSTOM_SCHEMAS.md)** — Extending Omadots with custom dotfiles, controls, formats, and shared schemas.
- **[Architecture](docs/ARCHITECTURE.md)** — QML frontend + stateless Python engine design, atomic writes, and safety contracts.
- **[CLI & IPC Reference](docs/CLI_REFERENCE.md)** — Direct `dotfiles_engine.py` commands (`list`, `inspect`, `set`, `discover`, `validate`, `agent-prompt`, `backups`, `restore`, `git-commit`), environment variables, and `omarchy-shell` IPC.
- **[Brand Guidelines & Asset Kit](docs/BRANDING.md)** — Precision Dark palette, voice & messaging, typography, SVG marks, wordmarks, and social preview assets.
- **[Changelog](CHANGELOG.md)** & **[Contributing](CONTRIBUTING.md)** — Release history and development guidelines.

---

## Development & Testing

`dotfiles_engine.py` uses only the Python 3.11+ standard library with zero external runtime dependencies.

```bash
# Run the full parser, writer, discovery, validation, backup, and git test suite
python3 -m unittest discover -s tests -v

# Validate Omarchy plugin manifest & structure
omarchy plugin validate ~/.config/omarchy/plugins/mtd3v.dotfiles
```

---

## License

Released under the [MIT License](LICENSE). Copyright © 2026 [Michael Trainor](https://github.com/michaeltrainor).
