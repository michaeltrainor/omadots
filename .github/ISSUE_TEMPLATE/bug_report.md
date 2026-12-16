---
name: Bug Report
about: Report a bug or unexpected behavior in Omadots
title: "[Bug] "
labels: bug
---

## Describe the Bug
A clear and concise description of what happened.

## Steps to Reproduce
1. Open the Omadots panel (`omarchy-shell mtd3v.dotfiles toggle`)
2. Select app / config: `...`
3. Change setting: `...`
4. Observe error or unexpected config output

## Expected Behavior
What you expected to happen.

## Environment
- **Omadots version**: (from `manifest.json`)
- **Omarchy version**:
- **Python version**: (`python3 --version`)
- **Target config format**: (`toml` / `kv` / `space-kv` / `ini` / `hyprlua` / `hyprconf` / `tmux` / `jsonc`)

## Config Snippet / Logs (Optional)
Paste a sanitized snippet of the relevant config file or output from running `python3 dotfiles_engine.py inspect --id <id>`.
