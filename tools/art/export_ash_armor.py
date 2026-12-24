"""Bake the fitted Meshy Ash Hunter accessories for the classic R15 rig."""
from pathlib import Path
import sys
import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
from export_meshy_armor import base_color, encode

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "assets/meshy/ash_hunter/classic_armor/ash_armor.glb"
OUTPUT = ROOT / "src/shared/HeroMeshData"
FITS = {
    "Head__AshHood": ((1.30, 1.37, 1.28), (0, .048, -.021), True),
    "UpperTorso__CrossedLeather": ((1.55, 1.13, .22), (0, .005, -.407), False),
    "LowerTorso__Sash": ((1.61, .53, .13), (0, .005, -.475), False),
}


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(SOURCE))
    sections = []
    total = 0
    for obj in sorted(bpy.context.scene.objects, key=lambda o: o.name):
        if obj.type != "MESH":
            continue
        size, offset, cover = FITS[obj.name]
        socket, piece = obj.name.split("__", 1)
        mesh = obj.data
        mesh.calc_loop_triangles()
        uv = mesh.uv_layers.active
        samplers = [base_color(m) for m in mesh.materials]
        normal_matrix = obj.matrix_world.to_3x3().inverted_safe().transposed()
        triangles = []
        for triangle in mesh.loop_triangles:
            corners = []
            for loop in triangle.loops:
                p = obj.matrix_world @ mesh.vertices[mesh.loops[loop].vertex_index].co
                n = (normal_matrix @ mesh.corner_normals[loop].vector).normalized()
                color = samplers[triangle.material_index](uv.data[loop].uv)
                corners.append(((-p.x, p.z, p.y), (-n.x, n.z, n.y), color))
            triangles.append(corners)
        points = [p for t in triangles for p, _, _ in t]
        low = [min(p[i] for p in points) for i in range(3)]
        high = [max(p[i] for p in points) for i in range(3)]
        center = tuple((a+b)/2 for a,b in zip(low,high))
        span = max(b-a for a,b in zip(low,high))
        for index, payload in enumerate(encode(triangles, center, span, False)):
            name = f"ash_armor_{piece}{index}"
            (OUTPUT / f"{name}.luau").write_text(f'return "{payload}"\n', encoding="utf-8")
            dims = ','.join(map(str,size))
            at = ','.join(map(str,offset))
            sections.append(f'{{"{socket}",script.Parent.{name},"{piece}",Vector3.new({dims}),CFrame.new({at}),{str(cover).lower()}}}')
        total += len(triangles)
        print(obj.name, len(triangles), flush=True)
    (OUTPUT / "ash_armor.luau").write_text('return {version=2,sections={' + ','.join(sections) + '}}\n', encoding="utf-8")
    print("total triangles", total, flush=True)


if __name__ == "__main__":
    main()
