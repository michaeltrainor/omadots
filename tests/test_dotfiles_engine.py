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
        self.assertIn("// User comment", updated)
        self.assertIn('"size": 13', updated)
        data = json.loads(eng.strip_jsonc_comments(updated))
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


    def test_jsonc_patch_keeps_shell_layout_and_zed_comment(self) -> None:
        shell = self.root / "shell.json"
        shell.write_text(
            "{\n"
            "  // keep me\n"
            "  \"bar\": {\n"
            "    \"position\": \"top\",\n"
            "    \"background\": \"none\",\n"
            "    \"layout\": {\n"
            "      \"left\": [{ \"id\": \"omarchy.menu\" }]\n"
            "    }\n"
            "  },\n"
            "  \"idle\": {\n"
            "    \"lock\": 300,\n"
            "    \"screensaver\": 150\n"
            "  }\n"
            "}\n",
            encoding="utf-8",
        )
        added = self.run_cli("add", "--path", str(shell), "--name", "Shell", "--format", "jsonc")
        saved = self.run_cli("set", "--id", added["id"], "--key", "idle.lock", "--value", "600", "--type", "int")
        self.assertTrue(saved["ok"])
        text = shell.read_text(encoding="utf-8")
        self.assertIn("// keep me", text)
        self.assertIn('"id": "omarchy.menu"', text)
        self.assertIn('"background": "none"', text)
        self.assertIn('"lock": 600', text)
        self.assertIn('"screensaver": 150', text)
        self.assertNotIn('"lock": 300', text)

        zed = '{\n  // theme note\n  "theme": "Tokyo Night",\n}\n'
        inserted = eng.update_config_text(zed, "jsonc", "vim_mode", True, "bool")
        self.assertIn("// theme note", inserted)
        self.assertIn('"theme": "Tokyo Night"', inserted)
        self.assertIn('"vim_mode": true', inserted)

        with self.assertRaises(ValueError):
            eng.update_jsonc_text(shell.read_text(encoding="utf-8"), "bar.layout", "gone", "string")

    def test_tmux_server_flag_last_assignment_wins(self) -> None:
        text = "set -g escape-time 0\nset -sg escape-time 10\nset -ag terminal-overrides \",*:RGB\"\n"
        items = {item["key"]: item for item in eng.parse_config_text(text, "tmux")}
        self.assertEqual(items["escape-time"]["value"], 10)
        self.assertEqual(items["escape-time"]["occurrence"], 1)
        self.assertNotIn("terminal-overrides", items)
        updated = eng.update_config_text(text, "tmux", "escape-time", 20, "int", occurrence=1)
        self.assertIn("set -g escape-time 0\n", updated)
        self.assertIn("set -sg escape-time 20\n", updated)
        self.assertIn('set -ag terminal-overrides ",*:RGB"', updated)

    def test_curated_numbers_match_app_types(self) -> None:
        # Ratios and opacities are floats. Counts, pixels, points, and
        # milliseconds are ints, including terminal and editor font sizes.
        floats = {
            ("hyprland-look", "decoration.dim_strength"),
            ("hyprland-look", "scrolling.column_width"),
            ("hyprland-input", "input.sensitivity"),
            ("hyprland-input", "input.touchpad.scroll_factor"),
            ("ghostty", "mouse-scroll-multiplier"),
            ("foot", "scrollback.multiplier"),
            ("alacritty", "window.opacity"),
            ("kitty", "background_opacity"),
        }
        seen_floats = set()
        for preset in eng.BUILTIN_PRESETS:
            schema = preset["schema"]
            for key, meta in schema.items():
                kind = meta.get("type")
                if kind not in ("int", "float"):
                    continue
                ident = (preset["id"], key)
                if ident in floats:
                    seen_floats.add(ident)
                    self.assertEqual(kind, "float", ident)
                else:
                    self.assertEqual(kind, "int", ident)
                    step = meta.get("step", 1)
                    self.assertEqual(step, int(step), ident)
        self.assertEqual(seen_floats, floats)
        for app, key in (("ghostty", "font-size"), ("alacritty", "font.size"), ("kitty", "font_size"), ("zed", "buffer_font_size"), ("zed", "ui_font_size")):
            preset = next(item for item in eng.BUILTIN_PRESETS if item["id"] == app)
            self.assertEqual(preset["schema"][key]["type"], "int")

    def test_shell_and_hypr_defaults_match_omarchy(self) -> None:
        shell = next(preset for preset in eng.BUILTIN_PRESETS if preset["id"] == "omarchy-shell")
        background = [opt["value"] for opt in shell["schema"]["bar.background"]["options"]]
        self.assertEqual(background, ["none", "glassy", "opaque"])
        dock = [opt["value"] for opt in shell["schema"]["dock.background"]["options"]]
        self.assertEqual(dock, ["auto", "glassy", "none"])
        self.assertEqual(shell["schema"]["dock.visibility"]["default"], "first-app")
        self.assertEqual(shell["schema"]["dock.visibility"]["defaultSource"], "omarchy")
        self.assertEqual(
            eng.resolved_apply_command(shell, "bar.background", "glassy"),
            ["omarchy", "bar", "background", "glassy"],
        )
        self.assertEqual(
            eng.resolved_apply_command(shell, "dock.visibility", "first-app"),
            ["omarchy", "dock", "visibility", "first-app"],
        )
        self.assertIsNone(eng.resolved_apply_command(shell, "idle.lock", 600))
        with self.assertRaises(ValueError):
            eng.resolved_apply_command(shell, "bar.background", "solid")
        with self.assertRaises(ValueError):
            eng.resolved_apply_command({"apply": {"x": ["rm", "-rf", "/"]}, "schema": {}}, "x", "now")

        look = next(preset for preset in eng.BUILTIN_PRESETS if preset["id"] == "hyprland-look")
        gaps = eng.build_schema_item("general.gaps_in", look["schema"]["general.gaps_in"], None)
        self.assertEqual(gaps["value"], 5)
        self.assertFalse(gaps["present"])
        self.assertEqual(gaps["defaultSource"], "omarchy")
        self.assertEqual(gaps["control"], "slider")
        layout = eng.build_schema_item("general.layout", look["schema"]["general.layout"], None)
        self.assertEqual(layout["control"], "segmented")
        bar = eng.build_schema_item("bar.position", shell["schema"]["bar.position"], None)
        self.assertEqual(bar["control"], "position")
        shelf = eng.build_schema_item("dock.background", shell["schema"]["dock.background"], None)
        self.assertEqual(shelf["control"], "swatch")

        typed = next(preset for preset in eng.BUILTIN_PRESETS if preset["id"] == "hyprland-input")
        self.assertTrue(typed["schema"]["input.numlock_by_default"]["default"])
        self.assertEqual(typed["schema"]["input.numlock_by_default"]["defaultSource"], "omarchy")

    def test_git_status_runs_once_per_repository(self) -> None:
        repo = self.root / "repo"
        repo.mkdir()
        subprocess.run(["git", "-C", str(repo), "init", "-q"], check=True)
        first = repo / "a.toml"
        second = repo / "b.toml"
        first.write_text("x = 1\n", encoding="utf-8")
        second.write_text("y = 2\n", encoding="utf-8")
        calls: list[list[str]] = []
        original = eng.run_git

        def wrapped(repo_dir: Path, args: list[str], timeout: float = 5.0):
            if args and args[0] == "status":
                calls.append(args)
            return original(repo_dir, args, timeout=timeout)

        eng.run_git = wrapped
        try:
            cache: dict[str, tuple[str, str, bool]] = {}
            one = eng.get_git_info(first, status_cache=cache)
            two = eng.get_git_info(second, status_cache=cache)
        finally:
            eng.run_git = original
        self.assertTrue(one["tracked"])
        self.assertTrue(two["tracked"])
        self.assertEqual(one["repoRoot"], two["repoRoot"])
        self.assertEqual(len(calls), 1)

    def test_discover_finds_safe_configs_and_skips_secrets_and_registered(self) -> None:
        cfg_root = self.root / "mock-config"
        (cfg_root / "yazi").mkdir(parents=True)
        (cfg_root / "yazi" / "yazi.toml").write_text("[mgr]\nshow_hidden = true\nratio = [1, 4, 3]\n", encoding="utf-8")
        (cfg_root / "mako").mkdir(parents=True)
        (cfg_root / "mako" / "config").write_text("font=monospace 10\ndefault-timeout=5000\n", encoding="utf-8")
        # Sensitive / secret / noise / binary files must never be discovered
        (cfg_root / "gh").mkdir(parents=True)
        (cfg_root / "gh" / "config.yml").write_text("git_protocol: ssh\n", encoding="utf-8")
        (cfg_root / "ssh").mkdir(parents=True)
        (cfg_root / "ssh" / "config").write_text("Host foo\n", encoding="utf-8")
        (cfg_root / "myapp").mkdir(parents=True)
        (cfg_root / "myapp" / "auth-token.json").write_text('{"token": "secret"}\n', encoding="utf-8")
        (cfg_root / "myapp" / "broken.conf").write_bytes(b"\x00\x01\x02binary")
        # Already registered file should be excluded from discovery
        (cfg_root / "already").mkdir(parents=True)
        reg_file = cfg_root / "already" / "already.toml"
        reg_file.write_text("enabled = true\n", encoding="utf-8")
        eng.cmd_add(eng.build_parser().parse_args(["add", "--path", str(reg_file), "--name", "Already"]))

        res = eng.cmd_discover(eng.build_parser().parse_args(["discover", "--root", str(cfg_root)]))
        self.assertTrue(res["ok"])
        paths = {Path(c["path"]).resolve() for c in res["candidates"]}
        self.assertIn((cfg_root / "yazi" / "yazi.toml").resolve(), paths)
        self.assertIn((cfg_root / "mako" / "config").resolve(), paths)
        self.assertNotIn(reg_file.resolve(), paths)
        self.assertNotIn((cfg_root / "gh" / "config.yml").resolve(), paths)
        self.assertNotIn((cfg_root / "ssh" / "config").resolve(), paths)
        self.assertNotIn((cfg_root / "myapp" / "auth-token.json").resolve(), paths)
        self.assertNotIn((cfg_root / "myapp" / "broken.conf").resolve(), paths)

    def test_validate_accepts_valid_schemas_and_catches_errors(self) -> None:
        app_cfg = self.root / "yazi.toml"
        app_cfg.write_text("[mgr]\nshow_hidden = true\n", encoding="utf-8")
        eng.save_registry({
            "configs": [
                {
                    "id": "yazi",
                    "name": "Yazi",
                    "category": "Tools",
                    "brandColor": "#F59E0B",
                    "path": str(app_cfg),
                    "format": "toml",
                    "curatedOnly": True,
                }
            ],
            "hiddenPresets": [],
            "schemas": {},
        })
        eng.schemas_path().write_text(json.dumps({
            "yazi": {
                "mgr.show_hidden": {
                    "label": "Show Hidden Files",
                    "section": "Manager",
                    "type": "bool",
                    "default": False,
                },
                "mgr.sort_by": {
                    "label": "Sort Order",
                    "section": "Manager",
                    "type": "select",
                    "control": "segmented",
                    "options": [
                        {"value": "natural", "label": "Natural"},
                        {"value": "mtime", "label": "Modified"},
                    ],
                },
            }
        }), encoding="utf-8")

        ok_res = eng.cmd_validate(eng.build_parser().parse_args(["validate", "--id", "yazi", "--dry-run"]))
        self.assertTrue(ok_res["ok"])
        self.assertTrue(ok_res["valid"])
        self.assertEqual(ok_res["errors"], [])
        self.assertEqual(ok_res["summary"]["dryRun"]["visibleCount"], 2)

        # Now write an invalid registry + schema and verify errors + non-zero exit
        eng.save_registry({
            "configs": [
                {
                    "id": "bad",
                    "path": "~/.ssh/config",
                    "format": "bogus",
                    "brandColor": "not-a-hex",
                }
            ],
            "hiddenPresets": [],
            "schemas": {
                "bad": {
                    "a": {"type": "int", "min": 10, "max": 5, "step": 0},
                    "b": {"type": "select", "control": "invalid-ctrl", "defaultSource": "custom"},
                }
            },
        })
        bad_res = eng.cmd_validate(eng.build_parser().parse_args(["validate", "--id", "bad"]))
        self.assertFalse(bad_res["ok"])
        self.assertFalse(bad_res["valid"])
        joined = "\n".join(bad_res["errors"])
        self.assertIn("sensitive/secret path", joined)
        self.assertIn("invalid format", joined)
        self.assertIn("invalid hex brandColor", joined)
        self.assertIn("greater than min", joined)
        self.assertIn("step must be a positive number", joined)
        self.assertIn("invalid control", joined)
        self.assertIn("requires a non-empty 'options' list", joined)
        self.assertIn("invalid defaultSource", joined)
        import contextlib, io
        with contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(eng.main(["validate", "--id", "bad"]), 1)

    def test_agent_prompt_discover_and_analyze_modes(self) -> None:
        cfg = self.root / "starship.toml"
        cfg.write_text("add_newline = false\n", encoding="utf-8")

        disc = eng.cmd_agent_prompt(eng.build_parser().parse_args(["agent-prompt", "--mode", "discover"]))
        self.assertTrue(disc["ok"])
        self.assertEqual(disc["command"][:3], ["omarchy", "agent", "prompt"])
        self.assertIn("SKILL.md", disc["prompt"])
        self.assertIn("validate --dry-run", disc["prompt"])

        ana = eng.cmd_agent_prompt(eng.build_parser().parse_args(["agent-prompt", "--mode", "analyze", "--path", str(cfg)]))
        self.assertTrue(ana["ok"])
        self.assertEqual(ana["mode"], "analyze")
        self.assertIn("starship.toml", ana["prompt"])

        with self.assertRaises(ValueError):
            eng.cmd_agent_prompt(eng.build_parser().parse_args(["agent-prompt", "--mode", "analyze", "--path", "~/.ssh/config"]))


if __name__ == "__main__":
    unittest.main()
