# Omadots User Guide

**Omadots** (`mtd3v.dotfiles`) brings native desktop settings for your dotfiles right to the [Omarchy](https://omarchy.org) bar — making it effortless to tweak Omarchy Shell, Hyprland, terminals, editors, and custom configs without digging through files or breaking comments and formatting.

---

## 1. Installation

### Clone & Link (Recommended)

```bash
git clone https://github.com/michaeltrainor/omadots.git ~/Work/omadots
mkdir -p ~/.config/omarchy/plugins
ln -s ~/Work/omadots ~/.config/omarchy/plugins/mtd3v.dotfiles
```

### Validate & Add to the Omarchy Bar

```bash
omarchy plugin validate ~/.config/omarchy/plugins/mtd3v.dotfiles
omarchy bar put mtd3v.dotfiles --section right
```

> **Tip:** Symlinking makes updates effortless—run `git pull` inside `~/Work/omadots` and Omarchy's shell hot-reloads the plugin automatically.

### Optional: Hyprland Keybind

Bind a shortcut in `~/.config/hypr/bindings.conf` (or your bindings file) to open or close the Omadots panel from anywhere:

```ini
bindd = SUPER SHIFT, D, Dotfiles settings, exec, omarchy-shell mtd3v.dotfiles toggle
```

---

## 2. Using the Panel

Left-clicking the tuner icon in the Omarchy bar opens the **Apps Library** view.

- **Installed-only discovery**: Built-in presets appear automatically only when the corresponding tool or config is present on your machine, keeping the list clean and relevant.
- **Effortless browsing**: Scroll through categorized app cards, filter with the search box, and open any app to tweak its settings right on the desktop.
- **Header toolbar actions**: Inside any app view, click toolbar icons to go back, reload the app, open the raw file in your editor, inspect/restore backups, view Git status and commit, or toggle Raw Mode (`{ }`).
- **Right-click quick action**: Right-clicking the bar button opens the currently viewed config file (or the registry file `~/.config/omarchy/dotfiles-manager.json` if in the list view) directly in `omarchy-launch-editor`.
- **Dirty git indicator**: When any tracked dotfile has uncommitted changes, the bar widget lights up as active and displays the dirty count in its tooltip and hero header.

### Optional Keyboard Shortcuts

If you prefer keeping your hands on the keyboard while the panel is open, these shortcuts are also supported:

#### Apps Library View
| Key | Action |
|---|---|
| `↑` / `↓` or `k` / `j` | Move selection |
| `Enter` / `→` / `l` | Open the selected app's settings |
| `/` | Focus search & filter apps |
| `a` | Toggle the **Register dotfile** drawer |
| `r` | Refresh app discovery and git status |
| `Tab` / `Shift+Tab` | Switch between adjacent Omarchy bar panels |
| `Esc` | Clear search, close open drawer, or close panel |

#### App Settings View
| Key | Action |
|---|---|
| `←` / `h` / `Esc` | Close open drawer or return to Apps Library |
| `/` | Filter settings |
| `r` | Run the app's reload command (e.g. `hyprctl reload`) |
| `o` | Open the raw config file in `omarchy-launch-editor` |
| `b` | Toggle the **Backups & restore** drawer |
| `g` | Toggle the **Git status & commit** drawer |

---

## 3. Native Controls & Smart Editing

Each curated setting renders the control that matches its semantics:

- **Position Pad** (`position`): A 4-edge desktop miniature (`Top`, `Bottom`, `Left`, `Right`) for bar and dock placement.
- **Material Swatches** (`swatch`): Visual chips showing `Clear`, `Glassy`, `Solid`, and `Auto` shelf/background treatments.
- **Segmented Controls** (`segmented`): Crisp inline toggle groups for short enumerations like dock visibility (`Always`, `Window`, `Edge`, `Off`).
- **Switches, Scroll-Safe Sliders, Dropdowns & Text Fields**: Immediate saves for toggles, press-and-drag bounded sliders (`ValueSlider`) with `-`/`+` step nudgers and directly editable numeric input fields (scrolling the list never accidentally nudges a slider), sanitized dropdowns, and explicit `Save` commit for free-form strings.

### Omarchy Bar, Dock & Idle Integration

For **Omarchy Shell** (`~/.config/omarchy/shell.json`):
- Bar position/background and dock position/background/visibility invoke Omarchy's own `omarchy bar` and `omarchy dock` CLI commands directly so live state and shell schema stay in sync.
- Idle timers (`idle.screensaver` and `idle.lock`) patch only those specific JSONC keys in place, leaving your custom bar layout and plugin arrangement completely untouched.
- Settings not explicitly present in your file display an **"Omarchy default · not overridden in file"** hint only when the default originates from Omarchy itself; clicking a shown default writes that explicit override to disk.

---

## 4. Backups & One-Click Restore

Before Omadots modifies any existing file, it automatically writes a timestamped snapshot to:

```text
~/.local/state/omarchy/dotfiles-manager/backups/<config-id>/
```

- Up to **20** snapshots are retained per config (oldest are pruned automatically).
- Click the **Backups** button in the header toolbar inside any app view to inspect timestamped snapshots and restore any previous version with a single click—or use **Revert latest** to undo your most recent change immediately.
- All file writes use atomic temp-file replacement (`os.replace`) in the target directory so a crash or power loss never leaves a half-written dotfile.

---

## 5. Git Workflow

If a dotfile lives inside a Git repository (such as a Stow, Chezmoi, or bare dotfiles repo):

1. Click the **Git** button in the app's settings toolbar to open the **Git status & commit** drawer.
2. View the current branch, clean/dirty status, and changed file count.
3. Enter a commit message (pre-populated with `Update <App> config`).
4. Choose **Commit file** to stage and commit *only* that config file, or **Commit all** (which prompts for an explicit second confirmation before staging the entire repository).

---

## 6. Raw Mode (`{ }`)

Built-in presets open in **Curated Mode**, surfacing only well-typed user settings and hiding noise like keybind arrays, `include` directives, and credential helpers.

Clicking the `{ }` toggle switches to **Raw Mode**, exposing every parsed key in the file—and letting you add arbitrary keys with `+`.

> **Caution:** Raw mode is an escape hatch. Editing complex non-curated structures (includes, multi-line arrays, keybinds, or git credential helpers) can alter lines that were not designed for flat key-value editing. Automatic backups are still created before every save so you can always revert from the **Backups** drawer.

---

## 7. Discovering & Analyzing Dotfiles

### Instant Local Discovery
Click **Discover** (the sparkle icon in the Apps Library header or footer) to scan `~/.config` for unregistered, parseable dotfiles. Secret and credential directories (`ssh`, `gnupg`, `aws`, `kube`, `gh`, password managers, tokens, caches) are excluded automatically.

For each discovered file, you can:
- Click **`+`** to register it immediately.
- Click **✨** to launch **Omarchy Agent** (`omarchy agent prompt`) pre-loaded to analyze that app's config and documentation and generate a curated visual schema.

### Full Desktop Scan & Schema Authoring with Omarchy Agent
Inside the **Discover** drawer, click **Scan with Agent** to launch your default Omarchy coding agent with Omadots' bundled discovery skill ([`skills/omadots-discover/SKILL.md`](../skills/omadots-discover/SKILL.md)). Inside any open app's settings view, you can also click the **✨** toolbar button to ask the agent to generate or expand curated controls for that specific config.

Every generated entry is stored locally in `~/.config/omarchy/dotfiles-manager.json` and `~/.config/omarchy/dotfiles-schemas.json` — never modifying your dotfiles during discovery — and self-verified with `dotfiles_engine.py validate --dry-run`.

### Manual Registration
Click **`+`** in the Apps Library header to register any config file by hand:

1. **Path**: e.g. `~/.config/myapp/config.toml`
2. **Display name** *(optional)*: defaults to the file or parent folder name
3. **Format**: `auto` (detects by extension/content) or one of `toml`, `kv`, `space-kv`, `ini`, `hyprlua`, `hyprconf`, `tmux`, `jsonc`
4. **Reload command** *(optional)*: e.g. `hyprctl reload` or `pkill -USR1 myapp`

Registrations are saved in `~/.config/omarchy/dotfiles-manager.json`. For custom labels, sliders, sections, and visual controls on your own dotfiles, see the [Custom Schemas Guide](CUSTOM_SCHEMAS.md).

---

## 8. Troubleshooting

- **Plugin doesn't appear in the bar**: Run `omarchy plugin validate ~/.config/omarchy/plugins/mtd3v.dotfiles` and check for errors, then re-add with `omarchy bar put mtd3v.dotfiles --section right`.
- **An installed app isn't listed**: Confirm its binary is in `$PATH` (or its config file exists) and check whether its preset ID was added to `hiddenPresets` in `~/.config/omarchy/dotfiles-manager.json`.
- **Verify engine output directly**: Run `python3 ~/.config/omarchy/plugins/mtd3v.dotfiles/dotfiles_engine.py list` to inspect the exact JSON catalog returned to the QML frontend.
