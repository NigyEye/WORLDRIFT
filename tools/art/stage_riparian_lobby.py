"""Refresh the single local QA place with the authored-river lobby toggle."""

import hashlib
from pathlib import Path
import sys
from xml.sax.saxutils import escape

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from install_verified_lifecycle_sources import ET, nodes, xml_spans


def main():
    qa = ROOT / "qa/runtime/lobby_relief"
    target = qa / "RiparianImportQA.rbxlx"
    assert not Path(str(target) + ".lock").exists()
    canonical = (ROOT / "CombatCore.rbxlx").read_bytes()
    owner = ("StarterPlayer", "StarterPlayerScripts")
    offsets = xml_spans(canonical)
    folder = ET.Element("Item", {"class": "Folder", "referent": "RBXRiparianPbrPilotData"})
    props = ET.SubElement(folder, "Properties")
    ET.SubElement(props, "string", {"name": "Name"}).text = "RiparianPbrPilotData"
    sources = [
        Path(__file__).with_name(name + ".luau")
        for name in ("RiparianPbrPilot", "RiparianWaterPreview", "RiparianGrassWind", "RiparianGroundSampler")
    ] + sorted((qa / "pbr_pilot").glob("*.luau"))
    for path in sources:
        item = ET.SubElement(folder, "Item", {"class": "ModuleScript", "referent": "RBXRiparianPilot" + path.stem})
        props = ET.SubElement(item, "Properties")
        ET.SubElement(props, "string", {"name": "Name"}).text = path.stem
        ET.SubElement(props, "ProtectedString", {"name": "Source"}).text = path.read_text("utf-8")

    scene_path = (*owner, "LobbyScene")
    scene = nodes(ET.fromstring(canonical))[scene_path].findtext("Properties/ProtectedString[@name='Source']")
    start = scene.index("\tlocal groundAt = require(script.Parent.ModeledValley)")
    end = scene.index("\n\n\t-- Twilight sky dome", start)
    previous = scene[start:end]
    legacy = previous[:previous.index("\n\tlocal ferns")]
    legacy = legacy.replace("local groundAt =", "groundAt =", 1)
    stage = '''	local groundAt
	local riparian
	if RunService:IsStudio() and Workspace:GetAttribute("PreviewAuthoredRiparian") then
		local ok, group, roots, _, sampleHeight = pcall(function()
			local pilot = require(script.Parent:WaitForChild("RiparianPbrPilotData"):WaitForChild("RiparianPbrPilot"))
			return pilot.build(model, ORIGIN)
		end)
		if ok then
			riparian, groundAt = group, sampleHeight
			riparian:SetAttribute("SupportedClumps", roots.supported)
			riparian:SetAttribute("MaxBurialError", roots.maxError)
		else
			warn("[RiparianPreview] using the original landscape:", group)
		end
	end
	if not riparian then
''' + "\n".join("\t" + line for line in legacy.splitlines()) + '''
	end
	local ferns = require(script.Parent.ValleyDetails).build(model, terrain, ORIGIN, riparian and {} or smoothRiver, groundAt) or {}'''
    scene = scene[:start] + stage + scene[end:]
    hook = "\tswitchLighting = function(inLobby)\n"
    assert scene.count(hook) == 1
    scene = scene.replace(hook, hook + '\t\tif riparian then riparian:SetAttribute("SceneryPaused", not inLobby) end\n')
    offset = offsets[owner]["close"]
    a, b = offsets[scene_path]["source"]
    out = canonical[:offset] + ET.tostring(folder, encoding="utf-8") + canonical[offset:]
    assert b < offset
    out = out[:a] + escape(scene).encode("utf-8") + out[b:]
    result = nodes(ET.fromstring(out))
    assert result[scene_path].findtext("Properties/ProtectedString[@name='Source']") == scene
    assert all((*owner, "RiparianPbrPilotData", path.stem) in result for path in sources)
    target.write_bytes(out)
    print(hashlib.sha256(out).hexdigest())


if __name__ == "__main__":
    main()
