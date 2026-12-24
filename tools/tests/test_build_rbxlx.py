"""Release artifact regressions: embedded geometry, references and exact source."""
import importlib.util
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("place_builder", ROOT / "tools/build_rbxlx.py")
builder = importlib.util.module_from_spec(spec)
spec.loader.exec_module(builder)

def name(item):
    value = item.find("Properties/string[@name='Name']")
    return value.text if value is not None else None

class BuildTests(unittest.TestCase):
    def test_source_build_embeds_resolved_geometry_and_current_sources(self):
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory) / "release.rbxlx"
            builder.build(True, output)
            root = ET.parse(output).getroot()
            items = list(root.iter("Item"))
            self.assertFalse(any(name(i) in {"Tests", "Tests2"} for i in items))
            template = next(i for i in items if name(i) == "SakuraTreePBR")
            self.assertEqual(sum(i.get("class") == "MeshPart" for i in template.iter("Item")), 2)
            self.assertFalse(any(i.get("class") in {"Script", "LocalScript", "ModuleScript"} for i in template.iter("Item")))
            valley = next(i for i in items if name(i) == "ValleyDetails" and i.get("class") == "Model")
            self.assertEqual(len(valley.findall(".//Item[@class='MeshPart']")), 14)
            self.assertEqual(len(valley.findall(".//Item[@class='Texture']")), 8)
            hashes = {i.get("md5") for i in root.findall("SharedStrings/SharedString")}
            self.assertTrue(hashes)
            for reference in root.iter("SharedString"):
                if reference.get("name"):
                    self.assertIn(reference.text, hashes)
            referents = [i.get("referent") for i in items if i.get("referent")]
            self.assertEqual(len(referents), len(set(referents)))
            for reference in root.iter("Ref"):
                if reference.text not in {None, "null", "nil"}:
                    self.assertIn(reference.text, referents)
            for folder, filename, instance in [
                ("client", "LobbyScene.luau", "LobbyScene"),
                ("client", "Lobby.client.luau", "Lobby"),
                ("client", "BattleCamera.luau", "BattleCamera"),
                ("client", "UltimateCamera.luau", "UltimateCamera"),
                ("client", "RiverLandscape.luau", "RiverLandscape"),
                ("shared", "HeroAnimationBindings.luau", "HeroAnimationBindings"),
                ("shared", "ImportedHeroRig.luau", "ImportedHeroRig"),
                ("shared", "HeroVisual.luau", "HeroVisual"),
                ("server", "WorldSetup.server.luau", "WorldSetup"),
                ("server", "ProfileStore.luau", "ProfileStore"),
                ("server", "Matchmaking.server.luau", "Matchmaking"),
            ]:
                script = next(i for i in items if name(i) == instance)
                self.assertEqual(script.find("Properties/ProtectedString[@name='Source']").text, (ROOT / "src" / folder / filename).read_text(encoding="utf-8-sig"))
            self.assertFalse(any("Unreviewed" in (name(i) or "") or "Candidate" in (name(i) or "") for i in items))

            scripts = next(item for item in items if item.get("class") == "StarterPlayerScripts")
            data = next(item for item in scripts.findall("Item") if name(item) == "SakuraData")
            chunks = {name(item): item.findtext("Properties/ProtectedString[@name='Source']")
                      for item in data.findall("Item[@class='ModuleScript']")}
            expected = {path.stem: path.read_text(encoding="utf-8-sig")
                        for path in (ROOT / "src/client/SakuraData").glob("*.luau")}
            self.assertTrue(expected)
            self.assertEqual(chunks, expected)

    def test_development_build_keeps_both_test_scripts(self):
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory) / "development.rbxlx"
            builder.build(False, output)
            names = {name(i) for i in ET.parse(output).getroot().iter("Item")}
            self.assertTrue({"Tests", "Tests2"}.issubset(names))

    def test_release_cli_uses_studio_authored_place(self):
        canonical = ROOT / "CombatCore.rbxlx"
        original = canonical.read_bytes()
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory) / "release.rbxlx"
            subprocess.run(
                [sys.executable, str(ROOT / "tools/build_rbxlx.py"), "--no-tests", "--output", str(output)],
                check=True, capture_output=True,
            )
            root = ET.parse(output).getroot()
            items = list(root.iter("Item"))
            names = {name(item) for item in items}
            self.assertTrue({"CombatCoreSceneAssets", "SakuraTreePBR", "ValleyDetails", "SafeSpawn"}.issubset(names))
            self.assertFalse({"Tests", "Tests2", "DevMatch", "CombatCorePrototypes"} & names)
            self.assertEqual(root.findtext(".//Item[@class='Terrain']/Properties/string[@name='Name']"), "Terrain")
            self.assertEqual(canonical.read_bytes(), original)
            builder.validate_references(root)

    def test_release_refuses_to_cut_a_referenced_test_object(self):
        with tempfile.TemporaryDirectory() as directory:
            place = Path(directory) / "input.rbxlx"
            output = Path(directory) / "release.rbxlx"
            place.write_text("""
<roblox version="4">
  <Item class="ServerScriptService" referent="service">
    <Properties><string name="Name">ServerScriptService</string></Properties>
    <Item class="Folder" referent="combat">
      <Properties><string name="Name">Combat</string><Ref name="ExampleRef">test</Ref></Properties>
      <Item class="Script" referent="test">
        <Properties><string name="Name">Tests</string></Properties>
      </Item>
    </Item>
  </Item>
</roblox>
""", encoding="utf-8")
            previous = b"previous build contents"
            output.write_bytes(previous)
            result = subprocess.run(
                [sys.executable, str(ROOT / "tools/build_rbxlx.py"), "--no-tests",
                 "--from-place", str(place), "--output", str(output)],
                capture_output=True, text=True,
            )
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("Dangling Ref ExampleRef: test", result.stderr)
            self.assertEqual(output.read_bytes(), previous)

    def test_canonical_release_rejects_stale_runtime_source(self):
        sys.path.insert(0, str(ROOT / "tools"))
        self.addCleanup(sys.path.remove, str(ROOT / "tools"))
        with tempfile.TemporaryDirectory() as directory:
            project = Path(directory)
            source = project / "src"
            for folder in builder.SOURCE_PATHS:
                (source / folder).mkdir(parents=True)
            world_setup = source / "server/WorldSetup.server.luau"
            world_setup.write_text('print("current")\n', encoding="utf-8")
            (source / "server/Tests.server.luau").write_text("-- development only\n", encoding="utf-8")
            place = project / "CombatCore.rbxlx"
            output = project / "release.rbxlx"
            previous = b"previous build contents"
            output.write_bytes(previous)
            root = ET.Element("roblox")
            service = builder.element(root, "ServerScriptService", "ServerScriptService")
            combat = builder.element(service, "Folder", "Combat")
            script = builder.element(combat, "Script", "WorldSetup")
            embedded = ET.SubElement(script.find("Properties"), "ProtectedString", {"name": "Source"})
            embedded.text = 'print("old")'
            ET.ElementTree(root).write(place, encoding="utf-8")

            with patch.object(builder, "CANONICAL_PLACE", place), patch.object(builder, "SRC", source):
                with self.assertRaisesRegex(ValueError, "source differs at ServerScriptService/Combat/WorldSetup"):
                    builder.build_release_from_place(place, output)
                self.assertEqual(output.read_bytes(), previous)

                embedded.text = 'print("current")'
                ET.ElementTree(root).write(place, encoding="utf-8")
                builder.build_release_from_place(place, output)
                self.assertEqual(output.read_bytes(), place.read_bytes())

if __name__ == "__main__":
    unittest.main()
