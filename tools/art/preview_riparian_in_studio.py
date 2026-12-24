"""Pack authored bank geometry for a local Studio comparison."""
import base64
import argparse
import io
import json
from pathlib import Path
import struct
import subprocess

import numpy as np
from PIL import Image

from pack_meshy_roblox import read_glb
from verify_guardian_animations import accessor, sha


ROOT = Path(__file__).resolve().parents[2]
PARTS = ROOT / "assets/environment/cliff_study/qa/riparian_bank/subclusters_v3/export/support/baked_v3_wateruv/parts"
OUT = ROOT / "qa/runtime/lobby_relief"
SECTIONS = {
    "WestShore": "ShoreLoft_-1",
    "EastShore": "ShoreLoft_1",
    "WestSoil": "OuterSoil_-1",
    "EastSoil": "OuterSoil_1",
    "SakuraSoil": "SakuraSoil_AuthoredCap",
    "RiverBed": "RiverBed_Gravel",
}


def load_section(path):
    doc, binary = read_glb(path)
    node, = [node for node in doc["nodes"] if "mesh" in node]
    if any(key in node for key in ("translation", "rotation", "scale", "matrix")):
        raise ValueError(f"{path.name} requires a node transform")
    primitive, = doc["meshes"][node["mesh"]]["primitives"]
    if primitive.get("mode", 4) != 4:
        raise ValueError(f"{path.name} is not triangulated")
    attrs = primitive["attributes"]
    vertices = accessor(doc, binary, attrs["POSITION"])
    triangles = accessor(doc, binary, primitive["indices"]).reshape(-1, 3)
    uv = accessor(doc, binary, attrs["TEXCOORD_0"])[triangles].mean(axis=1)
    material = doc["materials"][primitive["material"]]["pbrMetallicRoughness"]
    texture = doc["textures"][material["baseColorTexture"]["index"]]
    image = doc["images"][texture["source"]]
    view = doc["bufferViews"][image["bufferView"]]
    start = view.get("byteOffset", 0)
    with Image.open(io.BytesIO(binary[start:start + view["byteLength"]])) as image:
        pixels = np.asarray(image.convert("RGB"))
    h, w, _ = pixels.shape
    px, py = (np.clip(uv, 0, 1) * [w - 1, h - 1]).round().astype(int).T
    return vertices, triangles, pixels[py, px]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--sculpted", action="store_true", help="Pack the Blender sculpt study")
    args = parser.parse_args()
    parts = OUT / "parts" if args.sculpted else PARTS
    OUT.mkdir(parents=True, exist_ok=True)
    sections = {key: load_section(parts / f"{label}.glb") for key, label in SECTIONS.items()}
    samples = np.vstack([rows[2] for rows in sections.values()])
    quantized = Image.fromarray(samples.reshape(1, -1, 3), "RGB").quantize(colors=128)
    colors = np.asarray(quantized).reshape(-1)
    palette = np.asarray(quantized.getpalette(), dtype=int).reshape(-1, 3).tolist()
    modules = []
    start = 0
    metrics = {}
    for key, (vertices, triangles, _) in sections.items():
        bounds = [vertices.min(axis=0), vertices.max(axis=0)]
        center = (bounds[0] + bounds[1]) * .5
        positions = np.rint((vertices - center) * 64)
        if args.sculpted:
            positions, remap = np.unique(positions, axis=0, return_inverse=True)
            triangles = remap[triangles]
        if np.max(np.abs(positions)) >= 32768 or len(triangles) >= 20_000 or len(positions) >= 60_000:
            raise ValueError(f"{key} exceeds the existing mesh buffer limits")
        payload = bytearray(struct.pack("<HHfff", len(positions), len(triangles), *center))
        payload.extend(positions.astype("<i2").tobytes())
        for (a, b, c), tint in zip(triangles, colors[start:start + len(triangles)], strict=True):
            payload.extend(struct.pack("<HHHB", a, b, c, tint))
        start += len(triangles)
        compressed = subprocess.run(
            ["node", "-e", "const f=require('node:fs');const z=require('node:zlib');"
             "process.stdout.write(z.zstdCompressSync(f.readFileSync(0)));"],
            input=payload, check=True, capture_output=True,
        ).stdout
        modules.append(f'{key} = "{base64.b64encode(compressed).decode()}"')
        metrics[key] = {"triangles": len(triangles), "vertices": len(positions), "source_sha256": sha(parts / f"{SECTIONS[key]}.glb"),
                        "bounds": [v.tolist() for v in bounds]}
    lua_palette = str(palette).replace("[", "{").replace("]", "}")
    names = ", ".join(json.dumps(key) for key in sections)
    (OUT / "PreviewGeometry.luau").write_text(
        "return {\nPalette = " + lua_palette + ",\nSectionNames = {" + names + "},\n"
        + ",\n".join(modules) + "\n}\n", encoding="ascii",
    )
    (OUT / "GeometryQA.json").write_text(json.dumps({
        "scope": "Blender meshes compacted for local Studio comparison. Reduced baked color, no PBR, no animation, no upload.",
        "sections": metrics,
        "max_position_rounding_studs": 1 / 128,
    }, indent=2), encoding="utf-8")


if __name__ == "__main__":
    main()
