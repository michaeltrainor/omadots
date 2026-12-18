"""Live Omarchy CLI system settings providers, updates status & maintenance actions.

Wraps the real `omarchy` CLI with strict argv allowlists, safe timeouts, and graceful
degradation when commands are unavailable (e.g., CI or sandboxed environments).
"""

from __future__ import annotations

import re
import shutil
import subprocess
from typing import Any

OMARCHY_BIN = "omarchy"


def omarchy_available() -> bool:
    return shutil.which(OMARCHY_BIN) is not None


def _run(argv: list[str], timeout: float = 4.0) -> tuple[int, str, str]:
    try:
        proc = subprocess.run(
            argv,
            capture_output=True,
            text=True,
            timeout=timeout,
            check=False,
        )
        return proc.returncode, proc.stdout.strip(), proc.stderr.strip()
    except Exception as exc:
        return 1, "", str(exc)


def _list_lines(argv: list[str], fallback: list[str] | None = None, timeout: float = 4.0) -> list[str]:
    code, out, _ = _run(argv, timeout=timeout)
    if code != 0 or not out:
        return list(fallback or [])
    items = []
    for raw in out.splitlines():
        cleaned = re.sub(r"^[\*\s•→>-]+", "", raw).strip()
        if cleaned and cleaned not in items:
            items.append(cleaned)
    return items or list(fallback or [])


def _parse_power_profiles() -> tuple[str, list[str]]:
    code, out, _ = _run(["omarchy", "powerprofiles", "list", "--active-state"], timeout=3.0)
    if code != 0 or not out:
        return "balanced", ["power-saver", "balanced", "performance"]
    active = "balanced"
    options: list[str] = []
    for line in out.splitlines():
        s = line.strip()
        if not s:
            continue
        is_active = s.startswith("*") or "(active)" in s.lower() or "active" in s.lower().split()
        token = re.sub(r"^[\*\s•→>-]+", "", s).split()[0].rstrip(":").strip()
        if token in ("power-saver", "balanced", "performance"):
            if token not in options:
                options.append(token)
            if is_active:
                active = token
    if not options:
        options = ["power-saver", "balanced", "performance"]
    return active, options


def _read_toggle_flag(flag: str, default: bool = False) -> bool:
    code, out, _ = _run(["omarchy", "toggle", "enabled", flag], timeout=2.5)
    if code == 0:
        low = out.lower()
        if low in ("false", "0", "off", "disabled", "no"):
            return False
        return True
    return default


def _read_idle_allow() -> bool:
    code, out, _ = _run(["omarchy", "toggle", "idle", "status"], timeout=2.5)
    if code != 0:
        return True
    low = out.lower()
    if "stay-awake" in low or "disabled" in low or "inhibit" in low:
        return False
    return True


def _read_nightlight() -> bool:
    code, out, _ = _run(["omarchy", "toggle", "nightlight", "--status"], timeout=2.5)
    if code != 0:
        return False
    low = out.lower()
    return any(tok in low for tok in ("on", "active", "enabled", "running", "true"))


def _read_single_value(argv: list[str], fallback: str = "") -> str:
    code, out, _ = _run(argv, timeout=3.0)
    if code != 0 or not out:
        return fallback
    return out.splitlines()[0].strip()


SYSTEM_MODULES: list[dict[str, Any]] = [
    {
        "id": "omarchy-appearance",
        "name": "Appearance & Themes",
        "tagline": "System theme, font, icons & text scale",
        "category": "Omarchy System",
        "brandColor": "#7AA2F7",
        "icon": "\U000F03D8",
        "iconCandidates": ["/usr/share/omarchy/icon.png", "/usr/share/omarchy/logo.svg"],
        "isSystemModule": True,
        "reload": "omarchy theme refresh",
    },
    {
        "id": "omarchy-performance",
        "name": "Power & Performance",
        "tagline": "Power profiles, visual effects, idle & night light",
        "category": "Omarchy System",
        "brandColor": "#10B981",
        "icon": "\U000F04C5",
        "iconCandidates": ["/usr/share/omarchy/icon.png"],
        "isSystemModule": True,
        "reload": "",
    },
    {
        "id": "omarchy-defaults",
        "name": "Default Apps & DNS",
        "tagline": "Preferred terminal, editor, browser, agent & DNS",
        "category": "Omarchy System",
        "brandColor": "#6366F1",
        "icon": "\U000F003B",
        "iconCandidates": ["/usr/share/omarchy/icon.png"],
        "isSystemModule": True,
        "reload": "",
    },
    {
        "id": "omarchy-system",
        "name": "System & Channels",
        "tagline": "Release channel, crash capture & desktop toggles",
        "category": "Omarchy System",
        "brandColor": "#00D2FF",
        "icon": "\U000F0493",
        "iconCandidates": ["/usr/share/omarchy/icon.png"],
        "isSystemModule": True,
        "reload": "",
    },
]

SYSTEM_MODULE_IDS = {m["id"] for m in SYSTEM_MODULES}


def is_system_module(cfg_id: str) -> bool:
    return cfg_id in SYSTEM_MODULE_IDS


def list_system_modules(resolve_icon_fn: Any) -> list[dict[str, Any]]:
    avail = omarchy_available()
    out: list[dict[str, Any]] = []
    setting_counts = {
        "omarchy-appearance": 5,
        "omarchy-performance": 7,
        "omarchy-defaults": 5,
        "omarchy-system": 4,
    }
    for mod in SYSTEM_MODULES:
        out.append({
            "id": mod["id"],
            "name": mod["name"],
            "tagline": mod["tagline"],
            "category": mod["category"],
            "brandColor": mod["brandColor"],
            "icon": mod["icon"],
            "iconSource": resolve_icon_fn(mod.get("iconCandidates", [])),
            "path": f"omarchy://{mod['id']}",
            "displayPath": "Omarchy System CLI",
            "format": "omarchy",
            "detectedFormat": "omarchy",
            "exists": avail,
            "reload": mod.get("reload", ""),
            "isPreset": True,
            "isSystemModule": True,
            "curatedOnly": True,
            "settingCount": setting_counts.get(mod["id"], 0),
            "backupCount": 0,
            "git": {"tracked": False},
        })
    return out


def _item(
    key: str,
    section: str,
    label: str,
    stype: str,
    value: Any,
    control: str,
    description: str = "",
    options: list[dict[str, str]] | None = None,
    min_v: float | None = None,
    max_v: float | None = None,
    step_v: float | None = None,
) -> dict[str, Any]:
    it: dict[str, Any] = {
        "key": key,
        "section": section,
        "rawKey": key.split(".")[-1],
        "label": label,
        "description": description,
        "type": stype,
        "value": value,
        "line": 0,
        "occurrence": 0,
        "present": True,
        "curated": True,
        "control": control,
        "defaultSource": "omarchy",
    }
    if options:
        it["options"] = options
    if min_v is not None:
        it["min"] = min_v
    if max_v is not None:
        it["max"] = max_v
    if step_v is not None:
        it["step"] = step_v
    return it


def _opts(values: list[str], labels: dict[str, str] | None = None) -> list[dict[str, str]]:
    lbls = labels or {}
    return [{"value": v, "label": lbls.get(v, v)} for v in values]


def inspect_system_module(mod_id: str, resolve_icon_fn: Any) -> dict[str, Any]:
    mod = next((m for m in SYSTEM_MODULES if m["id"] == mod_id), None)
    if not mod:
        raise KeyError(f"Unknown Omarchy system module: {mod_id}")

    items: list[dict[str, Any]] = []
    if mod_id == "omarchy-appearance":
        cur_theme = _read_single_value(["omarchy", "theme", "current"], "tokyo-night")
        themes = _list_lines(["omarchy", "theme", "list"], [cur_theme])
        if cur_theme and cur_theme not in themes:
            themes.insert(0, cur_theme)

        cur_font = _read_single_value(["omarchy", "font", "current"], "JetBrainsMono Nerd Font")
        fonts = _list_lines(["omarchy", "font", "list"], [cur_font])
        if cur_font and cur_font not in fonts:
            fonts.insert(0, cur_font)

        cur_icons = _read_single_value(["omarchy", "icons", "current"], "default")
        icon_sets = _list_lines(["omarchy", "icons", "list"], [cur_icons])
        if cur_icons and cur_icons not in icon_sets:
            icon_sets.insert(0, cur_icons)

        text_scale_raw = _read_single_value(["omarchy", "display", "text", "size"], "12")
        m_scale = re.search(r"\d+", text_scale_raw)
        text_size_px = int(m_scale.group(0)) if m_scale else 12

        bg_intro_raw = _read_single_value(["omarchy", "theme", "bg", "intro", "status"], "enabled").lower()
        bg_intro = "disable" not in bg_intro_raw and "off" not in bg_intro_raw

        items = [
            _item("theme.current", "Theme & Palette", "Desktop Theme", "select", cur_theme, "dropdown",
                  "Live theme across Omarchy shell, terminals, editors, and Omadots", options=_opts(themes)),
            _item("icons.current", "Theme & Palette", "Icon Set", "select", cur_icons, "dropdown",
                  "Desktop and app icon pack", options=_opts(icon_sets)),
            _item("theme.bg_intro", "Theme & Palette", "Wallpaper Intro Animation", "bool", bg_intro, "toggle",
                  "Play subtle wallpaper intro transition on theme switch"),
            _item("font.current", "Typography", "System Monospace Font", "select", cur_font, "dropdown",
                  "Primary monospace typeface across terminals and UI", options=_opts(fonts)),
            _item("display.text_size", "Typography", "Global Text Size (px)", "int", text_size_px, "slider",
                  "Scale text across Omarchy shell, GTK apps, and terminals",
                  min_v=8, max_v=24, step_v=1),
        ]

    elif mod_id == "omarchy-performance":
        active_pp, pp_opts = _parse_power_profiles()
        pp_labels = {"power-saver": "Power Saver", "balanced": "Balanced", "performance": "Performance"}
        anims_on = not _read_toggle_flag("animations-off", default=False) and _read_toggle_flag("animations", default=True)
        allow_idle = _read_idle_allow()
        nightlight = _read_nightlight()
        screensaver = _read_toggle_flag("screensaver", default=True)
        suspend = _read_toggle_flag("suspend", default=True)
        dnd = _read_toggle_flag("notification-silencing", default=False)

        items = [
            _item("power.profile", "Power & Efficiency", "Active Power Profile", "select", active_pp, "segmented",
                  "Tune CPU governor and power policy for performance or battery life",
                  options=_opts(pp_opts, pp_labels)),
            _item("toggle.animations", "Graphics & Compositor", "Animations, Blur & Shadows", "bool", anims_on, "toggle",
                  "Disable for instant responsiveness and lower GPU/battery drain"),
            _item("toggle.idle", "Idle & Display", "Allow Automatic Idle / Lock", "bool", allow_idle, "toggle",
                  "Off keeps the display awake indefinitely (Stay Awake mode)"),
            _item("toggle.nightlight", "Idle & Display", "Night Light Filter", "bool", nightlight, "toggle",
                  "Warmer color temperature for evening comfort"),
            _item("toggle.screensaver", "Idle & Display", "Screensaver Enabled", "bool", screensaver, "toggle",
                  "Enable Omarchy screensaver before display lock"),
            _item("toggle.suspend", "Power & Efficiency", "Allow System Suspend", "bool", suspend, "toggle",
                  "Keep suspend available in the system power menu"),
            _item("toggle.notifications_silenced", "Focus", "Do Not Disturb", "bool", dnd, "toggle",
                  "Silence desktop notification popups"),
        ]

    elif mod_id == "omarchy-defaults":
        cur_dns = _read_single_value(["omarchy", "dns"], "DHCP")
        if cur_dns not in ("Cloudflare", "Google", "AliDNS", "DHCP"):
            cur_dns = "DHCP"
        items = [
            _item("default.terminal", "Preferred Applications", "Default Terminal", "select", "ghostty", "segmented",
                  "Terminal launched by xdg-terminal-exec and shortcuts",
                  options=_opts(["ghostty", "alacritty", "kitty", "foot"],
                                {"ghostty": "Ghostty", "alacritty": "Alacritty", "kitty": "Kitty", "foot": "Foot"})),
            _item("default.editor", "Preferred Applications", "Default Code Editor", "select", "zed", "dropdown",
                  "Editor launched by omarchy-launch-editor",
                  options=_opts(["plain", "zed", "nvim", "helix", "code", "cursor", "vim", "emacs"])),
            _item("default.browser", "Preferred Applications", "Default Browser", "select", "chromium", "dropdown",
                  "Browser registered for XDG HTTP/HTTPS handlers",
                  options=_opts(["chromium", "chrome", "brave", "firefox", "zen", "edge"])),
            _item("default.agent", "AI & Workflow", "Default Coding Agent", "select", "grok", "dropdown",
                  "Coding agent launched by omarchy agent commands",
                  options=_opts(["grok", "agy", "claude", "codex", "opencode", "cursor-agent", "local", "pi"])),
            _item("network.dns", "Network", "System DNS Resolver", "select", cur_dns, "segmented",
                  "Fast encrypted or automatic DHCP DNS provider",
                  options=_opts(["Cloudflare", "Google", "AliDNS", "DHCP"])),
        ]

    elif mod_id == "omarchy-system":
        cur_chan = _read_single_value(["omarchy", "channel", "current"], "stable")
        if cur_chan not in ("stable", "rc", "edge", "dev"):
            cur_chan = "stable"
        crash_cap = _read_toggle_flag("crash-capture", default=True)
        fs_desk = _read_toggle_flag("fullscreen-desktop", default=False)
        theme_sync = _read_toggle_flag("theme-sync", default=False)

        items = [
            _item("system.channel", "Updates & Releases", "Omarchy Release Channel", "select", cur_chan, "segmented",
                  "Track stable releases, release candidates, or edge updates",
                  options=_opts(["stable", "rc", "edge", "dev"],
                                {"stable": "Stable", "rc": "RC", "edge": "Edge", "dev": "Dev"})),
            _item("toggle.fullscreen_desktop", "Workspace Mode", "Fullscreen Desktop Mode", "bool", fs_desk, "toggle",
                  "Hide top bar and remove window gaps for distraction-free focus"),
            _item("toggle.crash_capture", "Diagnostics", "Crash Capture Notifications", "bool", crash_cap, "toggle",
                  "Notify when a desktop program crashes and dumps core"),
            _item("toggle.theme_sync", "Multi-Machine", "Herdr Theme Sync", "bool", theme_sync, "toggle",
                  "Mirror Omarchy theme changes across paired machines"),
        ]

    sections: dict[str, list[dict[str, Any]]] = {}
    order: list[str] = []
    for it in items:
        sec = it["section"]
        if sec not in sections:
            sections[sec] = []
            order.append(sec)
        sections[sec].append(it)

    return {
        "ok": True,
        "config": {
            "id": mod["id"],
            "name": mod["name"],
            "tagline": mod["tagline"],
            "category": mod["category"],
            "brandColor": mod["brandColor"],
            "icon": mod["icon"],
            "iconSource": resolve_icon_fn(mod.get("iconCandidates", [])),
            "path": f"omarchy://{mod['id']}",
            "displayPath": "Omarchy System CLI",
            "format": "omarchy",
            "detectedFormat": "omarchy",
            "exists": omarchy_available(),
            "reload": mod.get("reload", ""),
            "isPreset": True,
            "isSystemModule": True,
            "curatedOnly": True,
            "showingAll": False,
            "hiddenRawCount": 0,
            "itemCount": len(items),
            "backupCount": 0,
        },
        "sections": [{"name": s, "items": sections[s]} for s in order],
        "items": items,
        "backups": [],
        "git": {"tracked": False},
    }


def _safe_token(val: str) -> str:
    s = str(val).strip()
    if not s or len(s) > 120 or any(c in s for c in ("\n", "\r", "\x00", ";", "|", "&", "`", "$")):
        raise ValueError(f"Unsafe value rejected: {s!r}")
    return s


def resolve_system_set_command(mod_id: str, key: str, value: Any) -> list[str]:
    """Map an Omarchy system module key/value to an allowlisted `omarchy` argv."""
    val_str = _safe_token(str(value))
    is_true = val_str.lower() in ("true", "1", "yes", "on")

    if mod_id == "omarchy-appearance":
        if key == "theme.current":
            return ["omarchy", "theme", "set", val_str]
        if key == "font.current":
            return ["omarchy", "font", "set", val_str]
        if key == "icons.current":
            return ["omarchy", "icons", "set", val_str]
        if key == "display.text_size":
            num = int(round(float(val_str)))
            if not (8 <= num <= 28):
                raise ValueError("Text size must be between 8 and 28 px")
            return ["omarchy", "display", "text", "size", str(num)]
        if key == "theme.bg_intro":
            return ["omarchy", "theme", "bg", "intro", "enable" if is_true else "disable"]

    elif mod_id == "omarchy-performance":
        if key == "power.profile":
            if val_str not in ("power-saver", "balanced", "performance"):
                raise ValueError("Power profile must be power-saver, balanced, or performance")
            return ["omarchy", "powerprofiles", "set", "autodetect", val_str]
        if key == "toggle.animations":
            return ["omarchy", "toggle", "animations", "on" if is_true else "off"]
        if key == "toggle.idle":
            return ["omarchy", "toggle", "idle", "allow-idle" if is_true else "stay-awake"]
        if key == "toggle.nightlight":
            return ["omarchy", "toggle", "nightlight"]
        if key == "toggle.screensaver":
            return ["omarchy", "toggle", "screensaver"]
        if key == "toggle.suspend":
            return ["omarchy", "toggle", "suspend"]
        if key == "toggle.notifications_silenced":
            return ["omarchy", "toggle", "notification", "silencing"]

    elif mod_id == "omarchy-defaults":
        if key == "default.terminal":
            if val_str not in ("alacritty", "foot", "ghostty", "kitty"):
                raise ValueError(f"Unsupported terminal: {val_str}")
            return ["omarchy", "default", "terminal", val_str]
        if key == "default.editor":
            if val_str not in ("plain", "code", "cursor", "zed", "sublime_text", "helix", "vim", "emacs", "nvim"):
                raise ValueError(f"Unsupported editor: {val_str}")
            return ["omarchy", "default", "editor", val_str]
        if key == "default.browser":
            if val_str not in ("chromium", "chrome", "brave", "brave-origin", "edge", "firefox", "zen", "ladybird"):
                raise ValueError(f"Unsupported browser: {val_str}")
            return ["omarchy", "default", "browser", val_str]
        if key == "default.agent":
            allowed_agents = {
                "local", "pi", "omp", "opencode", "ori", "claude", "codex", "grok",
                "openclaw", "agy", "hermes", "copilot", "crush", "cursor-agent",
                "muse", "kimi", "qwen", "dsh", "mcode", "freebuff", "kilo", "devin", "amp",
            }
            if val_str not in allowed_agents:
                raise ValueError(f"Unsupported agent: {val_str}")
            return ["omarchy", "default", "agent", val_str]
        if key == "network.dns":
            if val_str not in ("Cloudflare", "Google", "AliDNS", "DHCP"):
                raise ValueError(f"Unsupported DNS provider: {val_str}")
            return ["omarchy", "dns", val_str]

    elif mod_id == "omarchy-system":
        if key == "system.channel":
            if val_str not in ("stable", "rc", "edge", "dev"):
                raise ValueError(f"Unsupported channel: {val_str}")
            return ["omarchy", "channel", "set", val_str]
        if key == "toggle.fullscreen_desktop":
            return ["omarchy", "toggle", "fullscreen", "desktop", "on" if is_true else "off"]
        if key == "toggle.crash_capture":
            return ["omarchy", "toggle", "crash", "capture"]
        if key == "toggle.theme_sync":
            return ["omarchy", "toggle", "theme", "sync"]

    raise ValueError(f"Unsupported Omarchy system setting: {mod_id}.{key}")


def set_system_setting(mod_id: str, key: str, value: Any, resolve_icon_fn: Any) -> dict[str, Any]:
    argv = resolve_system_set_command(mod_id, key, value)
    code, out, err = _run(argv, timeout=15.0)
    if code != 0:
        raise RuntimeError(err or out or f"Command failed ({code}): {' '.join(argv)}")
    refreshed = inspect_system_module(mod_id, resolve_icon_fn)
    refreshed["savedKey"] = key
    refreshed["appliedWith"] = argv
    return refreshed


MAINTENANCE_ACTIONS: dict[str, dict[str, Any]] = {
    "update-system": {
        "id": "update-system",
        "label": "Update Omarchy & System Packages",
        "description": "Runs `omarchy update` to upgrade Omarchy and Arch packages",
        "category": "Updates",
        "argv": ["omarchy", "update", "-y"],
        "icon": "\U000F06B0",
        "accent": "#00D2FF",
    },
    "update-aur": {
        "id": "update-aur",
        "label": "Update AUR Packages",
        "description": "Upgrade installed AUR packages",
        "category": "Updates",
        "argv": ["omarchy", "update", "aur", "pkgs"],
        "icon": "\U000F03D7",
        "accent": "#7AA2F7",
    },
    "update-mise": {
        "id": "update-mise",
        "label": "Update Mise Toolchains",
        "description": "Upgrade language runtimes managed by mise",
        "category": "Updates",
        "argv": ["omarchy", "update", "mise"],
        "icon": "\U000F0493",
        "accent": "#A855F7",
    },
    "update-firmware": {
        "id": "update-firmware",
        "label": "Update Firmware (fwupd)",
        "description": "Check and install system hardware firmware updates",
        "category": "Updates",
        "argv": ["omarchy", "update", "firmware"],
        "icon": "\U000F035B",
        "accent": "#F59E0B",
    },
    "prune-cache": {
        "id": "prune-cache",
        "label": "Prune Pacman Cache",
        "description": "Reclaim disk space by removing superseded package archives",
        "category": "Cleanup",
        "argv": ["omarchy", "update", "pkg", "prune"],
        "icon": "\U000F01B4",
        "accent": "#10B981",
    },
    "remove-orphans": {
        "id": "remove-orphans",
        "label": "Remove Orphan Packages",
        "description": "Clean up unused dependency packages",
        "category": "Cleanup",
        "argv": ["omarchy", "update", "orphan", "pkgs", "-y"],
        "icon": "\U000F05E8",
        "accent": "#10B981",
    },
    "snapshot-create": {
        "id": "snapshot-create",
        "label": "Create System Snapshot",
        "description": "Take a bootable system snapshot before making big changes",
        "category": "Snapshots",
        "argv": ["omarchy", "snapshot", "create"],
        "icon": "\U000F0100",
        "accent": "#6366F1",
    },
    "restart-shell": {
        "id": "restart-shell",
        "label": "Restart Omarchy Shell",
        "description": "Restart bar, dock, and shell widgets cleanly",
        "category": "Services",
        "argv": ["omarchy", "restart", "shell"],
        "icon": "\U000F0450",
        "accent": "#38BDF8",
    },
    "restart-hyprland": {
        "id": "restart-hyprland",
        "label": "Reload Hyprland",
        "description": "Reload compositor config without closing windows",
        "category": "Services",
        "argv": ["omarchy", "restart", "hyprctl"],
        "icon": "\U000F062E",
        "accent": "#00D2FF",
    },
    "restart-audio": {
        "id": "restart-audio",
        "label": "Restart Audio (PipeWire)",
        "description": "Recover stuck audio devices or PipeWire sessions",
        "category": "Services",
        "argv": ["omarchy", "restart", "audio"],
        "icon": "\U000F057E",
        "accent": "#EC4899",
    },
    "restart-bluetooth": {
        "id": "restart-bluetooth",
        "label": "Restart Bluetooth",
        "description": "Unblock and restart the Bluetooth stack",
        "category": "Services",
        "argv": ["omarchy", "restart", "bluetooth"],
        "icon": "\U000F00AF",
        "accent": "#3B82F6",
    },
    "restart-wifi": {
        "id": "restart-wifi",
        "label": "Restart Wi-Fi",
        "description": "Unblock and restart Wi-Fi networking",
        "category": "Services",
        "argv": ["omarchy", "restart", "wifi"],
        "icon": "\U000F05A9",
        "accent": "#14B8A6",
    },
    "next-wallpaper": {
        "id": "next-wallpaper",
        "label": "Next Theme Wallpaper",
        "description": "Cycle to the next background in your current Omarchy theme",
        "category": "Quick",
        "argv": ["omarchy", "theme", "bg", "next"],
        "icon": "\U000F02E9",
        "accent": "#7AA2F7",
    },
}


def get_updates_overview() -> dict[str, Any]:
    """Gather Omarchy version, channel, update availability, snapshots & actions."""
    avail = omarchy_available()
    version = _read_single_value(["omarchy", "version"], "Unknown") if avail else "Not detected"
    channel = _read_single_value(["omarchy", "channel", "current"], "stable") if avail else "stable"
    last_pkgs = _read_single_value(["omarchy", "version", "pkgs"], "") if avail else ""

    updates_available = False
    update_summary = "System appears up to date"
    if avail:
        code, out, _ = _run(["omarchy", "update", "available"], timeout=4.0)
        if code == 0 and out:
            low = out.lower()
            if "no " not in low and "up to date" not in low:
                updates_available = True
                update_summary = out.splitlines()[0][:140]
        elif code == 0:
            updates_available = True
            update_summary = "Omarchy update available"

    snapshots: list[str] = []
    if avail:
        code, out, _ = _run(["omarchy", "snapshot", "list"], timeout=4.0)
        if code == 0 and out:
            snapshots = [ln.strip() for ln in out.splitlines() if ln.strip()][:12]

    return {
        "ok": True,
        "omarchyAvailable": avail,
        "version": version,
        "channel": channel,
        "lastPackageUpgrade": last_pkgs,
        "updatesAvailable": updates_available,
        "updateSummary": update_summary,
        "snapshots": snapshots,
        "actions": list(MAINTENANCE_ACTIONS.values()),
    }
