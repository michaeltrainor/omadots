"""Read-only hardware/desktop profiler, local efficiency advisor & PII redactor.

Collects safe, non-sensitive telemetry (CPU, GPU, RAM, battery/AC state, power profile,
Hyprland & app settings) to power:
1. Instant offline Efficiency Score & actionable recommendations on the Overview page.
2. Grounded, privacy-redacted context payloads for the built-in Grok AI advisor.
"""

from __future__ import annotations

import os
import re
import shutil
import subprocess
from pathlib import Path
from typing import Any

REDACT_KEY_TOKENS = (
    "email", "mail", "token", "secret", "password", "passwd", "api_key",
    "apikey", "auth", "cookie", "credential", "signingkey", "proxy", "host",
)

EMAIL_RE = re.compile(r"\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}\b")
HOME_PATH_RE = re.compile(r"/home/[A-Za-z0-9._-]+")
SECRET_VAL_RE = re.compile(r"\b(?:xai|sk|ghp|gho|glpat|AKIA)[A-Za-z0-9_-]{12,}\b")


def redact_text(raw: str) -> str:
    text = EMAIL_RE.sub("<redacted-email>", raw)
    text = SECRET_VAL_RE.sub("<redacted-token>", text)
    text = HOME_PATH_RE.sub("~", text)
    return text


def redact_value(key: str, value: Any) -> Any:
    k_low = key.lower()
    if any(tok in k_low for tok in REDACT_KEY_TOKENS):
        return "<redacted>"
    if isinstance(value, str):
        return redact_text(value)
    return value


def _read_first_line(path: Path) -> str:
    try:
        return path.read_text(encoding="utf-8", errors="ignore").splitlines()[0].strip()
    except OSError:
        return ""


def collect_hardware_profile() -> dict[str, Any]:
    """Collect safe, non-identifying hardware & power facts from /proc and /sys."""
    cpu_model = "Unknown CPU"
    cpu_cores = os.cpu_count() or 1
    try:
        for line in Path("/proc/cpuinfo").read_text(encoding="utf-8", errors="ignore").splitlines():
            if line.lower().startswith("model name"):
                cpu_model = line.split(":", 1)[1].strip()
                break
    except OSError:
        pass

    mem_total_gb = 0.0
    mem_avail_gb = 0.0
    try:
        for line in Path("/proc/meminfo").read_text(encoding="utf-8", errors="ignore").splitlines():
            if line.startswith("MemTotal:"):
                kb = int(line.split()[1])
                mem_total_gb = round(kb / (1024 * 1024), 1)
            elif line.startswith("MemAvailable:"):
                kb = int(line.split()[1])
                mem_avail_gb = round(kb / (1024 * 1024), 1)
    except OSError:
        pass

    governor = _read_first_line(Path("/sys/devices/system/cpu/cpu0/cpufreq/scaling_governor")) or "unknown"

    # System battery / AC detection (skip HID peripheral batteries like mice/keyboards)
    has_battery = False
    on_battery = False
    battery_pct: int | None = None
    ps_root = Path("/sys/class/power_supply")
    if ps_root.is_dir():
        for dev in ps_root.iterdir():
            ptype = _read_first_line(dev / "type").lower()
            scope = _read_first_line(dev / "scope").lower()
            if ptype != "battery" or scope == "device":
                continue
            if dev.name.lower().startswith(("hid", "hidpp", "wacom", "sony", "xbox")):
                continue
            has_battery = True
            status = _read_first_line(dev / "status").lower()
            if status == "discharging":
                on_battery = True
            cap = _read_first_line(dev / "capacity")
            if cap.isdigit():
                battery_pct = int(cap)

    # GPU summary via lspci (non-identifying hardware class)
    gpus: list[str] = []
    if shutil.which("lspci"):
        try:
            proc = subprocess.run(["lspci"], capture_output=True, text=True, timeout=2.0, check=False)
            for line in proc.stdout.splitlines():
                if any(tag in line for tag in ("VGA compatible controller", "3D controller", "Display controller")):
                    desc = line.split(":", 2)[-1].strip()
                    gpus.append(desc[:100])
        except Exception:
            pass

    # Active display refresh rate via hyprctl (best effort)
    monitors: list[dict[str, Any]] = []
    if shutil.which("hyprctl"):
        try:
            import json
            proc = subprocess.run(["hyprctl", "monitors", "-j"], capture_output=True, text=True, timeout=2.0, check=False)
            if proc.returncode == 0 and proc.stdout.strip().startswith("["):
                for m in json.loads(proc.stdout):
                    if isinstance(m, dict):
                        monitors.append({
                            "width": m.get("width", 0),
                            "height": m.get("height", 0),
                            "refreshRate": round(float(m.get("refreshRate", 60.0)), 1),
                            "scale": m.get("scale", 1.0),
                            "vrr": bool(m.get("vrr", False)),
                        })
        except Exception:
            pass

    return {
        "cpuModel": cpu_model,
        "cpuCores": cpu_cores,
        "cpuGovernor": governor,
        "ramTotalGb": mem_total_gb,
        "ramAvailableGb": mem_avail_gb,
        "formFactor": "laptop" if has_battery else "desktop",
        "hasBattery": has_battery,
        "onBattery": on_battery,
        "batteryPercent": battery_pct,
        "gpus": gpus,
        "monitors": monitors,
    }


def evaluate_local_efficiency(
    hw: dict[str, Any],
    inspected_configs: dict[str, dict[str, Any]],
) -> dict[str, Any]:
    """Compute an instant offline efficiency score + concrete local recommendations."""
    recs: list[dict[str, Any]] = []
    score = 92

    def _val(cfg_id: str, key: str) -> Any:
        payload = inspected_configs.get(cfg_id)
        if not payload:
            return None
        for it in payload.get("items", []):
            if it.get("key") == key:
                return it.get("value")
        return None

    def _present(cfg_id: str, key: str) -> bool:
        payload = inspected_configs.get(cfg_id)
        if not payload:
            return False
        for it in payload.get("items", []):
            if it.get("key") == key:
                return bool(it.get("present", False))
        return False

    # 1. Laptop battery + heavy animations / performance profile
    if hw.get("hasBattery"):
        pp = _val("omarchy-performance", "power.profile")
        if hw.get("onBattery") and pp == "performance":
            score -= 12
            recs.append({
                "id": "battery-power-profile",
                "title": "Switch from Performance to Balanced/Power Saver on battery",
                "category": "Battery",
                "impact": "High",
                "reason": "Running the performance power profile while on battery drains charge significantly faster.",
                "changes": [{
                    "configId": "omarchy-performance",
                    "key": "power.profile",
                    "currentValue": "performance",
                    "proposedValue": "power-saver",
                    "type": "select",
                    "label": "Active Power Profile",
                }],
            })
        anims = _val("hyprland-look", "animations.enabled")
        if hw.get("onBattery") and anims is True:
            score -= 6
            recs.append({
                "id": "battery-hypr-animations",
                "title": "Disable Hyprland animations while mobile",
                "category": "Battery",
                "impact": "Medium",
                "reason": "Turning off compositor animations reduces GPU wakeups and makes window switching instantaneous.",
                "changes": [{
                    "configId": "hyprland-look",
                    "key": "animations.enabled",
                    "currentValue": True,
                    "proposedValue": False,
                    "type": "bool",
                    "label": "Window Animations",
                }],
            })

    # 2. Hyprland VFR (Variable Frame Rate)
    if "hyprland-monitors" in inspected_configs:
        vfr = _val("hyprland-monitors", "misc.vfr")
        if vfr is False or not _present("hyprland-monitors", "misc.vfr"):
            score -= 5
            recs.append({
                "id": "hypr-enable-vfr",
                "title": "Enable Hyprland Variable Frame Rate (VFR)",
                "category": "Performance",
                "impact": "Medium",
                "reason": "VFR avoids redrawing frames when the screen is idle, lowering GPU power and temperatures.",
                "changes": [{
                    "configId": "hyprland-monitors",
                    "key": "misc.vfr",
                    "currentValue": bool(vfr) if vfr is not None else False,
                    "proposedValue": True,
                    "type": "bool",
                    "label": "Variable Frame Rate (VFR)",
                }],
            })

    # 3. Tmux escape-time > 10ms hurts vim/neovim responsiveness
    if "tmux" in inspected_configs:
        esc = _val("tmux", "escape-time")
        if isinstance(esc, (int, float)) and esc > 10:
            score -= 4
            recs.append({
                "id": "tmux-zero-escape",
                "title": "Reduce Tmux escape-time delay for instant Escape response",
                "category": "Responsiveness",
                "impact": "Medium",
                "reason": f"Current escape-time is {esc}ms, which adds noticeable lag in Vim/Neovim inside Tmux.",
                "changes": [{
                    "configId": "tmux",
                    "key": "escape-time",
                    "currentValue": int(esc),
                    "proposedValue": 0,
                    "type": "int",
                    "label": "Escape Delay (ms)",
                }],
            })

    # 4. btop fast refresh interval burns CPU in background terminals
    if "btop" in inspected_configs:
        upd = _val("btop", "update_ms")
        if isinstance(upd, (int, float)) and upd < 1000:
            score -= 4
            recs.append({
                "id": "btop-refresh-interval",
                "title": "Raise btop refresh interval to 1500ms",
                "category": "Efficiency",
                "impact": "Low",
                "reason": f"Polling every {upd}ms increases background CPU wakeups when btop stays open.",
                "changes": [{
                    "configId": "btop",
                    "key": "update_ms",
                    "currentValue": int(upd),
                    "proposedValue": 1500,
                    "type": "int",
                    "label": "Refresh Interval (ms)",
                }],
            })

    # 5. Starship high command_timeout stalls shell prompt in large repos
    if "starship" in inspected_configs:
        cto = _val("starship", "command_timeout")
        if isinstance(cto, (int, float)) and cto > 800:
            score -= 3
            recs.append({
                "id": "starship-timeout",
                "title": "Tighten Starship prompt timeout to 500ms",
                "category": "Responsiveness",
                "impact": "Low",
                "reason": f"A {cto}ms timeout can freeze your terminal prompt in slow network/monorepo directories.",
                "changes": [{
                    "configId": "starship",
                    "key": "command_timeout",
                    "currentValue": int(cto),
                    "proposedValue": 500,
                    "type": "int",
                    "label": "Command Timeout (ms)",
                }],
            })

    # 6. MPV software decode instead of hwdec
    if "mpv" in inspected_configs:
        hwdec = _val("mpv", "hwdec")
        if hwdec in (None, "", "no"):
            score -= 5
            recs.append({
                "id": "mpv-hwdec",
                "title": "Enable GPU hardware decoding in MPV",
                "category": "Efficiency",
                "impact": "Medium",
                "reason": "Setting hwdec=auto-safe offloads video playback from CPU to GPU, cutting heat and fan noise.",
                "changes": [{
                    "configId": "mpv",
                    "key": "hwdec",
                    "currentValue": hwdec or "no",
                    "proposedValue": "auto-safe",
                    "type": "select",
                    "label": "Hardware Video Decode",
                }],
            })

    # 7. Git histogram diff + rerere productivity win
    if "git" in inspected_configs:
        diff_alg = _val("git", "diff.algorithm")
        if diff_alg != "histogram":
            score -= 2
            recs.append({
                "id": "git-histogram",
                "title": "Use Git histogram diff algorithm",
                "category": "Workflow",
                "impact": "Low",
                "reason": "Histogram produces cleaner, faster diffs than Myers on refactored code.",
                "changes": [{
                    "configId": "git",
                    "key": "diff.algorithm",
                    "currentValue": diff_alg or "myers",
                    "proposedValue": "histogram",
                    "type": "select",
                    "label": "Diff Algorithm",
                }],
            })

    score = max(40, min(100, score))
    return {
        "score": score,
        "grade": "A" if score >= 90 else ("B" if score >= 78 else ("C" if score >= 65 else "D")),
        "recommendations": recs,
        "summary": (
            "Your Omarchy setup looks well-tuned."
            if not recs
            else f"Found {len(recs)} quick efficiency improvement(s) you can review and apply."
        ),
    }
