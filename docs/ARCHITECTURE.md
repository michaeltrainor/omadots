# Architecture (v2.0)

Omadots v2 separates **deep desktop configuration & AI optimization** (a native C++20/Qt6 desktop app) from **quick daily access** (a thin Omarchy bar shortcut plugin), with both sharing one modular, zero-dependency Python 3.11+ engine.

---

## High-Level System Diagram

```mermaid
flowchart LR
    Bar["Omarchy Bar Quick Menu\n(BarWidget.qml)"] -->|Deep-link CLI args| IPC["SingleInstance IPC\n(QLocalServer / QLocalSocket)"]
    Bar -->|On-demand pins / updates| Engine["dotfiles_engine.py + engine/*\n(Unified Settings Engine)"]

    IPC --> App["Standalone App: omadots\n(C++20 + Qt 6 Quick)"]
    App -->|Persistent JSON-Lines `serve`| Engine
    App -->|Live colors.toml watch| Theme["ThemeController\n(Omarchy Theme Chameleon)"]
    App -->|Streaming QProcess| Runner["CommandRunner\n(omarchy update / snapshot / restart)"]
    App -->|HTTPS OpenAI-compatible| Grok["GrokClient\n(xAI Grok API / Local Endpoint)"]

    Engine --> SysCLI["Omarchy System CLI\n(theme, font, power, toggle, default, dns, channel)"]
    Engine --> Parsers["Comment-Preserving Writers\n(TOML, KV, Space-KV, INI, HyprLua, HyprConf, Tmux, JSONC)"]
    Engine --> Profiler["System Profiler & Heuristics\n(CPU/GPU/RAM/Battery + PII Redactor)"]
    Engine --> Bundles["Atomic Backups & Rollback Bundles\n(~/.local/state/omarchy/dotfiles-manager/)"]
```

---

## Component Breakdown

### 1. Native Standalone Desktop App (`app/`)
- **[`app/src/main.cpp`](../app/src/main.cpp)**: Entry point, CLI deep-link flags (`--page`, `--config`, `--search`, `--ask-grok`, `--run-update`), QML context setup, and single-instance window activation.
- **[`app/src/ThemeController.cpp`](../app/src/ThemeController.cpp)**: Watches `~/.config/omarchy/current/theme/colors.toml` via `QFileSystemWatcher` and derives dark/light-aware UI tokens live, falling back to Precision Dark.
- **[`app/src/EngineClient.cpp`](../app/src/EngineClient.cpp)**: Manages a persistent `python3 dotfiles_engine.py serve` process using newline-delimited JSON request/response envelopes for sub-5ms UI responsiveness and automatic crash recovery.
- **[`app/src/GrokClient.cpp`](../app/src/GrokClient.cpp)**: Native `QNetworkAccessManager` HTTPS client for xAI's `/chat/completions` API (and custom local/remote OpenAI-compatible URLs). Extracts fenced `omadots-plan` and schema JSON blocks cleanly for validation before display.
- **[`app/src/CommandRunner.cpp`](../app/src/CommandRunner.cpp)**: Executes Omarchy update, snapshot, and service restart commands asynchronously with real-time ANSI-stripped console streaming.
- **[`app/src/SingleInstance.cpp`](../app/src/SingleInstance.cpp)**: User-scoped `QLocalServer` IPC so clicking shortcuts in the bar plugin raises and routes the existing window instantly.
- **`app/qml/`**: Modern 3-pane Qt Quick shell (`Main.qml`), `OverviewView`, `SettingsView`, `UpdatesView`, `DiscoverView`, `BundlesView`, global `CommandPalette` (`Ctrl+K`), `GrokPanel` (`Ctrl+G`), and scroll-safe tactile controls (`AppSettingRow`, `AppValueSlider`, `AppChoiceField`, `AppBrandIcon`).

### 2. Unified Settings Engine (`dotfiles_engine.py` + `engine/`)
- **[`dotfiles_engine.py`](../dotfiles_engine.py)**: Core parsers, comment-preserving writers, atomic `os.replace()` saves, per-file backups, git integration, local discovery, schema validation, and `serve` JSONL RPC loop.
- **[`engine/omarchy_system.py`](../engine/omarchy_system.py)**: Allowlisted `omarchy` CLI adapters for Appearance & Themes, Power & Performance, Default Apps & DNS, System & Channels, Updates status, and Maintenance actions.
- **[`engine/extra_presets.py`](../engine/extra_presets.py)**: Curated app presets (`Hyprland Monitors`, `Yazi`, `Helix`, `MPV`, `Mako`, `Bat`, `Cava`, `Fastfetch`) with `createOnSave` support.
- **[`engine/profiler.py`](../engine/profiler.py)**: Read-only hardware & power telemetry (filtering out HID peripheral batteries), instant offline Efficiency Score heuristics, and PII/secret redaction.
- **[`engine/bundles.py`](../engine/bundles.py)**: Multi-file atomic Change Bundles with one-click full rollback and synced Pinned Quick Settings storage (`~/.config/omarchy/omadots-pins.json`).
- **[`engine/grok_helpers.py`](../engine/grok_helpers.py)**: Private `0600` AI config store (`~/.config/omarchy/omadots-ai.json`), compact redacted Grok context builder, and schema authoring prompt/installer.

### 3. Companion Bar Quick Menu (`BarWidget.qml` + `manifest.json`)
- Zero idle timers or background daemons.
- Loads pinned controls and update status strictly on popup open, lets users toggle pinned settings in place, trigger updates/wallpapers, or deep-link straight into the standalone `omadots` app.

---

## Safety & Privacy Contracts

1. **Strict Command Allowlists**: System settings and Omarchy CLI setters validate every command and argument against explicit allowlists (`resolve_system_set_command`, `ALLOWED_APPLY`).
2. **Never Blind AI Writes**: Grok outputs structured JSON plans (`omadots-plan`) that pass through `validate-plan` (type, option, range, and sensitive-path checks) before user approval and atomic bundle application.
3. **PII & Secret Redaction**: Secret directories/files (`~/.ssh`, `gnupg`, `aws`, `gh`, `.env`, `.key`, `omadots-ai.json`) are excluded from discovery and edits; emails, tokens, and home usernames are scrubbed from Grok context payloads.
4. **Atomic Rollback**: Every single-setting write snapshots the file; every multi-setting Apply Plan snapshots all touched files as one reversible bundle.
