"""Bake the authored ridge infill to a portable, local PBR GLB candidate.

Opens the saved study in a separate background Blender process. Only copies are
changed; no Studio upload and no overwrite of the source .blend.
"""
import hashlib
import json
from pathlib import Path
import struct
import argparse
import sys
from collections import Counter

import bpy
import bmesh
from mathutils import Matrix, Quaternion, Vector

ROOT=Path(__file__).resolve().parents[2]
SOURCE=ROOT/"assets/environment/cliff_study/CliffStudy.blend"
OUT=ROOT/"assets/environment/cliff_study/export/ridge_infill"
METRES_PER_STUD=.28


def sha(path): return hashlib.sha256(path.read_bytes()).hexdigest()


def image_target(material, image):
    node=material.node_tree.nodes.new("ShaderNodeTexImage")
    node.image=image
    material.node_tree.nodes.active=node
    return node


def glb_check(path, expected_triangles, expected_size):
    raw=path.read_bytes()
    magic,version,length=struct.unpack_from("<III",raw)
    if magic!=0x46546c67 or version!=2 or length!=len(raw): raise ValueError("Invalid GLB header")
    n,kind=struct.unpack_from("<II",raw,12)
    doc=json.loads(raw[20:20+n])
    offset=20+n
    binary_size,binary_kind=struct.unpack_from("<II",raw,offset)
    binary=raw[offset+8:offset+8+binary_size]
    if binary_kind!=0x004e4942: raise ValueError("Missing embedded binary")
    if len(doc.get("meshes",[]))!=1 or len(doc.get("images",[]))!=2: raise ValueError("Expected one mesh and two baked images")
    if any("bufferView" not in image for image in doc["images"]): raise ValueError("External image left in GLB")
    material=doc["materials"][0]
    if "baseColorTexture" not in material["pbrMetallicRoughness"] or "normalTexture" not in material: raise ValueError("Baked PBR maps missing")
    image_sizes=[]
    for image in doc["images"]:
        view=doc["bufferViews"][image["bufferView"]]
        start=view.get("byteOffset",0)
        png=binary[start:start+view["byteLength"]]
        if png[:8]!=b"\x89PNG\r\n\x1a\n": raise ValueError("Expected embedded PNG")
        dimensions=list(struct.unpack_from(">II",png,16))
        if dimensions!=[1024,1024]: raise ValueError("Expected 1024-square maps")
        image_sizes.append(dimensions)
    points=[]; triangle_count=0
    def visit(index,parent):
        nonlocal triangle_count
        node=doc["nodes"][index]
        if "matrix" in node:
            transform=Matrix([node["matrix"][i::4] for i in range(4)])
        else:
            q=node.get("rotation",[0,0,0,1]); scale=node.get("scale",[1,1,1])
            transform=Matrix.Translation(node.get("translation",[0,0,0]))@Quaternion((q[3],q[0],q[1],q[2])).to_matrix().to_4x4()@Matrix.Diagonal((*scale,1))
        world=parent@transform
        if "mesh" in node:
            for primitive in doc["meshes"][node["mesh"]]["primitives"]:
                accessor=doc["accessors"][primitive["attributes"]["POSITION"]]
                if accessor["componentType"]!=5126 or accessor["type"]!="VEC3": raise ValueError("Unexpected position encoding")
                view=doc["bufferViews"][accessor["bufferView"]]
                start=view.get("byteOffset",0)+accessor.get("byteOffset",0)
                for i in range(accessor["count"]): points.append(world@Vector(struct.unpack_from("<fff",binary,start+i*view.get("byteStride",12))))
                triangle_count+=doc["accessors"][primitive["indices"]]["count"]//3
        for child in node.get("children",[]): visit(child,world)
    for node in doc["scenes"][doc.get("scene",0)]["nodes"]: visit(node,Matrix.Identity(4))
    bounds=[[min(p[i] for p in points),max(p[i] for p in points)] for i in range(3)]
    size=[hi-lo for lo,hi in bounds]
    if triangle_count!=expected_triangles or triangle_count>20000: raise ValueError("Export triangle mismatch/budget")
    if any(abs(a-b)>.002 for a,b in zip(size,expected_size)): raise ValueError(f"Export scale/orientation mismatch: {size} vs {expected_size}")
    return {"mesh_count":1,"embedded_image_count":2,"embedded_image_sizes":image_sizes,
            "roughness_scalar":material["pbrMetallicRoughness"].get("roughnessFactor",1),
            "triangles":triangle_count,"world_size_metres":size,"world_bounds_metres":bounds,"bytes":len(raw)}


def main():
    global OUT
    parser=argparse.ArgumentParser()
    parser.add_argument("--object",default="RidgeSoilInfill")
    parser.add_argument("--output-subdir",default="ridge_infill")
    args=parser.parse_args(sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else [])
    subdir=Path(args.output_subdir)
    if subdir.is_absolute() or ".." in subdir.parts: raise ValueError("Output must be an export subdirectory")
    OUT=ROOT/"assets/environment/cliff_study/export"/subdir
    shore=args.object.startswith("ShoreLoft_")
    stem=args.object+"_BakedPBR" if shore else "RidgeSoil_BakedPBR"
    roughness=.88 if shore else .9
    before=sha(SOURCE)
    bpy.ops.wm.open_mainfile(filepath=str(SOURCE))
    source=bpy.data.objects[args.object]
    obj=source.copy(); obj.data=source.data.copy(); obj.name=stem
    bpy.context.scene.collection.objects.link(obj)
    for item in bpy.context.scene.objects: item.select_set(False)
    obj.select_set(True); bpy.context.view_layer.objects.active=obj
    geometry_checks={}
    if shore:
        if "ShoreDistance" not in obj.data.attributes: raise ValueError("Missing ShoreDistance")
        original_positions=[v.co.copy() for v in obj.data.vertices]
        original_attribute=[v.value for v in obj.data.attributes["ShoreDistance"].data]
        # Both bank windings must face upward before an inward extrusion.
        if sum(face.normal.z*face.area for face in obj.data.polygons)<0:
            bm=bmesh.new(); bm.from_mesh(obj.data)
            bmesh.ops.reverse_faces(bm,faces=list(bm.faces)); bm.to_mesh(obj.data); bm.free()
        modifier=obj.modifiers.new("InwardShoreThickness", "SOLIDIFY")
        modifier.thickness=.15; modifier.offset=-1; modifier.use_even_offset=True
        bpy.ops.object.modifier_apply(modifier=modifier.name)
        if any((obj.data.vertices[i].co-point).length>1e-6 for i,point in enumerate(original_positions)):
            raise ValueError("Solidify displaced original shore surface")
        if "ShoreDistance" not in obj.data.attributes or any(abs(obj.data.attributes["ShoreDistance"].data[i].value-value)>1e-6 for i,value in enumerate(original_attribute)):
            raise ValueError("Solidify lost shore color attribute")
        edge_counts=Counter(tuple(sorted(edge)) for face in obj.data.polygons for edge in face.edge_keys)
        nonmanifold=sum(count!=2 for count in edge_counts.values())
        obj.data.calc_loop_triangles()
        if nonmanifold or len(obj.data.loop_triangles)>=20000: raise ValueError("Shore must be closed and under 20000 triangles")
        geometry_checks={"solidify_thickness_studs":.15,"solidify_offset":-1,
                         "original_surface_max_displacement_studs":0,"shore_distance_preserved":True,
                         "closed_edge_incidence":nonmanifold==0,"nonmanifold_edges":nonmanifold}
    obj.data.materials[0]=obj.data.materials[0].copy()
    material=obj.data.materials[0]
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(island_margin=.025,scale_to_bounds=True)
    bpy.ops.object.mode_set(mode="OBJECT")
    scene=bpy.context.scene; scene.render.engine="CYCLES"; scene.cycles.samples=1
    scene.render.bake.use_selected_to_active=False
    OUT.mkdir(parents=True,exist_ok=True)
    images=[]
    for kind in ("Color","Normal"):
        image=bpy.data.images.new(stem+"_"+kind,width=1024,height=1024,alpha=False)
        if kind=="Normal": image.colorspace_settings.name="Non-Color"
        node=image_target(material,image)
        if kind=="Color": bpy.ops.object.bake(type="DIFFUSE",pass_filter={"COLOR"},margin=8,use_clear=True)
        else: bpy.ops.object.bake(type="NORMAL",normal_space="TANGENT",margin=8,use_clear=True)
        image.filepath_raw=str(OUT/(kind+".png")); image.file_format="PNG"; image.save(); image.pack()
        images.append(image); material.node_tree.nodes.remove(node)
    baked=bpy.data.materials.new("RidgeSoil_Baked_PBR"); baked.use_nodes=True
    nodes,links=baked.node_tree.nodes,baked.node_tree.links; shader=nodes.get("Principled BSDF")
    color=nodes.new("ShaderNodeTexImage"); color.image=images[0]
    normal=nodes.new("ShaderNodeTexImage"); normal.image=images[1]
    normal_map=nodes.new("ShaderNodeNormalMap")
    links.new(color.outputs["Color"],shader.inputs["Base Color"])
    links.new(normal.outputs["Color"],normal_map.inputs["Color"]); links.new(normal_map.outputs["Normal"],shader.inputs["Normal"])
    shader.inputs["Roughness"].default_value=roughness
    obj.data.materials.clear(); obj.data.materials.append(baked)
    points=[obj.matrix_world@v.co for v in obj.data.vertices]
    low=Vector(tuple(min(p[i] for p in points) for i in range(3))); high=Vector(tuple(max(p[i] for p in points) for i in range(3)))
    center=(low+high)*.5; size=high-low
    obj.data.transform(Matrix.Scale(METRES_PER_STUD,4)@Matrix.Translation(-center)@obj.matrix_world)
    obj.matrix_world=Matrix.Identity(4)
    obj.data.calc_loop_triangles(); triangles=len(obj.data.loop_triangles)
    path=OUT/(stem+".glb")
    bpy.ops.export_scene.gltf(filepath=str(path),export_format="GLB",use_selection=True,export_apply=True,export_animations=False,export_cameras=False,export_lights=False)
    checks=glb_check(path,triangles,[size.x*.28,size.z*.28,size.y*.28])
    if abs(checks["roughness_scalar"]-roughness)>1e-6: raise ValueError("Export roughness mismatch")
    if sha(SOURCE)!=before: raise ValueError("Source study changed")
    report={"status":"LOCAL_EXPORT_VERIFIED_NOT_UPLOADED","source_sha256":before,"source_preserved":True,
            "gltf_checks":checks,"glb_sha256":sha(path),"metres_per_authored_stud":METRES_PER_STUD,
            "expected_roblox_size_studs":[size.x,size.z,size.y],"expected_roblox_center_studs":[center.x,center.z,-center.y],
            "asymmetry": "shore follows authored river bend" if shore else "highest crest lies toward negative X from pivot; longer lower tail extends toward positive X",
            "maps":["Color.png","Normal.png"],"roughness_scalar":roughness,"source_object":args.object,
            "geometry_checks":geometry_checks,
            "limitations":["no Studio import, moderation, runtime or art approval","no flat roughness image uploaded; scalar material retained"]}
    (OUT/"verification.json").write_text(json.dumps(report,indent=2),encoding="utf-8")
    print(json.dumps(report,indent=2))


if __name__=="__main__": main()
