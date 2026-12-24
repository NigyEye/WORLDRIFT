"""Prepare and install the verified authored-valley place without rewriting Studio assets."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import sys
import uuid
from xml.sax.saxutils import escape

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from install_verified_lifecycle_sources import ET, fingerprint, nodes, xml_spans

CLIENT = ROOT / "src/client"
QA = ROOT / "qa/runtime/lobby_relief"
OWNER = ("StarterPlayer", "StarterPlayerScripts")
VALLEY = OWNER + ("RiparianValley",)
LOBBY = OWNER + ("LobbyScene",)


def digest(raw):
    return hashlib.sha256(raw).hexdigest()


def generate_sources():
    data = CLIENT / "RiparianValley/Data"
    data.mkdir(parents=True, exist_ok=True)
    names = []
    for path in sorted((QA / "pbr_pilot").glob("*.luau")):
        source = path.read_text("utf-8")
        if path.stem == "Layout":
            (data / path.name).write_text(source, encoding="utf-8")
            continue
        chunks = re.findall(r'"([A-Za-z0-9+/=]+)"', source)
        assert chunks and all(len(chunk) <= 40_000 for chunk in chunks)
        names.append(path.stem)
        if len(chunks) == 1:
            (data / path.name).write_text(f'return "{chunks[0]}"\n', encoding="ascii")
            continue
        dependencies = []
        for i, chunk in enumerate(chunks, 1):
            name = f"{path.stem}_{i:02d}"
            dependencies.append(f'\trequire(script.Parent:WaitForChild("{name}", 10)),')
            (data / f"{name}.luau").write_text(f'return "{chunk}"\n', encoding="ascii")
        (data / path.name).write_text("return table.concat({\n" + "\n".join(dependencies) + "\n})\n", encoding="ascii")
    index = "\n".join(f"\t{name} = true," for name in names)
    (data / "PayloadIndex.luau").write_text("return {\n" + index + "\n}\n", encoding="ascii")


def make_tree(path, parent=VALLEY[:-1]):
    name = path.name if path.is_dir() else path.stem
    key = parent + (name,)
    class_name = "Folder" if path.is_dir() else "ModuleScript"
    referent = "RBX" + uuid.uuid5(uuid.NAMESPACE_URL, "CombatCore/" + "/".join(key)).hex.upper()
    item = ET.Element("Item", {"class": class_name, "referent": referent})
    props = ET.SubElement(item, "Properties")
    ET.SubElement(props, "string", {"name": "Name"}).text = name
    if path.is_dir():
        for child in sorted(path.iterdir()):
            if child.is_dir() or child.suffix == ".luau":
                item.append(make_tree(child, key))
    else:
        source = path.read_text("utf-8")
        assert len(source.encode("utf-8")) < 100_000
        ET.SubElement(props, "ProtectedString", {"name": "Source"}).text = source
    return item


def patch(raw):
    old = ET.fromstring(raw)
    index = nodes(old)
    spans = xml_spans(raw)
    previous_valley = spans.get(VALLEY)
    if previous_valley:
        start, end = previous_valley["start"], previous_valley["close"] + len(b"</Item>")
    else:
        start = end = spans[OWNER]["close"]
    a, b = spans[LOBBY]["source"]
    assert a < b < start
    source = (CLIENT / "LobbyScene.luau").read_text("utf-8")
    folder = ET.tostring(make_tree(CLIENT / "RiparianValley"), encoding="utf-8")
    out = raw[:a] + escape(source).encode("utf-8") + raw[b:start] + folder + raw[end:]
    final = ET.fromstring(out)
    result = nodes(final)
    assert fingerprint(old, [VALLEY] if previous_valley else []) == fingerprint(final, [VALLEY])
    field = "Properties/ProtectedString[@name='Source']"
    assert result[LOBBY].findtext(field) == source
    for key, item in index.items():
        if key != LOBBY and key[:len(VALLEY)] != VALLEY:
            assert item.findtext(field) == result[key].findtext(field), key
    referents = [item.get("referent") for item in final.iter("Item") if item.get("referent")]
    assert len(set(referents)) == len(referents)
    return out, len(result) - len(index)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--apply", action="store_true")
    args = parser.parse_args()
    canonical = ROOT / "CombatCore.rbxlx"
    review = QA / "RiparianImportQA.rbxlx"
    raw = canonical.read_bytes()
    if not args.apply:
        assert not Path(str(review) + ".lock").exists()
        generate_sources()
    out, added = patch(raw)
    report = {"canonical_before": digest(raw), "candidate": digest(out), "added": added}
    if args.apply:
        assert review.read_bytes() == out
        assert not Path(str(canonical) + ".lock").exists()
        backup = ROOT / "qa/backups" / f"CombatCore.{digest(raw)[:12]}.rbxlx.bak"
        backup.parent.mkdir(exist_ok=True)
        if backup.exists():
            assert backup.read_bytes() == raw
        else:
            backup.write_bytes(raw)
        pending = canonical.with_suffix(".rbxlx.pending")
        with pending.open("xb") as file:
            file.write(out)
        try:
            assert canonical.read_bytes() == raw and not Path(str(canonical) + ".lock").exists()
            os.replace(pending, canonical)
        finally:
            pending.unlink(missing_ok=True)
        report["backup"] = str(backup)
    else:
        review.write_bytes(out)
    print(json.dumps(report))


if __name__ == "__main__":
    main()
