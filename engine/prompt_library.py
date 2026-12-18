"""Task-specific, token-efficient, direct prompt library for Omadots <-> Omarchy Agents.

Instead of dumping the entire catalog on every prompt, each task sends ONLY the exact
minimal context slice required, enforces a strict concise output contract, redacts PII,
and returns token estimates so agents respond fast and deterministically.
"""

from __future__ import annotations

import json
from typing import Any

from .profiler import redact_text, redact_value

# Keys relevant to system performance, latency, thermals & battery audits
PERF_RELEVANT_KEYS: dict[str, set[str]] = {
    "omarchy-performance": {"power.profile", "toggle.animations", "toggle.idle", "toggle.nightlight"},
    "omarchy-shell": {"bar.background", "dock.background", "dock.visibility", "idle.screensaver", "idle.lock"},
    "hyprland-look": {"animations.enabled", "decoration.rounding", "decoration.dim_inactive", "general.gaps_in", "general.gaps_out"},
    "hyprland-monitors": {"misc.vfr", "misc.vrr", "xwayland.force_zero_scaling"},
    "hyprland-input": {"input.repeat_rate", "input.repeat_delay", "input.accel_profile"},
    "ghostty": {"font-size", "mouse-scroll-multiplier", "resize-overlay"},
    "foot": {"scrollback.lines", "scrollback.multiplier"},
    "alacritty": {"window.opacity", "font.size"},
    "kitty": {"background_opacity", "enable_audio_bell"},
    "tmux": {"escape-time", "history-limit"},
    "btop": {"update_ms", "graph_symbol", "shown_boxes"},
    "starship": {"command_timeout"},
    "mpv": {"hwdec", "profile", "vo"},
    "yazi": {"preview.max_width", "preview.max_height", "preview.image_quality"},
    "cava": {"general.framerate", "general.bars"},
    "helix": {"editor.idle-timeout", "editor.lsp.display-inlay-hints"},
    "git": {"diff.algorithm", "rerere.enabled"},
}

GOAL_PRESETS: list[dict[str, str]] = [
    {
        "id": "max-performance",
        "label": "Max Responsiveness",
        "description": "Zero-lag input, snappy compositor, low escape/prompt latency",
        "goal": "Maximize desktop responsiveness and minimize latency across Omarchy, Hyprland, terminals, tmux, and shell tools.",
    },
    {
        "id": "quiet-efficiency",
        "label": "Quiet & Efficient",
        "description": "Lower GPU/CPU wakeups, reduce heat, fan noise, and power draw",
        "goal": "Minimize background CPU/GPU wakeups, thermal output, and power consumption while keeping the desktop smooth.",
    },
    {
        "id": "focus-minimal",
        "label": "Focus & Minimal",
        "description": "Hide visual distractions, tighten chrome, quiet notifications",
        "goal": "Create a distraction-free, minimal desktop layout with calm visuals and quiet notifications.",
    },
    {
        "id": "crisp-readability",
        "label": "Crisp Readability",
        "description": "Comfortable typography, clean spacing, consistent text scaling",
        "goal": "Optimize font sizing, text scaling, padding, and readability consistently across Omarchy and terminals.",
    },
]

TASK_SPECS: list[dict[str, str]] = [
    {"id": "locate_setting", "label": "Find Setting", "description": "Locate any setting across Omarchy & apps using a compact index"},
    {"id": "audit_performance", "label": "Performance Audit", "description": "Analyze hardware + performance keys for concrete speed & efficiency wins"},
    {"id": "tune_module", "label": "Tune Module", "description": "Optimize settings inside one specific Omarchy module or app"},
    {"id": "explain_setting", "label": "Explain Setting", "description": "Explain a single setting and recommend the best value for your hardware"},
    {"id": "apply_goal", "label": "Apply Desktop Goal", "description": "Translate a high-level goal into a validated multi-setting bundle"},
    {"id": "author_schema", "label": "Curate App Controls", "description": "Generate validated visual controls for an unregistered dotfile"},
    {"id": "diagnose_command", "label": "Diagnose Log", "description": "Inspect a failed update or reload log and give direct recovery steps"},
]

PLAN_CONTRACT = (
    "Output format:\n"
    "- Max 4 concise bullet points. No filler, no greeting, no file edits.\n"
    "- End with ONE fenced ```omadots-plan JSON block containing ONLY valid configId/key/proposedValue entries from the provided list:\n"
    '```omadots-plan\n'
    '{"title":"Short title","links":[{"configId":"...","key":"...","label":"..."}],'
    '"changes":[{"configId":"...","key":"...","proposedValue":true,"type":"bool","impact":"High","reason":"<12 words"}]}\n'
    '```'
)


def _hw_one_liner(hw: dict[str, Any]) -> str:
    gpus = hw.get("gpus") or []
    gpu = gpus[0] if gpus else "integrated/unknown GPU"
    pwr = f"battery {hw.get('batteryPercent')}%" if hw.get("onBattery") else ("laptop AC" if hw.get("hasBattery") else "desktop AC")
    return (
        f"HW: {hw.get('cpuModel', 'CPU')} ({hw.get('cpuCores', 1)}t, gov={hw.get('cpuGovernor', '?')}) | "
        f"RAM {hw.get('ramTotalGb', 0)}GB | GPU {gpu} | {pwr}"
    )


def _format_setting_line(cid: str, it: dict[str, Any]) -> str:
    val = redact_value(it["key"], it.get("value"))
    meta = it.get("type", "string")
    if it.get("options"):
        opts = [o["value"] if isinstance(o, dict) else str(o) for o in it["options"][:10]]
        meta += f"[{','.join(opts)}]"
    elif "min" in it and "max" in it:
        meta += f"[{it['min']}..{it['max']}]"
    return f"{cid}|{it['key']}|{it.get('label', it['key'])}|{meta}={val}"


def _estimate_tokens(text: str) -> int:
    return max(1, len(text) // 4)


def list_prompt_tasks() -> dict[str, Any]:
    return {
        "ok": True,
        "tasks": TASK_SPECS,
        "goals": GOAL_PRESETS,
    }


def build_task_prompt(
    task: str,
    catalog: list[dict[str, Any]],
    inspected: dict[str, dict[str, Any]],
    hw: dict[str, Any],
    *,
    query: str = "",
    config_id: str = "",
    key: str = "",
    goal: str = "",
    log_text: str = "",
    sample_text: str = "",
    help_snippet: str = "",
    cfg_name: str = "",
    cfg_path: str = "",
    cfg_fmt: str = "",
) -> dict[str, Any]:
    """Build a minimal, high-signal, PII-redacted prompt for a specific Omadots task."""
    hw_line = _hw_one_liner(hw)
    task = (task or "locate_setting").strip().lower()

    if task == "explain_setting":
        ins = inspected.get(config_id, {})
        item = next((i for i in ins.get("items", []) if i.get("key") == key), None)
        if not item:
            raise ValueError(f"Setting not found: {config_id}.{key}")
        line = _format_setting_line(config_id, item)
        desc = str(item.get("description") or "")
        prompt = (
            "Task: Explain this Omarchy/app setting and recommend the best value for the hardware below.\n"
            f"{hw_line}\n"
            f"Setting: {line}\n"
            + (f"Note: {desc}\n" if desc else "")
            + "\nRespond in 2-3 crisp sentences covering: (1) what it changes, (2) recommended value for this machine and why.\n"
            + "If a different value is clearly better, append a 1-item ```omadots-plan JSON block. Do not edit files."
        )
        return {
            "ok": True,
            "task": task,
            "title": f"Explain {item.get('label', key)}",
            "prompt": prompt,
            "contextPreview": f"{hw_line}\n{line}",
            "estimatedTokens": _estimate_tokens(prompt),
        }

    if task == "tune_module":
        ins = inspected.get(config_id)
        if not ins:
            raise ValueError(f"Unknown module: {config_id}")
        mod_name = ins.get("config", {}).get("name", config_id)
        lines = [_format_setting_line(config_id, it) for it in ins.get("items", []) if it.get("curated", True)]
        block = "\n".join(lines[:40])
        prompt = (
            f"Task: Audit and optimize ONLY the '{mod_name}' ({config_id}) settings below for this machine.\n"
            f"{hw_line}\n\n"
            "Current settings (configId|key|label|type[bounds]=current):\n"
            f"{block}\n\n"
            + (f"User focus: {redact_text(query)}\n\n" if query.strip() else "")
            + PLAN_CONTRACT
        )
        return {
            "ok": True,
            "task": task,
            "title": f"Tune {mod_name}",
            "prompt": prompt,
            "contextPreview": f"{hw_line}\n\n{block}",
            "estimatedTokens": _estimate_tokens(prompt),
        }

    if task == "audit_performance":
        lines: list[str] = []
        for cid, allow_keys in PERF_RELEVANT_KEYS.items():
            ins = inspected.get(cid)
            if not ins:
                continue
            for it in ins.get("items", []):
                if it.get("key") in allow_keys:
                    lines.append(_format_setting_line(cid, it))
        block = "\n".join(lines)
        prompt = (
            "Task: Performance, latency, thermal, and efficiency audit for this Omarchy Linux machine.\n"
            f"{hw_line}\n\n"
            "Performance-relevant settings (configId|key|label|type[bounds]=current):\n"
            f"{block}\n\n"
            "Recommend the top 3-6 highest-impact improvements. Skip settings already optimal.\n"
            + PLAN_CONTRACT
        )
        return {
            "ok": True,
            "task": task,
            "title": "System Performance Audit",
            "prompt": prompt,
            "contextPreview": f"{hw_line}\n\n{block}",
            "estimatedTokens": _estimate_tokens(prompt),
        }

    if task == "apply_goal":
        goal_text = goal.strip()
        preset = next((g for g in GOAL_PRESETS if g["id"] == goal_text), None)
        goal_label = preset["label"] if preset else (goal_text[:48] or "Custom Goal")
        resolved_goal = preset["goal"] if preset else goal_text
        if not resolved_goal:
            raise ValueError("apply_goal requires --goal")

        lines = []
        for entry in catalog:
            cid = entry["id"]
            ins = inspected.get(cid)
            if not ins:
                continue
            for it in ins.get("items", []):
                if it.get("curated", True):
                    lines.append(_format_setting_line(cid, it))
        block = "\n".join(lines[:140])
        prompt = (
            f"Task: Translate this desktop goal into a safe, cohesive multi-setting plan.\n"
            f"Goal: {redact_text(resolved_goal)}\n"
            f"{hw_line}\n\n"
            "Available settings (configId|key|label|type[bounds]=current):\n"
            f"{block}\n\n"
            "Propose 3-8 targeted changes that best achieve the goal.\n"
            + PLAN_CONTRACT
        )
        return {
            "ok": True,
            "task": task,
            "title": f"Goal: {goal_label}",
            "prompt": prompt,
            "contextPreview": f"Goal: {resolved_goal}\n{hw_line}\n\n{block}",
            "estimatedTokens": _estimate_tokens(prompt),
        }

    if task == "diagnose_command":
        cleaned_log = redact_text(log_text.strip())[-4000:]
        if not cleaned_log:
            raise ValueError("diagnose_command requires non-empty --log")
        prompt = (
            "Task: Diagnose this failed Omarchy maintenance/update command log.\n"
            f"{hw_line}\n\n"
            f"Log tail:\n```\n{cleaned_log}\n```\n\n"
            "Respond directly with:\n"
            "1. Root cause (1 sentence)\n"
            "2. Exact safe recovery command(s) for Omarchy/Arch Linux (no destructive commands).\n"
            "Do not edit files."
        )
        return {
            "ok": True,
            "task": task,
            "title": "Diagnose Command Output",
            "prompt": prompt,
            "contextPreview": cleaned_log,
            "estimatedTokens": _estimate_tokens(prompt),
        }

    if task == "author_schema":
        redacted_sample = redact_text(sample_text[:5000])
        redacted_help = redact_text(help_snippet[:3000])
        prompt = (
            f"Task: Emit ONLY a valid Omadots visual schema JSON for '{cfg_name}' "
            f"(id={config_id}, format={cfg_fmt}, path={redact_text(cfg_path)}). Do not edit files.\n"
            'Return ONE ```json block: {"entry":{"id","name","tagline","category","brandColor","icon","path","format","reload","curatedOnly":true},'
            '"schema":{"<key>":{"label","section","type","control?","options?","min?","max?","step?","default?","description"}}}\n'
            "Rules: 6-14 high-value scalar settings only. No secrets/tokens/keybinds/includes. "
            "Types: string|bool|int|float|select. Controls: position|swatch|segmented|toggle|slider|dropdown|text.\n\n"
            f"Config:\n```\n{redacted_sample}\n```\n"
            + (f"\nHelp:\n```\n{redacted_help}\n```\n" if redacted_help else "")
        )
        return {
            "ok": True,
            "task": task,
            "title": f"Curate {cfg_name}",
            "prompt": prompt,
            "contextPreview": f"Path: {redact_text(cfg_path)}\nFormat: {cfg_fmt}\n\n{redacted_sample[:1200]}",
            "estimatedTokens": _estimate_tokens(prompt),
        }

    # Default: locate_setting (ultra-compact index for fast natural-language finding + optional changes)
    lines = []
    for entry in catalog:
        cid = entry["id"]
        ins = inspected.get(cid)
        if not ins:
            continue
        for it in ins.get("items", []):
            if it.get("curated", True) or cid == config_id:
                lines.append(_format_setting_line(cid, it))
    block = "\n".join(lines[:160])
    prompt = (
        "Task: Locate the exact Omadots setting(s) answering the user's request and suggest values if asked.\n"
        f"{hw_line}\n"
        f"Request: {redact_text(query.strip())}\n\n"
        "Settings index (configId|key|label|type[bounds]=current):\n"
        f"{block}\n\n"
        + PLAN_CONTRACT
    )
    return {
        "ok": True,
        "task": "locate_setting",
        "title": "Find & Configure Setting",
        "prompt": prompt,
        "contextPreview": f"{hw_line}\nRequest: {redact_text(query.strip())}\n\n{block}",
        "estimatedTokens": _estimate_tokens(prompt),
    }
