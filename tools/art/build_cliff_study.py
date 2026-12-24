"""Compare a real cliff scan against the rejected stretched-boulder backdrop.

Blender-only staging; never writes production modules or the canonical place.
Run with -- --cliff-blend <prepared, packed LOD blend>.
"""
import argparse
import json
import math
import random
from pathlib import Path
import sys

import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/environment/cliff_study"


def append_sakura():
    source_path = ROOT / "assets/environment/user_sakura_v2/Sakura.blend"
    with bpy.data.libraries.load(str(source_path), link=False) as (source, target):
        target.objects = list(source.objects)
    for obj in target.objects:
        if obj:
            bpy.context.scene.collection.objects.link(obj)
    bpy.context.view_layer.update()
    meshes = [obj for obj in target.objects if obj and obj.type == "MESH"]
    trunk = next(obj for obj in meshes if obj.name.split(".")[0] == "Trunk")
    points = [obj.matrix_world @ Vector(corner) for obj in meshes for corner in obj.bound_box]
    low_z = min(point.z for point in points)
    scale = 64 / (max(point.z for point in points) - low_z)
    trunk_points = [trunk.matrix_world @ Vector(corner) for corner in trunk.bound_box]
    pivot = Vector(((min(p.x for p in trunk_points) + max(p.x for p in trunk_points)) / 2,
                    (min(p.y for p in trunk_points) + max(p.y for p in trunk_points)) / 2, low_z))
    transform = Matrix.Translation((19, 17, -7 - 64 * .18)) @ Matrix.Scale(scale, 4) @ Matrix.Translation(-pivot)
    worlds = {obj: obj.matrix_world.copy() for obj in meshes}
    for obj in meshes:
        obj.parent = None
        obj.matrix_world = transform @ worlds[obj]
        obj.name = "StudySakura_" + obj.name
    return {"source": str(source_path), "mesh_objects": len(meshes), "height": 64, "soil_y": -7, "root_embed": 11.52}


def texture_supports():
    """Use the real local gravel scan on the temporary soil, with world-scale mapping."""
    material = bpy.data.materials.new("Study river gravel")
    material.use_nodes = True
    nodes = material.node_tree.nodes
    links = material.node_tree.links
    shader = nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value = .86
    geometry = nodes.new("ShaderNodeNewGeometry")
    scale = nodes.new("ShaderNodeVectorMath")
    scale.operation = "SCALE"
    scale.inputs[3].default_value = .14
    links.new(geometry.outputs["Position"], scale.inputs[0])
    texture = nodes.new("ShaderNodeTexImage")
    texture.image = bpy.data.images.load(str(ROOT / "assets/environment/river_kit/gravel/river_small_rocks_diff_1k.jpg"))
    texture.projection = "BOX"
    texture.projection_blend = .3
    links.new(scale.outputs["Vector"], texture.inputs["Vector"])
    links.new(texture.outputs["Color"], shader.inputs["Base Color"])
    for obj in bpy.context.scene.objects:
        if obj.type == "MESH" and obj.name.startswith("BuriedFoundation_"):
            obj.data.materials.clear()
            obj.data.materials.append(material)


def append_distant_rocks():
    # The cropped Mountainside scan was rejected as a skyline. Compose complete
    # boulders instead, with uniform scales and actual supporting surface probes.
    templates=sorted((data for data in bpy.data.meshes if data.name.startswith("ScannedTemplate_")),key=lambda data:data.name)
    if len(templates)!=6: raise ValueError("Expected six scanned boulder templates")
    rng=random.Random(28611)
    anchors=[(0,-190,-235,18),(0,-155,-251,21),(0,-118,-258,19),
             (0,-81,-273,17),(0,-42,-286,16),(0,2,-288,14),
             (1,-163,-253,18),(1,-125,-266,21),(1,-89,-279,17),
             (1,-50,-295,15),(1,-8,-304,14),
             (2,-150,-270,18),(2,-116,-286,17),(2,-80,-298,14),(2,-43,-312,12)]
    support_trees=[]
    placements=[]
    for i,(layer,x,z,scale) in enumerate(anchors):
        mesh=templates[i%6]
        yaw=rng.uniform(-math.pi,math.pi)
        tilt=rng.uniform(-.06,.06)
        rotation=Matrix.Rotation(yaw,4,"Z")@Matrix.Rotation(tilt,4,"X")
        basis=rotation@Matrix.Scale(scale,4)
        local=[basis@vertex.co for vertex in mesh.vertices]
        low=min(p.z for p in local); height=max(p.z for p in local)-low
        hits=[]
        for attempt in range(4):
            for tree in support_trees:
                for dx,dy in ((0,0),(-6,0),(6,0),(0,-6),(0,6)):
                    location=tree.ray_cast(Vector((x+dx,-z+dy,150)),Vector((0,0,-1)),200)[0]
                    if location is not None: hits.append(location.z)
            if hits or not layer: break
            support=min((p for p in placements if p["layer"]<layer),key=lambda p:(p["roblox_xz"][0]-x)**2+(p["roblox_xz"][1]-z)**2)
            x=x*.55+support["roblox_xz"][0]*.45
            z=z*.55+support["roblox_xz"][1]*.45
        if layer and not hits: raise ValueError(f"No support below upper ridge boulder {i}")
        base=-12 if layer==0 else max(hits)-height*.55
        obj=bpy.data.objects.new(f"RidgeBoulder_{i:02d}",mesh)
        bpy.context.scene.collection.objects.link(obj)
        obj.matrix_world=Matrix.Translation((x,-z,base-low))@basis
        mesh.calc_loop_triangles()
        points=[obj.matrix_world@vertex.co for vertex in mesh.vertices]
        tree=BVHTree.FromPolygons(points,[tuple(tri.vertices) for tri in mesh.loop_triangles],all_triangles=True)
        overlaps=sum(len(tree.overlap(other)) for other in support_trees)
        if layer and not overlaps: raise ValueError(f"Upper ridge boulder {i} does not intersect its supports")
        support_trees.append(tree)
        placements.append({"name":obj.name,"template":mesh.name,"layer":layer,"roblox_xz":[x,z],
                           "uniform_scale":scale,"yaw_radians":yaw,"tilt_radians":tilt,
                           "base_y":base,"support_bvh_overlap_pairs":overlaps})
    return {"source":"six complete RiverRocks_LOD scanned boulder meshes; no cropped wall scan",
            "placements":placements,"count":len(placements),"uniform_scales":True}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cliff-blend", type=Path, required=True)
    parser.add_argument("--midground-outcrops", action="store_true", help="Include the reviewed local scan-placement study; not enabled for production")
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    bpy.ops.wm.open_mainfile(filepath=str(ROOT / "assets/environment/scanned_valley/Valley.blend"))
    for obj in list(bpy.data.objects):
        if "backdrop_" in obj.name:
            bpy.data.objects.remove(obj, do_unlink=True)
    with bpy.data.libraries.load(str(args.cliff_blend.resolve()), link=False) as (source, target):
        target.objects = [name for name in source.objects if name.startswith("CoastalCliff_LOD")]
    candidates = [obj for obj in target.objects if obj and obj.type == "MESH"]
    if len(candidates) != 1:
        raise ValueError(f"Expected one prepared cliff mesh; got {[obj.name for obj in candidates]}")
    template = candidates[0]
    template.data.calc_loop_triangles()
    if len(template.data.loop_triangles) > 15000:
        raise ValueError("Cliff exceeds staged per-mesh budget")
    texture_images = set()
    for mat in template.data.materials:
        if mat and mat.use_nodes:
            for node in mat.node_tree.nodes:
                if node.type == "TEX_IMAGE" and node.image:
                    tex = node.image
                    texture_images.add(tex.name)
                    if not all(tex.size) or (not tex.packed_file and not Path(bpy.path.abspath(tex.filepath, library=tex.library)).is_file()):
                        raise ValueError(f"Missing texture: {tex.name}")
    if len(texture_images) < 3:
        raise ValueError("Prepared cliff must retain diffuse, normal and roughness images")
    mesh = template.data.copy()
    # Apply source object transforms once before constructing uniform-scale instances.
    mesh.transform(template.matrix_world)
    low = Vector(tuple(min(v.co[i] for v in mesh.vertices) for i in range(3)))
    high = Vector(tuple(max(v.co[i] for v in mesh.vertices) for i in range(3)))
    center = (low + high) * .5
    for vertex in mesh.vertices:
        vertex.co -= Vector((center.x, center.y, low.z))
    mesh.calc_loop_triangles()
    bpy.data.objects.remove(template, do_unlink=True)
    placements = []
    # Follow the river's banks, rather than forming a straight distant fence.
    # Uniform scales preserve the scan's original strata and proportions.
    bank_placements = ((-111, 22, .75, 54), (-20, -61, .70, 63),
                       (-85, -111, .74, 135), (-13, -187, .78, 57))
    for index, (x, z, scale, yaw) in enumerate(bank_placements, 1):
        obj = bpy.data.objects.new(f"CoastalCliff_{index}", mesh)
        bpy.context.scene.collection.objects.link(obj)
        obj.location = (x, -z, -15)
        obj.scale = (scale,) * 3
        obj.rotation_euler.z = math.radians(yaw)
        placements.append({"name": obj.name, "roblox_xz": [x, z], "uniform_scale": scale, "yaw": yaw, "base_y": -15})
    sakura = append_sakura()
    sys.path.insert(0,str(Path(__file__).parent))
    import river_bank_geometry
    river_geometry = river_bank_geometry.build()
    import ridge_soil_geometry
    ridge_soil = ridge_soil_geometry.build()
    distant_rocks = append_distant_rocks()
    midground_rocks = None
    if args.midground_outcrops:
        import midground_rock_geometry
        midground_rocks = midground_rock_geometry.build()
    scene = bpy.context.scene
    sky=scene.world.node_tree.nodes.new("ShaderNodeTexEnvironment")
    sky.image=bpy.data.images.load(str(ROOT/"assets/textures/sky/qwantani_night_puresky.jpg"),check_existing=True)
    background=scene.world.node_tree.nodes.get("Background")
    grade=scene.world.node_tree.nodes.new("ShaderNodeMixRGB")
    grade.blend_type="MULTIPLY"; grade.inputs[0].default_value=1
    grade.inputs[2].default_value=(.045,.075,.22,1)
    scene.world.node_tree.links.new(sky.outputs["Color"],grade.inputs[1])
    scene.world.node_tree.links.new(grade.outputs[0],background.inputs["Color"])
    background.inputs["Strength"].default_value=.5
    camera = bpy.data.objects.new("CliffStudyCamera", bpy.data.cameras.new("CliffStudyCamera"))
    scene.collection.objects.link(camera)
    scene.camera = camera
    camera.location = (-11, -55, 28)
    camera.rotation_euler = (Vector((-3, 12, 27)) - camera.location).to_track_quat("-Z", "Y").to_euler()
    camera.data.lens = 22.741
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 24
    scene.cycles.use_denoising = True
    scene.render.filepath = str(OUT / "Review.png")
    OUT.mkdir(parents=True, exist_ok=True)
    bpy.ops.render.render(write_still=True)
    main_camera_matrix=camera.matrix_world.copy()
    camera.location=(-38,5,1)
    camera.rotation_euler=(Vector((-66,32,-11.7))-camera.location).to_track_quat("-Z","Y").to_euler()
    camera.data.lens=32
    scene.render.filepath=str(OUT/"WaterReview.png")
    bpy.ops.render.render(write_still=True)
    camera.matrix_world=main_camera_matrix
    camera.data.lens=22.741
    scene.render.filepath=str(OUT/"Review.png")
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT / "CliffStudy.blend"))
    (OUT / "manifest.json").write_text(json.dumps({
        "status": "STAGED_ART_REVIEW_REQUIRED", "production_changed": False,
        "source": str(args.cliff_blend.resolve()), "triangles_per_cliff": len(mesh.loop_triangles),
        "placements": placements,
        "sakura": sakura,
        "river_geometry": river_geometry,
        "distant_rocks": distant_rocks,
        "midground_rocks": midground_rocks,
        "ridge_soil": ridge_soil,
        "limitations": ["shore intersections and rock contact need visual review", "not ready for production"],
    }, indent=2), encoding="utf-8")


if __name__ == "__main__":
    main()
