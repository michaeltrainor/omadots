# Changelog

All notable changes to **Omadots** (`mtd3v.dotfiles`) are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.1.0] - 2026-12-15

### Added
- **Visual choice controls (`ChoiceField.qml`)**: Dedicated position pad (top/bottom/left/right screen edges), material swatch chips (`clear`, `glassy`, `solid`, `auto`), and segmented pickers for curated settings.
- **Native Omarchy CLI integration**: Changing `Omarchy Shell` bar position/background and dock position/background/visibility now delegates directly to `omarchy bar` and `omarchy dock` commands.
- **Targeted JSONC patching**: Updating idle timers in `~/.config/omarchy/shell.json` or settings in `~/.config/zed/settings.json` edits only the targeted key while preserving comments, formatting, and untouched bar layout structures.
- **Omarchy default attribution**: Settings not explicitly written in a config file are labeled as Omarchy defaults only when `defaultSource: "omarchy"` is defined.
- **Two-step "Commit all" confirmation**: Committing an entire git repository now requires an explicit confirmation step to prevent accidental staging of unrelated files.
- **Full brand identity & documentation suite**: Added vector/raster brand kit under `assets/brand/`, `docs/` guides (User Guide, Custom Schemas, Architecture, CLI Reference, Branding), MIT license, contributor guidelines, and GitHub Actions CI.

### Changed
- Improved `SettingRow.qml` control selection logic to prioritize explicit schema `control` hints before falling back to inferred types.
- Expanded unit test coverage (`tests/test_dotfiles_engine.py`) for JSONC comment/layout preservation, Omarchy default alignment, and tmux server flag precedence.

## [1.0.0] - 2026-12-15

### Added
- Initial release of the **Omadots** (`mtd3v.dotfiles`) Omarchy shell bar plugin.
- Curated, branded presets for 13 Omarchy and desktop apps (`Omarchy Shell`, `Hyprland Look & Feel`, `Hyprland Input`, `Ghostty`, `Foot`, `Alacritty`, `Kitty`, `Zed`, `Plain`, `Git`, `Starship`, `Tmux`, `btop`).
- Line- and comment-preserving parsers and atomic writers for `toml`, `kv`, `space-kv`, `ini`, `hyprlua`, `hyprconf`, `tmux`, and `jsonc`.
- Automatic timestamped backup snapshots before every write with one-click restore.
- Built-in git status detection, per-file commit, reload execution, and raw editor handoff via `omarchy-launch-editor`.
- Mouse-driven Omarchy bar panel with click/hover visual controls, right-click raw editor handoff, optional keyboard shortcuts, and IPC toggle (`omarchy-shell mtd3v.dotfiles toggle`).
