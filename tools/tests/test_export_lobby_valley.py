"""Regression tests for staging exports of the lobby-valley converter."""
import importlib.util
import json
from pathlib import Path
import sys
import tempfile
import types
import unittest
from unittest.mock import patch


ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("lobby_valley_exporter", ROOT / "tools/art/export_lobby_valley.py")
exporter = importlib.util.module_from_spec(spec)


class _NoopZstdCompressor:
    """The test validates routing, not the external compressor package."""
    def __init__(self, level):
        self.level = level

    def compress(self, data):
        return bytes(data)


zstandard_stub = types.ModuleType("zstandard")
zstandard_stub.ZstdCompressor = _NoopZstdCompressor
spec.loader.exec_module(exporter)


class LobbyValleyExportTests(unittest.TestCase):
    def test_staging_export_uses_all_overrides_and_leaves_default_destination_alone(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            staging = root / "scanned-valley"
            default_data = root / "checked-in-valley-data"
            sentinel = default_data / "keep.txt"
            default_data.mkdir()
            sentinel.write_text("unchanged", encoding="utf-8")
            blend = root / "candidate.blend"
            builder = root / "candidate_builder.py"

            def fake_blender(command, check):
                self.assertTrue(check)
                self.assertEqual(command[0], "fake-blender")
                self.assertEqual(command[command.index("--python") + 1], str(builder))
                separator = command.index("--")
                self.assertEqual(command[separator + 1], str(blend))
                Path(command[separator + 2]).write_text(json.dumps({
                    "palette": [[1, 2, 3]],
                    "placements": [[1, 2, 3, 4, 5, 6, 7, 8]],
                    "sections": {
                        "StagingSection": {
                            "vertices": [[0, 0, 0], [1, 0, 0], [0, 1, 0]],
                            "faces": [[0, 1, 2, 0]],
                        }
                    },
                }), encoding="utf-8")

            with patch.dict(sys.modules, {"zstandard": zstandard_stub}), patch.object(exporter, "DATA", default_data), patch.object(exporter.subprocess, "run", side_effect=fake_blender):
                exporter.export("fake-blender", output_dir=staging, blend_path=blend, builder=builder)

            self.assertEqual(sentinel.read_text(encoding="utf-8"), "unchanged")
            self.assertEqual(sorted(path.name for path in staging.iterdir()),
                             ["Geometry.luau", "Placements.luau", "StagingSection1.luau"])
            self.assertIn('require(data["StagingSection1"])', (staging / "Geometry.luau").read_text(encoding="utf-8"))

    def test_cli_preserves_positional_blender_and_accepts_staging_options(self):
        defaults = exporter.build_parser().parse_args(["blender.exe"])
        self.assertEqual(defaults.output_dir, exporter.DATA)
        self.assertEqual(defaults.blend_path, exporter.BLEND)
        self.assertEqual(defaults.builder, exporter.BUILDER)

        args = exporter.build_parser().parse_args([
            "blender.exe", "--output-dir", "stage", "--blend-path", "scene.blend", "--builder", "builder.py",
        ])
        self.assertEqual(args.blender, Path("blender.exe"))
        self.assertEqual(args.output_dir, Path("stage"))
        self.assertEqual(args.blend_path, Path("scene.blend"))
        self.assertEqual(args.builder, Path("builder.py"))


if __name__ == "__main__":
    unittest.main()
