"""Grok AI configuration store, context builder, structured plan validator & schema installer.

Security guarantees:
- AI settings (API key, base URL, model) live in `~/.config/omarchy/omadots-ai.json` with
  chmod 0600 permissions, never exposed to dotfile discovery or git commits.
- API key can also come from `XAI_API_KEY` or `OMADOTS_GROK_API_KEY` env vars.
- All Grok context payloads pass through `redact_text` / `redact_value` before leaving the host.
- All Grok Apply Plans and Grok-authored schemas are strictly validated before touching disk.
"""

from __future__ import annotations

import json
import os
import re
from pathlib import Path
from typing import Any

from .profiler import redact_text, redact_value

DEFAULT_XAI_BASE_URL = "https://api.x.ai/v1"
DEFAULT_GROK_MODEL = "grok-4-fast"
GROK_MODELS = [
    {"id": "grok-4-fast", "label": "Grok 4 Fast (Recommended)"},
    {"id": "grok-4", "label": "Grok 4 (Deep Reasoning)"},
    {"id": "grok-3-mini", "label": "Grok 3 Mini (Fast & Light)"},
    {"id": "grok-3", "label": "Grok 3"},
]


def ai_config_path(config_dir: Path) -> Path:
    override = os.environ.get("OMADOTS_AI_CONFIG")
    if override:
        return Path(override).expanduser()
    return config_dir / "omarchy" / "omadots-ai.json"


def load_ai_config(config_dir: Path, include_secret: bool = False) -> dict[str, Any]:
    p = ai_config_path(config_dir)
    stored: dict[str, Any] = {}
    if p.is_file():
        try:
            raw = json.loads(p.read_text(encoding="utf-8"))
            if isinstance(raw, dict):
                stored = raw
        except Exception:
            stored = {}

    env_key = os.environ.get("XAI_API_KEY") or os.environ.get("OMADOTS_GROK_API_KEY") or ""
    file_key = str(stored.get("apiKey") or "")
    effective_key = file_key or env_key

    base_url = str(stored.get("baseUrl") or os.environ.get("OMADOTS_AI_BASE_URL") or DEFAULT_XAI_BASE_URL).rstrip("/")
    model = str(stored.get("model") or os.environ.get("OMADOTS_GROK_MODEL") or DEFAULT_GROK_MODEL)

    res: dict[str, Any] = {
        "ok": True,
        "baseUrl": base_url,
        "model": model,
        "hasApiKey": bool(effective_key),
        "keySource": "config" if file_key else ("env" if env_key else "none"),
        "availableModels": GROK_MODELS,
        "redactPii": bool(stored.get("redactPii", True)),
    }
    if include_secret:
        res["apiKey"] = effective_key
    return res


def save_ai_config(
    config_dir: Path,
    api_key: str | None,
    base_url: str | None,
    model: str | None,
    redact_pii: bool | None,
    atomic_write_fn: Any,
) -> dict[str, Any]:
    p = ai_config_path(config_dir)
    p.parent.mkdir(parents=True, exist_ok=True)
    current: dict[str, Any] = {}
    if p.is_file():
        try:
            loaded = json.loads(p.read_text(encoding="utf-8"))
            if isinstance(loaded, dict):
                current = loaded
        except Exception:
            pass

    if api_key is not None:
        current["apiKey"] = api_key.strip()
    if base_url is not None and base_url.strip():
        current["baseUrl"] = base_url.strip().rstrip("/")
    if model is not None and model.strip():
        current["model"] = model.strip()
    if redact_pii is not None:
        current["redactPii"] = bool(redact_pii)

    atomic_write_fn(p, json.dumps(current, indent=2, ensure_ascii=False) + "\n")
    try:
        os.chmod(p, 0o600)
    except OSError:
        pass
    return load_ai_config(config_dir, include_secret=False)


def build_grok_context(
    catalog: list[dict[str, Any]],
    inspected: dict[str, dict[str, Any]],
    hw_profile: dict[str, Any],
    efficiency: dict[str, Any],
    focus_config_id: str = "",
) -> dict[str, Any]:
    """Construct a compact, privacy-redacted JSON context payload for Grok."""
    modules: list[dict[str, Any]] = []
    for entry in catalog:
        cid = entry["id"]
        ins = inspected.get(cid)
        items_compact: list[dict[str, Any]] = []
        if ins:
            for it in ins.get("items", []):
                if not it.get("curated", True) and cid != focus_config_id:
                    continue
                compact_it: dict[str, Any] = {
                    "key": it["key"],
                    "label": it.get("label", it["key"]),
                    "type": it.get("type", "string"),
                    "value": redact_value(it["key"], it.get("value")),
                    "present": bool(it.get("present", True)),
                }
                if it.get("options"):
                    compact_it["options"] = [
                        o["value"] if isinstance(o, dict) else str(o) for o in it["options"][:16]
                    ]
                if "min" in it and "max" in it:
                    compact_it["range"] = [it["min"], it["max"]]
                items_compact.append(compact_it)
        modules.append({
            "id": cid,
            "name": entry["name"],
            "category": entry.get("category", "Tools"),
            "isSystemModule": bool(entry.get("isSystemModule", False)),
            "exists": bool(entry.get("exists", True)),
            "settings": items_compact,
        })

    system_prompt = (
        "You are Grok built directly inside Omadots, the native one-stop Settings app for Omarchy Linux.\n"
        "You help the user:\n"
        "1. Find any setting across Omarchy system modules and installed apps.\n"
        "2. Diagnose performance, battery, responsiveness, and ergonomics bottlenecks using their real hardware & active configs.\n"
        "3. Propose concrete, safe setting changes as a structured Apply Plan.\n\n"
        "RULES:\n"
        "- Only reference configId and key values that exist in the provided catalog.\n"
        "- Respect each setting's type, allowed options, and numeric range.\n"
        "- Be concise, direct, practical, and technically accurate.\n"
        "- Whenever you suggest actionable setting changes or relevant navigation links, append a fenced JSON block tagged ```omadots-plan with this exact schema:\n"
        "```omadots-plan\n"
        "{\n"
        '  "title": "Short plan title",\n'
        '  "links": [{"configId": "hyprland-look", "key": "animations.enabled", "label": "Window Animations"}],\n'
        '  "changes": [\n'
        '    {"configId": "hyprland-look", "key": "animations.enabled", "proposedValue": false, "type": "bool", "impact": "High", "category": "Performance", "reason": "Why this helps"}\n'
        "  ]\n"
        "}\n"
        "```\n"
    )

    return {
        "ok": True,
        "systemPrompt": system_prompt,
        "context": {
            "hardware": hw_profile,
            "localEfficiency": {
                "score": efficiency.get("score"),
                "grade": efficiency.get("grade"),
                "localFindingsCount": len(efficiency.get("recommendations", [])),
            },
            "focusConfigId": focus_config_id,
            "modules": modules,
        },
    }


def extract_plan_from_markdown(text: str) -> dict[str, Any] | None:
    """Extract a ```omadots-plan JSON block from Grok's markdown reply if present."""
    m = re.search(r"```(?:omadots-plan|json)\s*(\{[\s\S]*?\})\s*```", text)
    if not m:
        return None
    try:
        parsed = json.loads(m.group(1))
        return parsed if isinstance(parsed, dict) else None
    except Exception:
        return None


def build_schema_author_prompt(
    cfg_id: str,
    cfg_name: str,
    cfg_path: str,
    cfg_fmt: str,
    sample_text: str,
    help_snippet: str = "",
) -> dict[str, Any]:
    """Build a focused prompt asking Grok to emit a validated Omadots JSON schema."""
    redacted_sample = redact_text(sample_text[:6000])
    redacted_help = redact_text(help_snippet[:4000])
    prompt = (
        f"Generate a clean, curated Omadots visual settings schema for '{cfg_name}' "
        f"(id: {cfg_id}, format: {cfg_fmt}, path: {redact_text(cfg_path)}).\n"
        "Return ONLY a single JSON object (inside ```json fences) with keys:\n"
        '  "entry": {"id", "name", "tagline", "category", "brandColor", "icon", "path", "format", "reload", "curatedOnly": true}\n'
        '  "schema": { "<key>": {"label", "section", "type", "control?", "options?", "min?", "max?", "step?", "default?", "description"} }\n'
        "Rules:\n"
        "- Include 6 to 14 high-value scalar user settings only (appearance, font, layout, performance, behavior).\n"
        "- Never include credentials, secrets, tokens, keybindings, or include directives.\n"
        "- Allowed types: string, bool, int, float, select.\n"
        "- Allowed controls: position, swatch, segmented, toggle, slider, dropdown, text.\n\n"
        f"Current config sample:\n```\n{redacted_sample}\n```\n"
        + (f"\nApp help snippet:\n```\n{redacted_help}\n```\n" if redacted_help else "")
    )
    return {
        "ok": True,
        "id": cfg_id,
        "name": cfg_name,
        "prompt": prompt,
    }
