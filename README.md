# Omadots (`mtd3v.dotfiles`)

A branded, keyboard-driven dotfiles settings hub for the [Omarchy](https://omarchy.org) shell.

## Features

- **Curated, app-branded settings**: Auto-detects Omarchy and installed apps/tools (`Omarchy Shell`, `Hyprland Look & Feel`, `Hyprland Input`, `Ghostty`, `Foot`, `Alacritty`, `Kitty`, `Zed`, `Plain`, `Git`, `Starship`, `Tmux`, `btop`), displaying only obvious user settings with native toggles, sliders, dropdowns, and text fields.
- **Any dotfile + custom schemas**: Register any config file (`+` or `a`) across `toml`, `kv`, `space-kv`, `ini`, `hyprlua`, `hyprconf`, `tmux`, and `jsonc`, or customize schemas in `~/.config/omarchy/dotfiles-manager.json` / `~/.config/omarchy/dotfiles-schemas.json`. Toggle `{ }` in any curated app to inspect or edit raw keys.
- **Safe atomic saves & auto-backups**: Every save writes atomically, preserves comments/formatting, and stores a timestamped backup under `~/.local/state/omarchy/dotfiles-manager/backups/` with one-click revert/restore (`b`).
- **Reload, raw editor & git**: Run per-config reload commands (`r`), open the raw file in `omarchy-launch-editor` (`o`), and inspect git status or quick-commit tracked dotfiles (`g`).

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
