#!/usr/bin/env python3
"""Comprehensive v2 unit & integration tests for Omadots engine v2 modules:
- Omarchy system CLI module listing, inspection, and command allowlist validation
- Global cross-app & cross-Omarchy search
- Hardware profiler, local efficiency heuristics, and PII/secret redaction
- Pinned quick settings store (pin/unpin/resolve)
- Multi-file Change Bundles (validate-plan, apply-plan, rollback-bundle)
- Grok AI config store (0600 perms), redacted context builder, and schema installer
- Persistent JSON-Lines `serve` worker round-trip
"""

from __future__ import annotations

import json
import os
import stat
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT_DIR = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT_DIR))
import dotfiles_engine as eng
from engine import omarchy_system as om_sys
from engine import profiler as prof
from engine import agent_helpers as agent_h


class EngineV2Tests(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        self.env_keys = (
            "DOTFILES_MANAGER_REGISTRY",
            "DOTFILES_MANAGER_SCHEMAS",
            "DOTFILES_MANAGER_STATE_DIR",
            "OMADOTS_PINS_PATH",
            "OMADOTS_AGENT_CONFIG",
        )
        self.old_env = {k: os.environ.get(k) for k in self.env_keys}
        os.environ["DOTFILES_MANAGER_REGISTRY"] = str(self.root / "registry.json")
        os.environ["DOTFILES_MANAGER_SCHEMAS"] = str(self.root / "schemas.json")
        os.environ["DOTFILES_MANAGER_STATE_DIR"] = str(self.root / "state")
        os.environ["OMADOTS_PINS_PATH"] = str(self.root / "pins.json")
        os.environ["OMADOTS_AGENT_CONFIG"] = str(self.root / "omadots-agent.json")

    def tearDown(self) -> None:
        for k, v in self.old_env.items():
            if v is None:
                os.environ.pop(k, None)
            else:
                os.environ[k] = v
        self.tmp.cleanup()

    def run_cli(self, *args: str) -> dict:
        proc = subprocess.run(
            [sys.executable, str(ROOT_DIR / "dotfiles_engine.py"), *args],
            capture_output=True,
            text=True,
            check=False,
        )
        self.assertTrue(proc.stdout.strip(), f"Empty stdout, stderr={proc.stderr}")
        return json.loads(proc.stdout)

    def test_omarchy_system_modules_listed_and_allowlisted(self) -> None:
        res = self.run_cli("list")
        self.assertTrue(res["ok"])
        ids = {c["id"] for c in res["configs"]}
        for expected in ("omarchy-appearance", "omarchy-performance", "omarchy-defaults", "omarchy-system"):
            self.assertIn(expected, ids)

        ins = self.run_cli("inspect", "--id", "omarchy-performance")
        self.assertTrue(ins["ok"])
        self.assertTrue(ins["config"]["isSystemModule"])
        keys = {i["key"] for i in ins["items"]}
        self.assertIn("power.profile", keys)
        self.assertIn("toggle.animations", keys)

        # Command allowlist checks
        self.assertEqual(
            om_sys.resolve_system_set_command("omarchy-performance", "power.profile", "power-saver"),
            ["omarchy", "powerprofiles", "set", "autodetect", "power-saver"],
        )
        self.assertEqual(
            om_sys.resolve_system_set_command("omarchy-appearance", "theme.current", "tokyo-night"),
            ["omarchy", "theme", "set", "tokyo-night"],
        )
        with self.assertRaises(ValueError):
            om_sys.resolve_system_set_command("omarchy-performance", "power.profile", "turbo; rm -rf /")
        with self.assertRaises(ValueError):
            om_sys.resolve_system_set_command("omarchy-defaults", "default.terminal", "evil-shell")

    def test_global_search_across_system_apps_and_actions(self) -> None:
        app_cfg = self.root / "custom-app.toml"
        app_cfg.write_text("scroll_speed = 2\nfont_size = 14\n", encoding="utf-8")
        self.run_cli("add", "--path", str(app_cfg), "--name", "HyperTerm", "--format", "toml")

        res_font = self.run_cli("search", "--query", "font")
        self.assertTrue(res_font["ok"])
        self.assertGreater(res_font["count"], 0)
        titles = [r["title"].lower() for r in res_font["results"]]
        self.assertTrue(any("font" in t for t in titles))

        res_upd = self.run_cli("search", "--query", "snapshot")
        self.assertTrue(res_upd["ok"])
        self.assertTrue(any(r["kind"] == "action" for r in res_upd["results"]))

    def test_pii_redaction_and_local_efficiency_heuristics(self) -> None:
        raw = "user=alice@example.com path=/home/alice/.config key=xai-1234567890abcdef12345"
        clean = prof.redact_text(raw)
        self.assertNotIn("alice@example.com", clean)
        self.assertNotIn("/home/alice", clean)
        self.assertNotIn("xai-1234567890abcdef12345", clean)
        self.assertEqual(prof.redact_value("user.email", "me@domain.com"), "<redacted>")
        self.assertEqual(prof.redact_value("font-size", 14), 14)

        mock_hw = {"hasBattery": True, "onBattery": True, "ramTotalGb": 16.0}
        mock_inspected = {
            "omarchy-performance": {"items": [{"key": "power.profile", "value": "performance", "present": True}]},
            "hyprland-look": {"items": [{"key": "animations.enabled", "value": True, "present": True}]},
            "tmux": {"items": [{"key": "escape-time", "value": 50, "present": True}]},
            "btop": {"items": [{"key": "update_ms", "value": 400, "present": True}]},
        }
        eff = prof.evaluate_local_efficiency(mock_hw, mock_inspected)
        self.assertLess(eff["score"], 85)
        rec_ids = {r["id"] for r in eff["recommendations"]}
        self.assertIn("battery-power-profile", rec_ids)
        self.assertIn("tmux-zero-escape", rec_ids)
        self.assertIn("btop-refresh-interval", rec_ids)

    def test_pins_pin_and_unpin(self) -> None:
        res_pin = self.run_cli("pin", "--id", "omarchy-appearance", "--key", "theme.current")
        self.assertTrue(res_pin["ok"])
        self.assertTrue(any(p["configId"] == "omarchy-appearance" and p["key"] == "theme.current" for p in res_pin["pins"]))
        self.assertTrue(any(r["configId"] == "omarchy-appearance" and r["key"] == "theme.current" for r in res_pin["resolved"]))

        res_unpin = self.run_cli("unpin", "--id", "omarchy-appearance", "--key", "theme.current")
        self.assertTrue(res_unpin["ok"])
        self.assertFalse(any(p["configId"] == "omarchy-appearance" and p["key"] == "theme.current" for p in res_unpin["pins"]))

    def test_validate_apply_plan_and_atomic_bundle_rollback(self) -> None:
        cfg_a = self.root / "alpha.toml"
        cfg_b = self.root / "beta.conf"
        cfg_a.write_text("# Alpha\nfont_size = 11\n", encoding="utf-8")
        cfg_b.write_text("# Beta\nupdate_ms = 500\n", encoding="utf-8")

        add_a = self.run_cli("add", "--path", str(cfg_a), "--name", "Alpha", "--format", "toml")
        add_b = self.run_cli("add", "--path", str(cfg_b), "--name", "Beta", "--format", "kv")
        id_a, id_b = add_a["id"], add_b["id"]

        plan = {
            "title": "Grok Efficiency Pass",
            "changes": [
                {"configId": id_a, "key": "font_size", "proposedValue": 14, "type": "int", "reason": "Better readability"},
                {"configId": id_b, "key": "update_ms", "proposedValue": 1500, "type": "int", "reason": "Lower CPU wakeups"},
            ],
        }
        val = self.run_cli("validate-plan", "--json", json.dumps(plan))
        self.assertTrue(val["ok"])
        self.assertEqual(len(val["changes"]), 2)

        applied = self.run_cli("apply-plan", "--source", "grok", "--json", json.dumps(plan))
        self.assertTrue(applied["ok"])
        self.assertEqual(applied["appliedCount"], 2)
        self.assertIn("font_size = 14", cfg_a.read_text(encoding="utf-8"))
        self.assertIn("update_ms = 1500", cfg_b.read_text(encoding="utf-8"))

        bid = applied["bundle"]["id"]
        bundles = self.run_cli("bundles")
        self.assertTrue(any(b["id"] == bid and not b["rolledBack"] for b in bundles["bundles"]))

        # One-click rollback restores BOTH files atomically!
        rb = self.run_cli("rollback-bundle", "--id", bid)
        self.assertTrue(rb["ok"])
        self.assertIn("font_size = 11", cfg_a.read_text(encoding="utf-8"))
        self.assertIn("update_ms = 500", cfg_b.read_text(encoding="utf-8"))
        self.assertTrue(any(b["id"] == bid and b["rolledBack"] for b in rb["bundles"]))

    def test_omarchy_agents_discovery_selection_context_and_schema_install(self) -> None:
        listed = self.run_cli("agents-list")
        self.assertTrue(listed["ok"])
        self.assertIn("agents", listed)
        agent_ids = {a["id"] for a in listed["agents"]}
        for expected in ("grok", "agy", "claude", "codex", "opencode", "pi"):
            self.assertIn(expected, agent_ids)

        sel = self.run_cli("agent-select", "--agent", "claude")
        self.assertTrue(sel["ok"])
        self.assertEqual(sel["preferredAgent"], "claude")

        sel_def = self.run_cli("agent-select", "--agent", "default")
        self.assertTrue(sel_def["ok"])
        self.assertEqual(sel_def["preferredAgent"], "default")

        bad_sel = self.run_cli("agent-select", "--agent", "not-a-real-agent")
        self.assertFalse(bad_sel["ok"])

        ctx = self.run_cli("agent-context")
        self.assertTrue(ctx["ok"])
        self.assertIn("omadots-plan", ctx["systemPrompt"])
        self.assertIn("hardware", ctx["context"])
        self.assertIn("modules", ctx["context"])
        self.assertIn("agents", ctx)

        # If at least one agent is installed on this host, agent-exec-spec resolves cleanly
        if listed["installedCount"] > 0:
            spec = self.run_cli("agent-exec-spec", "--agent", "default", "--prompt", "hello")
            self.assertTrue(spec["ok"])
            self.assertIsInstance(spec["headlessArgv"], list)
            self.assertIn("hello", spec["headlessArgv"])

        # Install an agent-authored schema and confirm dry-run validation passes
        sample_cfg = self.root / "zellij.toml"
        sample_cfg.write_text("simplified_ui = false\nscroll_buffer_size = 10000\n", encoding="utf-8")
        schema_payload = {
            "entry": {
                "id": "zellij-custom",
                "name": "Zellij",
                "tagline": "Terminal workspace multiplexer",
                "category": "Tools",
                "brandColor": "#34D399",
                "path": str(sample_cfg),
                "format": "toml",
                "curatedOnly": True,
            },
            "schema": {
                "simplified_ui": {"label": "Simplified UI", "section": "UI", "type": "bool", "default": False},
                "scroll_buffer_size": {"label": "Scrollback Lines", "section": "Performance", "type": "int", "min": 1000, "max": 50000, "step": 1000},
            },
        }
        inst = self.run_cli("install-schema", "--json", json.dumps(schema_payload))
        self.assertTrue(inst["ok"], inst)
        self.assertEqual(inst["id"], "zellij-custom")
        ins = self.run_cli("inspect", "--id", "zellij-custom")
        self.assertEqual(len(ins["items"]), 2)

        # Reject sensitive paths in install-schema
        bad_payload = dict(schema_payload)
        bad_payload["entry"] = dict(schema_payload["entry"], path="~/.ssh/config")
        bad_inst = self.run_cli("install-schema", "--json", json.dumps(bad_payload))
        self.assertFalse(bad_inst["ok"])

    def test_prompt_library_tasks_efficiency_and_redaction(self) -> None:
        tasks = self.run_cli("prompt-tasks")
        self.assertTrue(tasks["ok"])
        task_ids = {t["id"] for t in tasks["tasks"]}
        for expected in (
            "locate_setting", "audit_performance", "tune_module",
            "explain_setting", "apply_goal", "author_schema", "diagnose_command",
        ):
            self.assertIn(expected, task_ids)
        self.assertGreaterEqual(len(tasks["goals"]), 4)

        exp = self.run_cli("prompt-build", "--task", "explain_setting", "--id", "omarchy-performance", "--key", "toggle.animations")
        self.assertTrue(exp["ok"])
        self.assertLess(exp["estimatedTokens"], 300)
        self.assertIn("toggle.animations", exp["prompt"])

        tune = self.run_cli("prompt-build", "--task", "tune_module", "--id", "omarchy-performance")
        self.assertTrue(tune["ok"])
        self.assertIn("omadots-plan", tune["prompt"])

        aud = self.run_cli("prompt-build", "--task", "audit_performance")
        self.assertTrue(aud["ok"])
        self.assertLess(aud["estimatedTokens"], 1200)

        goal = self.run_cli("prompt-build", "--task", "apply_goal", "--goal", "quiet-efficiency")
        self.assertTrue(goal["ok"])
        self.assertIn("Quiet & Efficient", goal["title"])

        diag = self.run_cli("prompt-build", "--task", "diagnose_command", "--log", "error: failed to sync for alice@example.com at /home/alice/x")
        self.assertTrue(diag["ok"])
        self.assertNotIn("alice@example.com", diag["prompt"])
        self.assertNotIn("/home/alice", diag["prompt"])

    def test_persistent_serve_jsonl_worker(self) -> None:
        proc = subprocess.Popen(
            [sys.executable, str(ROOT_DIR / "dotfiles_engine.py"), "serve"],
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
        )
        assert proc.stdin and proc.stdout
        try:
            proc.stdin.write(json.dumps({"reqId": 101, "argv": ["list"]}) + "\n")
            proc.stdin.write(json.dumps({"reqId": 102, "argv": ["profile"]}) + "\n")
            proc.stdin.flush()

            r1 = json.loads(proc.stdout.readline())
            r2 = json.loads(proc.stdout.readline())
            self.assertEqual(r1["reqId"], 101)
            self.assertTrue(r1["payload"]["ok"])
            self.assertEqual(r2["reqId"], 102)
            self.assertTrue(r2["payload"]["ok"])
            self.assertIn("hardware", r2["payload"])
        finally:
            if proc.stdin:
                proc.stdin.close()
            if proc.stdout:
                proc.stdout.close()
            if proc.stderr:
                proc.stderr.close()
            proc.wait(timeout=3)


if __name__ == "__main__":
    unittest.main()
