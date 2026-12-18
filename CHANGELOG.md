# Changelog

All notable changes to **Omadots** are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [2.0.0] - 2026-12-18

### Added
- **Standalone Native Desktop App (`app/`, C++20 + Qt 6 Quick)**: Full 3-pane Omarchy Settings Hub with live Omarchy theme watching (`~/.config/omarchy/current/theme/colors.toml`), global `Ctrl+K` Command & Settings Palette, single-instance `QLocalServer` deep-linking (`--page`, `--config`, `--search`, `--ask-agent`, `--run-update`), and `./bin/build` installer + `.desktop` launcher entry.
- **Native Omarchy Agents Integration (`AgentClient` + `AgentPanel.qml` + `engine/agent_helpers.py`)**: Runs any installed Omarchy coding agent (Grok, Antigravity, Claude Code, Codex, OpenCode, Pi, OMP, Cursor Agent, Copilot) directly via Omarchy's own agent installations and accounts — zero manual API keys. Includes inline agent switcher, account status from `omarchy agent account list`, live streaming preview, clickable jump pills, hardware-aware Performance & Efficiency Audits, structured `omadots-plan` diff review, in-app schema generation (`✨ Curate with Agent`), interactive terminal handoff (`omarchy agent prompt`), PII redaction, and Payload Preview.
- **Live Omarchy System Providers (`engine/omarchy_system.py`)**: First-class interactive modules for **Appearance & Themes**, **Power & Performance**, **Default Apps & DNS**, **System & Channels**, plus a dedicated **Updates, Snapshots & Maintenance** hub with a live streaming console (`CommandRunner`).
- **Hardware Profiler & Offline Efficiency Score (`engine/profiler.py`)**: Collects read-only hardware/power facts (ignoring peripheral HID batteries) and computes an instant offline Efficiency Score with one-click fixes.
- **Atomic Multi-File Change Bundles & Pinned Quick Settings (`engine/bundles.py`)**: Validates and applies multi-setting plans atomically with one-click full bundle rollback, and syncs pinned settings (`📌`) between the standalone app and the bar plugin.
- **Expanded App Presets (`engine/extra_presets.py`)**: Added curated presets for `Hyprland Monitors`, `Yazi`, `Helix`, `MPV`, `Mako`, `Bat`, `Cava`, and `Fastfetch` with `createOnSave` support for installed tools.
- **Persistent JSON-Lines Engine Worker (`dotfiles_engine.py serve`)**: Sub-5ms in-app engine communication without per-click Python startup overhead.
- **Expanded Test Suite**: Added `tests/test_engine_v2.py` and C++/Qt6 offscreen tests in `tests/app/test_app_core.cpp`, plus GitHub Actions Qt6 build & test CI.

### Changed
- **Thin Companion Bar Plugin (`BarWidget.qml`)**: Streamlined from a 1,761-line full editor into a fast, zero-idle-overhead Quick Menu focused on system updates, one-click actions, synced Pinned Quick Settings, and deep-linking into the standalone `omadots` app (right-click launches the app directly).

## [1.2.0] - 2026-12-15

### Added
- **Local dotfile discovery (`discover`)**: Safely scans `~/.config` for unregistered, parseable dotfiles while excluding secrets, credentials, caches, and binary files.
- **Registry & schema validator (`validate`)**: Checks `dotfiles-manager.json` and `dotfiles-schemas.json` for schema types, control specs, numeric bounds, hex colors, secret-path safety, and optional `--dry-run` inspection.
- **Omarchy Agent discovery & schema authoring (`agent-prompt` + `skills/omadots-discover/SKILL.md`)**: Built-in **Discover** drawer in the Apps Library and **Analyze with Agent** toolbar action launch `omarchy agent prompt` with a bundled discovery skill so the user's Omarchy coding agent can analyze any app's config and defaults, author curated visual schemas, and self-verify them.
- **Scroll-safe `ValueSlider` & editable numeric inputs**: Replaced wheel-capturing sliders with a custom press-and-drag slider alongside an editable numeric input field so scrolling the settings list never accidentally changes values.

### Changed
- Refreshed **Precision Dark** branding assets (`hero-banner.png`, `social-preview.png`, `wordmark-dark.svg`, `wordmark-light.svg`), `README.md`, and `docs/` to reflect v1.2 native desktop settings positioning, local discovery, and Omarchy Agent authoring.

## [1.1.0] - 2026-12-15

### Added
- **Visual choice controls (`ChoiceField.qml`)**: Dedicated position pad (top/bottom/left/right screen edges), material swatch chips (`clear`, `glassy`, `solid`, `auto`), and segmented pickers for curated settings.
- **Native Omarchy CLI integration**: Changing `Omarchy Shell` bar position/background and dock position/background/visibility now delegates directly to `omarchy bar` and `omarchy dock` commands.
- **Targeted JSONC patching**: Updating idle timers in `~/.config/omarchy/shell.json` or settings in `~/.config/zed/settings.json` edits only the targeted key while preserving comments, formatting, and untouched bar layout structures.
- **Omarchy default attribution**: Settings not explicitly written in a config file are labeled as Omarchy defaults only when `defaultSource: "omarchy"` is defined.
- **Two-step "Commit all" confirmation**: Committing an entire git repository now requires an explicit confirmation step to prevent accidental staging of unrelated files.
- **Full brand identity & documentation suite**: Added vector/raster brand kit under `assets/brand/`, `docs/` guides (User Guide, Custom Schemas, Architecture, CLI Reference, Branding), MIT license, contributor guidelines, and GitHub Actions CI.

## [1.0.0] - 2026-12-15

### Added
- Initial release of the **Omadots** (`mtd3v.dotfiles`) Omarchy shell bar plugin with 13 curated presets, 8 comment-preserving formats, atomic backups, restore, reload, and git commit support.
