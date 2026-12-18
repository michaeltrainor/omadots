#!/usr/bin/env python3
"""Dotfiles manager backend for the Omarchy mtd3v.dotfiles shell plugin.

Provides curated, app-branded user settings alongside comment-preserving parsing &
writing for TOML, key=value (Ghostty/btop/.env), space-separated key-value (Kitty),
INI (Foot/Git/Plain/GTK), Hyprland .conf & Omarchy .lua (hl.config), Tmux .conf,
and JSON/JSONC, with atomic saves, automatic backups, restore, reload, and git commit.
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import os
import re
import shlex
import shutil
import subprocess
import sys
import tempfile
import tomllib
from pathlib import Path
from typing import Any

MAX_FILE_BYTES = 512 * 1024
MAX_ITEMS = 400
MAX_BACKUPS = 20
MAX_STRING_LEN = 2000

PLUGIN_DIR = Path(__file__).resolve().parent
ASSETS_ICON_DIR = PLUGIN_DIR / "assets" / "icons"

VALID_FORMATS = {"auto", "toml", "kv", "space-kv", "ini", "hyprconf", "hyprlua", "tmux", "jsonc"}
CATEGORY_ORDER = ["Omarchy System", "Omarchy", "Terminals", "Editors & Dev", "Tools", "Custom"]

from engine.extra_presets import EXTRA_PRESETS
from engine import omarchy_system as om_sys
from engine import profiler as prof
from engine import bundles as bndl
from engine import agent_helpers as agent_h
from engine import prompt_library as prompt_lib


def config_dir() -> Path:
    base = os.environ.get("XDG_CONFIG_HOME")
    return Path(base) if base else Path.home() / ".config"


def state_dir() -> Path:
    base = os.environ.get("XDG_STATE_HOME")
    return Path(base) if base else Path.home() / ".local" / "state"


def registry_path() -> Path:
    override = os.environ.get("DOTFILES_MANAGER_REGISTRY")
    if override:
        return Path(override).expanduser()
    return config_dir() / "omarchy" / "dotfiles-manager.json"


def schemas_path() -> Path:
    override = os.environ.get("DOTFILES_MANAGER_SCHEMAS")
    if override:
        return Path(override).expanduser()
    return config_dir() / "omarchy" / "dotfiles-schemas.json"


def backup_root() -> Path:
    override = os.environ.get("DOTFILES_MANAGER_STATE_DIR")
    if override:
        return Path(override).expanduser() / "backups"
    return state_dir() / "omarchy" / "dotfiles-manager" / "backups"


def sanitize_id(raw: str) -> str:
    cleaned = re.sub(r"[^a-zA-Z0-9._-]+", "-", raw.strip().lower()).strip("-.")
    return cleaned[:64] or "config"


def shorten_home(path_str: str) -> str:
    home = str(Path.home())
    if path_str == home:
        return "~"
    if path_str.startswith(home + os.sep):
        return "~" + path_str[len(home):]
    return path_str


def expand_path(path_str: str) -> Path:
    return Path(os.path.expandvars(path_str)).expanduser()


def humanize_key(key: str) -> str:
    leaf = key.split(".")[-1]
    parts = re.split(r"[-_]+", leaf)
    return " ".join(p.capitalize() if p else "" for p in parts).strip() or key


def resolve_icon_source(candidates: list[str]) -> str:
    """Return file:// URL for the first existing icon candidate (absolute or plugin-relative)."""
    for cand in candidates:
        if not cand:
            continue
        p = Path(cand)
        if not p.is_absolute():
            p = ASSETS_ICON_DIR / cand
        if p.is_file():
            return p.as_uri()
    return ""


# ---------------------------------------------------------------------------
# Curated, branded presets for Omarchy & installed apps/tools
# ---------------------------------------------------------------------------

BUILTIN_PRESETS: list[dict[str, Any]] = [
    {
        "id": "omarchy-shell",
        "name": "Omarchy Shell",
        "tagline": "Bar, dock & idle timers",
        "category": "Omarchy",
        "brandColor": "#7AA2F7",
        "icon": "\U000F0493",
        "iconCandidates": ["/usr/share/omarchy/icon.png", "/usr/share/omarchy/logo.svg"],
        "path": "~/.config/omarchy/shell.json",
        "format": "jsonc",
        "reload": "omarchy-shell shell reloadPlugins",
        "curatedOnly": True,
        "apply": {
            "bar.position": ["omarchy", "bar", "position"],
            "bar.background": ["omarchy", "bar", "background"],
            "dock.position": ["omarchy", "dock", "position"],
            "dock.background": ["omarchy", "dock", "background"],
            "dock.visibility": ["omarchy", "dock", "visibility"],
        },
        "schema": {
            "bar.position": {
                "label": "Bar Position", "section": "Bar", "type": "select", "control": "position",
                "options": [
                    {"value": "top", "label": "Top"},
                    {"value": "bottom", "label": "Bottom"},
                    {"value": "left", "label": "Left"},
                    {"value": "right", "label": "Right"},
                ],
                "default": "top", "defaultSource": "omarchy",
                "description": "Screen edge for the status bar",
            },
            "bar.background": {
                "label": "Bar Background", "section": "Bar", "type": "select", "control": "swatch",
                "options": [
                    {"value": "none", "label": "Clear", "swatch": "none", "tooltip": "No strip behind the bar"},
                    {"value": "glassy", "label": "Glassy", "swatch": "glassy", "tooltip": "Blur what is behind the bar"},
                    {"value": "opaque", "label": "Solid", "swatch": "opaque", "tooltip": "Solid themed strip"},
                ],
                "default": "none", "defaultSource": "omarchy",
                "description": "How the bar sits on the desktop",
            },
            "dock.position": {
                "label": "Dock Position", "section": "Dock", "type": "select", "control": "position",
                "options": [
                    {"value": "top", "label": "Top"},
                    {"value": "bottom", "label": "Bottom"},
                    {"value": "left", "label": "Left"},
                    {"value": "right", "label": "Right"},
                ],
                "default": "bottom", "defaultSource": "omarchy",
                "description": "Screen edge for the dock",
            },
            "dock.visibility": {
                "label": "Dock Visibility", "section": "Dock", "type": "select", "control": "segmented",
                "options": [
                    {"value": "always", "label": "Always", "tooltip": "Stay out on every workspace"},
                    {"value": "first-app", "label": "Window", "tooltip": "Hide until the workspace has a window"},
                    {"value": "hidden", "label": "Edge", "tooltip": "Show only while the pointer is at the edge"},
                    {"value": "off", "label": "Off", "tooltip": "Turn the dock off"},
                ],
                "default": "first-app", "defaultSource": "omarchy",
                "description": "When the dock is out",
            },
            "dock.background": {
                "label": "Dock Shelf", "section": "Dock", "type": "select", "control": "swatch",
                "options": [
                    {"value": "auto", "label": "Auto", "swatch": "auto", "tooltip": "Glassy once a window is open"},
                    {"value": "glassy", "label": "Glassy", "swatch": "glassy", "tooltip": "Always blur what is behind the dock"},
                    {"value": "none", "label": "Clear", "swatch": "none", "tooltip": "No shelf behind the icons"},
                ],
                "default": "auto", "defaultSource": "omarchy",
                "description": "Shelf behind the dock icons",
            },
            "idle.screensaver": {
                "label": "Screensaver Delay (s)", "section": "Idle & Lock", "type": "int",
                "min": 30, "max": 900, "step": 30, "default": 150, "defaultSource": "omarchy",
                "description": "Seconds idle before screensaver starts",
            },
            "idle.lock": {
                "label": "Lock Delay (s)", "section": "Idle & Lock", "type": "int",
                "min": 60, "max": 1800, "step": 30, "default": 300, "defaultSource": "omarchy",
                "description": "Seconds idle before locking session",
            },
        },
    },
    {
        "id": "hyprland-look",
        "name": "Hyprland Look & Feel",
        "tagline": "Gaps, borders, corners & animations",
        "category": "Omarchy",
        "brandColor": "#00D2FF",
        "icon": "\U000F062E",
        "iconCandidates": ["hyprland.svg"],
        "requireBin": "hyprctl",
        "path": "~/.config/hypr/looknfeel.lua",
        "format": "hyprlua",
        "reload": "hyprctl reload",
        "curatedOnly": True,
        "schema": {
            "general.gaps_in": {
                "label": "Inner Gaps", "section": "Windows & Layout", "type": "int",
                "min": 0, "max": 32, "step": 1, "default": 5, "defaultSource": "omarchy",
                "description": "Space between tiled windows",
            },
            "general.gaps_out": {
                "label": "Outer Gaps", "section": "Windows & Layout", "type": "int",
                "min": 0, "max": 48, "step": 1, "default": 10, "defaultSource": "omarchy",
                "description": "Space between windows and screen edge",
            },
            "general.border_size": {
                "label": "Border Width", "section": "Windows & Layout", "type": "int",
                "min": 0, "max": 8, "step": 1, "default": 2, "defaultSource": "omarchy",
            },
            "general.layout": {
                "label": "Tiling Layout", "section": "Windows & Layout", "type": "select",
                "options": ["dwindle", "master", "scrolling"], "default": "dwindle",
                "defaultSource": "omarchy",
            },
            "decoration.rounding": {
                "label": "Corner Rounding", "section": "Decoration", "type": "int",
                "min": 0, "max": 24, "step": 1, "default": 0, "defaultSource": "omarchy",
                "description": "Window corner radius in pixels",
            },
            "decoration.dim_inactive": {
                "label": "Dim Inactive Windows", "section": "Decoration", "type": "bool",
                "default": False,
            },
            "decoration.dim_strength": {
                "label": "Dim Strength", "section": "Decoration", "type": "float",
                "min": 0.0, "max": 0.6, "step": 0.05, "default": 0.15,
            },
            "animations.enabled": {
                "label": "Window Animations", "section": "Motion", "type": "bool",
                "default": True, "defaultSource": "omarchy",
            },
            "scrolling.column_width": {
                "label": "Scrolling Column Width", "section": "Motion", "type": "float",
                "min": 0.4, "max": 1.0, "step": 0.01, "default": 0.5,
                "description": "Width ratio when using scrolling layout",
            },
        },
    },
    {
        "id": "hyprland-input",
        "name": "Hyprland Input",
        "tagline": "Keyboard, mouse & touchpad feel",
        "category": "Omarchy",
        "brandColor": "#38BDF8",
        "icon": "\U000F030C",
        "iconCandidates": ["hyprland.svg"],
        "requireBin": "hyprctl",
        "path": "~/.config/hypr/input.lua",
        "format": "hyprlua",
        "reload": "hyprctl reload",
        "curatedOnly": True,
        "schema": {
            "input.kb_layout": {
                "label": "Keyboard Layout", "section": "Keyboard", "type": "string",
                "default": "us", "description": "Comma-separated XKB layouts (e.g. us,dk)",
            },
            "input.kb_options": {
                "label": "Keyboard Options", "section": "Keyboard", "type": "string",
                "default": "omarchy:shift_caps_compose",
            },
            "input.repeat_rate": {
                "label": "Key Repeat Rate", "section": "Keyboard", "type": "int",
                "min": 15, "max": 80, "step": 5, "default": 40, "defaultSource": "omarchy",
            },
            "input.repeat_delay": {
                "label": "Repeat Delay (ms)", "section": "Keyboard", "type": "int",
                "min": 120, "max": 600, "step": 10, "default": 250, "defaultSource": "omarchy",
            },
            "input.numlock_by_default": {
                "label": "NumLock on Startup", "section": "Keyboard", "type": "bool",
                "default": True, "defaultSource": "omarchy",
            },
            "input.sensitivity": {
                "label": "Pointer Sensitivity", "section": "Mouse", "type": "float",
                "min": -1.0, "max": 1.0, "step": 0.05, "default": 0.0, "defaultSource": "omarchy",
            },
            "input.accel_profile": {
                "label": "Acceleration Profile", "section": "Mouse", "type": "select",
                "options": ["adaptive", "flat"], "default": "adaptive",
            },
            "input.touchpad.natural_scroll": {
                "label": "Natural Scrolling", "section": "Touchpad", "type": "bool",
                "default": False, "defaultSource": "omarchy",
            },
            "input.touchpad.clickfinger_behavior": {
                "label": "Two-Finger Right Click", "section": "Touchpad", "type": "bool",
                "default": True, "defaultSource": "omarchy",
            },
            "input.touchpad.scroll_factor": {
                "label": "Touchpad Scroll Speed", "section": "Touchpad", "type": "float",
                "min": 0.1, "max": 2.0, "step": 0.05, "default": 0.4, "defaultSource": "omarchy",
            },
            "input.touchpad.disable_while_typing": {
                "label": "Disable While Typing", "section": "Touchpad", "type": "bool",
                "default": True,
            },
            "input.touchpad.tap_and_drag": {
                "label": "Tap and Drag", "section": "Touchpad", "type": "bool",
                "default": True,
            },
        },
    },
    {
        "id": "ghostty",
        "name": "Ghostty",
        "tagline": "GPU terminal font, padding & cursor",
        "category": "Terminals",
        "brandColor": "#6366F1",
        "icon": "\U000F018D",
        "iconCandidates": [
            "/usr/share/icons/hicolor/128x128/apps/com.mitchellh.ghostty.png",
            "/usr/share/icons/hicolor/512x512/apps/com.mitchellh.ghostty.png",
        ],
        "requireBin": "ghostty",
        "path": "~/.config/ghostty/config",
        "format": "kv",
        "reload": "pkill -SIGUSR2 ghostty",
        "curatedOnly": True,
        "schema": {
            "font-family": {"label": "Font Family", "section": "Font", "type": "string", "description": "Primary monospace typeface"},
            "font-style": {"label": "Font Style", "section": "Font", "type": "select", "options": ["Regular", "Medium", "Light", "Bold"]},
            "font-size": {"label": "Font Size", "section": "Font", "type": "int", "min": 6, "max": 36, "step": 1},
            "window-theme": {"label": "Window Theme", "section": "Window", "type": "select", "options": ["auto", "system", "light", "dark", "ghostty"]},
            "window-padding-x": {"label": "Horizontal Padding", "section": "Window", "type": "int", "min": 0, "max": 48, "step": 1},
            "window-padding-y": {"label": "Vertical Padding", "section": "Window", "type": "int", "min": 0, "max": 48, "step": 1},
            "confirm-close-surface": {"label": "Confirm Before Closing", "section": "Window", "type": "bool", "description": "Prompt when closing an active session"},
            "resize-overlay": {"label": "Resize Overlay", "section": "Window", "type": "select", "options": ["always", "never", "after-first"]},
            "gtk-toolbar-style": {"label": "GTK Toolbar Style", "section": "Window", "type": "select", "options": ["flat", "raised", "raised-border"]},
            "cursor-style": {"label": "Cursor Shape", "section": "Cursor", "type": "select", "options": ["block", "bar", "underline", "block_hollow"]},
            "cursor-style-blink": {"label": "Cursor Blink", "section": "Cursor", "type": "bool"},
            "mouse-scroll-multiplier": {"label": "Scroll Speed", "section": "Scrolling", "type": "float", "min": 0.1, "max": 4.0, "step": 0.05},
        },
    },
    {
        "id": "foot",
        "name": "Foot",
        "tagline": "Wayland terminal font, cursor & scrollback",
        "category": "Terminals",
        "brandColor": "#A78BFA",
        "icon": "\U000F018D",
        "iconCandidates": ["/usr/share/icons/hicolor/scalable/apps/foot.svg"],
        "requireBin": "foot",
        "path": "~/.config/foot/foot.ini",
        "format": "ini",
        "reload": "",
        "curatedOnly": True,
        "schema": {
            "main.font": {"label": "Font", "section": "Appearance", "type": "string", "description": "Font spec (e.g. JetBrainsMono Nerd Font:size=10)"},
            "main.pad": {"label": "Window Padding", "section": "Appearance", "type": "string", "description": "Horizontal x Vertical pixels (e.g. 14x14)"},
            "main.initial-window-mode": {"label": "Start Mode", "section": "Appearance", "type": "select", "options": ["windowed", "maximized", "fullscreen"]},
            "cursor.style": {"label": "Cursor Shape", "section": "Cursor", "type": "select", "options": ["block", "beam", "underline"]},
            "cursor.blink": {"label": "Cursor Blink", "section": "Cursor", "type": "bool"},
            "scrollback.lines": {"label": "Scrollback Lines", "section": "Scrollback", "type": "int", "min": 1000, "max": 100000, "step": 1000},
            "scrollback.multiplier": {"label": "Scroll Multiplier", "section": "Scrollback", "type": "float", "min": 1.0, "max": 15.0, "step": 0.5},
        },
    },
    {
        "id": "alacritty",
        "name": "Alacritty",
        "tagline": "Fast GPU terminal appearance & clipboard",
        "category": "Terminals",
        "brandColor": "#F46D01",
        "icon": "\U000F018D",
        "iconCandidates": ["alacritty.svg"],
        "requireBin": "alacritty",
        "path": "~/.config/alacritty/alacritty.toml",
        "format": "toml",
        "reload": "",
        "curatedOnly": True,
        "schema": {
            "font.normal.family": {"label": "Font Family", "section": "Font", "type": "string"},
            "font.normal.style": {"label": "Font Style", "section": "Font", "type": "string"},
            "font.size": {"label": "Font Size", "section": "Font", "type": "int", "min": 6, "max": 36, "step": 1},
            "window.padding.x": {"label": "Horizontal Padding", "section": "Window", "type": "int", "min": 0, "max": 48, "step": 1},
            "window.padding.y": {"label": "Vertical Padding", "section": "Window", "type": "int", "min": 0, "max": 48, "step": 1},
            "window.decorations": {"label": "Decorations", "section": "Window", "type": "select", "options": ["Full", "None", "Transparent", "Buttonless"]},
            "window.opacity": {"label": "Opacity", "section": "Window", "type": "float", "min": 0.2, "max": 1.0, "step": 0.05, "default": 1.0},
            "terminal.osc52": {"label": "OSC 52 Clipboard", "section": "Clipboard", "type": "select", "options": ["Disabled", "OnlyCopy", "OnlyPaste", "CopyPaste"]},
        },
    },
    {
        "id": "kitty",
        "name": "Kitty",
        "tagline": "GPU terminal font, opacity & bell",
        "category": "Terminals",
        "brandColor": "#C084FC",
        "icon": "\U000F018D",
        "iconCandidates": ["kitty.svg"],
        "requireBin": "kitty",
        "path": "~/.config/kitty/kitty.conf",
        "format": "space-kv",
        "reload": "pkill -SIGUSR1 kitty",
        "curatedOnly": True,
        "schema": {
            "font_family": {"label": "Font Family", "section": "Font", "type": "string", "default": "JetBrainsMono Nerd Font"},
            "font_size": {"label": "Font Size", "section": "Font", "type": "int", "min": 6, "max": 36, "step": 1},
            "window_padding_width": {"label": "Window Padding", "section": "Window", "type": "int", "min": 0, "max": 48, "step": 1, "default": 14},
            "background_opacity": {"label": "Opacity", "section": "Window", "type": "float", "min": 0.2, "max": 1.0, "step": 0.05, "default": 1.0},
            "enable_audio_bell": {"label": "Audio Bell", "section": "Behavior", "type": "bool", "default": False},
        },
    },
    {
        "id": "zed",
        "name": "Zed",
        "tagline": "Theme, fonts, vim mode & autosave",
        "category": "Editors & Dev",
        "brandColor": "#3B82F6",
        "icon": "\U000F0169",
        "iconCandidates": ["/usr/share/icons/hicolor/512x512/apps/zed.png"],
        "requireBin": ["zed", "zeditor"],
        "path": "~/.config/zed/settings.json",
        "format": "jsonc",
        "reload": "",
        "curatedOnly": True,
        "schema": {
            "theme": {"label": "Color Theme", "section": "Appearance", "type": "string"},
            "buffer_font_family": {"label": "Editor Font", "section": "Appearance", "type": "string"},
            "buffer_font_size": {"label": "Editor Font Size", "section": "Appearance", "type": "int", "min": 8, "max": 32, "step": 1, "default": 14},
            "ui_font_size": {"label": "UI Font Size", "section": "Appearance", "type": "int", "min": 10, "max": 28, "step": 1, "default": 15},
            "vim_mode": {"label": "Vim Mode", "section": "Editing", "type": "bool", "default": False},
            "tab_size": {"label": "Tab Size", "section": "Editing", "type": "int", "min": 2, "max": 8, "step": 1, "default": 2},
            "soft_wrap": {"label": "Soft Wrap", "section": "Editing", "type": "select", "options": ["none", "editor_width", "preferred_line_length", "bounded"], "default": "none"},
            "autosave": {"label": "Autosave", "section": "Editing", "type": "select", "options": ["off", "after_delay", "on_focus_change", "on_window_change"], "default": "off"},
            "format_on_save": {"label": "Format on Save", "section": "Editing", "type": "select", "options": ["on", "off"], "default": "on"},
        },
    },
    {
        "id": "plain",
        "name": "Plain",
        "tagline": "Omarchy plain text editor",
        "category": "Editors & Dev",
        "brandColor": "#94A3B8",
        "icon": "\U000F03EB",
        "iconCandidates": ["/usr/share/icons/hicolor/scalable/apps/plain.svg"],
        "requireBin": "plain",
        "path": "~/.config/plain/settings.conf",
        "format": "ini",
        "reload": "",
        "curatedOnly": True,
        "schema": {
            "General.wrap": {"label": "Word Wrap", "section": "Editor", "type": "bool", "default": True},
            "General.zoom": {"label": "Zoom Offset", "section": "Editor", "type": "int", "min": -6, "max": 12, "step": 1, "default": 0},
        },
    },
    {
        "id": "git",
        "name": "Git",
        "tagline": "Identity, pull/push workflow & diffs",
        "category": "Editors & Dev",
        "brandColor": "#F05032",
        "icon": "\U000F02A2",
        "iconCandidates": ["git.svg"],
        "requireBin": "git",
        "path": "~/.config/git/config",
        "format": "ini",
        "reload": "",
        "curatedOnly": True,
        "schema": {
            "user.name": {"label": "Author Name", "section": "Identity", "type": "string"},
            "user.email": {"label": "Author Email", "section": "Identity", "type": "string"},
            "init.defaultBranch": {"label": "Default Branch", "section": "Workflow", "type": "select", "options": ["main", "master"], "default": "main"},
            "pull.rebase": {"label": "Rebase on Pull", "section": "Workflow", "type": "bool", "description": "Rebase instead of merge commits"},
            "push.autoSetupRemote": {"label": "Auto Set Upstream", "section": "Workflow", "type": "bool", "description": "Set upstream branch on first push"},
            "commit.verbose": {"label": "Verbose Commits", "section": "Workflow", "type": "bool", "description": "Show full diff in commit message editor"},
            "rerere.enabled": {"label": "Reuse Conflict Fixes", "section": "Workflow", "type": "bool", "description": "Remember resolved merge conflicts"},
            "diff.algorithm": {"label": "Diff Algorithm", "section": "Diffs", "type": "select", "options": ["histogram", "patience", "minimal", "myers"]},
            "diff.colorMoved": {"label": "Highlight Moved Lines", "section": "Diffs", "type": "select", "options": ["plain", "zebra", "dimmed-zebra", "no"]},
        },
    },
    {
        "id": "starship",
        "name": "Starship",
        "tagline": "Shell prompt spacing, timeout & path depth",
        "category": "Tools",
        "brandColor": "#DD0B78",
        "icon": "\U000F0463",
        "iconCandidates": ["starship.svg"],
        "requireBin": "starship",
        "path": "~/.config/starship.toml",
        "format": "toml",
        "reload": "",
        "curatedOnly": True,
        "schema": {
            "add_newline": {"label": "Blank Line Before Prompt", "section": "Prompt", "type": "bool"},
            "command_timeout": {"label": "Command Timeout (ms)", "section": "Prompt", "type": "int", "min": 50, "max": 2000, "step": 50},
            "directory.truncation_length": {"label": "Folder Depth", "section": "Directory", "type": "int", "min": 0, "max": 10, "step": 1, "description": "Parent directories shown in prompt"},
            "directory.truncation_symbol": {"label": "Truncation Prefix", "section": "Directory", "type": "string"},
            "character.success_symbol": {"label": "Success Symbol", "section": "Symbols", "type": "string"},
            "character.error_symbol": {"label": "Error Symbol", "section": "Symbols", "type": "string"},
        },
    },
    {
        "id": "tmux",
        "name": "Tmux",
        "tagline": "Prefix, mouse, copy mode & scrollback",
        "category": "Tools",
        "brandColor": "#1BB91F",
        "icon": "\U000F018D",
        "iconCandidates": ["tmux.svg"],
        "requireBin": "tmux",
        "path": "~/.config/tmux/tmux.conf",
        "format": "tmux",
        "reload": "tmux source-file ~/.config/tmux/tmux.conf",
        "curatedOnly": True,
        "schema": {
            "prefix": {"label": "Prefix Key", "section": "Controls", "type": "select", "options": ["C-Space", "C-a", "C-b"], "default": "C-Space"},
            "mouse": {"label": "Mouse Support", "section": "Controls", "type": "bool", "default": True, "description": "Click panes, drag borders & scroll"},
            "mode-keys": {"label": "Copy Mode Keys", "section": "Controls", "type": "select", "options": ["vi", "emacs"], "default": "vi"},
            "escape-time": {"label": "Escape Delay (ms)", "section": "Controls", "type": "int", "min": 0, "max": 100, "step": 5, "default": 0},
            "base-index": {"label": "First Window Index", "section": "Windows & History", "type": "int", "min": 0, "max": 1, "step": 1, "default": 1},
            "renumber-windows": {"label": "Auto-Renumber Windows", "section": "Windows & History", "type": "bool", "default": True},
            "history-limit": {"label": "Scrollback Lines", "section": "Windows & History", "type": "int", "min": 2000, "max": 100000, "step": 2000, "default": 50000},
            "set-clipboard": {"label": "System Clipboard", "section": "Windows & History", "type": "bool", "default": True},
            "detach-on-destroy": {"label": "Detach on Session Close", "section": "Windows & History", "type": "bool", "default": False},
        },
    },
    {
        "id": "btop",
        "name": "btop",
        "tagline": "System monitor graphs, refresh & processes",
        "category": "Tools",
        "brandColor": "#10B981",
        "icon": "\U000F0127",
        "iconCandidates": ["/usr/share/icons/hicolor/scalable/apps/btop.svg", "/usr/share/icons/hicolor/48x48/apps/btop.png"],
        "requireBin": "btop",
        "path": "~/.config/btop/btop.conf",
        "format": "kv",
        "reload": "pkill -SIGUSR2 btop",
        "curatedOnly": True,
        "schema": {
            "vim_keys": {"label": "Vim Navigation Keys", "section": "Appearance", "type": "bool"},
            "rounded_corners": {"label": "Rounded Boxes", "section": "Appearance", "type": "bool"},
            "theme_background": {"label": "Opaque Background", "section": "Appearance", "type": "bool", "description": "Off allows terminal transparency"},
            "graph_symbol": {"label": "Graph Style", "section": "Appearance", "type": "select", "options": ["braille", "block", "tty"]},
            "update_ms": {"label": "Refresh Interval (ms)", "section": "Performance", "type": "int", "min": 200, "max": 5000, "step": 100},
            "shown_boxes": {"label": "Visible Panels", "section": "Performance", "type": "string", "description": "Space-separated: cpu mem net proc"},
            "proc_sorting": {"label": "Sort Processes By", "section": "Processes", "type": "select", "options": ["cpu lazy", "cpu direct", "memory", "pid", "program", "threads", "user"]},
            "proc_tree": {"label": "Process Tree View", "section": "Processes", "type": "bool"},
            "proc_reversed": {"label": "Reverse Sort Order", "section": "Processes", "type": "bool"},
            "proc_per_core": {"label": "Per-Core CPU %", "section": "Processes", "type": "bool"},
        },
    },
]


# ---------------------------------------------------------------------------
# Registry & User Schema loading
# ---------------------------------------------------------------------------

def strip_jsonc_comments(text: str) -> str:
    """Strip // and /* */ comments and trailing commas from JSONC while respecting strings."""
    out: list[str] = []
    i = 0
    n = len(text)
    in_str = False
    escaped = False
    while i < n:
        ch = text[i]
        if in_str:
            out.append(ch)
            if escaped:
                escaped = False
            elif ch == "\\":
                escaped = True
            elif ch == '"':
                in_str = False
            i += 1
            continue
        if ch == '"':
            in_str = True
            out.append(ch)
            i += 1
            continue
        if ch == "/" and i + 1 < n and text[i + 1] == "/":
            i += 2
            while i < n and text[i] != "\n":
                i += 1
            continue
        if ch == "/" and i + 1 < n and text[i + 1] == "*":
            i += 2
            while i + 1 < n and not (text[i] == "*" and text[i + 1] == "/"):
                i += 1
            i += 2
            continue
        out.append(ch)
        i += 1
    cleaned = "".join(out)
    cleaned = re.sub(r",(\s*[}\]])", r"\1", cleaned)
    return cleaned


def load_json_file(path: Path) -> dict[str, Any]:
    if not path.is_file():
        return {}
    try:
        raw = path.read_text(encoding="utf-8")
        data = json.loads(strip_jsonc_comments(raw))
        return data if isinstance(data, dict) else {}
    except Exception:
        return {}


def load_registry() -> dict[str, Any]:
    data = load_json_file(registry_path())
    return {
        "configs": data.get("configs", []) if isinstance(data.get("configs"), list) else [],
        "hiddenPresets": data.get("hiddenPresets", []) if isinstance(data.get("hiddenPresets"), list) else [],
        "schemas": data.get("schemas", {}) if isinstance(data.get("schemas"), dict) else {},
    }


def save_registry(data: dict[str, Any]) -> None:
    p = registry_path()
    p.parent.mkdir(parents=True, exist_ok=True)
    atomic_write_text(p, json.dumps(data, indent=2, ensure_ascii=False) + "\n")


def load_external_schemas() -> dict[str, Any]:
    return load_json_file(schemas_path())


def build_catalog(include_extra: bool = True) -> list[dict[str, Any]]:
    reg = load_registry()
    ext_schemas = load_external_schemas()
    hidden = {str(x) for x in reg["hiddenPresets"]}
    by_id: dict[str, dict[str, Any]] = {}
    order: list[str] = []

    presets_pool = list(BUILTIN_PRESETS) + (list(EXTRA_PRESETS) if include_extra else [])
    for preset in presets_pool:
        pid = preset["id"]
        if pid in hidden:
            continue
        req_bin = preset.get("requireBin")
        bin_found = True
        if req_bin:
            bins = req_bin if isinstance(req_bin, list) else [req_bin]
            bin_found = any(shutil.which(b) is not None for b in bins)
            if not bin_found:
                continue
        p = expand_path(preset["path"])
        if not p.is_file() and not (preset.get("createOnSave") and bin_found):
            continue
        merged_schema = dict(preset.get("schema", {}))
        if isinstance(ext_schemas.get(pid), dict):
            merged_schema.update(ext_schemas[pid])
        if isinstance(reg["schemas"].get(pid), dict):
            merged_schema.update(reg["schemas"][pid])
        icon_src = resolve_icon_source(preset.get("iconCandidates", []))
        entry = {
            "id": pid,
            "name": preset["name"],
            "tagline": preset.get("tagline", ""),
            "category": preset.get("category", "Tools"),
            "brandColor": preset.get("brandColor", ""),
            "icon": preset.get("icon", "\U000F107B"),
            "iconSource": icon_src,
            "path": str(p),
            "displayPath": shorten_home(str(p)),
            "format": preset.get("format", "auto"),
            "reload": preset.get("reload", ""),
            "isPreset": True,
            "isSystemModule": False,
            "createOnSave": bool(preset.get("createOnSave", False)),
            "curatedOnly": bool(preset.get("curatedOnly", False)),
            "schema": merged_schema,
            "apply": preset.get("apply") if isinstance(preset.get("apply"), dict) else {},
        }
        by_id[pid] = entry
        order.append(pid)

    for custom in reg["configs"]:
        if not isinstance(custom, dict) or not custom.get("path"):
            continue
        p = expand_path(str(custom["path"]))
        cid = sanitize_id(str(custom.get("id") or p.stem or p.name))
        existing_base = by_id.get(cid, {})
        same_path = bool(existing_base and str(existing_base.get("path")) == str(p))
        base = existing_base if same_path else {}
        merged_schema = dict(base.get("schema", {}))
        if isinstance(ext_schemas.get(cid), dict):
            merged_schema.update(ext_schemas[cid])
        if isinstance(reg["schemas"].get(cid), dict):
            merged_schema.update(reg["schemas"][cid])
        if isinstance(custom.get("schema"), dict):
            merged_schema.update(custom["schema"])
        fmt = str(custom.get("format") or base.get("format") or "auto")
        if fmt not in VALID_FORMATS:
            fmt = "auto"
        custom_icons = [str(custom["iconPath"])] if custom.get("iconPath") else []
        icon_src = resolve_icon_source(custom_icons) or base.get("iconSource", "")
        entry = {
            "id": cid,
            "name": str(custom.get("name") or base.get("name") or p.name),
            "tagline": str(custom.get("tagline") or base.get("tagline") or shorten_home(str(p))),
            "category": str(custom.get("category") or base.get("category") or "Custom"),
            "brandColor": str(custom.get("brandColor") or base.get("brandColor") or ""),
            "icon": str(custom.get("icon") or base.get("icon") or "\U000F107B"),
            "iconSource": icon_src,
            "path": str(p),
            "displayPath": shorten_home(str(p)),
            "format": fmt,
            "reload": str(custom.get("reload") if custom.get("reload") is not None else base.get("reload", "")),
            "isPreset": False,
            "isSystemModule": False,
            "curatedOnly": bool(custom.get("curatedOnly", base.get("curatedOnly", False))),
            "schema": merged_schema,
        }
        if cid not in by_id:
            order.append(cid)
        by_id[cid] = entry

    # Sort by CATEGORY_ORDER while preserving relative order inside each category
    def cat_rank(item: dict[str, Any]) -> int:
        cat = item.get("category", "Custom")
        return CATEGORY_ORDER.index(cat) if cat in CATEGORY_ORDER else len(CATEGORY_ORDER)

    ordered = [by_id[k] for k in order]
    ordered.sort(key=cat_rank)
    return ordered


def resolve_config(cfg_id: str | None, path_arg: str | None = None) -> dict[str, Any]:
    if path_arg:
        p = expand_path(path_arg)
        return {
            "id": sanitize_id(p.stem or p.name),
            "name": p.name,
            "tagline": shorten_home(str(p)),
            "category": "Custom",
            "brandColor": "",
            "icon": "\U000F107B",
            "iconSource": "",
            "path": str(p),
            "displayPath": shorten_home(str(p)),
            "format": "auto",
            "reload": "",
            "isPreset": False,
            "curatedOnly": False,
            "schema": {},
        }
    for entry in build_catalog():
        if entry["id"] == cfg_id:
            return entry
    raise KeyError(f"Unknown config id: {cfg_id}")


# ---------------------------------------------------------------------------
# Format detection & scalar parsing helpers
# ---------------------------------------------------------------------------

def detect_format(path: Path, text: str, declared: str = "auto") -> str:
    if declared and declared != "auto" and declared in VALID_FORMATS:
        return declared
    name = path.name.lower()
    suffix = path.suffix.lower()
    if suffix == ".toml":
        return "toml"
    if suffix in (".json", ".jsonc"):
        return "jsonc"
    if suffix == ".lua":
        return "hyprlua"
    if name == "tmux.conf" or name == ".tmux.conf":
        return "tmux"
    if suffix in (".ini", ".cfg") or name == "gitconfig" or (name == "config" and path.parent.name == "git"):
        return "ini"
    if name == "kitty.conf":
        return "space-kv"
    if suffix == ".conf":
        if re.search(r"^\s*\[[^\]]+\]\s*$", text, re.MULTILINE):
            return "ini"
        if re.search(r"^\s*[A-Za-z0-9_.:-]+\s*\{\s*(#.*)?$", text, re.MULTILINE):
            return "hyprconf"
        eq_lines = 0
        space_lines = 0
        for line in text.splitlines():
            s = line.strip()
            if not s or s.startswith("#") or s.startswith(";"):
                continue
            if "=" in s:
                eq_lines += 1
            elif re.match(r"^[A-Za-z0-9_.-]+\s+\S+", s):
                space_lines += 1
        return "space-kv" if space_lines > eq_lines else "kv"
    if re.search(r"^\s*\[[^\]]+\]\s*$", text, re.MULTILINE):
        return "ini"
    if text.lstrip().startswith("{"):
        return "jsonc"
    return "kv"


def infer_scalar(raw: str) -> tuple[str, Any]:
    s = raw.strip()
    if len(s) >= 2 and ((s[0] == '"' and s[-1] == '"') or (s[0] == "'" and s[-1] == "'")):
        inner = s[1:-1]
        if s[0] == '"':
            try:
                inner = json.loads(s)
            except Exception:
                pass
        return "string", str(inner)
    low = s.lower()
    if low == "true":
        return "bool", True
    if low == "false":
        return "bool", False
    if re.fullmatch(r"-?\d+", s):
        try:
            return "int", int(s)
        except ValueError:
            pass
    if re.fullmatch(r"-?\d+\.\d+", s):
        try:
            return "float", float(s)
        except ValueError:
            pass
    return "string", s


def coerce_value(value_str: Any, target_type: str) -> Any:
    if target_type == "bool":
        if isinstance(value_str, bool):
            return value_str
        return str(value_str).strip().lower() in ("true", "1", "yes", "on")
    if target_type == "int":
        return int(round(float(value_str)))
    if target_type == "float":
        return round(float(value_str), 6)
    return str(value_str)


def format_toml_scalar(value: Any, value_type: str, quote_hint: str = '"') -> str:
    if value_type == "bool":
        return "true" if value else "false"
    if value_type == "int":
        return str(int(value))
    if value_type == "float":
        s = f"{float(value):.6f}".rstrip("0").rstrip(".")
        return s if "." in s else s + ".0"
    sval = str(value)
    if quote_hint == "'" and "'" not in sval and "\n" not in sval:
        return f"'{sval}'"
    return json.dumps(sval, ensure_ascii=False)


def format_lua_scalar(value: Any, value_type: str) -> str:
    if value_type == "bool":
        return "true" if value else "false"
    if value_type == "int":
        return str(int(value))
    if value_type == "float":
        return f"{float(value):.6f}".rstrip("0").rstrip(".") or "0"
    return json.dumps(str(value), ensure_ascii=False)


def format_kv_scalar(value: Any, value_type: str, orig_raw: str = "") -> str:
    if value_type == "bool":
        low = orig_raw.strip().lower()
        if low in ("yes", "no"):
            return "yes" if value else "no"
        if low in ("on", "off"):
            return "on" if value else "off"
        return "true" if value else "false"
    if value_type == "int":
        return str(int(value))
    if value_type == "float":
        return f"{float(value):.6f}".rstrip("0").rstrip(".") or "0"
    sval = str(value)
    orig = orig_raw.strip()
    if (orig.startswith('"') and orig.endswith('"')) or (" " in sval and not orig):
        return json.dumps(sval, ensure_ascii=False)
    if orig.startswith("'") and orig.endswith("'") and "'" not in sval:
        return f"'{sval}'"
    return sval


def split_inline_comment(val_part: str, comment_char: str = "#") -> tuple[str, str]:
    """Split trailing comment outside quotes."""
    in_sq = False
    in_dq = False
    escaped = False
    clen = len(comment_char)
    for idx in range(len(val_part)):
        ch = val_part[idx]
        if escaped:
            escaped = False
            continue
        if ch == "\\" and in_dq:
            escaped = True
            continue
        if ch == '"' and not in_sq:
            in_dq = not in_dq
            continue
        if ch == "'" and not in_dq:
            in_sq = not in_sq
            continue
        if not in_sq and not in_dq and val_part[idx:idx + clen] == comment_char:
            if idx == 0 or val_part[idx - 1].isspace():
                return val_part[:idx].rstrip(), val_part[idx:]
    return val_part.rstrip(), ""


# ---------------------------------------------------------------------------
# Parsers
# ---------------------------------------------------------------------------

def parse_toml_items(text: str) -> list[dict[str, Any]]:
    items: list[dict[str, Any]] = []
    section = ""
    pending_comment = ""
    bracket_depth = 0

    for lineno, line in enumerate(text.splitlines(), start=1):
        stripped = line.strip()
        if bracket_depth > 0:
            bracket_depth += line.count("[") - line.count("]")
            if bracket_depth < 0:
                bracket_depth = 0
            pending_comment = ""
            continue
        if not stripped:
            pending_comment = ""
            continue
        if stripped.startswith("#"):
            pending_comment = stripped.lstrip("#").strip()
            continue
        sec_m = re.match(r"^\[\[?([A-Za-z0-9_.\-\"'\s]+)\]\]?\s*(?:#.*)?$", stripped)
        if sec_m and not stripped.startswith("[["):
            section = sec_m.group(1).strip()
            pending_comment = ""
            continue
        kv_m = re.match(r"^([A-Za-z0-9_.-]+)\s*=\s*(.+)$", stripped)
        if not kv_m:
            pending_comment = ""
            continue
        raw_k = kv_m.group(1).strip()
        val_raw, _ = split_inline_comment(kv_m.group(2))
        val_raw = val_raw.strip()

        if val_raw.startswith("[") and not val_raw.endswith("]"):
            bracket_depth += val_raw.count("[") - val_raw.count("]")
            pending_comment = ""
            continue
        if val_raw.startswith("[") and val_raw.endswith("]"):
            pending_comment = ""
            continue

        if val_raw.startswith("{") and val_raw.endswith("}"):
            try:
                parsed_inline = tomllib.loads(f"{raw_k} = {val_raw}")
                table_obj = parsed_inline
                for part in raw_k.split("."):
                    table_obj = table_obj[part]
                if isinstance(table_obj, dict):
                    for sub_k, sub_v in table_obj.items():
                        if isinstance(sub_v, (bool, int, float, str)):
                            vtype = (
                                "bool" if isinstance(sub_v, bool)
                                else "int" if isinstance(sub_v, int)
                                else "float" if isinstance(sub_v, float)
                                else "string"
                            )
                            full_k = f"{section}.{raw_k}.{sub_k}" if section else f"{raw_k}.{sub_k}"
                            items.append({
                                "key": full_k,
                                "section": section or "General",
                                "rawKey": f"{raw_k}.{sub_k}",
                                "type": vtype,
                                "value": sub_v,
                                "description": pending_comment,
                                "line": lineno,
                                "occurrence": 0,
                                "present": True,
                            })
            except Exception:
                pass
            pending_comment = ""
            continue

        try:
            parsed = tomllib.loads(f"v = {val_raw}")["v"]
            if isinstance(parsed, bool):
                vtype, val = "bool", parsed
            elif isinstance(parsed, int):
                vtype, val = "int", parsed
            elif isinstance(parsed, float):
                vtype, val = "float", parsed
            elif isinstance(parsed, str):
                vtype, val = "string", parsed
            else:
                pending_comment = ""
                continue
        except Exception:
            vtype, val = infer_scalar(val_raw)

        full_key = f"{section}.{raw_k}" if section else raw_k
        items.append({
            "key": full_key,
            "section": section or "General",
            "rawKey": raw_k,
            "type": vtype,
            "value": val,
            "description": pending_comment,
            "line": lineno,
            "occurrence": 0,
            "present": True,
        })
        pending_comment = ""
    return items


def parse_kv_items(text: str, is_ini: bool = False) -> list[dict[str, Any]]:
    items: list[dict[str, Any]] = []
    section = ""
    pending_comment = ""
    counts: dict[str, int] = {}

    for lineno, line in enumerate(text.splitlines(), start=1):
        stripped = line.strip()
        if not stripped:
            pending_comment = ""
            continue
        if stripped.startswith("#") or (is_ini and stripped.startswith(";")):
            pending_comment = stripped.lstrip("#;*? ").strip()
            continue
        if is_ini:
            sec_m = re.match(r"^\[([^\]]+)\]\s*(?:[#;].*)?$", stripped)
            if sec_m:
                section = sec_m.group(1).strip()
                pending_comment = ""
                continue
        if "=" not in stripped:
            pending_comment = ""
            continue
        key_part, val_part = stripped.split("=", 1)
        raw_k = key_part.strip()
        if not raw_k or " " in raw_k:
            pending_comment = ""
            continue
        val_clean, _ = split_inline_comment(val_part.strip())
        vtype, val = infer_scalar(val_clean)
        full_key = f"{section}.{raw_k}" if (is_ini and section) else raw_k
        occ = counts.get(full_key, 0)
        counts[full_key] = occ + 1
        items.append({
            "key": full_key,
            "section": section or "General",
            "rawKey": raw_k,
            "type": vtype,
            "value": val,
            "description": pending_comment,
            "line": lineno,
            "occurrence": occ,
            "present": True,
        })
        pending_comment = ""

    for it in items:
        if counts.get(it["key"], 0) > 1:
            it["repeated"] = True
            it["occurrenceTotal"] = counts[it["key"]]
    return items


def parse_space_kv_items(text: str) -> list[dict[str, Any]]:
    items: list[dict[str, Any]] = []
    pending_comment = ""
    counts: dict[str, int] = {}

    for lineno, line in enumerate(text.splitlines(), start=1):
        stripped = line.strip()
        if not stripped:
            pending_comment = ""
            continue
        if stripped.startswith("#"):
            pending_comment = stripped.lstrip("#").strip()
            continue
        m = re.match(r"^([A-Za-z0-9_.-]+)\s+(.+)$", stripped)
        if not m:
            pending_comment = ""
            continue
        raw_k = m.group(1).strip()
        val_clean, _ = split_inline_comment(m.group(2).strip())
        vtype, val = infer_scalar(val_clean)
        occ = counts.get(raw_k, 0)
        counts[raw_k] = occ + 1
        items.append({
            "key": raw_k,
            "section": "General",
            "rawKey": raw_k,
            "type": vtype,
            "value": val,
            "description": pending_comment,
            "line": lineno,
            "occurrence": occ,
            "present": True,
        })
        pending_comment = ""

    for it in items:
        if counts.get(it["key"], 0) > 1:
            it["repeated"] = True
            it["occurrenceTotal"] = counts[it["key"]]
    return items


def parse_tmux_items(text: str) -> list[dict[str, Any]]:
    items: list[dict[str, Any]] = []
    pending_comment = ""
    seen: dict[str, int] = {}

    for lineno, line in enumerate(text.splitlines(), start=1):
        stripped = line.strip()
        if not stripped:
            pending_comment = ""
            continue
        if stripped.startswith("#"):
            pending_comment = stripped.lstrip("#").strip()
            continue
        # Match `set -g key val`, `setw -g key val`, `set-option -g key val`, skip `-ag`
        m = re.match(r"^(set|setw|set-option|set-window-option)\s+(-[A-Za-z]+)\s+([A-Za-z0-9_-]+)\s+(.+)$", stripped)
        if not m:
            pending_comment = ""
            continue
        flags = m.group(2)
        if "a" in flags or "u" in flags:
            pending_comment = ""
            continue
        raw_k = m.group(3).strip()
        val_clean, _ = split_inline_comment(m.group(4).strip())
        low = val_clean.strip().lower()
        if low in ("on", "off"):
            vtype, val = "bool", low == "on"
        else:
            vtype, val = infer_scalar(val_clean)
        occ = seen.get(raw_k, 0)
        seen[raw_k] = occ + 1
        items.append({
            "key": raw_k,
            "section": "General",
            "rawKey": raw_k,
            "type": vtype,
            "value": val,
            "description": pending_comment,
            "line": lineno,
            "occurrence": occ,
            "present": True,
        })
        pending_comment = ""

    # The last assignment is the one Tmux applies. Keep its occurrence index
    # so a later write edits that line and leaves the earlier one alone.
    last: dict[str, dict[str, Any]] = {}
    order: list[str] = []
    for it in items:
        if it["key"] not in last:
            order.append(it["key"])
        last[it["key"]] = it
    return [last[key] for key in order]


def parse_hyprconf_items(text: str) -> list[dict[str, Any]]:
    items: list[dict[str, Any]] = []
    scope: list[str] = []
    pending_comment = ""
    counts: dict[str, int] = {}

    for lineno, line in enumerate(text.splitlines(), start=1):
        stripped = line.strip()
        if not stripped:
            pending_comment = ""
            continue
        if stripped.startswith("#"):
            pending_comment = stripped.lstrip("#").strip()
            continue
        if stripped == "}":
            if scope:
                scope.pop()
            pending_comment = ""
            continue
        blk_m = re.match(r"^([A-Za-z0-9_.:-]+)\s*\{\s*(?:#.*)?$", stripped)
        if blk_m:
            scope.append(blk_m.group(1).strip())
            pending_comment = ""
            continue
        if "=" in stripped:
            key_part, val_part = stripped.split("=", 1)
            raw_k = key_part.strip()
            val_clean, _ = split_inline_comment(val_part.strip())
            vtype, val = infer_scalar(val_clean)
            sec = ".".join(scope) if scope else "General"
            full_key = f"{'.'.join(scope)}.{raw_k}" if scope else raw_k
            occ = counts.get(full_key, 0)
            counts[full_key] = occ + 1
            items.append({
                "key": full_key,
                "section": sec,
                "rawKey": raw_k,
                "type": vtype,
                "value": val,
                "description": pending_comment,
                "line": lineno,
                "occurrence": occ,
                "present": True,
            })
        pending_comment = ""

    for it in items:
        if counts.get(it["key"], 0) > 1:
            it["repeated"] = True
            it["occurrenceTotal"] = counts[it["key"]]
    return items


def parse_hyprlua_items(text: str) -> list[dict[str, Any]]:
    """Parse active hl.config({ ... }) nested Lua tables in Omarchy Hyprland .lua files."""
    items: list[dict[str, Any]] = []
    in_config = False
    scope: list[str] = []
    pending_comment = ""

    for lineno, line in enumerate(text.splitlines(), start=1):
        stripped = line.strip()
        if not stripped:
            pending_comment = ""
            continue
        if stripped.startswith("--"):
            pending_comment = stripped.lstrip("-").strip()
            continue

        code, _ = split_inline_comment(stripped, comment_char="--")
        code = code.strip()
        if not code:
            continue

        if not in_config:
            if re.match(r"^hl\.config\s*\(\s*\{$", code):
                in_config = True
                scope = []
            pending_comment = ""
            continue

        if re.match(r"^\}\s*\)$", code):
            in_config = False
            scope = []
            pending_comment = ""
            continue

        if re.match(r"^\}\s*,?$", code):
            if scope:
                scope.pop()
            pending_comment = ""
            continue

        tbl_m = re.match(r"^([A-Za-z0-9_]+)\s*=\s*\{$", code)
        if tbl_m:
            scope.append(tbl_m.group(1))
            pending_comment = ""
            continue

        kv_m = re.match(r"^([A-Za-z0-9_]+)\s*=\s*(.+?)\s*,?$", code)
        if kv_m:
            raw_k = kv_m.group(1)
            val_raw = kv_m.group(2).rstrip(",").strip()
            if val_raw.startswith("{"):
                pending_comment = ""
                continue
            vtype, val = infer_scalar(val_raw)
            full_key = f"{'.'.join(scope)}.{raw_k}" if scope else raw_k
            items.append({
                "key": full_key,
                "section": ".".join(scope) if scope else "General",
                "rawKey": raw_k,
                "type": vtype,
                "value": val,
                "description": pending_comment,
                "line": lineno,
                "occurrence": 0,
                "present": True,
            })
            pending_comment = ""
    return items


def parse_jsonc_items(text: str) -> list[dict[str, Any]]:
    items: list[dict[str, Any]] = []
    data = json.loads(strip_jsonc_comments(text))
    if not isinstance(data, dict):
        return items

    def walk(obj: dict[str, Any], prefix: list[str]) -> None:
        for k, v in obj.items():
            if len(items) >= MAX_ITEMS:
                return
            path = prefix + [str(k)]
            full_key = ".".join(path)
            sec = prefix[0] if prefix else "General"
            if isinstance(v, dict):
                walk(v, path)
            elif isinstance(v, bool):
                items.append({
                    "key": full_key, "section": sec, "rawKey": ".".join(path[1:]) if prefix else str(k),
                    "type": "bool", "value": v, "description": "", "line": 0, "occurrence": 0, "present": True,
                })
            elif isinstance(v, int):
                items.append({
                    "key": full_key, "section": sec, "rawKey": ".".join(path[1:]) if prefix else str(k),
                    "type": "int", "value": v, "description": "", "line": 0, "occurrence": 0, "present": True,
                })
            elif isinstance(v, float):
                items.append({
                    "key": full_key, "section": sec, "rawKey": ".".join(path[1:]) if prefix else str(k),
                    "type": "float", "value": v, "description": "", "line": 0, "occurrence": 0, "present": True,
                })
            elif isinstance(v, str):
                items.append({
                    "key": full_key, "section": sec, "rawKey": ".".join(path[1:]) if prefix else str(k),
                    "type": "string", "value": v, "description": "", "line": 0, "occurrence": 0, "present": True,
                })

    walk(data, [])
    return items


def parse_config_text(text: str, fmt: str) -> list[dict[str, Any]]:
    if fmt == "toml":
        return parse_toml_items(text)
    if fmt == "ini":
        return parse_kv_items(text, is_ini=True)
    if fmt == "kv":
        return parse_kv_items(text, is_ini=False)
    if fmt == "space-kv":
        return parse_space_kv_items(text)
    if fmt == "tmux":
        return parse_tmux_items(text)
    if fmt == "hyprconf":
        return parse_hyprconf_items(text)
    if fmt == "hyprlua":
        return parse_hyprlua_items(text)
    if fmt == "jsonc":
        return parse_jsonc_items(text)
    return parse_kv_items(text, is_ini=False)


# ---------------------------------------------------------------------------
# Comment-preserving writers
# ---------------------------------------------------------------------------

def update_toml_text(text: str, key: str, value: Any, vtype: str) -> str:
    lines = text.splitlines(keepends=True)
    ending = "\n"
    section = ""
    bracket_depth = 0

    for idx, line in enumerate(lines):
        stripped = line.strip()
        if bracket_depth > 0:
            bracket_depth += line.count("[") - line.count("]")
            if bracket_depth < 0:
                bracket_depth = 0
            continue
        if not stripped or stripped.startswith("#"):
            continue
        sec_m = re.match(r"^\[([A-Za-z0-9_.\-\"'\s]+)\]\s*(?:#.*)?$", stripped)
        if sec_m and not stripped.startswith("[["):
            section = sec_m.group(1).strip()
            continue
        kv_m = re.match(r"^(\s*)([A-Za-z0-9_.-]+)(\s*=\s*)(.+?)(\r?\n?)$", line)
        if not kv_m:
            continue
        indent, raw_k, eq, rest, nl = kv_m.groups()
        val_raw, comment = split_inline_comment(rest)
        val_stripped = val_raw.strip()
        if val_stripped.startswith("[") and not val_stripped.endswith("]"):
            bracket_depth += val_stripped.count("[") - val_stripped.count("]")
            continue

        full_k = f"{section}.{raw_k}" if section else raw_k

        if full_k == key:
            quote_hint = "'" if val_stripped.startswith("'") else '"'
            formatted = format_toml_scalar(value, vtype, quote_hint=quote_hint)
            suffix = f" {comment}" if comment else ""
            lines[idx] = f"{indent}{raw_k}{eq}{formatted}{suffix}{nl or ending}"
            return "".join(lines)

        if val_stripped.startswith("{") and val_stripped.endswith("}") and key.startswith(full_k + "."):
            sub_k = key[len(full_k) + 1:]
            pattern = re.compile(
                rf"(\b{re.escape(sub_k)}\s*=\s*)(\"(?:\\.|[^\"\\])*\"|'[^']*'|[^,}}\s]+)"
            )
            m = pattern.search(val_stripped)
            if m:
                quote_hint = "'" if m.group(2).startswith("'") else '"'
                formatted = format_toml_scalar(value, vtype, quote_hint=quote_hint)
                new_val = val_stripped[:m.start(2)] + formatted + val_stripped[m.end(2):]
                suffix = f" {comment}" if comment else ""
                lines[idx] = f"{indent}{raw_k}{eq}{new_val}{suffix}{nl or ending}"
                return "".join(lines)

    formatted = format_toml_scalar(value, vtype)
    if "." in key:
        target_sec, leaf = key.split(".", 1)
        in_target = False
        insert_at: int | None = None
        for idx, line in enumerate(lines):
            s = line.strip()
            sec_m = re.match(r"^\[([A-Za-z0-9_.\-\"'\s]+)\]\s*(?:#.*)?$", s)
            if sec_m and not s.startswith("[["):
                if in_target:
                    insert_at = idx
                    break
                if sec_m.group(1).strip() == target_sec:
                    in_target = True
        if in_target:
            if insert_at is None:
                if lines and not lines[-1].endswith("\n"):
                    lines[-1] += "\n"
                lines.append(f"{leaf} = {formatted}\n")
            else:
                lines.insert(insert_at, f"{leaf} = {formatted}\n")
            return "".join(lines)
        if lines and not lines[-1].endswith("\n"):
            lines[-1] += "\n"
        if lines and lines[-1].strip() != "":
            lines.append("\n")
        lines.append(f"[{target_sec}]\n{leaf} = {formatted}\n")
        return "".join(lines)

    for idx, line in enumerate(lines):
        if re.match(r"^\s*\[.+\]", line):
            lines.insert(idx, f"{key} = {formatted}\n")
            return "".join(lines)
    if lines and not lines[-1].endswith("\n"):
        lines[-1] += "\n"
    lines.append(f"{key} = {formatted}\n")
    return "".join(lines)


def update_kv_text(text: str, key: str, value: Any, vtype: str, is_ini: bool = False, occurrence: int = 0) -> str:
    lines = text.splitlines(keepends=True)
    section = ""
    seen = 0

    for idx, line in enumerate(lines):
        stripped = line.strip()
        if not stripped or stripped.startswith("#") or (is_ini and stripped.startswith(";")):
            continue
        if is_ini:
            sec_m = re.match(r"^\[([^\]]+)\]\s*(?:[#;].*)?$", stripped)
            if sec_m:
                section = sec_m.group(1).strip()
                continue
        m = re.match(r"^(\s*)([^\s=]+)(\s*=\s*)(.*?)(\r?\n?)$", line)
        if not m:
            continue
        indent, raw_k, eq, rest, nl = m.groups()
        full_k = f"{section}.{raw_k}" if (is_ini and section) else raw_k
        if full_k == key:
            if seen == occurrence:
                val_raw, comment = split_inline_comment(rest)
                formatted = format_kv_scalar(value, vtype, orig_raw=val_raw)
                suffix = f" {comment}" if comment else ""
                lines[idx] = f"{indent}{raw_k}{eq}{formatted}{suffix}{nl or '\n'}"
                return "".join(lines)
            seen += 1

    formatted = format_kv_scalar(value, vtype)
    if is_ini and "." in key:
        target_sec, leaf = key.split(".", 1)
        in_target = False
        insert_at: int | None = None
        for idx, line in enumerate(lines):
            s = line.strip()
            sec_m = re.match(r"^\[([^\]]+)\]\s*(?:[#;].*)?$", s)
            if sec_m:
                if in_target:
                    insert_at = idx
                    break
                if sec_m.group(1).strip() == target_sec:
                    in_target = True
        if in_target:
            if insert_at is None:
                if lines and not lines[-1].endswith("\n"):
                    lines[-1] += "\n"
                lines.append(f"{leaf} = {formatted}\n")
            else:
                lines.insert(insert_at, f"{leaf} = {formatted}\n")
            return "".join(lines)
        if lines and not lines[-1].endswith("\n"):
            lines[-1] += "\n"
        if lines and lines[-1].strip() != "":
            lines.append("\n")
        lines.append(f"[{target_sec}]\n{leaf} = {formatted}\n")
        return "".join(lines)

    if lines and not lines[-1].endswith("\n"):
        lines[-1] += "\n"
    lines.append(f"{key} = {formatted}\n")
    return "".join(lines)


def update_space_kv_text(text: str, key: str, value: Any, vtype: str, occurrence: int = 0) -> str:
    lines = text.splitlines(keepends=True)
    seen = 0

    for idx, line in enumerate(lines):
        stripped = line.strip()
        if not stripped or stripped.startswith("#"):
            continue
        m = re.match(r"^(\s*)([A-Za-z0-9_.-]+)(\s+)(.*?)(\r?\n?)$", line)
        if not m:
            continue
        indent, raw_k, ws, rest, nl = m.groups()
        if raw_k == key:
            if seen == occurrence:
                val_raw, comment = split_inline_comment(rest)
                formatted = format_kv_scalar(value, vtype, orig_raw=val_raw)
                suffix = f" {comment}" if comment else ""
                lines[idx] = f"{indent}{raw_k}{ws}{formatted}{suffix}{nl or '\n'}"
                return "".join(lines)
            seen += 1

    # Kitty booleans conventionally use yes/no
    formatted = ("yes" if value else "no") if vtype == "bool" else format_kv_scalar(value, vtype)
    if lines and not lines[-1].endswith("\n"):
        lines[-1] += "\n"
    lines.append(f"{key} {formatted}\n")
    return "".join(lines)


def update_tmux_text(text: str, key: str, value: Any, vtype: str, occurrence: int = 0) -> str:
    lines = text.splitlines(keepends=True)
    seen = 0
    formatted = ("on" if value else "off") if vtype == "bool" else format_kv_scalar(value, vtype)

    for idx, line in enumerate(lines):
        stripped = line.strip()
        if not stripped or stripped.startswith("#"):
            continue
        m = re.match(r"^(\s*)(set|setw|set-option|set-window-option)(\s+-[A-Za-z]+\s+)([A-Za-z0-9_-]+)(\s+)(.*?)(\r?\n?)$", line)
        if not m:
            continue
        indent, cmd, flags, raw_k, ws, rest, nl = m.groups()
        if "a" in flags or "u" in flags:
            continue
        if raw_k == key:
            if seen == occurrence:
                val_raw, comment = split_inline_comment(rest)
                fval = ("on" if value else "off") if vtype == "bool" else format_kv_scalar(value, vtype, orig_raw=val_raw)
                suffix = f" {comment}" if comment else ""
                lines[idx] = f"{indent}{cmd}{flags}{raw_k}{ws}{fval}{suffix}{nl or '\n'}"
                return "".join(lines)
            seen += 1

    if lines and not lines[-1].endswith("\n"):
        lines[-1] += "\n"
    lines.append(f"set -g {key} {formatted}\n")
    return "".join(lines)


def update_hyprconf_text(text: str, key: str, value: Any, vtype: str, occurrence: int = 0) -> str:
    lines = text.splitlines(keepends=True)
    scope: list[str] = []
    seen = 0

    for idx, line in enumerate(lines):
        stripped = line.strip()
        if not stripped or stripped.startswith("#"):
            continue
        if stripped == "}":
            if scope:
                scope.pop()
            continue
        blk_m = re.match(r"^([A-Za-z0-9_.:-]+)\s*\{\s*(?:#.*)?$", stripped)
        if blk_m:
            scope.append(blk_m.group(1).strip())
            continue
        m = re.match(r"^(\s*)([^\s=]+)(\s*=\s*)(.*?)(\r?\n?)$", line)
        if not m:
            continue
        indent, raw_k, eq, rest, nl = m.groups()
        full_k = f"{'.'.join(scope)}.{raw_k}" if scope else raw_k
        if full_k == key:
            if seen == occurrence:
                val_raw, comment = split_inline_comment(rest)
                formatted = format_kv_scalar(value, vtype, orig_raw=val_raw)
                suffix = f" {comment}" if comment else ""
                lines[idx] = f"{indent}{raw_k}{eq}{formatted}{suffix}{nl or '\n'}"
                return "".join(lines)
            seen += 1

    formatted = format_kv_scalar(value, vtype)
    if "." in key:
        parts = key.split(".")
        target_scope = parts[:-1]
        leaf = parts[-1]
        scope = []
        for idx, line in enumerate(lines):
            stripped = line.strip()
            if stripped == "}":
                if scope == target_scope:
                    indent = "  " * len(scope)
                    lines.insert(idx, f"{indent}{leaf} = {formatted}\n")
                    return "".join(lines)
                if scope:
                    scope.pop()
                continue
            blk_m = re.match(r"^([A-Za-z0-9_.:-]+)\s*\{\s*(?:#.*)?$", stripped)
            if blk_m:
                scope.append(blk_m.group(1).strip())
        if lines and not lines[-1].endswith("\n"):
            lines[-1] += "\n"
        if lines and lines[-1].strip() != "":
            lines.append("\n")
        for depth, blk in enumerate(target_scope):
            lines.append(f"{'  ' * depth}{blk} {{\n")
        lines.append(f"{'  ' * len(target_scope)}{leaf} = {formatted}\n")
        for depth in reversed(range(len(target_scope))):
            lines.append(f"{'  ' * depth}}}\n")
        return "".join(lines)

    if lines and not lines[-1].endswith("\n"):
        lines[-1] += "\n"
    lines.append(f"{key} = {formatted}\n")
    return "".join(lines)


def update_hyprlua_text(text: str, key: str, value: Any, vtype: str) -> str:
    """Update or insert a key inside an active hl.config({ ... }) block while preserving comments."""
    lines = text.splitlines(keepends=True)
    formatted = format_lua_scalar(value, vtype)
    in_config = False
    scope: list[str] = []

    # Pass 1: update existing active key in-place
    for idx, line in enumerate(lines):
        stripped = line.strip()
        if not stripped or stripped.startswith("--"):
            continue
        code, comment = split_inline_comment(line.rstrip("\r\n"), comment_char="--")
        code_s = code.strip()
        if not in_config:
            if re.match(r"^hl\.config\s*\(\s*\{$", code_s):
                in_config = True
                scope = []
            continue
        if re.match(r"^\}\s*\)$", code_s):
            in_config = False
            scope = []
            continue
        if re.match(r"^\}\s*,?$", code_s):
            if scope:
                scope.pop()
            continue
        tbl_m = re.match(r"^([A-Za-z0-9_]+)\s*=\s*\{$", code_s)
        if tbl_m:
            scope.append(tbl_m.group(1))
            continue
        kv_m = re.match(r"^(\s*)([A-Za-z0-9_]+)(\s*=\s*)(.+?)(,?)(\s*)$", code)
        if kv_m:
            indent, raw_k, eq, _old, comma, _sp = kv_m.groups()
            full_k = f"{'.'.join(scope)}.{raw_k}" if scope else raw_k
            if full_k == key:
                suffix = f" {comment}" if comment else ""
                lines[idx] = f"{indent}{raw_k}{eq}{formatted},{suffix}\n"
                return "".join(lines)

    # Pass 2: insert inside an existing matching table inside hl.config({ ... })
    parts = key.split(".")
    target_scope = parts[:-1]
    leaf = parts[-1]
    in_config = False
    scope = []
    for idx, line in enumerate(lines):
        stripped = line.strip()
        if not stripped or stripped.startswith("--"):
            continue
        code, _ = split_inline_comment(stripped, comment_char="--")
        code_s = code.strip()
        if not in_config:
            if re.match(r"^hl\.config\s*\(\s*\{$", code_s):
                in_config = True
                scope = []
            continue
        if re.match(r"^\}\s*\)$", code_s):
            # If target_scope is empty or no subtable matched yet, insert subtable right before closing })
            if target_scope:
                new_lines: list[str] = []
                for depth, blk in enumerate(target_scope):
                    new_lines.append(f"{'  ' * (depth + 1)}{blk} = {{\n")
                new_lines.append(f"{'  ' * (len(target_scope) + 1)}{leaf} = {formatted},\n")
                for depth in reversed(range(len(target_scope))):
                    new_lines.append(f"{'  ' * (depth + 1)}}},\n")
                lines[idx:idx] = new_lines
                return "".join(lines)
            in_config = False
            scope = []
            continue
        if re.match(r"^\}\s*,?$", code_s):
            if scope == target_scope:
                indent = "  " * (len(scope) + 1)
                lines.insert(idx, f"{indent}{leaf} = {formatted},\n")
                return "".join(lines)
            # If we're closing a prefix of target_scope (e.g. closing `input` while inserting `input.touchpad.natural_scroll`)
            if len(scope) > 0 and target_scope[:len(scope)] == scope:
                rem = target_scope[len(scope):]
                new_lines = []
                base = len(scope) + 1
                for offset, blk in enumerate(rem):
                    new_lines.append(f"{'  ' * (base + offset)}{blk} = {{\n")
                new_lines.append(f"{'  ' * (base + len(rem))}{leaf} = {formatted},\n")
                for offset in reversed(range(len(rem))):
                    new_lines.append(f"{'  ' * (base + offset)}}},\n")
                lines[idx:idx] = new_lines
                return "".join(lines)
            if scope:
                scope.pop()
            continue
        tbl_m = re.match(r"^([A-Za-z0-9_]+)\s*=\s*\{$", code_s)
        if tbl_m:
            scope.append(tbl_m.group(1))

    # Pass 3: append a brand-new hl.config({ ... }) block at end of file
    if lines and not lines[-1].endswith("\n"):
        lines[-1] += "\n"
    if lines and lines[-1].strip() != "":
        lines.append("\n")
    lines.append("hl.config({\n")
    for depth, blk in enumerate(target_scope):
        lines.append(f"{'  ' * (depth + 1)}{blk} = {{\n")
    lines.append(f"{'  ' * (len(target_scope) + 1)}{leaf} = {formatted},\n")
    for depth in reversed(range(len(target_scope))):
        lines.append(f"{'  ' * (depth + 1)}}},\n")
    lines.append("})\n")
    return "".join(lines)


def format_json_scalar(value: Any, vtype: str) -> str:
    if vtype == "bool":
        return "true" if value else "false"
    if vtype == "int":
        return str(int(value))
    if vtype == "float":
        text = f"{float(value):.6f}".rstrip("0").rstrip(".")
        return text if text not in ("", "-", ".") else "0"
    return json.dumps(str(value), ensure_ascii=False)


class _JsoncEditor:
    """Find one scalar in a JSONC document without rewriting the rest of it."""

    def __init__(self, text: str):
        self.text = text
        self.n = len(text)
        self.i = 0

    def peek(self) -> str:
        return self.text[self.i] if self.i < self.n else ""

    def skip_ws_comments(self) -> None:
        while self.i < self.n:
            ch = self.text[self.i]
            if ch in " \t\r\n":
                self.i += 1
                continue
            if ch == "/" and self.i + 1 < self.n and self.text[self.i + 1] == "/":
                self.i += 2
                while self.i < self.n and self.text[self.i] != "\n":
                    self.i += 1
                continue
            if ch == "/" and self.i + 1 < self.n and self.text[self.i + 1] == "*":
                self.i += 2
                while self.i + 1 < self.n and not (self.text[self.i] == "*" and self.text[self.i + 1] == "/"):
                    self.i += 1
                self.i = min(self.n, self.i + 2)
                continue
            break

    def skip_string(self) -> None:
        if self.peek() != '"':
            raise ValueError("Expected a string")
        self.i += 1
        while self.i < self.n:
            ch = self.text[self.i]
            if ch == "\\":
                self.i += 2
                continue
            self.i += 1
            if ch == '"':
                return
        raise ValueError("Unterminated string")

    def parse_string(self) -> str:
        start = self.i
        self.skip_string()
        try:
            parsed = json.loads(self.text[start:self.i])
        except Exception:
            parsed = self.text[start + 1:self.i - 1]
        return str(parsed)

    def skip_literal(self) -> None:
        while self.i < self.n and self.text[self.i] not in ",}] \t\r\n/":
            self.i += 1

    def skip_value(self) -> None:
        self.skip_ws_comments()
        ch = self.peek()
        if ch == '"':
            self.skip_string()
        elif ch == "{":
            self.skip_container("}")
        elif ch == "[":
            self.skip_container("]")
        elif ch:
            self.skip_literal()
        else:
            raise ValueError("Unexpected end of JSON")

    def skip_container(self, end: str) -> None:
        self.i += 1
        while self.i < self.n:
            self.skip_ws_comments()
            if self.peek() == end:
                self.i += 1
                return
            if self.peek() == ",":
                self.i += 1
                continue
            if end == "}":
                self.skip_string()
                self.skip_ws_comments()
                if self.peek() == ":":
                    self.i += 1
            self.skip_value()
        raise ValueError("Unbalanced JSON")

    def locate(self, parts: list[str]) -> dict[str, Any]:
        self.i = 0
        self.skip_ws_comments()
        if self.i >= self.n:
            return {"kind": "fresh", "parts": parts}
        if self.peek() != "{":
            raise ValueError("JSON root must be an object")
        return self._walk_object(parts)

    def _walk_object(self, parts: list[str]) -> dict[str, Any]:
        if self.peek() != "{":
            raise ValueError("Refusing to replace a nested value with a scalar")
        self.i += 1
        last_value_end: int | None = None
        while True:
            self.skip_ws_comments()
            if self.peek() == "}":
                needs_comma = False
                if last_value_end is not None:
                    between = strip_jsonc_comments(self.text[last_value_end:self.i])
                    needs_comma = "," not in between
                return {
                    "kind": "insert",
                    "brace": self.i,
                    "parts": parts,
                    "needs_comma": needs_comma,
                }
            if self.peek() == ",":
                self.i += 1
                continue
            key = self.parse_string()
            self.skip_ws_comments()
            if self.peek() != ":":
                raise ValueError("Expected ':' in JSON object")
            self.i += 1
            self.skip_ws_comments()
            if key == parts[0]:
                if len(parts) == 1:
                    if self.peek() in "{[":
                        raise ValueError(f"Refusing to replace nested value at '{'.'.join(parts)}'")
                    start = self.i
                    if self.peek() == '"':
                        self.skip_string()
                    else:
                        self.skip_literal()
                    return {"kind": "replace", "start": start, "end": self.i}
                return self._walk_object(parts[1:])
            self.skip_value()
            last_value_end = self.i


def _render_json_member(parts: list[str], formatted: str, key_indent: int) -> str:
    key = json.dumps(parts[0], ensure_ascii=False)
    if len(parts) == 1:
        return f"{' ' * key_indent}{key}: {formatted}"
    nested = _render_json_member(parts[1:], formatted, key_indent + 2)
    return f"{' ' * key_indent}{key}: {{\n{nested}\n{' ' * key_indent}}}"


def _splice_json_member(text: str, edit: dict[str, Any], formatted: str) -> str:
    if edit["kind"] == "fresh":
        body = _render_json_member(edit["parts"], formatted, 2)
        return "{\n" + body + "\n}\n"
    if edit["kind"] == "replace":
        return text[:edit["start"]] + formatted + text[edit["end"]:]
    brace = int(edit["brace"])
    line_start = text.rfind("\n", 0, brace) + 1
    brace_indent = len(text[line_start:brace]) - len(text[line_start:brace].lstrip(" "))
    member = _render_json_member(edit["parts"], formatted, brace_indent + 2)
    comma = "," if edit["needs_comma"] else ""
    if text[line_start:brace].strip() == "":
        insertion = f"{comma}\n{member}\n{' ' * brace_indent}"
    else:
        insertion = f"{comma} {member.strip()} "
    return text[:brace] + insertion + text[brace:]


def update_jsonc_text(text: str, key: str, value: Any, vtype: str) -> str:
    """Patch one scalar and leave comments, arrays, and neighboring keys in place."""
    parts = [part for part in key.split(".") if part]
    if not parts:
        raise ValueError("Key is required")
    formatted = format_json_scalar(value, vtype)
    edit = _JsoncEditor(text).locate(parts)
    updated = _splice_json_member(text, edit, formatted)
    if not updated.endswith("\n"):
        updated += "\n"
    return updated


def update_config_text(text: str, fmt: str, key: str, value: Any, vtype: str, occurrence: int = 0) -> str:
    if fmt == "toml":
        return update_toml_text(text, key, value, vtype)
    if fmt == "ini":
        return update_kv_text(text, key, value, vtype, is_ini=True, occurrence=occurrence)
    if fmt == "kv":
        return update_kv_text(text, key, value, vtype, is_ini=False, occurrence=occurrence)
    if fmt == "space-kv":
        return update_space_kv_text(text, key, value, vtype, occurrence=occurrence)
    if fmt == "tmux":
        return update_tmux_text(text, key, value, vtype, occurrence=occurrence)
    if fmt == "hyprconf":
        return update_hyprconf_text(text, key, value, vtype, occurrence=occurrence)
    if fmt == "hyprlua":
        return update_hyprlua_text(text, key, value, vtype)
    if fmt == "jsonc":
        return update_jsonc_text(text, key, value, vtype)
    return update_kv_text(text, key, value, vtype, is_ini=False, occurrence=occurrence)


# ---------------------------------------------------------------------------
# Atomic writes & Backups
# ---------------------------------------------------------------------------

def atomic_write_text(path: Path, content: str) -> None:
    target = path.resolve() if path.is_symlink() else path
    target.parent.mkdir(parents=True, exist_ok=True)
    mode = None
    if target.exists():
        try:
            mode = target.stat().st_mode & 0o777
        except OSError:
            mode = None
    fd, tmp_name = tempfile.mkstemp(prefix=".dotfiles-tmp-", dir=str(target.parent))
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as fh:
            fh.write(content)
        if mode is not None:
            os.chmod(tmp_name, mode)
        os.replace(tmp_name, target)
    except Exception:
        try:
            os.unlink(tmp_name)
        except OSError:
            pass
        raise


def config_backup_dir(cfg_id: str) -> Path:
    return backup_root() / sanitize_id(cfg_id)


def list_backups(cfg_id: str) -> list[dict[str, Any]]:
    bdir = config_backup_dir(cfg_id)
    if not bdir.is_dir():
        return []
    entries = []
    for p in sorted(bdir.glob("*.bak"), key=lambda x: x.stat().st_mtime, reverse=True):
        st = p.stat()
        entries.append({
            "name": p.name,
            "size": st.st_size,
            "mtimeIso": dt.datetime.fromtimestamp(st.st_mtime, tz=dt.timezone.utc).isoformat(),
        })
    return entries[:MAX_BACKUPS]


def create_backup(cfg_id: str, path: Path, prefix: str = "save") -> dict[str, Any] | None:
    if not path.is_file():
        return None
    bdir = config_backup_dir(cfg_id)
    bdir.mkdir(parents=True, exist_ok=True)
    stamp = dt.datetime.now(tz=dt.timezone.utc).strftime("%Y%m%dT%H%M%S.%fZ")
    bpath = bdir / f"{stamp}-{prefix}.bak"
    shutil.copy2(path, bpath)
    all_baks = sorted(bdir.glob("*.bak"), key=lambda x: x.stat().st_mtime, reverse=True)
    for old in all_baks[MAX_BACKUPS:]:
        try:
            old.unlink()
        except OSError:
            pass
    st = bpath.stat()
    return {
        "name": bpath.name,
        "size": st.st_size,
        "mtimeIso": dt.datetime.fromtimestamp(st.st_mtime, tz=dt.timezone.utc).isoformat(),
    }


def restore_backup(cfg_id: str, path: Path, backup_name: str | None = None) -> dict[str, Any]:
    bdir = config_backup_dir(cfg_id)
    if not bdir.is_dir():
        raise FileNotFoundError("No backups found for this config")
    baks = sorted(bdir.glob("*.bak"), key=lambda x: x.stat().st_mtime, reverse=True)
    if not baks:
        raise FileNotFoundError("No backups found for this config")
    if backup_name:
        safe_name = Path(backup_name).name
        candidate = bdir / safe_name
        if not candidate.is_file():
            raise FileNotFoundError(f"Backup not found: {safe_name}")
        chosen = candidate
    else:
        chosen = baks[0]

    if path.is_file():
        create_backup(cfg_id, path, prefix="pre-restore")
    content = chosen.read_text(encoding="utf-8")
    atomic_write_text(path, content)
    return {
        "restored": chosen.name,
        "backups": list_backups(cfg_id),
    }


# ---------------------------------------------------------------------------
# Git integration
# ---------------------------------------------------------------------------

def run_git(repo_dir: Path, args: list[str], timeout: float = 5.0) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        ["git", "-C", str(repo_dir), *args],
        capture_output=True,
        text=True,
        timeout=timeout,
        check=False,
    )


def get_git_info(
    path: Path,
    detailed: bool = False,
    status_cache: dict[str, tuple[str, str, bool]] | None = None,
) -> dict[str, Any]:
    real_path = path.resolve() if path.exists() else path.parent.resolve() / path.name
    work_dir = real_path.parent if real_path.parent.exists() else Path.home()
    try:
        top = run_git(work_dir, ["rev-parse", "--show-toplevel"])
    except Exception:
        return {"tracked": False}
    if top.returncode != 0 or not top.stdout.strip():
        return {"tracked": False}

    repo_root = Path(top.stdout.strip())
    cache_key = str(repo_root)
    cached = status_cache.get(cache_key) if status_cache is not None else None
    if cached is None:
        branch_res = run_git(repo_root, ["rev-parse", "--abbrev-ref", "HEAD"])
        branch = branch_res.stdout.strip() if branch_res.returncode == 0 else "HEAD"
        status_res = run_git(repo_root, ["status", "--porcelain=v1", "-uall"])
        status_ok = status_res.returncode == 0
        status_text = status_res.stdout if status_ok else ""
        if status_cache is not None:
            status_cache[cache_key] = (branch, status_text, status_ok)
    else:
        branch, status_text, status_ok = cached

    changed_files: list[dict[str, str]] = []
    file_status = ""
    rel_str = ""
    try:
        rel_str = str(real_path.relative_to(repo_root))
    except ValueError:
        rel_str = ""

    if status_ok:
        for line in status_text.splitlines():
            if len(line) < 4:
                continue
            code = line[:2]
            fpath = line[3:].strip().strip('"')
            changed_files.append({"code": code.strip() or "M", "path": fpath})
            if rel_str and (fpath == rel_str or fpath.endswith(" -> " + rel_str)):
                file_status = code.strip() or "M"

    info: dict[str, Any] = {
        "tracked": True,
        "repoRoot": str(repo_root),
        "displayRepoRoot": shorten_home(str(repo_root)),
        "branch": branch,
        "dirty": len(changed_files) > 0,
        "changedCount": len(changed_files),
        "fileDirty": bool(file_status),
        "fileStatus": file_status,
        "relativePath": rel_str,
    }
    if detailed:
        info["changedFiles"] = changed_files[:40]
    return info


def git_commit_config(path: Path, message: str, scope: str = "file") -> dict[str, Any]:
    msg = message.strip()
    if not msg:
        raise ValueError("Commit message cannot be empty")
    if len(msg) > 200:
        msg = msg[:200]
    info = get_git_info(path, detailed=True)
    if not info.get("tracked"):
        raise RuntimeError("This dotfile is not inside a git repository")
    repo_root = Path(info["repoRoot"])
    rel_path = info.get("relativePath", "")

    if scope == "all":
        add_res = run_git(repo_root, ["add", "-A"])
    else:
        if not rel_path:
            raise RuntimeError("Cannot resolve path inside git repository")
        add_res = run_git(repo_root, ["add", "--", rel_path])
    if add_res.returncode != 0:
        raise RuntimeError(add_res.stderr.strip() or "git add failed")

    diff_res = run_git(repo_root, ["diff", "--cached", "--quiet"])
    if diff_res.returncode == 0:
        raise RuntimeError("Nothing staged to commit")

    commit_res = run_git(repo_root, ["commit", "-m", msg])
    if commit_res.returncode != 0:
        raise RuntimeError(commit_res.stderr.strip() or commit_res.stdout.strip() or "git commit failed")

    sha_res = run_git(repo_root, ["rev-parse", "--short", "HEAD"])
    sha = sha_res.stdout.strip() if sha_res.returncode == 0 else ""
    return {
        "commit": sha,
        "message": msg,
        "git": get_git_info(path, detailed=True),
    }


# ---------------------------------------------------------------------------
# Schema merging & section grouping (curated-first!)
# ---------------------------------------------------------------------------

CONTROL_NAMES = {"segmented", "dropdown", "slider", "toggle", "text", "position", "swatch"}
ALLOWED_APPLY = {
    ("omarchy", "bar", "position"),
    ("omarchy", "bar", "background"),
    ("omarchy", "dock", "position"),
    ("omarchy", "dock", "background"),
    ("omarchy", "dock", "visibility"),
}


def normalize_options(options: list[Any]) -> list[dict[str, str]]:
    normalized: list[dict[str, str]] = []
    for opt in options:
        if isinstance(opt, dict) and opt.get("value") is not None:
            item = {"value": str(opt["value"]), "label": str(opt.get("label") or opt["value"])}
            swatch = str(opt.get("swatch") or "")
            if swatch in {"none", "glassy", "opaque", "auto"}:
                item["swatch"] = swatch
            tooltip = str(opt.get("tooltip") or "").strip()
            if tooltip:
                item["tooltip"] = tooltip[:160]
        elif isinstance(opt, (str, int, float, bool)):
            item = {"value": str(opt), "label": str(opt)}
        else:
            continue
        normalized.append(item)
    return normalized


def infer_control(stype: str, meta: dict[str, Any], options: list[dict[str, str]]) -> str:
    explicit = str(meta.get("control") or "")
    if explicit in CONTROL_NAMES:
        return explicit
    if any(opt.get("swatch") for opt in options):
        return "swatch"
    if stype == "bool":
        return "toggle"
    has_range = (
        stype in {"int", "float"}
        and isinstance(meta.get("min"), (int, float))
        and isinstance(meta.get("max"), (int, float))
        and meta["max"] > meta["min"]
    )
    if has_range:
        return "slider"
    if stype == "select" or options:
        values = [opt["value"] for opt in options]
        if values and set(values) <= {"top", "bottom", "left", "right"} and len(values) >= 3:
            return "position"
        labels = [opt["label"] for opt in options]
        if 0 < len(labels) <= 4 and all(len(label) <= 14 for label in labels):
            return "segmented"
        if options:
            return "dropdown"
    return "text"


def resolved_apply_command(entry: dict[str, Any], key: str, value: Any) -> list[str] | None:
    """Return an allowlisted Omarchy setter, or None when the key is a file edit."""
    apply_map = entry.get("apply")
    if not isinstance(apply_map, dict) or key not in apply_map:
        return None
    base = apply_map.get(key)
    if not isinstance(base, list) or not base:
        return None
    argv = [str(part) for part in base]
    if tuple(argv) not in ALLOWED_APPLY:
        raise ValueError("This setting does not have an allowed Omarchy command")
    text = str(value)
    if not re.fullmatch(r"[A-Za-z0-9._-]+", text):
        raise ValueError("Value is not allowed for this setting")
    schema = entry.get("schema") if isinstance(entry.get("schema"), dict) else {}
    meta = schema.get(key) if isinstance(schema, dict) else None
    allowed: list[str] = []
    if isinstance(meta, dict) and isinstance(meta.get("options"), list):
        for opt in meta["options"]:
            if isinstance(opt, dict):
                allowed.append(str(opt.get("value")))
            else:
                allowed.append(str(opt))
    if allowed and text not in allowed:
        raise ValueError(f"Value must be one of: {', '.join(allowed)}")
    return argv + [text]


def build_schema_item(sk: str, meta: dict[str, Any], parsed_match: dict[str, Any] | None) -> dict[str, Any]:
    stype = meta.get("type", parsed_match["type"] if parsed_match else "string")
    if stype not in ("bool", "int", "float", "select", "string"):
        stype = "string"
    options = normalize_options(meta["options"]) if isinstance(meta.get("options"), list) else []
    if options and stype == "string":
        stype = "select"

    if parsed_match is not None:
        raw_val = parsed_match["value"]
        try:
            val = coerce_value(raw_val, stype) if stype != "select" else str(raw_val)
        except Exception:
            val = raw_val
        present = True
        line = parsed_match.get("line", 0)
        occ = parsed_match.get("occurrence", 0)
        desc = str(meta.get("description") or parsed_match.get("description") or "")
    else:
        default_val = meta.get("default")
        if default_val is None:
            default_val = False if stype == "bool" else (0 if stype in ("int", "float") else "")
        val = default_val
        present = False
        line = 0
        occ = 0
        desc = str(meta.get("description") or "")

    if isinstance(val, str) and len(val) > MAX_STRING_LEN:
        val = val[:MAX_STRING_LEN]

    entry: dict[str, Any] = {
        "key": sk,
        "section": str(meta.get("section") or (sk.split(".")[0] if "." in sk else "General")),
        "rawKey": sk.split(".")[-1],
        "label": str(meta.get("label") or humanize_key(sk)),
        "description": desc,
        "type": stype,
        "value": val,
        "line": line,
        "occurrence": occ,
        "present": present,
        "curated": True,
        "control": infer_control(stype, meta, options),
    }
    if meta.get("defaultSource") == "omarchy":
        entry["defaultSource"] = "omarchy"
    if "default" in meta:
        entry["defaultValue"] = meta["default"]
    if options:
        entry["options"] = options
    for num_k in ("min", "max", "step"):
        if num_k in meta and isinstance(meta[num_k], (int, float)):
            entry[num_k] = meta[num_k]
    return entry


def merge_items_with_schema(
    parsed_items: list[dict[str, Any]],
    schema: dict[str, Any],
    curated_only: bool = False,
) -> tuple[list[dict[str, Any]], int]:
    """Merge parsed keys with schema. Returns (items, hiddenRawCount)."""
    parsed_first: dict[str, dict[str, Any]] = {}
    for it in parsed_items:
        if it["key"] not in parsed_first:
            parsed_first[it["key"]] = it

    result: list[dict[str, Any]] = []
    schema_keys: set[str] = set()

    # 1. Emit schema-curated keys in exact curated order
    if isinstance(schema, dict) and schema:
        for sk, meta in schema.items():
            if not isinstance(meta, dict):
                continue
            schema_keys.add(sk)
            result.append(build_schema_item(sk, meta, parsed_first.get(sk)))

    # 2. Count / optionally include non-curated raw keys from the file
    extra_raw = [it for it in parsed_items if it["key"] not in schema_keys]
    if curated_only and schema_keys:
        return result[:MAX_ITEMS], len(extra_raw)

    for it in extra_raw:
        if len(result) >= MAX_ITEMS:
            break
        item = dict(it)
        if not item.get("label"):
            base_label = humanize_key(item.get("rawKey") or item["key"])
            if item.get("repeated"):
                base_label = f"{base_label} #{item['occurrence'] + 1}"
            item["label"] = base_label
        if isinstance(item.get("value"), str) and len(item["value"]) > MAX_STRING_LEN:
            item["value"] = item["value"][:MAX_STRING_LEN]
        item["curated"] = False
        if item.get("type") == "bool":
            item["control"] = "toggle"
        elif item.get("type") in ("int", "float") and isinstance(item.get("min"), (int, float)) and isinstance(item.get("max"), (int, float)):
            item["control"] = "slider"
        else:
            item["control"] = "text"
        result.append(item)

    return result, 0


def group_sections(items: list[dict[str, Any]]) -> list[dict[str, Any]]:
    sections: dict[str, list[dict[str, Any]]] = {}
    order: list[str] = []
    for it in items:
        sec = str(it.get("section") or "General")
        if sec not in sections:
            sections[sec] = []
            order.append(sec)
        sections[sec].append(it)
    return [{"name": s, "items": sections[s]} for s in order]


# ---------------------------------------------------------------------------
# Subcommand handlers
# ---------------------------------------------------------------------------

def cmd_list(args: argparse.Namespace) -> dict[str, Any]:
    include_system = not bool(getattr(args, "files_only", False))
    catalog = build_catalog()
    out: list[dict[str, Any]] = []
    if include_system:
        out.extend(om_sys.list_system_modules(resolve_icon_source))
    status_cache: dict[str, tuple[str, str, bool]] = {}
    for entry in catalog:
        p = Path(entry["path"])
        exists = p.is_file()
        detected = entry["format"]
        if exists and detected == "auto":
            try:
                sample = p.read_text(encoding="utf-8", errors="replace")[:4096]
                detected = detect_format(p, sample, "auto")
            except OSError:
                detected = "kv"
        git_info = get_git_info(p, detailed=False, status_cache=status_cache) if exists else {"tracked": False}
        out.append({
            "id": entry["id"],
            "name": entry["name"],
            "tagline": entry.get("tagline", ""),
            "category": entry.get("category", "Custom"),
            "brandColor": entry.get("brandColor", ""),
            "icon": entry["icon"],
            "iconSource": entry.get("iconSource", ""),
            "path": entry["path"],
            "displayPath": entry["displayPath"],
            "format": entry["format"],
            "detectedFormat": detected,
            "exists": exists,
            "reload": entry["reload"],
            "isPreset": entry["isPreset"],
            "isSystemModule": False,
            "createOnSave": bool(entry.get("createOnSave", False)),
            "curatedOnly": entry.get("curatedOnly", False),
            "settingCount": len(entry.get("schema", {})) if entry.get("curatedOnly") else 0,
            "backupCount": len(list_backups(entry["id"])),
            "git": git_info,
        })
    return {
        "ok": True,
        "registryPath": str(registry_path()),
        "schemasPath": str(schemas_path()),
        "omarchyAvailable": om_sys.omarchy_available(),
        "configs": out,
    }


def read_config_safe(path: Path) -> str:
    if not path.is_file():
        return ""
    size = path.stat().st_size
    if size > MAX_FILE_BYTES:
        raise ValueError(f"File exceeds {MAX_FILE_BYTES // 1024} KB limit")
    return path.read_text(encoding="utf-8")


def cmd_inspect(args: argparse.Namespace) -> dict[str, Any]:
    if getattr(args, "id", "") and om_sys.is_system_module(args.id):
        return om_sys.inspect_system_module(args.id, resolve_icon_source)
    entry = resolve_config(args.id, args.path)
    p = Path(entry["path"])
    exists = p.is_file()
    text = read_config_safe(p) if exists else ""
    fmt = detect_format(p, text, entry.get("format", "auto"))
    parsed = parse_config_text(text, fmt) if text else []
    show_all = bool(getattr(args, "all", False))
    curated_only = bool(entry.get("curatedOnly", False)) and not show_all
    merged, hidden_raw_count = merge_items_with_schema(parsed, entry.get("schema", {}), curated_only=curated_only)
    sections = group_sections(merged)
    backups = list_backups(entry["id"])
    git_info = get_git_info(p, detailed=True) if exists else {"tracked": False}
    return {
        "ok": True,
        "config": {
            "id": entry["id"],
            "name": entry["name"],
            "tagline": entry.get("tagline", ""),
            "category": entry.get("category", "Custom"),
            "brandColor": entry.get("brandColor", ""),
            "icon": entry["icon"],
            "iconSource": entry.get("iconSource", ""),
            "path": entry["path"],
            "displayPath": entry["displayPath"],
            "format": entry["format"],
            "detectedFormat": fmt,
            "exists": exists,
            "reload": entry["reload"],
            "isPreset": entry["isPreset"],
            "isSystemModule": False,
            "curatedOnly": bool(entry.get("curatedOnly", False)),
            "showingAll": show_all,
            "hiddenRawCount": hidden_raw_count,
            "itemCount": len(merged),
            "backupCount": len(backups),
        },
        "sections": sections,
        "items": merged,
        "backups": backups,
        "git": git_info,
    }


def cmd_set(args: argparse.Namespace) -> dict[str, Any]:
    if getattr(args, "id", "") and om_sys.is_system_module(args.id):
        return om_sys.set_system_setting(args.id, args.key, args.value, resolve_icon_source)
    entry = resolve_config(args.id, args.path)
    p = Path(entry["path"])
    if not p.exists():
        p.parent.mkdir(parents=True, exist_ok=True)
    text = read_config_safe(p) if p.is_file() else ""
    fmt = detect_format(p, text, entry.get("format", "auto"))
    vtype = args.type or "string"
    val = coerce_value(args.value, vtype)
    apply_argv = resolved_apply_command(entry, args.key, val)
    if apply_argv:
        if p.is_file():
            create_backup(entry["id"], p, prefix="save")
        proc = subprocess.run(apply_argv, capture_output=True, text=True, timeout=15, check=False)
        if proc.returncode != 0:
            detail = proc.stderr.strip() or proc.stdout.strip() or f"Exited with code {proc.returncode}"
            raise RuntimeError(detail)
        refreshed = cmd_inspect(argparse.Namespace(id=args.id, path=args.path, all=getattr(args, "all", False)))
        refreshed["savedKey"] = args.key
        refreshed["appliedWith"] = apply_argv[0:3]
        return refreshed
    new_text = update_config_text(text, fmt, args.key, val, vtype, occurrence=args.occurrence)

    if fmt == "toml":
        try:
            tomllib.loads(new_text)
        except Exception as exc:
            raise ValueError(f"Resulting TOML would be invalid: {exc}") from exc
    elif fmt == "jsonc":
        try:
            json.loads(strip_jsonc_comments(new_text))
        except Exception as exc:
            raise ValueError(f"Resulting JSON would be invalid: {exc}") from exc
    elif fmt == "hyprlua":
        # Verify balanced curly braces on non-comment lines
        opens = sum(split_inline_comment(l, "--")[0].count("{") for l in new_text.splitlines())
        closes = sum(split_inline_comment(l, "--")[0].count("}") for l in new_text.splitlines())
        if opens != closes:
            raise ValueError("Resulting Lua would have unbalanced braces")

    backup = create_backup(entry["id"], p, prefix="save")
    atomic_write_text(p, new_text)

    refreshed = cmd_inspect(argparse.Namespace(id=args.id, path=args.path, all=getattr(args, "all", False)))
    refreshed["backup"] = backup
    refreshed["savedKey"] = args.key
    return refreshed


def cmd_backups(args: argparse.Namespace) -> dict[str, Any]:
    if getattr(args, "id", "") and om_sys.is_system_module(args.id):
        return {"ok": True, "id": args.id, "backups": []}
    entry = resolve_config(args.id, args.path)
    return {
        "ok": True,
        "id": entry["id"],
        "backups": list_backups(entry["id"]),
    }


def cmd_restore(args: argparse.Namespace) -> dict[str, Any]:
    entry = resolve_config(args.id, args.path)
    p = Path(entry["path"])
    res = restore_backup(entry["id"], p, backup_name=args.backup)
    refreshed = cmd_inspect(argparse.Namespace(id=args.id, path=args.path, all=getattr(args, "all", False)))
    refreshed["restored"] = res["restored"]
    return refreshed


def cmd_reload(args: argparse.Namespace) -> dict[str, Any]:
    if getattr(args, "id", "") and om_sys.is_system_module(args.id):
        mod = next((m for m in om_sys.SYSTEM_MODULES if m["id"] == args.id), None)
        cmd_str = str((mod or {}).get("reload") or "").strip()
    else:
        entry = resolve_config(args.id, args.path)
        cmd_str = str(entry.get("reload") or "").strip()
    if not cmd_str:
        raise ValueError("No reload command configured for this dotfile")
    argv = [os.path.expanduser(tok) for tok in shlex.split(cmd_str)]
    if not argv:
        raise ValueError("Empty reload command")
    proc = subprocess.run(argv, capture_output=True, text=True, timeout=10, check=False)
    return {
        "ok": proc.returncode == 0,
        "exitCode": proc.returncode,
        "command": cmd_str,
        "stdout": proc.stdout.strip()[:400],
        "stderr": proc.stderr.strip()[:400],
        "error": "" if proc.returncode == 0 else (proc.stderr.strip() or f"Exited with code {proc.returncode}"),
    }


def cmd_git_status(args: argparse.Namespace) -> dict[str, Any]:
    entry = resolve_config(args.id, args.path)
    return {
        "ok": True,
        "git": get_git_info(Path(entry["path"]), detailed=True),
    }


def cmd_git_commit(args: argparse.Namespace) -> dict[str, Any]:
    entry = resolve_config(args.id, args.path)
    res = git_commit_config(Path(entry["path"]), args.message, scope=args.scope)
    return {"ok": True, **res}


def cmd_add(args: argparse.Namespace) -> dict[str, Any]:
    raw_path = args.path.strip()
    if not raw_path:
        raise ValueError("File path is required")
    p = expand_path(raw_path)
    fmt = args.format or "auto"
    if fmt not in VALID_FORMATS:
        fmt = "auto"
    name = (args.name or "").strip() or (p.parent.name.capitalize() if p.name in ("config", "settings.json", "settings.ini") else p.stem)
    cid = sanitize_id(args.id or name or p.stem)

    reg = load_registry()
    reg["hiddenPresets"] = [x for x in reg["hiddenPresets"] if x != cid]
    new_entry = {
        "id": cid,
        "name": name,
        "path": shorten_home(str(p)),
        "format": fmt,
        "reload": (args.reload or "").strip(),
    }
    if args.icon:
        new_entry["icon"] = args.icon
    if args.color:
        new_entry["brandColor"] = args.color

    replaced = False
    for idx, existing in enumerate(reg["configs"]):
        if isinstance(existing, dict) and sanitize_id(str(existing.get("id") or "")) == cid:
            existing.update(new_entry)
            reg["configs"][idx] = existing
            replaced = True
            break
    if not replaced:
        reg["configs"].append(new_entry)
    save_registry(reg)
    return {
        "ok": True,
        "id": cid,
        "list": cmd_list(args),
    }


def cmd_remove(args: argparse.Namespace) -> dict[str, Any]:
    cid = sanitize_id(args.id)
    reg = load_registry()
    before = len(reg["configs"])
    reg["configs"] = [
        c for c in reg["configs"]
        if not (isinstance(c, dict) and sanitize_id(str(c.get("id") or "")) == cid)
    ]
    is_preset = any(p["id"] == cid for p in (BUILTIN_PRESETS + EXTRA_PRESETS))
    if is_preset and cid not in reg["hiddenPresets"]:
        reg["hiddenPresets"].append(cid)
    elif len(reg["configs"]) == before and not is_preset:
        raise KeyError(f"Config not found: {cid}")
    save_registry(reg)
    return {
        "ok": True,
        "removed": cid,
        "list": cmd_list(args),
    }


def cmd_init_registry(_args: argparse.Namespace) -> dict[str, Any]:
    p = registry_path()
    if not p.is_file():
        save_registry({
            "configs": [],
            "hiddenPresets": [],
            "schemas": {},
        })
    return {"ok": True, "registryPath": str(p)}


# ---------------------------------------------------------------------------
# Local dotfile discovery, schema validation & Omarchy agent prompt builder
# ---------------------------------------------------------------------------

VALID_FIELD_TYPES = {"string", "bool", "int", "float", "select"}
VALID_CONTROL_KINDS = {"", "position", "swatch", "segmented", "toggle", "slider", "dropdown", "text"}
HEX_COLOR_RE = re.compile(r"^#(?:[0-9a-fA-F]{3}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$")

DISCOVERY_BLOCKED_DIRS = {
    "ssh", ".ssh", "gnupg", ".gnupg", "aws", ".aws", "kube", ".kube", "gh",
    "gcloud", "1password", "bitwarden", "keepass", "keepassxc", "keyring", "keyrings",
    "chromium", "google-chrome", "brave", "bravesoftware", "vivaldi", "firefox", "mozilla",
    "discord", "slack", "spotify", "element", "signal", "telegram",
    "pulse", "pipewire", "systemd", "dconf", "ibus", "fcitx", "fcitx5",
    "gtk-2.0", "gtk-3.0", "gtk-4.0", "qt5ct", "qt6ct", "autostart", "menus", "applications",
    "omarchy", "hypr", "cache", "caches", "logs", "log", "state", "sessions", "backups",
    "trash", "node_modules", ".git", "__pycache__", "venv", ".venv",
    "antigravity", "claude", "codex", "cursor", "opencode", "copilot", "gemini", "code",
}

SENSITIVE_DIR_NAMES = {
    "ssh", ".ssh", "gnupg", ".gnupg", "aws", ".aws", "kube", ".kube",
    "gh", "gcloud", "1password", "bitwarden", "keepass", "keepassxc", "keyring", "keyrings",
}

SENSITIVE_NAME_TOKENS = (
    "secret", "token", "auth", "cred", "password", "passwd", "cookie",
    "oauth", "netrc", "private", "id_rsa", "id_ed25519", "keyring", "vault",
    "omadots-ai",
)

DISCOVERY_NOISE_TOKENS = (
    "history", "cache", "state", "session", "lock", "socket", "backup",
    "sqlite", "journal", "recent", "mimeapps", "user-dirs", "known_hosts",
    "hosts.yml", "hosts.yaml", "cookies", "bookmarks",
)

DISCOVERY_ALLOWED_EXTS = {".toml", ".ini", ".conf", ".cfg", ".json", ".jsonc"}
DISCOVERY_ALLOWED_NAMES = {"config", "settings", "prefs", "rc", ".tmux.conf", ".gitconfig"}

SKILL_PATH = PLUGIN_DIR / "skills" / "omadots-discover" / "SKILL.md"


def is_sensitive_path(path: Path) -> bool:
    """Return True if the path looks like a credential, token, or secret file."""
    lower_parts = [part.lower() for part in path.parts]
    for part in lower_parts[:-1]:
        if part in SENSITIVE_DIR_NAMES:
            return True
    name_low = path.name.lower()
    if name_low == ".env" or name_low.startswith(".env.") or name_low.endswith(".pem") or name_low.endswith(".key"):
        return True
    return any(tok in name_low for tok in SENSITIVE_NAME_TOKENS)


def _is_discovery_noise(path: Path) -> bool:
    name_low = path.name.lower()
    if any(tok in name_low for tok in DISCOVERY_NOISE_TOKENS):
        return True
    if name_low.endswith((".bak", ".tmp", ".swp", ".log", ".db", ".pid", ".lock", ".old")):
        return True
    return False


def _candidate_display_name(path: Path, config_root: Path) -> str:
    try:
        rel = path.relative_to(config_root)
        parts = rel.parts
    except ValueError:
        parts = (path.name,)
    if len(parts) >= 2:
        app = parts[0]
        stem = path.stem.lower()
        if stem in ("config", "settings", "prefs", app.lower()):
            return humanize_key(app)
        return f"{humanize_key(app)} ({path.name})"
    return humanize_key(path.stem.lstrip(".") or path.name.lstrip("."))


def discover_candidates(root_dir: Path | None = None, limit: int = 30) -> list[dict[str, Any]]:
    """Scan local config directory for safe, parseable, unregistered dotfiles."""
    cfg_root = root_dir if root_dir is not None else config_dir()
    catalog = build_catalog()
    reg = load_registry()
    known_paths: set[str] = set()
    known_ids: set[str] = set(str(x) for x in reg["hiddenPresets"])
    for item in catalog:
        known_ids.add(str(item["id"]))
        try:
            known_paths.add(str(Path(item["path"]).resolve()))
        except OSError:
            known_paths.add(str(item["path"]))
    for preset in BUILTIN_PRESETS:
        if preset["id"] in known_ids:
            try:
                known_paths.add(str(expand_path(preset["path"]).resolve()))
            except OSError:
                pass

    candidate_files: list[tuple[Path, str]] = []
    if cfg_root.is_dir():
        try:
            top_entries = sorted(cfg_root.iterdir(), key=lambda x: x.name.lower())
        except OSError:
            top_entries = []
        for entry in top_entries:
            name_low = entry.name.lower()
            if name_low.startswith("."):
                continue
            if entry.is_file():
                if entry.suffix.lower() in DISCOVERY_ALLOWED_EXTS or name_low in DISCOVERY_ALLOWED_NAMES:
                    candidate_files.append((entry, entry.stem.lower()))
            elif entry.is_dir():
                if name_low in DISCOVERY_BLOCKED_DIRS or name_low in SENSITIVE_DIR_NAMES:
                    continue
                try:
                    sub_entries = sorted(entry.iterdir(), key=lambda x: x.name.lower())
                except OSError:
                    continue
                for sub in sub_entries:
                    if not sub.is_file():
                        continue
                    sub_low = sub.name.lower()
                    if sub.suffix.lower() in DISCOVERY_ALLOWED_EXTS or sub_low in DISCOVERY_ALLOWED_NAMES:
                        candidate_files.append((sub, name_low))

    results: list[dict[str, Any]] = []
    seen_resolved: set[str] = set()

    for path, app_hint in candidate_files:
        if is_sensitive_path(path) or _is_discovery_noise(path):
            continue
        try:
            resolved = str(path.resolve())
            st = path.stat()
        except OSError:
            continue
        if resolved in known_paths or resolved in seen_resolved:
            continue
        if st.st_size <= 0 or st.st_size > MAX_FILE_BYTES:
            continue
        seen_resolved.add(resolved)

        try:
            raw_bytes = path.read_bytes()
        except OSError:
            continue
        if b"\x00" in raw_bytes[:2048]:
            continue
        text = raw_bytes.decode("utf-8", errors="replace")
        fmt = detect_format(path, text, "auto")
        parsed = parse_config_text(text, fmt)
        if not parsed:
            continue

        display_name = _candidate_display_name(path, cfg_root)
        cid = sanitize_id(app_hint if path.stem.lower() in ("config", "settings", "prefs", app_hint) else f"{app_hint}-{path.stem}")
        has_bin = bool(app_hint and shutil.which(app_hint) is not None)
        results.append({
            "id": cid,
            "name": display_name,
            "app": app_hint,
            "path": str(path),
            "displayPath": shorten_home(str(path)),
            "format": fmt,
            "settingCount": len(parsed),
            "hasBinary": has_bin,
        })

    results.sort(key=lambda r: (not r["hasBinary"], -min(r["settingCount"], 50), r["name"].lower()))
    return results[: max(1, min(limit, 100))]


def cmd_discover(args: argparse.Namespace) -> dict[str, Any]:
    root_arg = getattr(args, "root", "") or ""
    root_dir = expand_path(root_arg) if root_arg else None
    limit = int(getattr(args, "limit", 30) or 30)
    candidates = discover_candidates(root_dir=root_dir, limit=limit)
    return {
        "ok": True,
        "candidates": candidates,
        "count": len(candidates),
        "agentAvailable": shutil.which("omarchy") is not None,
    }


def _validate_schema_dict(schema_map: Any, scope_label: str, errors: list[str], warnings: list[str]) -> int:
    if not isinstance(schema_map, dict):
        errors.append(f"{scope_label}: schema must be a JSON object")
        return 0
    checked = 0
    for key, spec in schema_map.items():
        if not isinstance(key, str) or not key.strip():
            errors.append(f"{scope_label}: empty schema key")
            continue
        if not isinstance(spec, dict):
            errors.append(f"{scope_label}.{key}: field definition must be an object")
            continue
        checked += 1
        ftype = str(spec.get("type") or "string")
        if ftype not in VALID_FIELD_TYPES:
            errors.append(f"{scope_label}.{key}: invalid type '{ftype}'")
        control = str(spec.get("control") or "")
        if control not in VALID_CONTROL_KINDS:
            errors.append(f"{scope_label}.{key}: invalid control '{control}'")
        if "min" in spec or "max" in spec:
            lo = spec.get("min")
            hi = spec.get("max")
            if lo is not None and not isinstance(lo, (int, float)):
                errors.append(f"{scope_label}.{key}: min must be numeric")
            if hi is not None and not isinstance(hi, (int, float)):
                errors.append(f"{scope_label}.{key}: max must be numeric")
            if isinstance(lo, (int, float)) and isinstance(hi, (int, float)) and hi <= lo:
                errors.append(f"{scope_label}.{key}: max ({hi}) must be greater than min ({lo})")
        if "step" in spec:
            step = spec.get("step")
            if not isinstance(step, (int, float)) or step <= 0:
                errors.append(f"{scope_label}.{key}: step must be a positive number")
        needs_opts = ftype == "select" or control in ("position", "swatch", "segmented", "dropdown")
        if needs_opts:
            opts = spec.get("options")
            if not isinstance(opts, list) or len(opts) == 0:
                errors.append(f"{scope_label}.{key}: requires a non-empty 'options' list")
        default_source = str(spec.get("defaultSource") or "")
        if default_source not in ("", "omarchy"):
            errors.append(f"{scope_label}.{key}: invalid defaultSource '{default_source}' (expected 'omarchy' or omitted)")
        if not spec.get("label"):
            warnings.append(f"{scope_label}.{key}: missing human-readable 'label'")
    return checked


def cmd_validate(args: argparse.Namespace) -> dict[str, Any]:
    errors: list[str] = []
    warnings: list[str] = []
    target_id = sanitize_id(args.id) if getattr(args, "id", "") else ""
    dry_run = bool(getattr(args, "dry_run", False))

    reg_file = registry_path()
    sch_file = schemas_path()
    reg_raw: dict[str, Any] = {}
    sch_raw: dict[str, Any] = {}

    if reg_file.is_file():
        try:
            loaded = json.loads(reg_file.read_text(encoding="utf-8"))
            if not isinstance(loaded, dict):
                errors.append(f"{reg_file}: root must be a JSON object")
            else:
                reg_raw = loaded
        except (OSError, json.JSONDecodeError) as exc:
            errors.append(f"{reg_file}: invalid JSON ({exc})")

    if sch_file.is_file():
        try:
            loaded = json.loads(sch_file.read_text(encoding="utf-8"))
            if not isinstance(loaded, dict):
                errors.append(f"{sch_file}: root must be a JSON object")
            else:
                sch_raw = loaded
        except (OSError, json.JSONDecodeError) as exc:
            errors.append(f"{sch_file}: invalid JSON ({exc})")

    configs_checked = 0
    fields_checked = 0

    configs_list = reg_raw.get("configs", [])
    if "configs" in reg_raw and not isinstance(configs_list, list):
        errors.append("registry.configs must be a list")
        configs_list = []

    for idx, entry in enumerate(configs_list):
        if not isinstance(entry, dict):
            errors.append(f"registry.configs[{idx}]: must be an object")
            continue
        cid = sanitize_id(str(entry.get("id") or ""))
        if target_id and cid != target_id:
            continue
        configs_checked += 1
        raw_p = str(entry.get("path") or "").strip()
        if not raw_p:
            errors.append(f"registry.configs[{idx}] ({cid}): missing 'path'")
        else:
            ep = expand_path(raw_p)
            if is_sensitive_path(ep):
                errors.append(f"registry.configs[{idx}] ({cid}): refused sensitive/secret path '{raw_p}'")
            elif not ep.is_file():
                warnings.append(f"registry.configs[{idx}] ({cid}): file does not exist yet at '{raw_p}'")
        fmt = str(entry.get("format") or "auto")
        if fmt not in VALID_FORMATS:
            errors.append(f"registry.configs[{idx}] ({cid}): invalid format '{fmt}'")
        color = str(entry.get("brandColor") or "").strip()
        if color and not HEX_COLOR_RE.match(color):
            errors.append(f"registry.configs[{idx}] ({cid}): invalid hex brandColor '{color}'")
        cat = str(entry.get("category") or "")
        if cat and cat not in CATEGORY_ORDER:
            warnings.append(f"registry.configs[{idx}] ({cid}): unknown category '{cat}' (expected one of {', '.join(CATEGORY_ORDER)})")
        if "apply" in entry:
            ap = entry["apply"]
            if not isinstance(ap, dict) or any(not isinstance(v, list) or not v for v in ap.values()):
                errors.append(f"registry.configs[{idx}] ({cid}): 'apply' must map keys to non-empty command lists")
        if "schema" in entry:
            fields_checked += _validate_schema_dict(entry["schema"], f"registry.configs[{cid}].schema", errors, warnings)

    if "schemas" in reg_raw:
        if not isinstance(reg_raw["schemas"], dict):
            errors.append("registry.schemas must be an object")
        else:
            for cid, smap in reg_raw["schemas"].items():
                if target_id and sanitize_id(str(cid)) != target_id:
                    continue
                fields_checked += _validate_schema_dict(smap, f"registry.schemas[{cid}]", errors, warnings)

    for cid, smap in sch_raw.items():
        if target_id and sanitize_id(str(cid)) != target_id:
            continue
        fields_checked += _validate_schema_dict(smap, f"externalSchemas[{cid}]", errors, warnings)

    dry_run_summary: dict[str, Any] | None = None
    if dry_run:
        if not target_id:
            errors.append("--dry-run requires --id <config-id>")
        else:
            try:
                entry = resolve_config(target_id, "")
                p = Path(entry["path"])
                if is_sensitive_path(p):
                    errors.append(f"{target_id}: refused sensitive path '{p}'")
                else:
                    text = read_config_safe(p) if p.is_file() else ""
                    fmt = detect_format(p, text, entry.get("format", "auto"))
                    parsed = parse_config_text(text, fmt) if text else []
                    merged, hidden_raw = merge_items_with_schema(
                        parsed, entry.get("schema", {}), curated_only=bool(entry.get("curatedOnly", False))
                    )
                    if not merged:
                        warnings.append(f"{target_id}: dry-run produced 0 visible settings")
                    dry_run_summary = {
                        "id": target_id,
                        "path": str(p),
                        "exists": p.is_file(),
                        "format": fmt,
                        "parsedCount": len(parsed),
                        "visibleCount": len(merged),
                        "hiddenRawCount": hidden_raw,
                    }
            except Exception as exc:
                errors.append(f"dry-run failed for '{target_id}': {exc}")

    valid = len(errors) == 0
    return {
        "ok": valid,
        "valid": valid,
        "errors": errors,
        "warnings": warnings,
        "summary": {
            "registryPath": str(reg_file),
            "schemasPath": str(sch_file),
            "configsChecked": configs_checked,
            "fieldsChecked": fields_checked,
            "dryRun": dry_run_summary,
        },
    }


def cmd_agent_prompt(args: argparse.Namespace) -> dict[str, Any]:
    mode = getattr(args, "mode", "discover") or "discover"
    engine_bin = str(Path(__file__).resolve())
    skill_hint = str(SKILL_PATH) if SKILL_PATH.is_file() else str(PLUGIN_DIR / "docs" / "CUSTOM_SCHEMAS.md")

    if mode == "analyze":
        target_id = (getattr(args, "id", "") or "").strip()
        target_path = (getattr(args, "path", "") or "").strip()
        if target_id:
            entry = resolve_config(target_id, "")
            cfg_path = entry["path"]
            cfg_name = entry["name"]
            cfg_id = entry["id"]
            cfg_fmt = entry.get("format", "auto")
        elif target_path:
            p = expand_path(target_path)
            if is_sensitive_path(p):
                raise ValueError(f"Refused to analyze sensitive path: {target_path}")
            cfg_path = str(p)
            cfg_name = _candidate_display_name(p, config_dir())
            cfg_id = sanitize_id(p.parent.name if p.stem.lower() in ("config", "settings") else p.stem)
            cfg_fmt = detect_format(p, read_config_safe(p) if p.is_file() else "", "auto")
        else:
            raise ValueError("analyze mode requires --id or --path")

        prompt = (
            f"Read the Omadots discovery skill at {skill_hint} and follow it carefully.\n\n"
            f"Task: Analyze the dotfile '{cfg_name}' at {shorten_home(cfg_path)} (id: {cfg_id}, detected format: {cfg_fmt}) "
            f"and generate a clean, curated Omadots settings schema for it.\n"
            f"- Inspect the file and the app's defaults/help docs to identify the most useful user-facing settings, valid options, safe numeric ranges, reload command, icon, and brandColor.\n"
            f"- Never modify the user's dotfile itself and never include secrets, credentials, or fragile keybind/include lines (set curatedOnly: true).\n"
            f"- Save the config registration to {shorten_home(str(registry_path()))} and its schema to {shorten_home(str(schemas_path()))}.\n"
            f"- Verify with: python3 {engine_bin} validate --dry-run --id {cfg_id} && python3 {engine_bin} inspect --id {cfg_id}"
        )
        return {
            "ok": True,
            "mode": "analyze",
            "id": cfg_id,
            "path": cfg_path,
            "prompt": prompt,
            "command": ["omarchy", "agent", "prompt", prompt],
        }

    # Default: discover mode
    candidates = discover_candidates(limit=12)
    cand_lines = "\n".join(
        f"  - {c['name']} ({c['displayPath']}, format={c['format']}, keys={c['settingCount']})"
        for c in candidates[:10]
    )
    cand_block = f"\nPre-scanned local candidates:\n{cand_lines}\n" if cand_lines else "\n(No obvious candidates in ~/.config yet — check installed desktop apps and user dotfiles.)\n"
    prompt = (
        f"Read the Omadots discovery skill at {skill_hint} and follow it carefully.\n\n"
        f"Task: Discover the best unregistered desktop dotfiles on this machine and build curated Omadots visual settings panels for them.\n"
        f"{cand_block}\n"
        f"- Ask me which discovered apps I want to add (or propose the top 3-5 installed tools), skip any secret/credential/cache files, and never edit my dotfiles directly.\n"
        f"- For each selected app, inspect its config and defaults/help to craft a curated schema with the right controls (slider, toggle, segmented, dropdown, text), reload command, icon, and brandColor.\n"
        f"- Write entries to {shorten_home(str(registry_path()))} and schemas to {shorten_home(str(schemas_path()))}.\n"
        f"- Verify every added app with: python3 {engine_bin} validate --dry-run --id <id>"
    )
    return {
        "ok": True,
        "mode": "discover",
        "candidateCount": len(candidates),
        "prompt": prompt,
        "command": ["omarchy", "agent", "prompt", prompt],
    }


# ---------------------------------------------------------------------------
# v2 Subcommands: Global Search, Updates, Profiler, Pins, Bundles, Grok, Serve
# ---------------------------------------------------------------------------

def _inspect_all_modules() -> tuple[list[dict[str, Any]], dict[str, dict[str, Any]]]:
    list_res = cmd_list(argparse.Namespace(files_only=False))
    configs = list_res["configs"]
    inspected: dict[str, dict[str, Any]] = {}
    for entry in configs:
        cid = entry["id"]
        try:
            inspected[cid] = cmd_inspect(argparse.Namespace(id=cid, path="", all=False))
        except Exception:
            continue
    return configs, inspected


def cmd_search(args: argparse.Namespace) -> dict[str, Any]:
    query = str(getattr(args, "query", "") or "").strip().lower()
    limit = max(1, min(int(getattr(args, "limit", 40) or 40), 120))
    configs, inspected = _inspect_all_modules()

    results: list[dict[str, Any]] = []
    tokens = [t for t in re.split(r"\s+", query) if t]

    def score_text(hay: str, title: str) -> int:
        if not tokens:
            return 10
        h = hay.lower()
        t = title.lower()
        score = 0
        for tok in tokens:
            if tok in t:
                score += 12
            elif tok in h:
                score += 5
            else:
                return 0
        if query and t.startswith(query):
            score += 15
        return score

    # 1. Maintenance & Omarchy actions
    for act in om_sys.MAINTENANCE_ACTIONS.values():
        hay = f"{act['label']} {act['description']} {act['category']} {' '.join(act['argv'])}"
        sc = score_text(hay, act["label"])
        if sc > 0:
            results.append({
                "kind": "action",
                "score": sc,
                "actionId": act["id"],
                "title": act["label"],
                "subtitle": act["description"],
                "category": act["category"],
                "brandColor": act.get("accent", "#00D2FF"),
                "icon": act.get("icon", "\U000F0493"),
                "argv": act["argv"],
            })

    # 2. Config modules & individual settings
    for entry in configs:
        cid = entry["id"]
        app_hay = f"{entry['name']} {entry.get('tagline', '')} {entry.get('category', '')} {cid}"
        app_sc = score_text(app_hay, entry["name"])
        if app_sc > 0:
            results.append({
                "kind": "config",
                "score": app_sc + 2,
                "configId": cid,
                "title": entry["name"],
                "subtitle": entry.get("tagline") or entry.get("displayPath", ""),
                "category": entry.get("category", "Tools"),
                "brandColor": entry.get("brandColor", "#7AA2F7"),
                "icon": entry.get("icon", "\U000F107B"),
                "iconSource": entry.get("iconSource", ""),
                "isSystemModule": bool(entry.get("isSystemModule", False)),
            })

        ins = inspected.get(cid)
        if not ins:
            continue
        for it in ins.get("items", []):
            hay = (
                f"{entry['name']} {it.get('label', '')} {it.get('key', '')} "
                f"{it.get('section', '')} {it.get('description', '')} {it.get('value', '')}"
            )
            sc = score_text(hay, str(it.get("label") or it.get("key")))
            if sc > 0:
                results.append({
                    "kind": "setting",
                    "score": sc,
                    "configId": cid,
                    "configName": entry["name"],
                    "key": it["key"],
                    "title": it.get("label") or it["key"],
                    "subtitle": f"{entry['name']} · {it.get('section', 'General')} · {it.get('value')}",
                    "description": it.get("description", ""),
                    "category": entry.get("category", "Tools"),
                    "brandColor": entry.get("brandColor", "#7AA2F7"),
                    "icon": entry.get("icon", "\U000F107B"),
                    "iconSource": entry.get("iconSource", ""),
                    "item": it,
                })

    results.sort(key=lambda r: (-r["score"], r["title"].lower()))
    return {
        "ok": True,
        "query": query,
        "count": len(results[:limit]),
        "results": results[:limit],
    }


def cmd_updates_overview(_args: argparse.Namespace) -> dict[str, Any]:
    return om_sys.get_updates_overview()


def cmd_profile(_args: argparse.Namespace) -> dict[str, Any]:
    hw = prof.collect_hardware_profile()
    configs, inspected = _inspect_all_modules()
    eff = prof.evaluate_local_efficiency(hw, inspected)
    dirty_git = sum(1 for c in configs if c.get("git", {}).get("dirty"))
    return {
        "ok": True,
        "hardware": hw,
        "efficiency": eff,
        "stats": {
            "moduleCount": len(configs),
            "systemModules": sum(1 for c in configs if c.get("isSystemModule")),
            "appConfigs": sum(1 for c in configs if not c.get("isSystemModule")),
            "dirtyGitCount": dirty_git,
            "bundleCount": len(bndl.list_bundles(state_dir())),
        },
    }


def _resolve_pins_payload() -> dict[str, Any]:
    pins = bndl.load_pins(config_dir())
    configs, inspected = _inspect_all_modules()
    cfg_by_id = {c["id"]: c for c in configs}
    resolved: list[dict[str, Any]] = []
    for pin in pins:
        cid = pin["configId"]
        key = pin["key"]
        ins = inspected.get(cid)
        cfg = cfg_by_id.get(cid)
        if not ins or not cfg:
            continue
        item = next((it for it in ins.get("items", []) if it.get("key") == key), None)
        if not item:
            continue
        resolved.append({
            "configId": cid,
            "configName": cfg["name"],
            "brandColor": cfg.get("brandColor", "#7AA2F7"),
            "icon": cfg.get("icon", "\U000F107B"),
            "iconSource": cfg.get("iconSource", ""),
            "isSystemModule": bool(cfg.get("isSystemModule", False)),
            "key": key,
            "item": item,
        })
    return {"ok": True, "pins": pins, "resolved": resolved}


def cmd_pins(_args: argparse.Namespace) -> dict[str, Any]:
    return _resolve_pins_payload()


def cmd_pin(args: argparse.Namespace) -> dict[str, Any]:
    bndl.pin_setting(config_dir(), args.id, args.key, atomic_write_text)
    return _resolve_pins_payload()


def cmd_unpin(args: argparse.Namespace) -> dict[str, Any]:
    bndl.unpin_setting(config_dir(), args.id, args.key, atomic_write_text)
    return _resolve_pins_payload()


def _validate_plan_changes(raw_changes: Any) -> tuple[list[dict[str, Any]], list[str]]:
    if not isinstance(raw_changes, list) or not raw_changes:
        return [], ["Plan must include a non-empty 'changes' list"]
    configs, inspected = _inspect_all_modules()
    cfg_by_id = {c["id"]: c for c in configs}
    validated: list[dict[str, Any]] = []
    errors: list[str] = []

    for idx, ch in enumerate(raw_changes):
        if not isinstance(ch, dict):
            errors.append(f"changes[{idx}]: must be an object")
            continue
        cid = str(ch.get("configId") or "").strip()
        key = str(ch.get("key") or "").strip()
        if not cid or not key:
            errors.append(f"changes[{idx}]: configId and key are required")
            continue
        cfg = cfg_by_id.get(cid)
        if not cfg:
            errors.append(f"changes[{idx}]: unknown configId '{cid}'")
            continue
        if not cfg.get("isSystemModule") and is_sensitive_path(Path(cfg["path"])):
            errors.append(f"changes[{idx}]: refused sensitive config '{cid}'")
            continue
        ins = inspected.get(cid, {})
        existing = next((it for it in ins.get("items", []) if it.get("key") == key), None)
        vtype = str(ch.get("type") or (existing.get("type") if existing else "string") or "string")
        if vtype == "select":
            vtype = "string"
        proposed = ch.get("proposedValue")
        if proposed is None and "value" in ch:
            proposed = ch["value"]
        if proposed is None:
            errors.append(f"changes[{idx}] ({cid}.{key}): missing proposedValue")
            continue

        # Enforce schema options/range if present
        if existing:
            opts = existing.get("options") or []
            if opts:
                allowed = [o["value"] if isinstance(o, dict) else str(o) for o in opts]
                if str(proposed) not in allowed:
                    errors.append(f"changes[{idx}] ({cid}.{key}): '{proposed}' not in allowed options {allowed}")
                    continue
            if vtype in ("int", "float"):
                try:
                    num = float(proposed)
                    if "min" in existing and num < float(existing["min"]):
                        errors.append(f"changes[{idx}] ({cid}.{key}): {num} below min {existing['min']}")
                        continue
                    if "max" in existing and num > float(existing["max"]):
                        errors.append(f"changes[{idx}] ({cid}.{key}): {num} above max {existing['max']}")
                        continue
                except (ValueError, TypeError):
                    errors.append(f"changes[{idx}] ({cid}.{key}): invalid numeric value '{proposed}'")
                    continue

        if cfg.get("isSystemModule"):
            try:
                om_sys.resolve_system_set_command(cid, key, proposed)
            except Exception as exc:
                errors.append(f"changes[{idx}] ({cid}.{key}): {exc}")
                continue

        validated.append({
            "configId": cid,
            "configName": cfg["name"],
            "key": key,
            "label": str(ch.get("label") or (existing.get("label") if existing else humanize_key(key))),
            "type": vtype,
            "currentValue": existing.get("value") if existing else None,
            "previousValue": existing.get("value") if existing else None,
            "proposedValue": coerce_value(proposed, vtype),
            "reason": str(ch.get("reason") or ""),
            "impact": str(ch.get("impact") or "Medium"),
            "category": str(ch.get("category") or "Optimization"),
            "isSystemModule": bool(cfg.get("isSystemModule", False)),
            "path": cfg.get("path", ""),
            "reload": cfg.get("reload", ""),
        })
    return validated, errors


def cmd_validate_plan(args: argparse.Namespace) -> dict[str, Any]:
    raw = json.loads(args.json)
    changes_in = raw.get("changes", raw) if isinstance(raw, dict) else raw
    validated, errors = _validate_plan_changes(changes_in)
    return {
        "ok": len(errors) == 0,
        "valid": len(errors) == 0,
        "changes": validated,
        "errors": errors,
    }


def cmd_apply_plan(args: argparse.Namespace) -> dict[str, Any]:
    raw = json.loads(args.json)
    changes_in = raw.get("changes", raw) if isinstance(raw, dict) else raw
    title = (getattr(args, "title", "") or (raw.get("title") if isinstance(raw, dict) else "") or "Optimization Plan")
    source = getattr(args, "source", "grok") or "grok"

    validated, errors = _validate_plan_changes(changes_in)
    if errors:
        return {"ok": False, "error": "; ".join(errors[:3]), "errors": errors}

    # Snapshot all unique file-backed configs before applying
    seen_files: set[str] = set()
    snapshots: list[dict[str, Any]] = []
    for ch in validated:
        if not ch["isSystemModule"] and ch["path"] and ch["path"] not in seen_files:
            seen_files.add(ch["path"])
            snapshots.append({"configId": ch["configId"], "path": ch["path"]})

    bundle = bndl.create_bundle_record(
        state_dir(), title=title, source=source, snapshots=snapshots, changes=validated, atomic_write_fn=atomic_write_text
    )

    applied: list[dict[str, Any]] = []
    apply_errors: list[str] = []
    for ch in validated:
        try:
            set_args = argparse.Namespace(
                id=ch["configId"],
                path="",
                key=ch["key"],
                value=str(ch["proposedValue"]),
                type=ch["type"],
                occurrence=0,
                all=False,
                create=True,
            )
            cmd_set(set_args)
            applied.append({"configId": ch["configId"], "key": ch["key"], "value": ch["proposedValue"]})
        except Exception as exc:
            apply_errors.append(f"{ch['configId']}.{ch['key']}: {exc}")

    return {
        "ok": len(apply_errors) == 0,
        "bundle": bundle,
        "applied": applied,
        "appliedCount": len(applied),
        "errors": apply_errors,
        "error": "; ".join(apply_errors[:3]) if apply_errors else "",
    }


def cmd_bundles(_args: argparse.Namespace) -> dict[str, Any]:
    return {"ok": True, "bundles": bndl.list_bundles(state_dir())}


def cmd_rollback_bundle(args: argparse.Namespace) -> dict[str, Any]:
    def _revert_sys(cid: str, key: str, val: Any) -> None:
        if om_sys.is_system_module(cid):
            om_sys.set_system_setting(cid, key, val, resolve_icon_source)

    return bndl.rollback_bundle(state_dir(), args.id, atomic_write_text, system_revert_fn=_revert_sys)


def cmd_agents_list(_args: argparse.Namespace) -> dict[str, Any]:
    return agent_h.discover_omarchy_agents(config_dir())


def cmd_agent_select(args: argparse.Namespace) -> dict[str, Any]:
    redact = None
    if getattr(args, "redact_pii", "") != "":
        redact = str(args.redact_pii).lower() in ("true", "1", "yes", "on")
    agent_h.save_agent_prefs(
        config_dir(),
        preferred_agent=args.agent if getattr(args, "agent", None) is not None else None,
        redact_pii=redact,
        atomic_write_fn=atomic_write_text,
    )
    return agent_h.discover_omarchy_agents(config_dir())


def cmd_agent_exec_spec(args: argparse.Namespace) -> dict[str, Any]:
    return agent_h.resolve_agent_execution(
        config_dir(),
        agent_id=str(getattr(args, "agent", "") or "default"),
        prompt=str(args.prompt),
    )


def cmd_agent_context(args: argparse.Namespace) -> dict[str, Any]:
    configs, inspected = _inspect_all_modules()
    hw = prof.collect_hardware_profile()
    eff = prof.evaluate_local_efficiency(hw, inspected)
    ctx = agent_h.build_agent_context(
        configs, inspected, hw, eff, focus_config_id=str(getattr(args, "focus", "") or "")
    )
    ctx["agents"] = agent_h.discover_omarchy_agents(config_dir())
    return ctx


def cmd_prompt_tasks(_args: argparse.Namespace) -> dict[str, Any]:
    return prompt_lib.list_prompt_tasks()


def cmd_prompt_build(args: argparse.Namespace) -> dict[str, Any]:
    task = str(getattr(args, "task", "locate_setting") or "locate_setting")
    configs, inspected = _inspect_all_modules()
    hw = prof.collect_hardware_profile()

    sample = ""
    help_out = ""
    cfg_name = ""
    cfg_path = ""
    cfg_fmt = ""
    cfg_id = str(getattr(args, "id", "") or "").strip()

    if task == "author_schema":
        target_path = str(getattr(args, "path", "") or "").strip()
        if cfg_id:
            entry = resolve_config(cfg_id, "")
            p = Path(entry["path"])
            cfg_name = entry["name"]
            cfg_fmt = entry.get("format", "auto")
        elif target_path:
            p = expand_path(target_path)
            if is_sensitive_path(p):
                raise ValueError(f"Refused sensitive path: {target_path}")
            cfg_name = _candidate_display_name(p, config_dir())
            cfg_id = sanitize_id(p.parent.name if p.stem.lower() in ("config", "settings") else p.stem)
            cfg_fmt = detect_format(p, read_config_safe(p) if p.is_file() else "", "auto")
        else:
            raise ValueError("author_schema requires --id or --path")
        cfg_path = str(p)
        sample = read_config_safe(p) if p.is_file() else ""
        bin_guess = sanitize_id(cfg_id).split("-")[0]
        if bin_guess and shutil.which(bin_guess):
            try:
                pr = subprocess.run([bin_guess, "--help"], capture_output=True, text=True, timeout=2.0, check=False)
                help_out = (pr.stdout or pr.stderr)[:3000]
            except Exception:
                pass

    built = prompt_lib.build_task_prompt(
        task,
        configs,
        inspected,
        hw,
        query=str(getattr(args, "query", "") or ""),
        config_id=cfg_id,
        key=str(getattr(args, "key", "") or ""),
        goal=str(getattr(args, "goal", "") or ""),
        log_text=str(getattr(args, "log", "") or ""),
        sample_text=sample,
        help_snippet=help_out,
        cfg_name=cfg_name,
        cfg_path=cfg_path,
        cfg_fmt=cfg_fmt,
    )

    if bool(getattr(args, "resolve_agent", False)):
        exec_spec = agent_h.resolve_agent_execution(
            config_dir(),
            agent_id=str(getattr(args, "agent", "") or "default"),
            prompt=built["prompt"],
        )
        built["agentId"] = exec_spec["agentId"]
        built["agentName"] = exec_spec["agentName"]
        built["headlessArgv"] = exec_spec["headlessArgv"]
        built["interactiveArgv"] = exec_spec["interactiveArgv"]
    return built


def cmd_agent_schema_prompt(args: argparse.Namespace) -> dict[str, Any]:
    target_id = str(getattr(args, "id", "") or "").strip()
    target_path = str(getattr(args, "path", "") or "").strip()
    if target_id:
        entry = resolve_config(target_id, "")
        p = Path(entry["path"])
        cfg_id = entry["id"]
        cfg_name = entry["name"]
        cfg_fmt = entry.get("format", "auto")
    elif target_path:
        p = expand_path(target_path)
        if is_sensitive_path(p):
            raise ValueError(f"Refused sensitive path: {target_path}")
        cfg_name = _candidate_display_name(p, config_dir())
        cfg_id = sanitize_id(p.parent.name if p.stem.lower() in ("config", "settings") else p.stem)
        cfg_fmt = detect_format(p, read_config_safe(p) if p.is_file() else "", "auto")
    else:
        raise ValueError("agent-schema-prompt requires --id or --path")

    sample = read_config_safe(p) if p.is_file() else ""
    help_out = ""
    bin_guess = sanitize_id(cfg_id).split("-")[0]
    if bin_guess and shutil.which(bin_guess):
        try:
            pr = subprocess.run([bin_guess, "--help"], capture_output=True, text=True, timeout=2.0, check=False)
            help_out = (pr.stdout or pr.stderr)[:3500]
        except Exception:
            pass
    return agent_h.build_schema_author_prompt(cfg_id, cfg_name, str(p), cfg_fmt, sample, help_out)


def cmd_install_schema(args: argparse.Namespace) -> dict[str, Any]:
    """Validate and non-destructively merge a Grok-authored config entry + schema."""
    payload = json.loads(args.json)
    if not isinstance(payload, dict):
        raise ValueError("Schema payload must be a JSON object")
    entry_in = payload.get("entry")
    schema_in = payload.get("schema")
    if not isinstance(entry_in, dict) or not entry_in.get("path"):
        raise ValueError("Payload must contain 'entry' with a 'path'")
    if not isinstance(schema_in, dict) or not schema_in:
        raise ValueError("Payload must contain a non-empty 'schema' object")

    ep = expand_path(str(entry_in["path"]))
    if is_sensitive_path(ep):
        raise ValueError(f"Refused sensitive path: {entry_in['path']}")

    errors: list[str] = []
    warnings: list[str] = []
    _validate_schema_dict(schema_in, "schema", errors, warnings)
    if errors:
        return {"ok": False, "error": "; ".join(errors[:3]), "errors": errors, "warnings": warnings}

    cid = sanitize_id(str(entry_in.get("id") or ep.stem or ep.name))
    fmt = str(entry_in.get("format") or "auto")
    if fmt not in VALID_FORMATS:
        fmt = "auto"
    color = str(entry_in.get("brandColor") or "#7AA2F7")
    if not HEX_COLOR_RE.match(color):
        color = "#7AA2F7"

    reg = load_registry()
    reg["hiddenPresets"] = [x for x in reg["hiddenPresets"] if x != cid]
    new_entry = {
        "id": cid,
        "name": str(entry_in.get("name") or humanize_key(cid)),
        "tagline": str(entry_in.get("tagline") or shorten_home(str(ep))),
        "category": str(entry_in.get("category") or "Tools") if str(entry_in.get("category") or "Tools") in CATEGORY_ORDER else "Custom",
        "brandColor": color,
        "icon": str(entry_in.get("icon") or "\U000F107B"),
        "path": shorten_home(str(ep)),
        "format": fmt,
        "reload": str(entry_in.get("reload") or ""),
        "curatedOnly": bool(entry_in.get("curatedOnly", True)),
    }
    replaced = False
    for idx, ex in enumerate(reg["configs"]):
        if isinstance(ex, dict) and sanitize_id(str(ex.get("id") or "")) == cid:
            ex.update(new_entry)
            reg["configs"][idx] = ex
            replaced = True
            break
    if not replaced:
        reg["configs"].append(new_entry)
    save_registry(reg)

    ext_schemas = load_external_schemas()
    ext_schemas[cid] = schema_in
    sp = schemas_path()
    sp.parent.mkdir(parents=True, exist_ok=True)
    atomic_write_text(sp, json.dumps(ext_schemas, indent=2, ensure_ascii=False) + "\n")

    val_res = cmd_validate(argparse.Namespace(id=cid, dry_run=True))
    return {
        "ok": val_res["valid"],
        "id": cid,
        "validation": val_res,
        "warnings": warnings + val_res.get("warnings", []),
        "error": "; ".join(val_res.get("errors", [])[:3]) if not val_res["valid"] else "",
    }


def cmd_serve(_args: argparse.Namespace) -> int:
    """Concurrent JSON-Lines RPC worker so slow CLI checks never block fast list/inspect calls."""
    from concurrent.futures import ThreadPoolExecutor
    import threading

    parser = build_parser()
    handlers = _command_handlers()
    write_lock = threading.Lock()
    mutating_cmds = {"set", "restore", "add", "remove", "pin", "unpin", "apply-plan", "rollback-bundle", "install-schema", "agent-select", "git-commit"}
    mutate_lock = threading.Lock()

    def handle_line(raw_line: str) -> None:
        line = raw_line.strip()
        if not line:
            return
        req_id = None
        try:
            req = json.loads(line)
            req_id = req.get("reqId")
            argv = req.get("argv")
            if not isinstance(argv, list) or not argv:
                raise ValueError("Request must provide non-empty 'argv' list")
            ns = parser.parse_args([str(a) for a in argv])
            if ns.cmd == "serve":
                raise ValueError("Recursive serve not allowed")
            if ns.cmd in mutating_cmds:
                with mutate_lock:
                    payload = handlers[ns.cmd](ns)
            else:
                payload = handlers[ns.cmd](ns)
            out = {"reqId": req_id, "payload": payload}
        except SystemExit as exc:
            out = {"reqId": req_id, "payload": {"ok": False, "error": f"Invalid arguments ({exc.code})"}}
        except Exception as exc:
            out = {"reqId": req_id, "payload": {"ok": False, "error": str(exc)}}
        encoded = json.dumps(out, ensure_ascii=False) + "\n"
        with write_lock:
            sys.stdout.write(encoded)
            sys.stdout.flush()

    with ThreadPoolExecutor(max_workers=6) as pool:
        futures = []
        for raw_line in sys.stdin:
            if raw_line.strip():
                futures.append(pool.submit(handle_line, raw_line))
        for fut in futures:
            fut.result()
    return 0


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(prog="dotfiles_engine.py")
    sub = parser.add_subparsers(dest="cmd", required=True)

    p_list = sub.add_parser("list")
    p_list.add_argument("--files-only", action="store_true")
    sub.add_parser("init-registry")
    sub.add_parser("serve")
    sub.add_parser("updates-overview")
    sub.add_parser("profile")
    sub.add_parser("pins")
    sub.add_parser("bundles")

    p_ins = sub.add_parser("inspect")
    p_ins.add_argument("--id", default="")
    p_ins.add_argument("--path", default="")
    p_ins.add_argument("--all", action="store_true")

    p_set = sub.add_parser("set")
    p_set.add_argument("--id", default="")
    p_set.add_argument("--path", default="")
    p_set.add_argument("--key", required=True)
    p_set.add_argument("--value", required=True)
    p_set.add_argument("--type", default="string")
    p_set.add_argument("--occurrence", type=int, default=0)
    p_set.add_argument("--all", action="store_true")
    p_set.add_argument("--create", action="store_true")

    p_bak = sub.add_parser("backups")
    p_bak.add_argument("--id", default="")
    p_bak.add_argument("--path", default="")

    p_res = sub.add_parser("restore")
    p_res.add_argument("--id", default="")
    p_res.add_argument("--path", default="")
    p_res.add_argument("--backup", default="")
    p_res.add_argument("--all", action="store_true")

    p_rel = sub.add_parser("reload")
    p_rel.add_argument("--id", default="")
    p_rel.add_argument("--path", default="")

    p_gs = sub.add_parser("git-status")
    p_gs.add_argument("--id", default="")
    p_gs.add_argument("--path", default="")

    p_gc = sub.add_parser("git-commit")
    p_gc.add_argument("--id", default="")
    p_gc.add_argument("--path", default="")
    p_gc.add_argument("--message", required=True)
    p_gc.add_argument("--scope", choices=["file", "all"], default="file")

    p_add = sub.add_parser("add")
    p_add.add_argument("--path", required=True)
    p_add.add_argument("--name", default="")
    p_add.add_argument("--id", default="")
    p_add.add_argument("--format", default="auto")
    p_add.add_argument("--reload", default="")
    p_add.add_argument("--icon", default="")
    p_add.add_argument("--color", default="")

    p_rem = sub.add_parser("remove")
    p_rem.add_argument("--id", required=True)

    p_disc = sub.add_parser("discover")
    p_disc.add_argument("--root", default="")
    p_disc.add_argument("--limit", type=int, default=30)

    p_val = sub.add_parser("validate")
    p_val.add_argument("--id", default="")
    p_val.add_argument("--dry-run", action="store_true")

    p_ap = sub.add_parser("agent-prompt")
    p_ap.add_argument("--mode", choices=["discover", "analyze"], default="discover")
    p_ap.add_argument("--id", default="")
    p_ap.add_argument("--path", default="")

    p_srch = sub.add_parser("search")
    p_srch.add_argument("--query", default="")
    p_srch.add_argument("--limit", type=int, default=40)

    p_pin = sub.add_parser("pin")
    p_pin.add_argument("--id", required=True)
    p_pin.add_argument("--key", required=True)

    p_unpin = sub.add_parser("unpin")
    p_unpin.add_argument("--id", required=True)
    p_unpin.add_argument("--key", required=True)

    p_vplan = sub.add_parser("validate-plan")
    p_vplan.add_argument("--json", required=True)

    p_aplan = sub.add_parser("apply-plan")
    p_aplan.add_argument("--json", required=True)
    p_aplan.add_argument("--title", default="")
    p_aplan.add_argument("--source", default="grok")

    p_rb = sub.add_parser("rollback-bundle")
    p_rb.add_argument("--id", required=True)

    sub.add_parser("agents-list")
    sub.add_parser("prompt-tasks")

    p_pb = sub.add_parser("prompt-build")
    p_pb.add_argument("--task", required=True)
    p_pb.add_argument("--query", default="")
    p_pb.add_argument("--id", default="")
    p_pb.add_argument("--path", default="")
    p_pb.add_argument("--key", default="")
    p_pb.add_argument("--goal", default="")
    p_pb.add_argument("--log", default="")
    p_pb.add_argument("--agent", default="default")
    p_pb.add_argument("--resolve-agent", action="store_true")

    p_asel = sub.add_parser("agent-select")
    p_asel.add_argument("--agent", default=None)
    p_asel.add_argument("--redact-pii", default="")

    p_aex = sub.add_parser("agent-exec-spec")
    p_aex.add_argument("--agent", default="default")
    p_aex.add_argument("--prompt", required=True)

    p_actx = sub.add_parser("agent-context")
    p_actx.add_argument("--focus", default="")

    p_asp = sub.add_parser("agent-schema-prompt")
    p_asp.add_argument("--id", default="")
    p_asp.add_argument("--path", default="")

    p_isch = sub.add_parser("install-schema")
    p_isch.add_argument("--json", required=True)

    return parser


def _command_handlers() -> dict[str, Any]:
    return {
        "list": cmd_list,
        "init-registry": cmd_init_registry,
        "inspect": cmd_inspect,
        "set": cmd_set,
        "backups": cmd_backups,
        "restore": cmd_restore,
        "reload": cmd_reload,
        "git-status": cmd_git_status,
        "git-commit": cmd_git_commit,
        "add": cmd_add,
        "remove": cmd_remove,
        "discover": cmd_discover,
        "validate": cmd_validate,
        "agent-prompt": cmd_agent_prompt,
        "search": cmd_search,
        "updates-overview": cmd_updates_overview,
        "profile": cmd_profile,
        "pins": cmd_pins,
        "pin": cmd_pin,
        "unpin": cmd_unpin,
        "validate-plan": cmd_validate_plan,
        "apply-plan": cmd_apply_plan,
        "bundles": cmd_bundles,
        "rollback-bundle": cmd_rollback_bundle,
        "agents-list": cmd_agents_list,
        "prompt-tasks": cmd_prompt_tasks,
        "prompt-build": cmd_prompt_build,
        "agent-select": cmd_agent_select,
        "agent-exec-spec": cmd_agent_exec_spec,
        "agent-context": cmd_agent_context,
        "agent-schema-prompt": cmd_agent_schema_prompt,
        "install-schema": cmd_install_schema,
    }


def main(argv: list[str] | None = None) -> int:
    parser = build_parser()
    args = parser.parse_args(argv)
    if args.cmd == "serve":
        return cmd_serve(args)
    handlers = _command_handlers()
    try:
        payload = handlers[args.cmd](args)
        print(json.dumps(payload, ensure_ascii=False))
        return 0 if payload.get("ok", True) else 1
    except Exception as exc:
        print(json.dumps({"ok": False, "error": str(exc)}, ensure_ascii=False))
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
