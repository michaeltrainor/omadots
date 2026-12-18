<p align="center">
  <img src="assets/brand/hero-banner.png" alt="Omadots — One-stop Omarchy Settings Hub powered by Omarchy Agents" width="100%">
</p>

<h1 align="center">Omadots</h1>

<p align="center">
  <strong>The one-stop native Settings Hub for <a href="https://omarchy.org">Omarchy</a> — powered by Omarchy Agents and a lightweight Bar Quick Menu.</strong><br>
  Manage Omarchy system settings, updates, snapshots, Hyprland, terminals, editors, and CLI tools from one native Qt Quick desktop app — and let any installed Omarchy agent (Grok, Antigravity, Claude Code, Codex, OpenCode, Pi, and more) find settings, audit performance, and apply safe rollbackable optimization bundles.
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-7AA2F7?style=flat-square&labelColor=0B0F19" alt="MIT License"></a>
  <a href="manifest.json"><img src="https://img.shields.io/badge/plugin-mtd3v.dotfiles-00D2FF?style=flat-square&labelColor=0B0F19" alt="Companion Bar Plugin"></a>
  <a href="CHANGELOG.md"><img src="https://img.shields.io/badge/version-2.0.0-6366F1?style=flat-square&labelColor=0B0F19" alt="Version 2.0.0"></a>
  <a href=".github/workflows/ci.yml"><img src="https://img.shields.io/badge/tests-32%20passing-10B981?style=flat-square&labelColor=0B0F19" alt="32 Tests Passing"></a>
  <a href="docs/ARCHITECTURE.md"><img src="https://img.shields.io/badge/stack-C%2B%2B20%20Qt6%20%2B%20Python%203.11%2B-8B9BB4?style=flat-square&labelColor=0B0F19" alt="C++20 Qt6 + Python"></a>
</p>

<p align="center">
  <a href="#whats-new-in-v20">What's New in v2.0</a> •
  <a href="#built-in-omarchy-agent-integration">Omarchy Agents</a> •
  <a href="#companion-bar-quick-menu">Bar Quick Menu</a> •
  <a href="#installation">Installation</a> •
  <a href="#supported-modules--apps">Supported Modules</a> •
  <a href="#documentation">Docs</a>
</p>

---

## What's New in v2.0

Omadots evolved from a bar popover into a **two-part native desktop architecture**:

1. **Standalone Native Desktop App (`omadots`)** — Built in **C++20 + Qt 6 Quick**, live-following your active Omarchy theme (`~/.config/omarchy/current/theme/colors.toml`), with single-instance IPC deep-linking, global **`Ctrl+K`** search across every setting and action, and a persistent sub-5ms settings engine worker.
2. **One-Stop Omarchy System Coverage** — Controls both live **`omarchy` CLI system modules** (Themes, Fonts, Icon Sets, Global Text Scale, Power Profiles, Animations/Night Light/Idle/DND toggles, Default Apps, DNS, Release Channels, Updates, Bootable Snapshots, Service Restarts) **and** 21+ curated app dotfiles (`Hyprland`, `Omarchy Shell`, `Ghostty`, `Foot`, `Alacritty`, `Kitty`, `Zed`, `Plain`, `Helix`, `Git`, `Starship`, `Tmux`, `btop`, `Yazi`, `MPV`, `Mako`, `Bat`, `Cava`, `Fastfetch`, plus any custom config).
3. **Native Omarchy Agents Integration (`Ctrl+G`)** — Runs your installed **Omarchy coding agents** directly (Grok, Antigravity, Claude Code, Codex, OpenCode, Pi, OMP, Cursor Agent, Copilot) using Omarchy's own agent accounts and default agent selection — **zero manual API keys required**.
4. **Atomic Rollback Bundles** — Every optimization pass or multi-setting fix snapshots every touched config into a single bundle under `~/.local/state/omarchy/dotfiles-manager/bundles/` so you can undo an entire optimization pass in one click.
5. **Lightweight Companion Bar Plugin (`mtd3v.dotfiles`)** — Slimmed down into a zero-idle-overhead quick-access shortcut menu for system updates, one-click wallpaper cycling, **Pinned Quick Settings** (pin any setting with `📌` in the app), and instant deep-links into the standalone app.

---

## Built-in Omarchy Agent Integration

Press **`Ctrl+G`** (or click **Omarchy Agent** in the sidebar / bar plugin) to use any installed Omarchy agent right inside Omadots:

- **Use Any Omarchy Agent, Zero API Keys** — Automatically detects installed agents (`grok`, `agy`, `claude`, `codex`, `opencode`, `pi`, `omp`, `cursor-agent`, `copilot`), reads signed-in status from `omarchy agent account list`, follows `omarchy default agent` in **Auto** mode, or lets you switch agents in one click right from the panel header.
- **Natural-Language Setting Finder** — Ask *"Where do I turn off window animations or adjust touchpad scroll speed?"* and get clickable **Jump to Setting** links across all Omarchy modules and installed apps.
- **Hardware-Aware Performance & Efficiency Audit** — Click **⚡ Audit Performance** to analyze your real read-only hardware profile (CPU, GPU, RAM, form factor, power state) alongside your active Omarchy, Hyprland, terminal, and tool configs.
- **Offline Efficiency Score Included** — Even completely offline, the Overview dashboard calculates an instant local Efficiency Score (`A`–`D`) with one-click local optimizations (e.g. Hyprland VFR, Tmux `escape-time`, btop refresh interval, MPV hardware decoding, Git histogram diffs).
- **Safe Structured Apply Plans** — Agents never edit files blindly. They emit a structured `omadots-plan` validated against Omadots' schemas and allowlists, presented as a checkbox diff list (`current → proposed`) and applied as an undoable **Rollback Bundle**.
- **In-App Schema Authoring** — On the **Discover Apps** page, click **✨ Curate with Agent** on any unregistered `~/.config` file to generate, dry-run validate, and install visual controls immediately.
- **One-Click Terminal Handoff & Privacy Preview** — Jump to a full interactive `omarchy agent prompt` terminal anytime, and inspect the exact PII-redacted JSON context sent to your agent via the **Payload Preview** (`👁`) button.

---

## Companion Bar Quick Menu

The Omarchy bar widget (`mtd3v.dotfiles`) stays ultra-lightweight and focused on daily shortcuts:

- **Left-click**: Opens the compact Quick Menu showing Omarchy update status, one-click **Update System** (`omadots --run-update`), **Updates & Snapshots**, **Next Wallpaper**, your **Pinned Quick Settings**, and deep-link pills (`Appearance`, `Performance`, `Hyprland`, `Discover`, `Bundles`, `Ask Agent`).
- **Right-click**: Launches or focuses the standalone `omadots` app immediately.

---

## Supported Modules & Apps

### Live Omarchy System Modules
- **Appearance & Themes** — Live desktop theme, monospace font, icon set, global text scale, wallpaper intro
- **Power & Performance** — Power profiles (`power-saver` / `balanced` / `performance`), animations/blur/shadows, stay-awake/idle, night light, screensaver, suspend, do-not-disturb
- **Default Apps & DNS** — Preferred terminal, editor, browser, coding agent, and system DNS resolver
- **System & Channels** — Release channel (`stable` / `rc` / `edge` / `dev`), fullscreen desktop mode, crash capture, Herdr theme sync
- **Updates, Snapshots & Maintenance Hub** — Live streaming `omarchy update` console, AUR/mise/firmware updates, pacman cache pruning, orphan cleanup, bootable snapshots, and one-click service restarts (`shell`, `hyprctl`, `audio`, `bluetooth`, `wifi`)

### Curated File-Backed Presets (Comment-Preserving Atomic Writes)
`Omarchy Shell` · `Hyprland Look & Feel` · `Hyprland Input` · `Hyprland Monitors` · `Ghostty` · `Foot` · `Alacritty` · `Kitty` · `Zed` · `Plain` · `Helix` · `Git` · `Starship` · `Tmux` · `btop` · `Yazi` · `MPV` · `Mako` · `Bat` · `Cava` · `Fastfetch` + unlimited discovered & custom dotfiles across `toml`, `kv`, `space-kv`, `ini`, `hyprlua`, `hyprconf`, `tmux`, and `jsonc`.

---

## Installation

### 1. Build & Install the Standalone App

Requires `cmake`, `ninja`, `g++`, Qt 6 (`qt6-base`, `qt6-declarative`, `qt6-svg`), and Python 3.11+ (all pre-installed on Omarchy):

```bash
git clone https://github.com/michaeltrainor/omadots.git ~/Work/omadots
cd ~/Work/omadots
./bin/build
```

This release-builds `omadots`, installs `~/.local/bin/omadots`, bundles the engine into `~/.local/share/omadots/`, and registers the **Omadots** desktop entry in your Omarchy Apps launcher.

### 2. Link the Companion Bar Quick Menu Plugin

```bash
mkdir -p ~/.config/omarchy/plugins
ln -s ~/Work/omadots ~/.config/omarchy/plugins/mtd3v.dotfiles
omarchy plugin validate ~/.config/omarchy/plugins/mtd3v.dotfiles
omarchy bar put mtd3v.dotfiles --section right
```

### 3. CLI Deep Links & Keybinds

```bash
omadots                           # Open or focus Omadots
omadots --page updates            # Open Updates & Snapshots hub
omadots --run-update              # Jump to Updates and run `omarchy update`
omadots --config hyprland-look    # Jump straight to Hyprland Look & Feel
omadots --search "font"           # Open global Ctrl+K search pre-filled
omadots --ask-agent               # Open directly with the Omarchy Agent panel
```

---

## Development & Testing

```bash
# Run Python engine v1 + v2 unit tests (25 tests)
python3 -m unittest discover -s tests -v

# Build & run C++20 / Qt6 offscreen app tests (7 tests)
cmake -S app -B build -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build build --parallel
QT_QPA_PLATFORM=offscreen ctest --test-dir build --output-on-failure

# Validate companion Omarchy bar plugin
omarchy plugin validate ~/Work/omadots
```

---

## Documentation

- **[Architecture](docs/ARCHITECTURE.md)** — Standalone C++20/Qt6 app, persistent JSONL engine, Omarchy Agent runner, single-instance IPC, and thin bar plugin design.
- **[CLI & IPC Reference](docs/CLI_REFERENCE.md)** — `omadots` CLI deep links and all `dotfiles_engine.py` v2 subcommands.
- **[Custom Schemas & Registry](docs/CUSTOM_SCHEMAS.md)** — Extending Omadots with custom apps, schemas, and visual controls.
- **[User Guide](docs/USER_GUIDE.md)** & **[Brand Kit](docs/BRANDING.md)** & **[Changelog](CHANGELOG.md)**.

---

## License

Released under the [MIT License](LICENSE). Copyright © 2026 [Michael Trainor](https://github.com/michaeltrainor).
