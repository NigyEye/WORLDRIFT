#!/usr/bin/env python3
"""Package the Studio-authored place or build a separate source-only place."""
from __future__ import annotations

import argparse
from pathlib import Path
import tempfile
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
CANONICAL_PLACE = ROOT / "CombatCore.rbxlx"
RELEASE_PLACE = ROOT / "qa" / "build" / "CombatCore.release.rbxlx"
SRC = ROOT / "src"
if not (SRC / "shared").is_dir() and (SRC / "src" / "shared").is_dir():
    SRC = SRC / "src"

TEST_FILES = {"Tests.server.luau", "Tests2.server.luau", "DevMatch.server.luau"}
SOURCE_PATHS = {
    "shared": ("ReplicatedStorage", "Shared"),
    "server": ("ServerScriptService", "Combat"),
    "client": ("StarterPlayer", "StarterPlayerScripts"),
}
RELEASE_EXCLUSIONS = {
    *(("ServerScriptService", "Combat", name.split(".")[0]) for name in TEST_FILES),
    ("ServerStorage", "CombatCorePrototypes"),
    ("ServerStorage", "SakuraBranch_Candidate_106731221944301"),
}


def source_identity(path: Path) -> tuple[str, str]:
    cls = "LocalScript" if ".client." in path.name else "Script" if ".server." in path.name else "ModuleScript"
    return path.name.split(".")[0], cls


def validate_embedded_sources(inventory: dict[tuple[str, ...], ET.Element]) -> None:
    problems = []
    for folder, studio_path in SOURCE_PATHS.items():
        source_root = SRC / folder
        if not source_root.is_dir():
            raise ValueError(f"Missing source directory: {source_root}")
        for path in sorted(source_root.rglob("*")):
            if not path.is_file() or path.suffix.lower() not in {".lua", ".luau"}:
                continue
            name, cls = source_identity(path)
            key = (*studio_path, *path.relative_to(source_root).parts[:-1], name)
            if key in RELEASE_EXCLUSIONS:
                continue
            item = inventory.get(key)
            location = "/".join(key)
            if item is None:
                problems.append(f"missing {location}")
                continue
            if item.get("class") != cls:
                problems.append(f"expected {cls} at {location}")
                continue
            embedded = item.find("Properties/ProtectedString[@name='Source']")
            source = path.read_text(encoding="utf-8-sig")
            if embedded is None or (embedded.text or "").rstrip("\n") != source.rstrip("\n"):
                problems.append(f"source differs at {location}")
    if problems:
        raise ValueError("Sync CombatCore.rbxlx with src before packaging:\n  " + "\n  ".join(problems))


def ensure_distinct_output(place: Path, output: Path) -> None:
    if output.resolve() in {place.resolve(), CANONICAL_PLACE.resolve()}:
        raise ValueError("Build output must differ from the source and canonical places")


def validate_references(root: ET.Element) -> None:
    referents = set()
    for item in root.iter("Item"):
        referent = item.get("referent")
        if referent is None:
            continue
        if referent in referents:
            raise ValueError(f"Duplicate Item referent: {referent}")
        referents.add(referent)
    for reference in root.iter("Ref"):
        if reference.text not in {None, "null", "nil"} and reference.text not in referents:
            raise ValueError(f"Dangling Ref {reference.get('name')}: {reference.text}")
    strings = {entry.get("md5") for entry in root.findall("SharedStrings/SharedString")}
    for reference in root.iter("SharedString"):
        if reference.get("name") and reference.text not in strings:
            raise ValueError(f"Missing SharedString {reference.get('name')}: {reference.text}")


def build_release_from_place(place: Path, output: Path) -> Path:
    """Strip known development objects while preserving Studio-authored bytes."""
    from install_verified_lifecycle_sources import nodes, xml_spans

    ensure_distinct_output(place, output)
    raw = place.read_bytes()
    root = ET.fromstring(raw)
    if root.tag != "roblox":
        raise ValueError("Expected a Roblox XML place")
    inventory = nodes(root)
    if ("ServerScriptService", "Combat") not in inventory:
        raise ValueError("Expected the CombatCore server tree")
    cuts = []
    for path, span in xml_spans(raw).items():
        if path in RELEASE_EXCLUSIONS:
            end = span["close"]
            if raw[end:end + 7] != b"</Item>":
                raise ValueError(f"Expected closing Item tag for {path}")
            cuts.append((span["start"], end + 7))
    for start, end in sorted(cuts, reverse=True):
        raw = raw[:start] + raw[end:]
    release = ET.fromstring(raw)
    retained = nodes(release)
    expected = {key for key in inventory if not any(key[:len(path)] == path for path in RELEASE_EXCLUSIONS)}
    if retained.keys() != expected:
        raise ValueError("Unexpected change to the place tree")
    validate_references(release)
    if place.resolve() == CANONICAL_PLACE.resolve():
        validate_embedded_sources(retained)
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=output.parent, suffix=".rbxlx.pending", delete=False) as handle:
        temporary = Path(handle.name)
    try:
        temporary.write_bytes(raw)
        temporary.replace(output)
    finally:
        temporary.unlink(missing_ok=True)
    return output


def element(parent: ET.Element, class_name: str, name: str) -> ET.Element:
    item = ET.SubElement(parent, "Item", {"class": class_name})
    props = ET.SubElement(item, "Properties")
    ET.SubElement(props, "string", {"name": "Name"}).text = name
    return item


def add_source(parent: ET.Element, path: Path) -> None:
    name, cls = source_identity(path)
    item = element(parent, cls, name)
    props = item.find("Properties")
    assert props is not None
    ET.SubElement(props, "ProtectedString", {"name": "Source"}).text = path.read_text(encoding="utf-8-sig")


def add_folder(parent: ET.Element, name: str, path: Path) -> None:
    folder = element(parent, "Folder", name)
    for child in sorted(path.iterdir(), key=lambda p: (p.is_file(), p.name.lower())):
        if child.is_dir():
            add_folder(folder, child.name, child)
        elif child.suffix.lower() in {".lua", ".luau"}:
            add_source(folder, child)


def add_vector(parent: ET.Element, name: str, x: float, y: float, z: float) -> None:
    v = ET.SubElement(parent, "Vector3", {"name": name})
    for axis, value in (("X", x), ("Y", y), ("Z", z)):
        ET.SubElement(v, axis).text = str(value)


def add_cframe(parent: ET.Element, name: str, x: float, y: float, z: float) -> None:
    cf = ET.SubElement(parent, "CoordinateFrame", {"name": name})
    for axis, value in (("X", x), ("Y", y), ("Z", z)):
        ET.SubElement(cf, axis).text = str(value)
    for axis, value in zip(("R00", "R01", "R02", "R10", "R11", "R12", "R20", "R21", "R22"), (1,0,0,0,1,0,0,0,1)):
        ET.SubElement(cf, axis).text = str(value)


def add_safe_world(parent: ET.Element) -> None:
    world = element(parent, "Workspace", "Workspace")
    floor = element(world, "Part", "Baseplate")
    fp = floor.find("Properties")
    assert fp is not None
    ET.SubElement(fp, "bool", {"name": "Anchored"}).text = "true"
    ET.SubElement(fp, "bool", {"name": "CanCollide"}).text = "true"
    ET.SubElement(fp, "bool", {"name": "CanTouch"}).text = "true"
    ET.SubElement(fp, "token", {"name": "Material"}).text = "256"
    add_vector(fp, "Size", 2048, 8, 2048)
    add_vector(fp, "Position", 0, -4, 0)
    add_cframe(fp, "CFrame", 0, -4, 0)

    spawn = element(world, "SpawnLocation", "SafeSpawn")
    sp = spawn.find("Properties")
    assert sp is not None
    ET.SubElement(sp, "bool", {"name": "Anchored"}).text = "true"
    ET.SubElement(sp, "bool", {"name": "CanCollide"}).text = "true"
    ET.SubElement(sp, "bool", {"name": "Neutral"}).text = "true"
    ET.SubElement(sp, "float", {"name": "Transparency"}).text = "0"
    add_vector(sp, "Size", 32, 2, 32)
    add_vector(sp, "Position", 0, 1, 0)
    add_cframe(sp, "CFrame", 0, 1, 0)


def build(no_tests: bool, output: Path) -> Path:
    ensure_distinct_output(CANONICAL_PLACE, output)
    data = ET.Element("roblox", {
        "xmlns:xmime": "http://www.w3.org/2005/05/xmlmime",
        "xmlns:xsi": "http://www.w3.org/2001/XMLSchema-instance",
        "xsi:noNamespaceSchemaLocation": "http://www.roblox.com/roblox.xsd",
        "version": "4",
    })
    ET.SubElement(data, "External").text = "null"
    ET.SubElement(data, "External").text = "nil"
    # RBXLX stores services as top-level Items under <roblox>; a DataModel
    # wrapper is not part of the place format and makes Studio load an empty place.
    root = data

    add_safe_world(root)

    replicated = element(root, "ReplicatedStorage", "ReplicatedStorage")
    add_folder(replicated, "Shared", SRC / "shared")
    scene_assets = element(replicated, "Folder", "CombatCoreSceneAssets")
    shared_strings = {}
    for artifact_name in ("SakuraTreePBR", "ValleyDetails"):
        artifact_path = ROOT / "assets" / "environment" / (artifact_name + ".rbxmx")
        artifact_root = ET.parse(artifact_path).getroot()
        models = artifact_root.findall("Item")
        if len(models) != 1 or models[0].get("class") != "Model":
            raise ValueError(f"{artifact_name} must contain exactly one Model")
        if any(item.get("class") in {"Script", "LocalScript", "ModuleScript"}
               for item in models[0].iter("Item")):
            raise ValueError(f"{artifact_name} must contain geometry only")
        entries = {entry.get("md5"): entry for entry in artifact_root.findall("SharedStrings/SharedString")}
        for reference in models[0].iter("SharedString"):
            if reference.text not in entries:
                raise ValueError(f"{artifact_name}: missing SharedString {reference.text}")
        for digest, entry in entries.items():
            if digest in shared_strings and shared_strings[digest].text != entry.text:
                raise ValueError(f"Conflicting SharedString {digest}")
            shared_strings[digest] = entry
        scene_assets.append(models[0])


    server = element(root, "ServerScriptService", "ServerScriptService")
    combat = element(server, "Folder", "Combat")
    for path in sorted((SRC / "server").glob("*")):
        if not path.is_file() or path.suffix.lower() not in {".lua", ".luau"}:
            continue
        if no_tests and path.name in TEST_FILES:
            continue
        add_source(combat, path)

    starter = element(root, "StarterPlayer", "StarterPlayer")
    scripts = element(starter, "StarterPlayerScripts", "StarterPlayerScripts")
    for path in sorted((SRC / "client").glob("*")):
        if path.is_dir():
            add_folder(scripts, path.name, path)
        elif path.suffix.lower() in {".lua", ".luau"}:
            add_source(scripts, path)

    if shared_strings:
        string_table = ET.SubElement(data, "SharedStrings")
        for digest in sorted(shared_strings):
            string_table.append(shared_strings[digest])
    output.parent.mkdir(parents=True, exist_ok=True)
    ET.indent(data, space="  ")
    ET.ElementTree(data).write(output, encoding="utf-8", xml_declaration=True)
    return output


def main(argv: list[str] | None = None) -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--no-tests", action="store_true", help="omit test scripts and the development match launcher")
    parser.add_argument("--output", type=Path, help="write a review build without replacing the canonical place")
    source = parser.add_mutually_exclusive_group()
    source.add_argument("--from-place", type=Path, help="use a specific Studio-authored CombatCore XML place")
    source.add_argument("--from-sources", action="store_true", help="create a standalone place from src and model templates")
    args = parser.parse_args(argv)
    try:
        if args.from_place and (not args.no_tests or not args.output):
            parser.error("--from-place requires --no-tests and a distinct --output")
        if args.no_tests and not args.from_sources:
            print(build_release_from_place(args.from_place or CANONICAL_PLACE, args.output or RELEASE_PLACE))
            return
        if not args.output:
            parser.error("source builds require --output to a separate file")
        print(build(args.no_tests, args.output))
    except (OSError, ValueError, ET.ParseError) as error:
        parser.exit(1, f"{parser.prog}: {error}\n")


if __name__ == "__main__":
    main()
