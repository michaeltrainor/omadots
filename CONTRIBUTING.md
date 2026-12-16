# Contributing to Omadots

Thank you for your interest in contributing to **Omadots** (`mtd3v.dotfiles`)! Whether you are adding a curated app preset, improving a config parser, fixing a QML UI bug, or expanding translations, contributions are welcome.

## Development Setup

1. Clone the repository:

   ```bash
   git clone https://github.com/michaeltrainor/omadots.git ~/Work/omadots
   cd ~/Work/omadots
   ```

2. Symlink the repository into Omarchy's shell plugins directory for live hot-reload:

   ```bash
   mkdir -p ~/.config/omarchy/plugins
   ln -s ~/Work/omadots ~/.config/omarchy/plugins/mtd3v.dotfiles
   ```

3. Validate the plugin manifest and add it to the bar:

   ```bash
   omarchy plugin validate ~/.config/omarchy/plugins/mtd3v.dotfiles
   omarchy bar put mtd3v.dotfiles --section right
   ```

## Running Tests & Validation

All backend parser, writer, backup, git, and sanitization contracts are covered by Python's standard `unittest` suite (zero external dependencies):

```bash
python3 -m unittest discover -s tests -v
```

If you have Omarchy installed, also run plugin validation before opening a pull request:

```bash
omarchy plugin validate .
```

## Guidelines

### Adding a New Built-in App Preset
- Add the preset entry to `BUILTIN_PRESETS` in [`dotfiles_engine.py`](dotfiles_engine.py).
- Set `requireBin` (or `requirePath`) so the app only appears when actually installed on the user's system.
- Keep `curatedOnly: True` and include only high-value user-facing settings with clear labels, sections, bounds, and accurate defaults.
- Only set `"defaultSource": "omarchy"` when the default value genuinely comes from Omarchy's shipped defaults.
- If adding a custom monochrome or branded SVG icon to `assets/icons/`, keep it clean, minimal, and crisp at small sizes (20–30px).

### Modifying Parsers & Writers
- **Never strip comments, includes, or unrelated lines** when updating a key.
- Writes must remain **atomic** (write to temporary file in the target directory, then `os.replace`) and create a timestamped backup before modifying an existing file.
- Add round-trip regression tests in [`tests/test_dotfiles_engine.py`](tests/test_dotfiles_engine.py) for every format change or edge case.

### Editing QML UI
- Follow Omarchy's theme tokens (`Commons.Color`, `Style.space(...)`, `Style.font`, `Style.cornerRadius`) so Omadots adapts live to every Omarchy theme and font scale.
- Never hardcode user-visible strings in QML; add keys to [`i18n/en.json`](i18n/en.json) and reference them via `strings.t(...)` / `strings.tn(...)`.
- Keep mouse/pointer interactions (click targets, hover states, sliders, visual pickers) responsive and clear, and ensure all text displayed from external config files or git output passes through `Model.sanitizePlain(...)`.

## Pull Request Process

1. Fork the repository and create a descriptive feature branch (`git checkout -b feat/add-neovim-preset`).
2. Keep commits focused and well-explained.
3. Verify `python3 -m unittest discover -s tests -v` passes completely.
4. Open a Pull Request using the PR template and include screenshots for UI changes when possible.
