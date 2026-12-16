#!/usr/bin/env python3
"""Unit & regression tests for dotfiles_engine.py and Model.js safety helpers."""

from __future__ import annotations

import json
import os
import re
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

PLUGIN_DIR = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(PLUGIN_DIR))
import dotfiles_engine as eng


class DotfilesEngineTests(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        self.old_env = {
            k: os.environ.get(k)
            for k in ("DOTFILES_MANAGER_REGISTRY", "DOTFILES_MANAGER_SCHEMAS", "DOTFILES_MANAGER_STATE_DIR")
        }
        os.environ["DOTFILES_MANAGER_REGISTRY"] = str(self.root / "registry.json")
        os.environ["DOTFILES_MANAGER_SCHEMAS"] = str(self.root / "schemas.json")
        os.environ["DOTFILES_MANAGER_STATE_DIR"] = str(self.root / "state")

    def tearDown(self) -> None:
        for k, v in self.old_env.items():
            if v is None:
                os.environ.pop(k, None)
            else:
                os.environ[k] = v
        self.tmp.cleanup()

    def run_cli(self, *args: str) -> dict:
        proc = subprocess.run(
            [sys.executable, str(PLUGIN_DIR / "dotfiles_engine.py"), *args],
            capture_output=True,
            text=True,
            check=False,
        )
        self.assertTrue(proc.stdout.strip(), f"Empty stdout, stderr={proc.stderr}")
        return json.loads(proc.stdout)

    def test_kv_ghostty_roundtrip_preserves_comments_and_repeated_keys(self) -> None:
        cfg = self.root / "ghostty.conf"
        cfg.write_text(
            "# Dynamic theme\n"
            "font-size = 12 # base size\n"
            "confirm-close-surface=false\n"
            "cursor-style = \"block\"\n"
            "keybind = shift+insert=paste_from_clipboard\n"
            "keybind = control+insert=copy_to_clipboard\n",
            encoding="utf-8",
        )
        items = eng.parse_config_text(cfg.read_text(), "kv")
        by_key = {(i["key"], i["occurrence"]): i for i in items}
        self.assertEqual(by_key[("font-size", 0)]["type"], "int")
        self.assertEqual(by_key[("font-size", 0)]["value"], 12)
        self.assertEqual(by_key[("confirm-close-surface", 0)]["type"], "bool")
        self.assertEqual(by_key[("confirm-close-surface", 0)]["value"], False)
        self.assertEqual(by_key[("keybind", 1)]["value"], "control+insert=copy_to_clipboard")

        updated = eng.update_config_text(cfg.read_text(), "kv", "font-size", 14, "int")
        updated = eng.update_config_text(updated, "kv", "confirm-close-surface", True, "bool")
        updated = eng.update_config_text(updated, "kv", "cursor-style", "bar", "string")
        self.assertIn("# Dynamic theme", updated)
        self.assertIn("font-size = 14 # base size", updated)
        self.assertIn("confirm-close-surface=true", updated)
        self.assertIn('cursor-style = "bar"', updated)
        self.assertIn("keybind = shift+insert=paste_from_clipboard", updated)
        self.assertIn("keybind = control+insert=copy_to_clipboard", updated)

    def test_toml_roundtrip_preserves_comments_and_inline_tables(self) -> None:
        cfg = self.root / "alacritty.toml"
        cfg.write_text(
            "# Header comment\n"
            "add_newline = true\n\n"
            "[font]\n"
            "normal = { family = \"JetBrainsMono\", style = \"Regular\" }\n"
            "size = 9\n\n"
            "[window]\n"
            "padding.x = 14\n"
            "decorations = \"None\"\n",
            encoding="utf-8",
        )
        items = eng.parse_config_text(cfg.read_text(), "toml")
        m = {i["key"]: i for i in items}
        self.assertEqual(m["font.normal.family"]["value"], "JetBrainsMono")
        self.assertEqual(m["font.size"]["value"], 9)
        self.assertEqual(m["window.padding.x"]["value"], 14)

        updated = eng.update_config_text(cfg.read_text(), "toml", "font.size", 11.5, "float")
        updated = eng.update_config_text(updated, "toml", "font.normal.family", "Fira Code", "string")
        updated = eng.update_config_text(updated, "toml", "window.opacity", 0.9, "float")
        self.assertIn("# Header comment", updated)
        self.assertIn('family = "Fira Code"', updated)
        self.assertIn("size = 11.5", updated)
        self.assertIn("opacity = 0.9", updated)
        import tomllib
        parsed = tomllib.loads(updated)
        self.assertEqual(parsed["font"]["size"], 11.5)
        self.assertEqual(parsed["font"]["normal"]["family"], "Fira Code")
        self.assertEqual(parsed["window"]["opacity"], 0.9)

    def test_space_kv_kitty_roundtrip(self) -> None:
        cfg = self.root / "kitty.conf"
        cfg.write_text("# Kitty config\ninclude theme.conf\nfont_size 9.0\n", encoding="utf-8")
        self.assertEqual(eng.detect_format(cfg, cfg.read_text()), "space-kv")
        updated = eng.update_config_text(cfg.read_text(), "space-kv", "font_size", 12.5, "float")
        updated = eng.update_config_text(updated, "space-kv", "enable_audio_bell", False, "bool")
        self.assertIn("# Kitty config", updated)
        self.assertIn("include theme.conf", updated)
        self.assertIn("font_size 12.5", updated)
        self.assertIn("enable_audio_bell no", updated)

    def test_tmux_roundtrip_preserves_keybinds_and_on_off(self) -> None:
        cfg = self.root / "tmux.conf"
        cfg.write_text(
            "# Prefix\n"
            "set -g prefix C-Space\n"
            "bind -N \"Split\" h split-window -v\n"
            "setw -g mode-keys vi\n"
            "set -g mouse on\n"
            "set -g history-limit 50000\n"
            "set -ag terminal-overrides \",*:RGB\"\n",
            encoding="utf-8",
        )
        self.assertEqual(eng.detect_format(cfg, cfg.read_text()), "tmux")
        items = eng.parse_config_text(cfg.read_text(), "tmux")
        m = {i["key"]: i for i in items}
        self.assertEqual(m["prefix"]["value"], "C-Space")
        self.assertEqual(m["mouse"]["type"], "bool")
        self.assertEqual(m["mouse"]["value"], True)
        self.assertEqual(m["history-limit"]["value"], 50000)
        self.assertNotIn("terminal-overrides", m)

        updated = eng.update_config_text(cfg.read_text(), "tmux", "mouse", False, "bool")
        updated = eng.update_config_text(updated, "tmux", "history-limit", 100000, "int")
        updated = eng.update_config_text(updated, "tmux", "mode-keys", "emacs", "string")
        self.assertIn("set -g mouse off", updated)
        self.assertIn("set -g history-limit 100000", updated)
        self.assertIn("setw -g mode-keys emacs", updated)
        self.assertIn('bind -N "Split" h split-window -v', updated)
        self.assertIn('set -ag terminal-overrides ",*:RGB"', updated)

    def test_hyprlua_roundtrip_commented_and_existing_blocks(self) -> None:
        # Case 1: file with only commented examples (like default looknfeel.lua)
        look = self.root / "looknfeel.lua"
        look.write_text(
            "-- Commented example\n"
            "-- hl.config({\n"
            "--   decoration = { rounding = 8 },\n"
            "-- })\n",
            encoding="utf-8",
        )
        self.assertEqual(eng.detect_format(look, look.read_text()), "hyprlua")
        self.assertEqual(eng.parse_config_text(look.read_text(), "hyprlua"), [])

        u1 = eng.update_config_text(look.read_text(), "hyprlua", "decoration.rounding", 10, "int")
        u2 = eng.update_config_text(u1, "hyprlua", "decoration.dim_inactive", True, "bool")
        u3 = eng.update_config_text(u2, "hyprlua", "general.gaps_in", 4, "int")
        self.assertIn("-- Commented example", u3)
        parsed = {i["key"]: i["value"] for i in eng.parse_config_text(u3, "hyprlua")}
        self.assertEqual(parsed["decoration.rounding"], 10)
        self.assertEqual(parsed["decoration.dim_inactive"], True)
        self.assertEqual(parsed["general.gaps_in"], 4)

        # Case 2: nested subtable inside existing hl.config({ input = { ... } })
        inp = self.root / "input.lua"
        inp.write_text(
            "hl.config({\n"
            "  input = {\n"
            "    kb_options = \"omarchy:shift_caps_compose\",\n"
            "  },\n"
            "})\n",
            encoding="utf-8",
        )
        i1 = eng.update_config_text(inp.read_text(), "hyprlua", "input.touchpad.natural_scroll", True, "bool")
        i2 = eng.update_config_text(i1, "hyprlua", "input.repeat_rate", 50, "int")
        parsed2 = {i["key"]: i["value"] for i in eng.parse_config_text(i2, "hyprlua")}
        self.assertEqual(parsed2["input.kb_options"], "omarchy:shift_caps_compose")
        self.assertEqual(parsed2["input.touchpad.natural_scroll"], True)
        self.assertEqual(parsed2["input.repeat_rate"], 50)

    def test_curated_only_hides_raw_noise_until_all_requested(self) -> None:
        parsed = [
            {"key": "font-size", "section": "General", "rawKey": "font-size", "type": "int", "value": 12, "line": 1, "occurrence": 0, "present": True},
            {"key": "keybind", "section": "General", "rawKey": "keybind", "type": "string", "value": "a=b", "line": 2, "occurrence": 0, "present": True},
            {"key": "config-file", "section": "General", "rawKey": "config-file", "type": "string", "value": "x", "line": 3, "occurrence": 0, "present": True},
        ]
        schema = {
            "font-size": {"label": "Font Size", "section": "Font", "type": "int"},
            "cursor-style": {"label": "Cursor Shape", "section": "Cursor", "type": "select", "options": ["block", "bar"], "default": "block"},
        }
        curated, hidden = eng.merge_items_with_schema(parsed, schema, curated_only=True)
        self.assertEqual([i["key"] for i in curated], ["font-size", "cursor-style"])
        self.assertEqual(hidden, 2)

        all_items, hidden_all = eng.merge_items_with_schema(parsed, schema, curated_only=False)
        self.assertEqual(len(all_items), 4)
        self.assertEqual(hidden_all, 0)

    def test_hyprconf_roundtrip(self) -> None:
        cfg = self.root / "hyprland.conf"
        cfg.write_text(
            "# Hyprland\n"
            "general {\n"
            "  gaps_in = 4\n"
            "  gaps_out = 8\n"
            "}\n"
            "decoration {\n"
            "  rounding = 6\n"
            "}\n",
            encoding="utf-8",
        )
        self.assertEqual(eng.detect_format(cfg, cfg.read_text()), "hyprconf")
        updated = eng.update_config_text(cfg.read_text(), "hyprconf", "general.gaps_in", 10, "int")
        updated = eng.update_config_text(updated, "hyprconf", "decoration.dim_inactive", True, "bool")
        self.assertIn("gaps_in = 10", updated)
        self.assertIn("dim_inactive = true", updated)

    def test_jsonc_parse_and_update(self) -> None:
        cfg = self.root / "settings.json"
        cfg.write_text(
            "{\n"
            "  // User comment\n"
            "  \"vim_mode\": false,\n"
            "  \"font\": { \"size\": 13, },\n"
            "}\n",
            encoding="utf-8",
        )
        items = eng.parse_config_text(cfg.read_text(), "jsonc")
        m = {i["key"]: i for i in items}
        self.assertEqual(m["vim_mode"]["value"], False)
        self.assertEqual(m["font.size"]["value"], 13)
        updated = eng.update_config_text(cfg.read_text(), "jsonc", "vim_mode", True, "bool")
        data = json.loads(updated)
        self.assertTrue(data["vim_mode"])
        self.assertEqual(data["font"]["size"], 13)

    def test_add_set_backup_restore_and_git_commit_flow(self) -> None:
        repo = self.root / "dotfiles-repo"
        repo.mkdir()
        subprocess.run(["git", "-C", str(repo), "init", "-q"], check=True)
        subprocess.run(["git", "-C", str(repo), "config", "user.email", "test@example.com"], check=True)
        subprocess.run(["git", "-C", str(repo), "config", "user.name", "Tester"], check=True)

        dot = repo / "app.toml"
        dot.write_text("# My app\nenabled = false\nsize = 10\n", encoding="utf-8")
        subprocess.run(["git", "-C", str(repo), "add", "app.toml"], check=True)
        subprocess.run(["git", "-C", str(repo), "commit", "-q", "-m", "initial"], check=True)

        res_add = self.run_cli("add", "--path", str(dot), "--name", "MyApp", "--format", "toml", "--reload", "true")
        self.assertTrue(res_add["ok"])
        cid = res_add["id"]

        res_ins = self.run_cli("inspect", "--id", cid)
        self.assertTrue(res_ins["ok"])
        self.assertTrue(res_ins["git"]["tracked"])
        self.assertFalse(res_ins["git"]["dirty"])

        res_set = self.run_cli("set", "--id", cid, "--key", "size", "--value", "22", "--type", "int")
        self.assertTrue(res_set["ok"])
        self.assertEqual(len(res_set["backups"]), 1)
        self.assertTrue(res_set["git"]["dirty"])
        self.assertIn("size = 22", dot.read_text())

        res_rel = self.run_cli("reload", "--id", cid)
        self.assertTrue(res_rel["ok"])

        res_gc = self.run_cli("git-commit", "--id", cid, "--message", "Bump font size", "--scope", "file")
        self.assertTrue(res_gc["ok"])
        self.assertTrue(res_gc["commit"])
        self.assertFalse(res_gc["git"]["dirty"])

        res_rest = self.run_cli("restore", "--id", cid)
        self.assertTrue(res_rest["ok"])
        self.assertIn("size = 10", dot.read_text())
        self.assertGreaterEqual(len(res_rest["backups"]), 2)

        res_rem = self.run_cli("remove", "--id", cid)
        self.assertTrue(res_rem["ok"])
        self.assertTrue(dot.is_file())

    def test_markup_injection_sanitization_contract(self) -> None:
        model_src = (PLUGIN_DIR / "Model.js").read_text(encoding="utf-8")
        self.assertIn("function sanitizePlain", model_src)
        if subprocess.run(["which", "node"], capture_output=True).returncode == 0:
            js_code = re.sub(r"^\.pragma library\s*", "", model_src) + """
const dirty = '<img src="https://example.invalid/tracker"><b>Hello</b>\\n\\tWorld';
const clean = sanitizePlain(dirty, 80);
if (clean.includes('<') || clean.includes('>')) {
  console.error('Markup not neutralized:', clean);
  process.exit(1);
}
const opts = sanitizeDropdownOptions(['<script>x</script>', { value: 'raw', label: '<i>it</i>' }]);
if (opts[0].label.includes('<') || opts[1].label.includes('<')) {
  console.error('Dropdown options not neutralized:', opts);
  process.exit(1);
}
console.log('OK');
"""
            res = subprocess.run(["node", "-e", js_code], capture_output=True, text=True, check=False)
            self.assertEqual(res.returncode, 0, res.stderr)
            self.assertEqual(res.stdout.strip(), "OK")


if __name__ == "__main__":
    unittest.main()
