"""Check the QA runner itself, without launching a game or invoking Zig."""
import contextlib
import io
import json
import re
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "project"))
import check
import live


class Architecture(unittest.TestCase):
    def test_imports_independent_of_package_list(self):
        manifest = check.manifest()
        files = set(manifest["FILES"])
        check.dependencies(files)
        files.remove("scripts/lib/yandaxi_city.luau")
        with self.assertRaisesRegex(ValueError, "yandaxi.luau -> .*yandaxi_city.luau"):
            check.dependencies(files)

    def test_nested_and_computed_imports(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "scripts/lib").mkdir(parents=True)
            (root / "scripts/yandaxi.luau").write_text('require("yandaxi_game")')
            game = root / "scripts/lib/yandaxi_game.luau"
            files = {"scripts/yandaxi.luau", "scripts/lib/yandaxi_game.luau"}
            game.write_text('require("yandaxi_child")')
            with self.assertRaisesRegex(ValueError, "game.luau -> .*child.luau"):
                check.dependencies(files, root)
            game.write_text("require(name)")
            with self.assertRaisesRegex(ValueError, "literal"):
                check.dependencies(files, root)

    def test_entry_boots_with_only_shipped_modules(self):
        # Luau CLI resolves relative paths. Supply VISE's two built-ins and run
        # the actual entry, registration tick and teardown in a disposable tree.
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "scripts/lib").mkdir(parents=True)
            for name in check.manifest()["FILES"]:
                if not name.endswith(".luau"):
                    continue
                source = (check.ROOT / name).read_text("utf8")

                def relative(match):
                    module = match[1]
                    if module in ("game_ui", "phone_app"):
                        return "builtin"
                    prefix = "./lib/" if name == "scripts/yandaxi.luau" else "./"
                    return f'require("{prefix}{module}")'

                source = check.IMPORT.sub(relative, source)
                if name == "scripts/yandaxi.luau":
                    fixture = (check.ROOT / "tests/boot.luau").read_text("utf8")
                    (root / "scripts/boot.luau").write_text(fixture, "utf8")
                    source = 'require("./boot")(function(vise, builtin)\n' + source + '\nend)\n'
                (root / name).write_text(source, "utf8")
            output = check.command(check.tool("luau"), root / "scripts/yandaxi.luau")
            self.assertIn("PASS registration", output)

    def test_world_bindings_match_disposable_game(self):
        for name in ("scripts/yandaxi.luau", "tests/game.luau"):
            text = (check.ROOT / name).read_text("utf8").replace("../scripts/lib/", "")
            start = text.index('require("yandaxi_game")')
            binding = text[start:text.index("})", start)+2]
            assignments = re.findall(r'(\w+)\s*=\s*require\("yandaxi_(\w+)"\)', binding)
            self.assertCountEqual(assignments, [(part, part) for part in live.GAME_PARTS], name)

    def test_failed_luau_result_survives_sprite_check(self):
        def simulate(name):
            if name == "city_ui":
                raise ValueError("fixture failure")
            return "1 group"

        with tempfile.TemporaryDirectory() as tmp, patch.object(check, "ROOT", Path(tmp)), \
                patch.object(check, "suite", simulate), patch.object(check, "command", return_value="OK"), \
                patch.object(check, "validate_sources", return_value="OK"), \
                patch.object(sys, "argv", ["check.py", "--record"]), contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(check.main(), 1)
            results = json.loads((Path(tmp) / "local-only/checks.jsonl").read_text("utf8"))["checks"]
            self.assertEqual(results["city_ui"]["status"], "FAIL")
            self.assertEqual(results["city_ui.sprites"]["status"], "PASS")


if __name__ == "__main__":
    unittest.main()
