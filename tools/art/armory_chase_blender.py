"""Blender 5.2. Run AFTER python tools/art/armory_chase.py --proof.
Save the individually editable reliefs and render them on the original
foundry objects without adding any of those reference props to the kit.
"""
import bpy
import json
from pathlib import Path
import runpy, sys

tool=Path(__file__).resolve()
sys.argv=[str(tool),'--','ArmoryChase']
kit=runpy.run_path(str(tool.with_name("atmosphere_blender.py")))
group,material,link,coordinate,color=[kit[k] for k in ("group","material","link","coordinate","color")]
scene=kit['scene']
root=kit['art']
# Brushed, pitted edges in the inspection scene only. In game the vertex
# colour patina combines with native metal and fabric materials.
def finish(mat,fabric=False):
    nodes=mat.node_tree.nodes
    links=mat.node_tree.links
    bs=nodes.get('Principled BSDF')
    bs.inputs['Metallic'].default_value=.06 if fabric else .62
    bs.inputs['Roughness'].default_value=.72 if fabric else .34
    n=nodes.new("ShaderNodeTexNoise")
    n.inputs['Scale'].default_value=34 if fabric else 17
    n.inputs['Detail'].default_value=5
    n.location=(-630,-242)
    bump=nodes.new("ShaderNodeBump")
    bump.location=(-264,-267)
    bump.inputs['Strength'].default_value=.19 if fabric else .13
    bump.inputs['Distance'].default_value=.007 if fabric else .0027
    links.new(n.outputs['Fac'],bump.inputs['Height'])
    links.new(bump.outputs['Normal'],bs.inputs['Normal'])
for name,m in kit["mats"].items():
    finish(m,name=='ChaseWeave')
scene.cycles.samples=6
scene.render.resolution_percentage=100
bpy.ops.wm.save_as_mainfile(filepath=str(root/'ArmoryChase.blend'),compress=True)
refs=tool.with_name('armory_chase_refs.json')
props=group('Existing Foundry | proof only')
for name,q in json.loads(refs.read_text()).items():
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata([coordinate(p) for p in q['p']],[],q['f'])
    mesh.materials.append(material('Reference'))
    attrs=mesh.color_attributes.new(name='Pigment',type='BYTE_COLOR',domain='POINT')
    for cell,c in zip(attrs.data,q['c']):cell.color=color(c)
    mesh.update()
    link(name,mesh,props)
for cam in kit['cameras']:
    scene.camera=cam
    scene.render.filepath=str(root/(cam.name+'.png'))
    bpy.ops.render.render(write_still=True)
