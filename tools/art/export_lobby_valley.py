"""Export the Blender cliff arrangement into small, static client mesh buffers."""
import argparse
import base64
import json
from pathlib import Path
import struct
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
DATA = ROOT / "src/client/ValleyData"
BLEND = ROOT / "assets/environment/LobbyValley.blend"
BUILDER = Path(__file__).with_name("build_lobby_valley.py")


def export(blender, output_dir=DATA, blend_path=BLEND, builder=BUILDER):
    """Export a valley into *output_dir* without changing the source destination.

    The optional paths deliberately belong to this invocation only.  This lets
    an experimental scan write to a staging directory while the checked-in
    ``src/client/ValleyData`` modules remain untouched.
    """
    output_dir = Path(output_dir)
    blend_path = Path(blend_path)
    builder = Path(builder)
    with tempfile.TemporaryDirectory(prefix="combatcore-valley-") as scratch:
        output = Path(scratch) / "geometry.json"
        subprocess.run([str(blender), "--background", "--factory-startup", "--python-exit-code", "1",
                        "--python", str(builder), "--", str(blend_path), str(output)], check=True)
        data = json.loads(output.read_text(encoding="utf-8"))
    # Keep argument inspection usable on workstations that do not have the
    # optional exporter dependency installed yet.
    from zstandard import ZstdCompressor
    output_dir.mkdir(parents=True, exist_ok=True)
    modules = ['local data = script.Parent', 'return {', '    Palette = ' + str(data['palette']).replace('[', '{').replace(']', '}') + ',']
    layout = ['return {']
    for position in data["placements"]:
        layout.append("    {" + ", ".join(f"{value:.3f}" for value in position) + "},")
    (output_dir / "Placements.luau").write_text("\n".join([*layout, "}", ""]), encoding="utf-8")
    for name, shape in data["sections"].items():
        vertices, faces = shape["vertices"], shape["faces"]
        assert len(vertices) < 60_000 and len(faces) < 20_000, name
        center = [(min(v[i] for v in vertices) + max(v[i] for v in vertices)) * .5 for i in range(3)]
        raw = bytearray(struct.pack("<HHfff", len(vertices), len(faces), *center))
        for vertex in vertices:
            raw.extend(struct.pack("<hhh", *(round((value-mid)*64) for value, mid in zip(vertex, center))))
        for face in faces:
            raw.extend(struct.pack("<HHHB", *face))
        encoded = base64.b64encode(ZstdCompressor(level=10).compress(raw)).decode("ascii")
        requires = []
        for i, start in enumerate(range(0, len(encoded), 36000), 1):
            key = f"{name}{i}"
            (output_dir / f"{key}.luau").write_text(f'return "{encoded[start:start+36000]}"\n', encoding="utf-8")
            requires.append(f'require(data["{key}"])')
        modules.append(f"    {name} = table.concat({{{', '.join(requires)}}}),")
        print(f"{name}: {len(vertices)} vertices and {len(faces)} faces")
    (output_dir / "Geometry.luau").write_text("\n".join([*modules, "}", ""]), encoding="utf-8")


def build_parser():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("blender", type=Path, help="Blender executable")
    parser.add_argument("--output-dir", type=Path, default=DATA,
                        help="destination for generated Luau modules (default: src/client/ValleyData)")
    parser.add_argument("--blend-path", type=Path, default=BLEND,
                        help="source .blend file (default: assets/environment/LobbyValley.blend)")
    parser.add_argument("--builder", type=Path, default=BUILDER,
                        help="Blender Python builder (default: tools/art/build_lobby_valley.py)")
    return parser


if __name__ == "__main__":
    args = build_parser().parse_args()
    export(args.blender, args.output_dir, args.blend_path, args.builder)
