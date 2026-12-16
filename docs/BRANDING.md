# Omadots Brand Guidelines

The **Omadots** visual identity — **Precision Dark** — pairs tactile desktop controls with modern Wayland minimalism. Every visual element reflects what Omadots does: turning raw dotfiles into a clean, native settings experience right on your desktop — immediate, trustworthy, and effortless to use.

---

## Messaging & Positioning

- **Product Name**: `Omadots` (display title) / `omadots` (wordmark, lowercase geometric bold)
- **Primary Tagline**: *Native desktop settings for your Omarchy dotfiles*
- **Supporting Line**: *Tweak Omarchy Shell, Hyprland, terminals, editors, and custom configs right from your bar — without hunting through files or breaking a single comment.*
- **Voice**: Direct, grounded, and desktop-native. Emphasize calm precision, safety (line-preserving atomic saves, automatic backups), and effortless discovery rather than terminal-only jargon.

---

## Brand Story & Concept

The Omadots mark combines two ideas:
1. **Three precision tuner tracks** with staggered concentric control nodes (top left-of-center cobalt, middle right-of-center electric cyan, bottom centered cobalt) representing curated, tactile settings controls.
2. **Calibrated dot detents** along each track evoking Unix dotfiles (`.config`, `.toml`, `.lua`) framed inside a dark satin obsidian squircle.

---

## Color Palette

| Role | Name | Hex | Usage |
|---|---|---|---|
| **Canvas** | Obsidian | `#0B0F19` | Primary dark backgrounds, banners, social cards |
| **Surface** | Elevated Slate | `#131A2A` | Cards, icon tile fills, panel containers |
| **Border** | Hairline Slate | `#243049` | 1px subtle strokes, dividers, grid rules |
| **Primary Accent** | Omarchy Cobalt | `#7AA2F7` | Primary active states, top/bottom tuner nodes, brand highlights |
| **Signal Accent** | Electric Cyan | `#00D2FF` | Secondary active highlights, middle tuner node, discovery accents |
| **Depth Accent** | Indigo | `#6366F1` | Gradient depth, subtle ambient lighting, version badges |
| **Status / Clean** | Emerald | `#10B981` | Clean git state, saved confirmation badges |
| **Foreground** | Crisp Off-White | `#E6EDF7` | Primary typography, node centers |
| **Muted Text** | Cool Slate | `#8B9BB4` | Subtitles, metadata, secondary descriptions |

---

## Typography

- **Wordmark**: Lowercase `omadots` set in a clean geometric sans-serif (`Inter` / system geometric sans) at Bold (`700`) weight with tight tracking (`-0.03em`).
- **UI & Documentation**: `Inter` (or system UI sans) for body copy; `JetBrains Mono` (or system monospace) for dotfile paths, keys, CLI commands, and format badges.

---

## Brand Assets Inventory

All official brand assets live under [`assets/brand/`](../assets/brand/):

| Asset | Path | Format & Size | Recommended Use |
|---|---|---|---|
| **Hero Banner** | [`hero-banner.png`](../assets/brand/hero-banner.png) | PNG (1400×788, 16:9) | GitHub README header, release notes, blog posts |
| **Social Preview** | [`social-preview.png`](../assets/brand/social-preview.png) | PNG (1280×640, 2:1) | GitHub Repository Settings → Social preview (Open Graph) |
| **App Icon** | [`app-icon.png`](../assets/brand/app-icon.png) | PNG (512×512, 1:1) | Launcher promos, avatars, showcase cards |
| **Primary Mark** | [`logo-mark.svg`](../assets/brand/logo-mark.svg) | SVG | Scalable emblem on dark or light backgrounds |
| **Monochrome Light Mark** | [`logo-mark-mono-light.svg`](../assets/brand/logo-mark-mono-light.svg) | SVG | Single-color overlays on dark surfaces |
| **Monochrome Dark Mark** | [`logo-mark-mono-dark.svg`](../assets/brand/logo-mark-mono-dark.svg) | SVG | Single-color overlays on light surfaces / print |
| **Dark Wordmark Lockup** | [`wordmark-dark.svg`](../assets/brand/wordmark-dark.svg) | SVG | Horizontal lockup for dark backgrounds |
| **Light Wordmark Lockup** | [`wordmark-light.svg`](../assets/brand/wordmark-light.svg) | SVG | Horizontal lockup for light backgrounds |

### App Icons (`assets/icons/`)
Curated monochrome/branded vector icons for supported tools live in [`assets/icons/`](../assets/icons/) (`alacritty.svg`, `git.svg`, `hyprland.svg`, `kitty.svg`, `starship.svg`, `tmux.svg`).

---

## Usage Guidelines

### Do
- Maintain clearspace around the mark equal to at least **25% of the icon width** on all sides.
- Use `wordmark-dark.svg` on dark surfaces (`#0B0F19`–`#1E293B`) and `wordmark-light.svg` on light surfaces (`#F8FAFC`–`#FFFFFF`).
- Keep gradients subtle and focused around the Omarchy Cobalt (`#7AA2F7`) → Electric Cyan (`#00D2FF`) spectrum.

### Don't
- Don't stretch, skew, or rotate the emblem.
- Don't alter the spacing or proportions of the three staggered tuner tracks and concentric nodes.
- Don't place the full-color dark wordmark on low-contrast mid-gray backgrounds.
