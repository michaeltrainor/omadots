"""Multi-file Change Bundles (atomic apply + one-click rollback) & Pinned Quick Settings."""

from __future__ import annotations

import datetime as dt
import json
import os
import shutil
import uuid
from pathlib import Path
from typing import Any

MAX_BUNDLES = 30

DEFAULT_PINS: list[dict[str, str]] = [
    {"configId": "omarchy-performance", "key": "power.profile"},
    {"configId": "omarchy-performance", "key": "toggle.animations"},
    {"configId": "omarchy-performance", "key": "toggle.nightlight"},
    {"configId": "omarchy-shell", "key": "dock.visibility"},
    {"configId": "omarchy-shell", "key": "bar.position"},
    {"configId": "hyprland-look", "key": "general.gaps_out"},
]


def pins_path(config_dir: Path) -> Path:
    override = os.environ.get("OMADOTS_PINS_PATH")
    if override:
        return Path(override).expanduser()
    return config_dir / "omarchy" / "omadots-pins.json"


def bundles_root(state_dir: Path) -> Path:
    override = os.environ.get("DOTFILES_MANAGER_STATE_DIR")
    if override:
        return Path(override).expanduser() / "bundles"
    return state_dir / "omarchy" / "dotfiles-manager" / "bundles"


def load_pins(config_dir: Path) -> list[dict[str, str]]:
    p = pins_path(config_dir)
    if not p.is_file():
        return list(DEFAULT_PINS)
    try:
        data = json.loads(p.read_text(encoding="utf-8"))
        raw = data.get("pins", []) if isinstance(data, dict) else []
        out: list[dict[str, str]] = []
        seen: set[tuple[str, str]] = set()
        for item in raw:
            if not isinstance(item, dict):
                continue
            cid = str(item.get("configId") or "").strip()
            key = str(item.get("key") or "").strip()
            if cid and key and (cid, key) not in seen:
                seen.add((cid, key))
                out.append({"configId": cid, "key": key})
        return out
    except Exception:
        return list(DEFAULT_PINS)


def save_pins(config_dir: Path, pins: list[dict[str, str]], atomic_write_fn: Any) -> list[dict[str, str]]:
    p = pins_path(config_dir)
    p.parent.mkdir(parents=True, exist_ok=True)
    atomic_write_fn(p, json.dumps({"pins": pins}, indent=2, ensure_ascii=False) + "\n")
    return pins


def pin_setting(config_dir: Path, config_id: str, key: str, atomic_write_fn: Any) -> list[dict[str, str]]:
    pins = load_pins(config_dir)
    if not any(x["configId"] == config_id and x["key"] == key for x in pins):
        pins.append({"configId": config_id, "key": key})
    return save_pins(config_dir, pins, atomic_write_fn)


def unpin_setting(config_dir: Path, config_id: str, key: str, atomic_write_fn: Any) -> list[dict[str, str]]:
    pins = [x for x in load_pins(config_dir) if not (x["configId"] == config_id and x["key"] == key)]
    return save_pins(config_dir, pins, atomic_write_fn)


def list_bundles(state_dir: Path) -> list[dict[str, Any]]:
    root = bundles_root(state_dir)
    if not root.is_dir():
        return []
    entries: list[dict[str, Any]] = []
    for meta_file in sorted(root.glob("*/bundle.json"), reverse=True):
        try:
            meta = json.loads(meta_file.read_text(encoding="utf-8"))
            if isinstance(meta, dict):
                entries.append(meta)
        except Exception:
            continue
    entries.sort(key=lambda e: str(e.get("createdAt") or ""), reverse=True)
    return entries[:MAX_BUNDLES]


def create_bundle_record(
    state_dir: Path,
    title: str,
    source: str,
    snapshots: list[dict[str, Any]],
    changes: list[dict[str, Any]],
    atomic_write_fn: Any,
) -> dict[str, Any]:
    root = bundles_root(state_dir)
    root.mkdir(parents=True, exist_ok=True)
    now = dt.datetime.now(tz=dt.timezone.utc)
    bid = f"{now.strftime('%Y%m%dT%H%M%SZ')}-{uuid.uuid4().hex[:6]}"
    bdir = root / bid
    bdir.mkdir(parents=True, exist_ok=True)

    saved_files: list[dict[str, Any]] = []
    for idx, snap in enumerate(snapshots):
        src = Path(snap["path"])
        snap_name = f"{idx:02d}-{snap['configId']}.bak"
        existed = src.is_file()
        if existed:
            shutil.copy2(src, bdir / snap_name)
        saved_files.append({
            "configId": snap["configId"],
            "path": str(src),
            "existed": existed,
            "snapshotFile": snap_name if existed else "",
        })

    record: dict[str, Any] = {
        "id": bid,
        "title": title[:120] or "Settings Bundle",
        "source": source,
        "createdAt": now.isoformat(),
        "rolledBack": False,
        "files": saved_files,
        "changes": changes,
    }
    atomic_write_fn(bdir / "bundle.json", json.dumps(record, indent=2, ensure_ascii=False) + "\n")

    # Prune old bundles
    all_dirs = sorted([d for d in root.iterdir() if d.is_dir()], key=lambda x: x.name, reverse=True)
    for old_dir in all_dirs[MAX_BUNDLES:]:
        shutil.rmtree(old_dir, ignore_errors=True)

    return record


def rollback_bundle(
    state_dir: Path,
    bundle_id: str,
    atomic_write_fn: Any,
    system_revert_fn: Any | None = None,
) -> dict[str, Any]:
    root = bundles_root(state_dir)
    safe_id = Path(bundle_id).name
    bdir = root / safe_id
    meta_file = bdir / "bundle.json"
    if not meta_file.is_file():
        raise FileNotFoundError(f"Bundle not found: {safe_id}")

    record = json.loads(meta_file.read_text(encoding="utf-8"))
    restored_files: list[str] = []
    reverted_system: list[str] = []

    for fmeta in record.get("files", []):
        target = Path(fmeta["path"])
        if fmeta.get("existed") and fmeta.get("snapshotFile"):
            snap_file = bdir / Path(fmeta["snapshotFile"]).name
            if snap_file.is_file():
                atomic_write_fn(target, snap_file.read_text(encoding="utf-8"))
                restored_files.append(str(target))
        elif not fmeta.get("existed") and target.is_file():
            try:
                target.unlink()
                restored_files.append(f"removed:{target}")
            except OSError:
                pass

    if system_revert_fn is not None:
        for ch in record.get("changes", []):
            if ch.get("isSystemModule") and "previousValue" in ch:
                try:
                    system_revert_fn(ch["configId"], ch["key"], ch["previousValue"])
                    reverted_system.append(f"{ch['configId']}.{ch['key']}")
                except Exception:
                    pass

    record["rolledBack"] = True
    record["rolledBackAt"] = dt.datetime.now(tz=dt.timezone.utc).isoformat()
    atomic_write_fn(meta_file, json.dumps(record, indent=2, ensure_ascii=False) + "\n")

    return {
        "ok": True,
        "bundleId": safe_id,
        "restoredFiles": restored_files,
        "revertedSystem": reverted_system,
        "bundles": list_bundles(state_dir),
    }
