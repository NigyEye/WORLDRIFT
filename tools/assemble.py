"""Build an isolated QA27 D place from the read-only A copy and the current D/src.

    python -B tools/assemble.py --output Trial.rbxlx

The intermediate FoundryQA27.rbxlx includes the test scripts. The output
is a release with the project's usual exclusions. No Studio or network calls.
"""
import argparse
import base64
import json
import math
from pathlib import Path
import re
import struct
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET

import numpy as np
import zstandard

import build_rbxlx as build
from install_verified_lifecycle_sources import nodes
import sync_place_sources as sync


D = Path(__file__).resolve().parents[1]
BASE = D / "studio" / "FoundryQA27.baseline.rbxlx"
SHA = "9d79b5409405003e81300c48d5d035dc73b3ce4e5f9a99fc4d921168d2cc5e41"
STAGE = D / "FoundryQA27.rbxlx"
CLIENT = build.SOURCE_PATHS["client"]


def check(ok, reason):
    if not ok:
        raise ValueError(reason)


def stable_ids(raw, added):
    # sync.plan assigns fresh referents for new modules. Derive the new IDs
    # from their paths so re-running the same build is byte-reproducible.
    # Never reserialize the authored place or renumber existing objects.
    index = nodes(ET.fromstring(raw))
    ids = {}
    for path in added:
        old = index[tuple(path.split("/"))].get("referent")
        check(old and raw.count(old.encode()) == 1, f"Unexpected references to {path}")
        ids[old.encode()] = ("RBX" + sync.sha(("QA27-D/" + path).encode())[:32].upper()).encode()
    if not ids:
        return raw
    return re.sub(b"|".join(map(re.escape, ids)), lambda m: ids[m[0]], raw)


def validate_kit(index, kit):
    def script(name):
        obj = index[CLIENT + (name,)]
        check(obj.get("class") == "ModuleScript", f"Not a module: {name}")
        return obj.findtext(sync.SOURCE)

    stats = json.loads((D / "art" / "atmosphere" / kit / "metrics.json").read_text(encoding="utf-8"))
    pairs = re.findall(r'\{"([^"]+)","([^"]+)",Enum\.Material\.', script(kit + "Data"))
    entries = stats["entries"]
    check(pairs and pairs == [(e["layer"], e["file"]) for e in entries], f"Stale {kit} manifest")
    keys = [name for _, name in pairs]
    packed = {k[-1] for k in index if k[:-1] == CLIENT and k[-1].startswith(kit + "Shard")}
    check(len(set(keys)) == len(keys) == stats["layers"] and set(keys) == packed, f"Shard mismatch: {kit}")
    tris = chars = 0
    decoder = zstandard.ZstdDecompressor()
    for row in entries:
        name = row["file"]
        match = re.search(r'\breturn\s+"([A-Za-z0-9+/=]+)"\s*$', script(name))
        check(match and len(match[1]) == row["chars"], f"Missing or incomplete {name}")
        packet = decoder.decompress(base64.b64decode(match[1], validate=True))
        nv, nt, x, y, z, step = struct.unpack_from("<HHffff", packet)
        check((nv, nt) == (row["vertices"], row["triangles"]) and 0 < nt <= 19000, name)
        check(all(map(math.isfinite, (x, y, z, step))) and step > 0, f"Invalid transform {name}")
        check(len(packet) == 20 + 12 * nv + 6 * nt, f"Invalid packet size {name}")
        vertices = np.frombuffer(packet, "<i2", count=nv * 6, offset=20).reshape(nv, 6)[:, :3]
        faces = np.frombuffer(packet, "<u2", offset=20 + 12 * nv).reshape(nt, 3)
        check(faces.max() < nv, f"Index out of bounds {name}")
        a, b, c = vertices.astype(np.int64)[faces.T]
        check(np.any(np.cross(b - a, c - a), axis=1).all(), f"Zero-area triangle {name}")
        tris += nt
        chars += len(match[1])
    check((tris, chars) == (stats["triangles"], stats["encoded"]), f"Invalid totals {kit}")
    return {"shards": len(keys), "triangles": tris, "encoded": chars}


def verify(raw, sources, excluded):
    root = ET.fromstring(raw)
    build.validate_references(root)
    index = nodes(root)
    build.validate_embedded_sources(index)
    scripts = {k for k, item in index.items() if item.find(sync.SOURCE) is not None}
    expected = sources.keys() - excluded
    check(scripts == expected, f"Unexpected source paths: {scripts ^ expected}")
    for k in expected:
        cls, code = sources[k]
        check(index[k].get("class") == cls and
              (index[k].findtext(sync.SOURCE) or "").rstrip("\n") == code.rstrip("\n"), f"Mismatch at {k}")
    return index


def writable_target(path):
    check(path.resolve().parent == D and not path.is_symlink(), f"Not a local output: {path}")
    check(not Path(str(path) + ".lock").exists(), f"Open in Studio: {path.name}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", required=True, help="Local .rbxlx name in D")
    parser.add_argument("--replace", action="store_true", help="Replace the named D release if it exists")
    args = parser.parse_args()
    output = D / args.output
    check(output.suffix.lower() == ".rbxlx" and output.name == args.output, "Provide one .rbxlx filename")
    check(output not in (STAGE, build.CANONICAL_PLACE), "Release must have a distinct name")
    writable_target(output)
    writable_target(STAGE)
    check(not output.exists() or args.replace, "Choose another output name or use --replace")
    base = BASE.read_bytes()
    check(sync.sha(base) == SHA, f"Unexpected baseline: {BASE}")
    sources = sync.sources()
    staged, report = sync.plan(base)
    check(not report["relocated"], "Unexpected source relocation")
    staged = stable_ids(staged, report["added"])
    inventory = verify(staged, sources, set())
    keep = {k for k in inventory if not any(k[:len(p)] == p for p in build.RELEASE_EXCLUSIONS)}
    del inventory
    # Only verified artifacts leave the staging directory. In particular,
    # an incomplete parallel art export cannot overwrite the previous build.
    with tempfile.TemporaryDirectory(dir=D, prefix="qa27_build_") as folder:
        work = Path(folder)
        source = work / STAGE.name
        final = work / output.name
        source.write_bytes(staged)
        subprocess.run([sys.executable, "-B", str(D / "tools" / "build_rbxlx.py"),
                        "--no-tests", "--from-place", source.name, "--output", final.name],
                       check=True, cwd=work)
        release = final.read_bytes()
        index = verify(release, sources, build.RELEASE_EXCLUSIONS)
        check(index.keys() == keep, "Unexpected difference in release tree")
        kits = {k: validate_kit(index, k) for k in ("Underforge", "ArmoryChase")}
        check(sync.sources() == sources, "Source tree changed during assembly. Repeat the command.")
        check(sync.sha(BASE.read_bytes()) == SHA, "Baseline changed during assembly")
        writable_target(output)
        writable_target(STAGE)
        if not STAGE.exists() or STAGE.read_bytes() != staged:
            source.replace(STAGE)
        final.replace(output)
    check(STAGE.read_bytes() == staged and output.read_bytes() == release, "Post-write mismatch")
    print(json.dumps(dict(output=str(output), sha256=sync.sha(release), base=SHA, staged=sync.sha(staged),
                          input_sources=len(sources), release_sources=len(sources.keys()-build.RELEASE_EXCLUSIONS),
                          new=len(report["added"]), changed=len(report["changed"]), items=len(index),
                          references="verified", authored_scene_preserved=report["non_source_xml_preserved"],
                          kits=kits), indent=2))


if __name__ == "__main__":
    main()
