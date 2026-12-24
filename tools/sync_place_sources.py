"""Sync embedded scripts to src after Studio tests. Preserve authored scene bytes.
Dry run by default. Write only with --apply <original-sha256> on a closed file.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import uuid
from xml.etree import ElementTree as ET
from xml.sax.saxutils import escape

from build_rbxlx import (CANONICAL_PLACE, SRC, SOURCE_PATHS, source_identity,
                         validate_embedded_sources, validate_references)
from install_verified_lifecycle_sources import nodes, xml_spans, fingerprint

SOURCE = "Properties/ProtectedString[@name='Source']"


def sha(data):
    return hashlib.sha256(data).hexdigest()


def sources():
    out = {}
    for kind, prefix in SOURCE_PATHS.items():
        base = SRC / kind
        for path in sorted(base.rglob("*")):
            if path.suffix not in (".lua", ".luau"):
                continue
            name, cls = source_identity(path)
            key = prefix + path.relative_to(base).parts[:-1] + (name,)
            if key in out:
                raise ValueError(f"duplicate {key}")
            out[key] = (cls, path.read_text(encoding="utf-8-sig"))
    return out


def plan(raw):
    root = ET.fromstring(raw)
    items = nodes(root)
    spans = xml_spans(raw)
    desired = sources()
    edits, added, retired, changed = [], [], [], []
    server, client = SOURCE_PATHS["server"], SOURCE_PATHS["client"]
    # The former server-only surface builder and its tiles now belong to the viewer.
    # Retain referents for moved modules; do not prune any unrelated Studio objects.
    moved = {}
    for key, obj in items.items():
        if key[:-1] != server or key in desired:
            continue
        name = key[-1]
        if name.startswith("FoundryTile") or name in {"FoundryFinishData", "FoundryFinishes"}:
            dest = client + (name,)
            if dest not in desired or dest in items or obj.get("class") != "ModuleScript" or obj.findall("Item"):
                raise ValueError(f"ambiguous finish module {name}")
            moved[dest] = key
            retired.append(key)
            rec = spans[key]
            end = rec["close"] + len(b"</Item>")
            while raw[end:end+1].isspace():
                end += 1
            edits.append((rec["start"], end, b""))
    for key, (cls, code) in desired.items():
        obj = items.get(key)
        if obj is not None:
            if obj.get("class") != cls or obj.find(SOURCE) is None:
                raise ValueError(f"script class or source mismatch {key}")
            if (obj.findtext(SOURCE) or "").rstrip("\n") == code.rstrip("\n"):
                continue
            start, end = spans[key]["source"]
            if start > end:
                raise ValueError(f"self-closing source is unsupported {key}")
            edits.append((start, end, escape(code).encode("utf-8")))
            changed.append(key)
        else:
            if key in moved:
                obj = items[moved[key]]
                obj.find(SOURCE).text = code
            else:
                obj = ET.Element("Item", {"class": cls, "referent": "RBX" + uuid.uuid4().hex.upper()})
                props = ET.SubElement(obj, "Properties")
                ET.SubElement(props, "string", name="Name").text = key[-1]
                ET.SubElement(props, "ProtectedString", name="Source").text = code
            offset = spans[key[:-1]]["close"]
            edits.append((offset, offset, ET.tostring(obj, encoding="utf-8")))
            added.append(key)
    parts = []
    pos = 0
    for start, end, text in sorted(edits, key=lambda x: x[0]):
        if start < pos:
            raise ValueError("overlapping edits")
        parts.extend((raw[pos:start], text))
        pos = end
    parts.append(raw[pos:])
    patched = b"".join(parts)
    final = ET.fromstring(patched)
    index = nodes(final)
    validate_embedded_sources(index)
    validate_references(final)
    for key, (_, code) in desired.items():
        if index[key].findtext(SOURCE).rstrip("\n") != code.rstrip("\n"):
            raise ValueError(f"source verification {key}")
    if fingerprint(root, retired) != fingerprint(final, added):
        raise ValueError("non-script XML state changed")
    report = {"before": sha(raw), "after": sha(patched),
              "checked": len(desired), "changed": ["/".join(x) for x in changed],
              "added": ["/".join(x) for x in added],
              "relocated": ["/".join(x) for x in retired],
              "non_source_xml_preserved": True}
    return patched, report


def sync(expected=None):
    target = CANONICAL_PLACE
    lock = Path(str(target) + ".lock")
    raw = target.read_bytes()
    if expected and (sha(raw) != expected.lower() or lock.exists()):
        raise RuntimeError("place changed or open")
    result, report = plan(raw)
    if expected and raw != result:
        folder = target.parent / "qa" / "backups"
        folder.mkdir(parents=True, exist_ok=True)
        backup = folder / ("CombatCore." + report["before"][:16] + ".rbxlx.bak")
        if not backup.exists():
            backup.write_bytes(raw)
        if backup.read_bytes() != raw:
            raise RuntimeError("backup verification failed")
        pending = target.with_suffix(".rbxlx.pending")
        with pending.open("xb") as f:
            f.write(result)
        if lock.exists() or target.read_bytes() != raw or pending.read_bytes() != result:
            raise RuntimeError("refusing to overwrite an open or changed place")
        os.replace(pending, target)
        report["backup"] = str(backup)
        out = target.parent / "qa" / "runtime" / "script_sync.json"
        out.write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding="utf-8")
    print(json.dumps({k:len(v) if isinstance(v,list) else v for k,v in report.items()}))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--apply", metavar="EXPECTED_SHA256")
    sync(parser.parse_args().apply)
