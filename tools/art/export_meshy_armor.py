"""Bake Meshy accessory geometry and base-color texels for local Studio previews.

Original GLB and PBR maps remain in assets/meshy/storm_armor. Run this script
with Blender's background Python after all four Meshy tasks finish.
"""
import base64
from collections import defaultdict
from pathlib import Path
import struct
import sys

import bpy

ROOT = Path(__file__).resolve().parents[2]
INPUT = ROOT / "assets" / "meshy" / "storm_armor"
OUTPUT = ROOT / "src" / "shared" / "HeroMeshData"
PIECES = {
    "helmet": ("Head",),
    "cuirass": ("UpperTorso",),
    "pauldron": ("LeftUpperArm", "RightUpperArm"),
    "vambrace": ("LeftLowerArm", "RightLowerArm"),
    "greave": ("LeftLowerLeg", "RightLowerLeg"),
    "sabre": ("RightHand",),
}


def base_color(material):
    if not material or not material.use_nodes:
        return lambda uv: (124, 139, 151)
    shader = next((node for node in material.node_tree.nodes if node.type == "BSDF_PRINCIPLED"), None)
    if not shader:
        return lambda uv: (124, 139, 151)
    socket = shader.inputs["Base Color"]
    if not socket.is_linked:
        color = tuple(round(v * 255) for v in socket.default_value[:3])
        return lambda uv: color
    texture = socket.links[0].from_node
    image = texture.image if texture.type == "TEX_IMAGE" else None
    if not image or not all(image.size):
        return lambda uv: (124, 139, 151)
    width, height = image.size
    from array import array
    pixels = array("f", [0]) * (width * height * 4)
    image.pixels.foreach_get(pixels)
    def sample(uv):
        col = min(width - 1, round((uv.x % 1) * (width - 1)))
        row = min(height - 1, round((uv.y % 1) * (height - 1)))
        offset = (row * width + col) * 4
        return tuple(round(max(0, min(1, pixels[offset + i])) * 255) for i in range(3))
    return sample


def load_geometry(path, piece):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(path))
    groups = defaultdict(list)
    for obj in bpy.context.scene.objects:
        if obj.type != "MESH":
            continue
        mesh = obj.data
        mesh.calc_loop_triangles()
        uv = mesh.uv_layers.active
        samplers = [base_color(material) for material in mesh.materials]
        normals = obj.matrix_world.to_3x3().inverted_safe().transposed()
        for triangle in mesh.loop_triangles:
            points = groups[obj.name]
            corners = []
            for loop in triangle.loops:
                vertex = obj.matrix_world @ mesh.vertices[mesh.loops[loop].vertex_index].co
                normal = (normals @ mesh.corner_normals[loop].vector).normalized()
                color = samplers[triangle.material_index](uv.data[loop].uv) if uv and samplers else (124, 139, 151)
                corners.append(((-vertex.x, vertex.z, vertex.y), (-normal.x, normal.z, normal.y), color))
            points.append(corners)
    triangles = [triangle for group in groups.values() for triangle in group]
    if not triangles:
        raise ValueError(f"No geometry in {path}")
    points = [position for triangle in triangles for position, _, _ in triangle]
    low = [min(p[i] for p in points) for i in range(3)]
    high = [max(p[i] for p in points) for i in range(3)]
    if piece == "vambrace" and high[0]-low[0] > high[1]-low[1]:
        # Meshy placed the cuff horizontally on its turntable.
        triangles = [[((-p[1], p[0], p[2]), (-n[1], n[0], n[2]), color)
                      for p,n,color in triangle] for triangle in triangles]
        low = [-high[1], low[0], low[2]]
        high = [-min(p[1] for p in points), high[0], high[2]]
    return triangles, tuple((a+b)/2 for a,b in zip(low,high)), max(b-a for a,b in zip(low,high))


def encode(triangles, center, span, reflect):
    records = []
    for start in range(0, len(triangles), 2300):
        verts = {}
        faces = bytearray()
        for triangle in triangles[start:start+2300]:
            keys = []
            for pos, normal, color in triangle:
                local = [(p-c) * 2048 / span for p,c in zip(pos, center)]
                direction = list(normal)
                if reflect:
                    local[0] *= -1
                    direction[0] *= -1
                keys.append((*map(round, local), *(round(n*127) for n in direction), *color))
            if len({v[:3] for v in keys}) < 3:
                continue
            if reflect:
                keys.reverse()
            faces.extend(struct.pack("<HHH", *(verts.setdefault(k, len(verts)) for k in keys)))
        payload = struct.pack("<HH", len(verts), len(faces)//6)
        payload += b"".join(struct.pack("<hhhbbbBBB", *key) for key in verts)
        records.append(base64.b64encode(payload + faces).decode("ascii"))
    return records


def main():
    sections = []
    for part, bones in PIECES.items():
        if part in {"greave", "sabre"} and not (INPUT / part / "model.glb").exists():
            continue
        triangles, center, span = load_geometry(INPUT / part / "model.glb", part)
        for bone in bones:
            for index, data in enumerate(encode(triangles, center, span, len(bones) > 1 and bone.startswith("Right"))):
                name = f"storm_armor_{bone}{index}"
                (OUTPUT / f"{name}.luau").write_text(f'return "{data}"\n', encoding="utf-8")
                sections.append(f'{{"{bone}",script.Parent.{name}}}')
        print(part, len(triangles), flush=True)
    config = 'return {version=2,sections={' + ','.join(sections) + '}}\n'
    (OUTPUT / "storm_armor.luau").write_text(config, encoding="utf-8")


if __name__ == "__main__":
    main()
