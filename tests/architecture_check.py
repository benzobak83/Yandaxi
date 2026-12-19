"""Check the QA runner itself, without launching a game or invoking Zig."""
import contextlib
import io
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "project"))
import check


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
