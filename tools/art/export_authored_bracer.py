"""Stage authored bracer buffers without replacing the accepted bow or live data.
Run in Blender after the authored asset has passed visual review.
"""
import json
from pathlib import Path
import sys
import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(Path(__file__).parent))
from export_meshy_armor import encode, base_color

FOLDER = ROOT / 'assets/meshy/ash_equipment/bracer_authored'
OUT = FOLDER / 'HeroMeshData'

def main():
    bpy.ops.wm.open_mainfile(filepath=str(FOLDER / 'Bracer.blend'))
    objects = [o for o in bpy.context.scene.objects if o.type == 'MESH' and o.name.startswith('Armor_')]
    assert objects, 'No Armor_ mesh objects; refuse to export review scenery'
    triangles = []
    for obj in objects:
        mesh = obj.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
        try:
            mesh.calc_loop_triangles()
            samplers = [base_color(m) for m in mesh.materials]
            uv = mesh.uv_layers.active
            normal_matrix = obj.matrix_world.to_3x3().inverted_safe().transposed()
            for tri in mesh.loop_triangles:
                corners = []
                for loop in tri.loops:
                    p = obj.matrix_world @ mesh.vertices[mesh.loops[loop].vertex_index].co
                    n = (normal_matrix @ mesh.corner_normals[loop].vector).normalized()
                    color = samplers[tri.material_index](uv.data[loop].uv if uv else Vector((0, 0)))
                    # Authored front is Blender -Y, Roblox front is -Z. This
                    # reflection also requires reversing triangle winding.
                    corners.append(((p.x,p.z,p.y),(n.x,n.z,n.y),color))
                triangles.append(corners[::-1])
        finally:
            obj.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh_clear()
    assert len(triangles) <= 4000, 'Bracer exceeds reviewed geometry budget'
    points = [Vector(p) for tri in triangles for p,_,_ in tri]
    low = Vector(tuple(min(p[i] for p in points) for i in range(3)))
    high = Vector(tuple(max(p[i] for p in points) for i in range(3)))
    center, size = (low+high)*.5, high-low
    OUT.mkdir(parents=True, exist_ok=True)
    sections = []
    for i, payload in enumerate(encode(triangles, center, max(size), False)):
        name = f'ash_bracer_Buffer{i}'
        (OUT/f'{name}.luau').write_text(f'return "{payload}"\n')
        v = ','.join(f'{x:.7g}' for x in size)
        c = ','.join(f'{x:.7g}' for x in center)
        sections.append('{"RightLowerArm",script.Parent.'+name+',"AshBracer",Vector3.new('+v+'),CFrame.new('+c+'),false}')
    (OUT/'ash_bracer.luau').write_text('return {version=2,sections={'+','.join(sections)+'}}\n')
    (OUT/'export.json').write_text(json.dumps({'triangles':len(triangles),'objects':[o.name for o in objects],'bounds_size':list(size),'status':'staged_not_installed'},indent=2))

if __name__ == '__main__':
    main()
