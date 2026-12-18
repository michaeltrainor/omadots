"""Native Omarchy Agent discovery, headless execution specs, context builder & schema helpers.

Integrates directly with Omarchy's own coding agents (`omarchy default agent`,
`omarchy agent account list`, `omarchy agent prompt`, and installed agent CLIs such as
grok, claude, codex, agy, opencode, pi, omp, cursor-agent, copilot) — zero manual API keys.
"""

from __future__ import annotations

import json
import os
import re
import shutil
import subprocess
from pathlib import Path
from typing import Any

from .profiler import redact_text, redact_value

# Ordered registry of Omarchy-supported coding agents and their non-interactive headless CLIs.
# Every entry uses explicit argv templates (no shell interpolation).
KNOWN_AGENTS: list[dict[str, Any]] = [
    {
        "id": "grok",
        "name": "Grok",
        "binary": "grok",
        "accountProvider": "grok",
        "tagline": "xAI Grok via Omarchy agent",
        "headlessArgs": ["grok", "-p", "{prompt}", "--output-format", "plain", "--no-memory"],
    },
    {
        "id": "agy",
        "name": "Antigravity",
        "binary": "agy",
        "accountProvider": "agy",
        "tagline": "Google Antigravity agent",
        "headlessArgs": ["agy", "-p", "{prompt}", "--output-format", "text", "--disable-slash-commands"],
    },
    {
        "id": "claude",
        "name": "Claude Code",
        "binary": "claude",
        "accountProvider": "claude",
        "tagline": "Anthropic Claude via Omarchy agent",
        "headlessArgs": ["claude", "-p", "{prompt}", "--output-format", "text"],
    },
    {
        "id": "codex",
        "name": "Codex",
        "binary": "codex",
        "accountProvider": "codex",
        "tagline": "OpenAI Codex via Omarchy agent",
        "headlessArgs": ["codex", "exec", "{prompt}"],
    },
    {
        "id": "opencode",
        "name": "OpenCode",
        "binary": "opencode",
        "accountProvider": "opencode",
        "tagline": "OpenCode CLI agent",
        "headlessArgs": ["opencode", "run", "{prompt}"],
    },
    {
        "id": "pi",
        "name": "Pi",
        "binary": "pi",
        "accountProvider": "",
        "tagline": "Pi coding agent",
        "headlessArgs": ["pi", "-p", "{prompt}"],
    },
    {
        "id": "omp",
        "name": "OMP",
        "binary": "omp",
        "accountProvider": "",
        "tagline": "OMP coding agent",
        "headlessArgs": ["omp", "-p", "{prompt}"],
    },
    {
        "id": "cursor-agent",
        "name": "Cursor Agent",
        "binary": "cursor-agent",
        "accountProvider": "cursor",
        "tagline": "Cursor CLI agent",
        "headlessArgs": ["cursor-agent", "-p", "{prompt}"],
    },
    {
        "id": "copilot",
        "name": "Copilot",
        "binary": "copilot",
        "accountProvider": "copilot",
        "tagline": "GitHub Copilot CLI agent",
        "headlessArgs": ["copilot", "-p", "{prompt}"],
    },
]

AGENT_BY_ID: dict[str, dict[str, Any]] = {a["id"]: a for a in KNOWN_AGENTS}


def agent_prefs_path(config_dir: Path) -> Path:
    override = os.environ.get("OMADOTS_AGENT_CONFIG")
    if override:
        return Path(override).expanduser()
    return config_dir / "omarchy" / "omadots-agent.json"


def load_agent_prefs(config_dir: Path) -> dict[str, Any]:
    p = agent_prefs_path(config_dir)
    if p.is_file():
        try:
            data = json.loads(p.read_text(encoding="utf-8"))
            if isinstance(data, dict):
                return {
                    "preferredAgent": str(data.get("preferredAgent") or "default").strip() or "default",
                    "redactPii": bool(data.get("redactPii", True)),
                }
        except Exception:
            pass
    return {"preferredAgent": "default", "redactPii": True}


def save_agent_prefs(
    config_dir: Path,
    preferred_agent: str | None,
    redact_pii: bool | None,
    atomic_write_fn: Any,
) -> dict[str, Any]:
    cur = load_agent_prefs(config_dir)
    if preferred_agent is not None:
        cleaned = preferred_agent.strip().lower()
        if cleaned != "default" and cleaned not in AGENT_BY_ID:
            raise ValueError(f"Unknown Omarchy agent: {preferred_agent}")
        cur["preferredAgent"] = cleaned
    if redact_pii is not None:
        cur["redactPii"] = bool(redact_pii)

    p = agent_prefs_path(config_dir)
    p.parent.mkdir(parents=True, exist_ok=True)
    atomic_write_fn(p, json.dumps(cur, indent=2, ensure_ascii=False) + "\n")
    return cur


def _query_omarchy_accounts() -> dict[str, dict[str, Any]]:
    """Query `omarchy agent account list --json` for signed-in status across providers."""
    if shutil.which("omarchy") is None:
        return {}
    try:
        proc = subprocess.run(
            ["omarchy", "agent", "account", "list", "--json"],
            capture_output=True,
            text=True,
            timeout=3.0,
            check=False,
        )
        if proc.returncode != 0 or not proc.stdout.strip().startswith("["):
            return {}
        raw = json.loads(proc.stdout)
        out: dict[str, dict[str, Any]] = {}
        for item in raw:
            if not isinstance(item, dict):
                continue
            prov = str(item.get("provider") or "").lower()
            accounts = item.get("accounts") if isinstance(item.get("accounts"), list) else []
            signed_in = any(bool(a.get("signedIn")) for a in accounts if isinstance(a, dict))
            active_label = str(item.get("active") or "")
            out[prov] = {
                "provider": prov,
                "name": str(item.get("name") or prov),
                "signedIn": signed_in,
                "activeAccount": active_label,
                "accountCount": len(accounts),
            }
        return out
    except Exception:
        return {}


def detect_omarchy_default_agent(config_dir: Path) -> str:
    """Best-effort detection of Omarchy's configured default coding agent."""
    candidates = [
        config_dir / "omarchy" / "default" / "agent",
        config_dir / "omarchy" / "agents" / "default",
        config_dir / "omarchy" / "current" / "agent",
    ]
    for path in candidates:
        if path.is_file():
            try:
                tok = path.read_text(encoding="utf-8", errors="ignore").strip().splitlines()[0].strip().lower()
                if tok in AGENT_BY_ID:
                    return tok
            except Exception:
                pass
    # Also check shell.json / env override
    env_def = os.environ.get("OMARCHY_DEFAULT_AGENT", "").strip().lower()
    if env_def in AGENT_BY_ID:
        return env_def
    return ""


def discover_omarchy_agents(config_dir: Path) -> dict[str, Any]:
    """Return all Omarchy agents, installed state, signed-in accounts, and effective active agent."""
    prefs = load_agent_prefs(config_dir)
    accounts = _query_omarchy_accounts()
    omarchy_def = detect_omarchy_default_agent(config_dir)
    omarchy_cli = shutil.which("omarchy") is not None

    agents: list[dict[str, Any]] = []
    installed_ids: list[str] = []
    for spec in KNOWN_AGENTS:
        aid = spec["id"]
        installed = shutil.which(spec["binary"]) is not None
        if installed:
            installed_ids.append(aid)
        acct = accounts.get(spec["accountProvider"], {})
        agents.append({
            "id": aid,
            "name": spec["name"],
            "tagline": spec["tagline"],
            "binary": spec["binary"],
            "installed": installed,
            "signedIn": bool(acct.get("signedIn", False)),
            "activeAccount": str(acct.get("activeAccount") or ""),
            "accountProvider": spec["accountProvider"],
            "isOmarchyDefault": bool(omarchy_def and aid == omarchy_def),
        })

    # Determine effective agent when user chose "default"
    pref = prefs["preferredAgent"]
    effective = ""
    if pref != "default" and pref in installed_ids:
        effective = pref
    elif omarchy_def and omarchy_def in installed_ids:
        effective = omarchy_def
    else:
        # Prefer signed-in installed agent, otherwise first installed agent
        signed_installed = [a["id"] for a in agents if a["installed"] and a["signedIn"]]
        if signed_installed:
            effective = signed_installed[0]
        elif installed_ids:
            effective = installed_ids[0]

    effective_name = AGENT_BY_ID[effective]["name"] if effective in AGENT_BY_ID else "Omarchy Agent"

    return {
        "ok": True,
        "omarchyAvailable": omarchy_cli,
        "preferredAgent": pref,
        "omarchyDefaultAgent": omarchy_def,
        "effectiveAgent": effective,
        "effectiveAgentName": effective_name,
        "redactPii": prefs["redactPii"],
        "agents": agents,
        "installedCount": len(installed_ids),
    }


def resolve_agent_execution(config_dir: Path, agent_id: str, prompt: str) -> dict[str, Any]:
    """Resolve safe headless argv + interactive terminal argv for an Omarchy agent."""
    info = discover_omarchy_agents(config_dir)
    chosen = (agent_id or "").strip().lower()
    if not chosen or chosen == "default":
        chosen = info["effectiveAgent"]

    if not chosen or chosen not in AGENT_BY_ID:
        raise RuntimeError(
            "No installed Omarchy coding agent was found in PATH. "
            "Install or sign in to an agent via `omarchy default agent` or `omarchy agent account add`."
        )

    spec = AGENT_BY_ID[chosen]
    if shutil.which(spec["binary"]) is None:
        raise RuntimeError(f"Agent '{spec['name']}' ({spec['binary']}) is not installed.")

    headless_argv = [
        (prompt if tok == "{prompt}" else tok)
        for tok in spec["headlessArgs"]
    ]
    interactive_argv = (
        ["omarchy", "agent", "prompt", prompt]
        if info["omarchyAvailable"]
        else [spec["binary"], prompt]
    )

    return {
        "ok": True,
        "agentId": chosen,
        "agentName": spec["name"],
        "headlessArgv": headless_argv,
        "interactiveArgv": interactive_argv,
    }


def build_agent_context(
    catalog: list[dict[str, Any]],
    inspected: dict[str, dict[str, Any]],
    hw_profile: dict[str, Any],
    efficiency: dict[str, Any],
    focus_config_id: str = "",
) -> dict[str, Any]:
    """Construct a compact, privacy-redacted JSON context payload for any Omarchy agent."""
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
        "You are an Omarchy AI Agent running inside Omadots, the native one-stop Settings Hub for Omarchy Linux.\n"
        "You help the user:\n"
        "1. Find any setting across Omarchy system modules and installed apps.\n"
        "2. Diagnose performance, battery, responsiveness, and ergonomics bottlenecks using their real hardware & active configs.\n"
        "3. Propose concrete, safe setting changes as a structured Apply Plan.\n\n"
        "STRICT RULES:\n"
        "- Do NOT edit any files directly during this response — Omadots will validate and apply approved changes atomically with rollback bundles.\n"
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
    """Extract a ```omadots-plan JSON block from an agent's markdown reply if present."""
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
    """Build a focused prompt asking the active Omarchy agent to emit a validated Omadots JSON schema."""
    redacted_sample = redact_text(sample_text[:6000])
    redacted_help = redact_text(help_snippet[:4000])
    prompt = (
        f"Do NOT modify any files on disk. Generate a clean, curated Omadots visual settings schema for '{cfg_name}' "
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
