# Omadots (`mtd3v.dotfiles`)

A branded, keyboard-driven dotfiles settings hub for the [Omarchy](https://omarchy.org) shell.

## Features

- **Curated overrides for Omarchy and the apps it ships**: Shows `Omarchy Shell`, `Hyprland Look & Feel`, `Hyprland Input`, and installed tools (`Ghostty`, `Foot`, `Alacritty`, `Kitty`, `Zed`, `Plain`, `Git`, `Starship`, `Tmux`, `btop`) only when that app is present. Each setting uses the control that matches it: a position pad, material swatches, short segments, a switch, a slider, or a text field.
- **Omarchy's own commands for the bar and dock**: Position, background, and dock visibility call `omarchy bar` and `omarchy dock`. Idle timers are patched inside `shell.json` so the bar layout is left untouched. A value that is not in the file is labeled as an Omarchy default only when that default comes from Omarchy itself.
- **Line-preserving saves**: TOML, INI, key-value, Kitty, Hyprland, Tmux, and JSON/JSONC edits change the one value and keep comments, includes, and neighboring keys. A timestamped backup is stored under `~/.local/state/omarchy/dotfiles-manager/backups/` before every save (`b` restores).
- **Raw mode is an escape hatch**: `{ }` reveals every parsed key. That view can break includes, arrays, keybinds, and credential helpers, because those lines are not curated settings.
- **Reload, editor, and git**: Run the app's reload command (`r`), open the file in `omarchy-launch-editor` (`o`), or commit that file (`g`). Committing the whole repository asks first.

Register another file with `+` or `a`. Formats: `toml`, `kv`, `space-kv`, `ini`, `hyprlua`, `hyprconf`, `tmux`, and `jsonc`. Extra schemas live in `~/.config/omarchy/dotfiles-manager.json` and `~/.config/omarchy/dotfiles-schemas.json`.

## Development

Symlink this repository into Omarchy's plugin directory for live hot-reload:

```bash
ln -s ~/Work/omadots ~/.config/omarchy/plugins/mtd3v.dotfiles
omarchy plugin validate ~/.config/omarchy/plugins/mtd3v.dotfiles
omarchy bar put mtd3v.dotfiles --section right
```

Run tests:

```bash
python3 -m unittest discover -s tests -v
```

Toggle the panel via IPC or a Hyprland keybind:

```bash
omarchy-shell mtd3v.dotfiles toggle
```
