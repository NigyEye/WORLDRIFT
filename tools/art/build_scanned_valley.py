"""Build a staged valley from the real packed RiverRocks_LOD source meshes.

No Terrain, generated ring terraces, or production files are changed.  The output is a
Blender-only layout study to judge the scanned-rock silhouette from the lobby camera.
"""

import json
import math
import random
from pathlib import Path

import bpy
from mathutils import Vector


ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "assets/environment/river_kit/rocks/RiverRocks_LOD.blend"
OUT = ROOT / "assets/environment/scanned_valley"
BLEND = OUT / "Valley.blend"
REVIEW = OUT / "Review.png"
OVERVIEW = OUT / "Overview.png"
MANIFEST = OUT / "manifest.json"

# Roblox X/Y/Z -> Blender X/-Z/Y. The river is deliberately the same S curve as LobbyScene.
RIVER = [(-104, 47), (-81, 15), (-63, -21), (-48, -52), (-39, -70),
         (-27, -92), (-32, -116), (-56, -140), (-60, -168), (-39, -200), (-21, -232)]
RNG = random.Random(86211)
PLACEMENTS = []


def roblox_to_blender(x, y, z):
    return (x, -z, y)


def collection(name):
    existing = bpy.data.collections.get(name)
    if existing:
        return existing
    made = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(made)
    return made


def move_to_collection(obj, target):
    for old in list(obj.users_collection):
        old.objects.unlink(obj)
    target.objects.link(obj)


def bounds_center(mesh):
    mins = [min(vertex.co[i] for vertex in mesh.vertices) for i in range(3)]
    maxs = [max(vertex.co[i] for vertex in mesh.vertices) for i in range(3)]
    return Vector(tuple((mins[i] + maxs[i]) * 0.5 for i in range(3)))


def load_centered_templates():
    """Append the actual six low-LOD meshes, retain their packed material/image data."""
    with bpy.data.libraries.load(str(SOURCE), link=False) as (from_data, to_data):
        to_data.objects = [name for name in from_data.objects if name.startswith("RiverRock")]
    templates = []
    for loaded in to_data.objects:
        if not loaded or loaded.type != "MESH":
            continue
        source_name = loaded.name
        centered = loaded.data.copy()
        center = bounds_center(centered)
        for vertex in centered.vertices:
            vertex.co -= center
        centered.name = "ScannedTemplate_" + source_name
        # The appended object itself is never linked into the staged world.
        bpy.data.objects.remove(loaded, do_unlink=True)
        templates.append((source_name, centered))
    if len(templates) != 6:
        raise RuntimeError("Expected six RiverRock templates, got %d" % len(templates))
    return templates


def place_rock(rocks, label, x, z, y, scale, yaw, tier):
    variant_name, template = RNG.choice(rocks)
    obj = bpy.data.objects.new("ScannedRock_%02d_%s" % (len(PLACEMENTS) + 1, label), template)
    floor = -7.0 if tier == "sakura_support" else -18.0
    y = floor - min(v.co.z for v in template.vertices)*scale[2]
    obj.location = roblox_to_blender(x, y, z)
    obj.rotation_euler[2] = math.radians(yaw)
    obj.scale = scale
    move_to_collection(obj, collection("ScannedRiverRocks"))
    PLACEMENTS.append({
        "object": obj.name,
        "template": variant_name,
        "roblox_position": [round(x, 3), round(y, 3), round(z, 3)],
        "blender_position": [round(value, 3) for value in obj.location],
        "scale": [round(value, 3) for value in scale],
        "yaw_degrees": round(yaw, 2),
        "tier": tier,
        "base_height": floor,
        "native_triangles": len(template.polygons),
        "material_names": [material.name for material in template.materials],
    })
    return obj


def bank_rocks(rocks):
    # Two interlocking tiers per river side, 4 rocks per segment. No rock centre enters
    # the 8–10-stud water corridor; partially buried overlaps break all circular patterns.
    for segment, (a, b) in enumerate(zip(RIVER, RIVER[1:]), 1):
        ax, az = a
        bx, bz = b
        dx, dz = bx - ax, bz - az
        length = math.hypot(dx, dz)
        nx, nz = -dz / length, dx / length
        tx, tz = dx / length, dz / length
        midpoint = ((ax + bx) * 0.5, (az + bz) * 0.5)
        for side, side_name in ((-1, "west"), (1, "east")):
            # Water-edge buttress, lower and visually dense.
            offset = RNG.uniform(17.0, 20.0)
            along = RNG.uniform(-length * 0.16, length * 0.16)
            x = midpoint[0] + nx * side * offset + tx * along
            z = midpoint[1] + nz * side * offset + tz * along
            xy = RNG.uniform(4.5, 6.8)
            vertical = RNG.uniform(4.2, 6.5)
            place_rock(rocks, "%02d_%s_inner" % (segment, side_name), x, z, -6.8 + RNG.uniform(-1.4, 1.8),
                       (xy * RNG.uniform(.82, 1.10), xy * RNG.uniform(.88, 1.12), vertical),
                       RNG.uniform(-38, 38), "inner_bank")
            # Outer shoulder overlaps the inner mass and climbs toward the distant valley.
            offset = RNG.uniform(32.0, 40.0)
            along = RNG.uniform(-length * 0.34, length * 0.34)
            x = midpoint[0] + nx * side * offset + tx * along
            z = midpoint[1] + nz * side * offset + tz * along
            xy = RNG.uniform(6.0, 9.0)
            vertical = RNG.uniform(6.0, 9.0)
            place_rock(rocks, "%02d_%s_outer" % (segment, side_name), x, z, 0.2 + RNG.uniform(-1.8, 5.3),
                       (xy * RNG.uniform(.82, 1.12), xy * RNG.uniform(.82, 1.12), vertical),
                       RNG.uniform(-48, 48), "outer_shoulder")


def tree_support(rocks):
    # Clear, non-water footing around the requested sakura anchor (19, -17). The centre
    # remains open for the trunk; five buried asymmetric buttresses carry its root zone.
    root_x, root_z = 19.0, -17.0
    place_rock(rocks, "tree_buried_foundation", root_x, root_z, -12.0, (16,15,8), 13, "sakura_foundation")
    support = [(-8.2, -4.0, 18), (7.1, -6.0, -24), (-8.8, 6.6, 41), (8.4, 7.4, -36), (0.8, 10.1, 8), (12.8, 1.0, 66)]
    for index, (dx, dz, yaw) in enumerate(support, 1):
        spread = RNG.uniform(4.8, 6.8)
        place_rock(rocks, "tree_support_%02d" % index, root_x + dx, root_z + dz, -1.6 + RNG.uniform(-1.2, 2.8),
                   (spread * RNG.uniform(.88, 1.08), spread * RNG.uniform(.88, 1.12), RNG.uniform(5.0, 7.2)),
                   yaw + RNG.uniform(-12, 12), "sakura_support")
    marker = bpy.data.objects.new("SakuraTree_BBoxMarker_render_off", None)
    marker.location = roblox_to_blender(root_x, 8.0, root_z)
    marker.empty_display_type = "CUBE"
    marker.empty_display_size = 18
    marker.hide_render = True
    marker["roblox_tree_anchor"] = [root_x, root_z]
    move_to_collection(marker, collection("TreeSupportMarker"))


def distant_backdrop(rocks):
    # Four oblique high masses stop the lobby view from reading as a flat open void.
    for index, (x, z, y, yaw) in enumerate([(-135,-155,34,-22),(-85,-210,45,31),(-25,-245,60,-38),(75,-170,42,22)], 1):
        horizontal = RNG.uniform(35.0, 45.0)
        place_rock(rocks, "backdrop_%02d" % index, x, z, y,
                   (horizontal * RNG.uniform(.85, 1.12), horizontal * RNG.uniform(.80, 1.10), RNG.uniform(55.0, 70.0)),
                   yaw + RNG.uniform(-15, 15), "distant_backdrop")


def water_material():
    material = bpy.data.materials.new("Staged River Water")
    material.use_nodes = True
    principled = material.node_tree.nodes.get("Principled BSDF")
    principled.inputs["Base Color"].default_value = (0.012, 0.085, 0.13, 1.0)
    principled.inputs["Metallic"].default_value = 0.16
    principled.inputs["Roughness"].default_value = 0.19
    return material


def catmull(p0, p1, p2, p3, t):
    t2, t3 = t * t, t * t * t
    return (
        0.5 * ((2 * p1[0]) + (-p0[0] + p2[0]) * t + (2*p0[0] - 5*p1[0] + 4*p2[0] - p3[0]) * t2 + (-p0[0] + 3*p1[0] - 3*p2[0] + p3[0]) * t3),
        0.5 * ((2 * p1[1]) + (-p0[1] + p2[1]) * t + (2*p0[1] - 5*p1[1] + 4*p2[1] - p3[1]) * t2 + (-p0[1] + 3*p1[1] - 3*p2[1] + p3[1]) * t3),
    )


def build_river_ribbon():
    samples = []
    for i in range(len(RIVER) - 1):
        p0 = RIVER[max(0, i - 1)]
        p1, p2 = RIVER[i], RIVER[i + 1]
        p3 = RIVER[min(len(RIVER) - 1, i + 2)]
        for step in range(4):
            samples.append(catmull(p0, p1, p2, p3, step / 4.0))
    samples.append(RIVER[-1])
    vertices = []
    for i, point in enumerate(samples):
        previous = samples[max(0, i - 1)]
        following = samples[min(len(samples) - 1, i + 1)]
        dx, dz = following[0] - previous[0], following[1] - previous[1]
        length = math.hypot(dx, dz)
        nx, nz = -dz / length, dx / length
        width = 8.0 + (i % 7) * 0.26  # Half-width: full corridor is 16.0–19.12 studs.
        vertices.extend((roblox_to_blender(point[0] + nx * width, -11.7, point[1] + nz * width),
                         roblox_to_blender(point[0] - nx * width, -11.7, point[1] - nz * width)))
    faces = [(i * 2, i * 2 + 1, i * 2 + 3, i * 2 + 2) for i in range(len(samples) - 1)]
    mesh = bpy.data.meshes.new("ScannedValley_RiverRibbon")
    mesh.from_pydata(vertices, [], faces)
    mesh.materials.append(water_material())
    river = bpy.data.objects.new("RiverRibbon_SCurve_16_to_19_studs", mesh)
    collection("RiverRibbon").objects.link(river)
    return samples


def build_foundations(samples):
    """Low support aprons under the separate scans; no height-field landform."""
    mat = bpy.data.materials.new("Buried moss and soil support")
    mat.diffuse_color = (.065,.09,.045,1)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = mat.diffuse_color
    bsdf.inputs["Roughness"].default_value = .95
    for side in (-1,1):
        vertices, faces = [], []
        for i, point in enumerate(samples):
            prev, nxt = samples[max(0,i-1)], samples[min(len(samples)-1,i+1)]
            dx,dz=nxt[0]-prev[0],nxt[1]-prev[1]
            length=math.hypot(dx,dz)
            nx,nz=-dz/length*side,dx/length*side
            width=8.0+(i%7)*.26
            for distance,level in ((width,-11.9),(25,-17),(65,-17),(125,-18)):
                vertices.append(roblox_to_blender(point[0]+nx*distance,level,point[1]+nz*distance))
        for i in range(len(samples)-1):
            for j in range(3):
                face=(i*4+j,(i+1)*4+j,(i+1)*4+j+1,i*4+j+1)
                a,b,c=(Vector(vertices[k]) for k in face[:3])
                faces.append(face if (b-a).cross(c-a).z>0 else face[::-1])
        mesh=bpy.data.meshes.new("BuriedFoundation")
        mesh.from_pydata(vertices,[],faces)
        mesh.materials.append(mat)
        obj=bpy.data.objects.new("BuriedFoundation_%s"%side,mesh)
        collection("BuriedFoundations").objects.link(obj)


def look_at(obj, target):
    obj.rotation_euler = (Vector(target) - obj.location).to_track_quat("-Z", "Y").to_euler()


def add_area(location, energy, size, color, target):
    bpy.ops.object.light_add(type="AREA", location=location)
    light = bpy.context.object
    light.data.energy = energy
    light.data.shape = "DISK"
    light.data.size = size
    light.data.color = color
    look_at(light, target)


def render(camera_location, camera_target, path, lens):
    bpy.ops.object.camera_add(location=camera_location)
    camera = bpy.context.object
    camera.data.lens = lens
    look_at(camera, camera_target)
    bpy.context.scene.camera = camera
    scene = bpy.context.scene
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(camera, do_unlink=True)


def setup_render():
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 1600
    scene.render.resolution_y = 900
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.world = bpy.data.worlds.new("Evening valley world")
    scene.world.use_nodes = True
    background = scene.world.node_tree.nodes.get("Background")
    background.inputs["Color"].default_value = (0.012, 0.021, 0.050, 1.0)
    background.inputs["Strength"].default_value = 0.34
    scene.view_settings.look = "AgX - Medium High Contrast"
    scene.view_settings.exposure = 1.55
    # Moonlit key + warm low fill maintains the moss texture without flattening it.
    add_area((-44, -62, 84), 76000, 55, (0.40, 0.57, 1.0), (-3, 12, 8))
    add_area((38, 12, 37), 36000, 35, (1.0, 0.34, 0.18), (12, 16, 3))
    add_area((-12, 28, 19), 18000, 20, (0.32, 0.84, 0.67), (-10, -35, 0))
    bpy.ops.object.light_add(type="SUN", location=(0, 0, 60))
    moon = bpy.context.object
    moon.data.energy = 1.7
    moon.data.color = (0.42, 0.55, 1.0)
    moon.rotation_euler = (math.radians(26), math.radians(-18), math.radians(-36))


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rocks = load_centered_templates()
    bank_rocks(rocks)
    tree_support(rocks)
    distant_backdrop(rocks)
    samples = build_river_ribbon()
    build_foundations(samples)
    setup_render()

    # Exact requested Roblox lobby camera/focus converted to Blender coordinates.
    render(roblox_to_blender(-11, 28, 55), roblox_to_blender(-3, 27, -12), REVIEW, 22.741)
    # Secondary overview helps judge the whole S curve without changing the required review view.
    render((0, 240, 260), (-35, 110, 0), OVERVIEW, 24)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND))

    native_triangles = sum(item["native_triangles"] for item in PLACEMENTS)
    manifest = {
        "status": "STAGED_LAYOUT_REVIEW_REQUIRED",
        "production_changed": False,
        "source_path": str(SOURCE),
        "source_geometry": {"templates": [name for name, _ in rocks], "source_triangle_range": [1595, 1596], "packed_textures_retained": True},
        "placement_count": len(PLACEMENTS),
        "placements": PLACEMENTS,
        "native_draw_triangle_count": native_triangles,
        "river": {"source_points_roblox_xz": RIVER, "ribbon_sample_count": len(samples), "half_width_studs_range": [8.0, 9.56], "width_studs_range": [16.0,19.12], "water_y": -11.7},
        "tree_support": {"anchor_roblox_xz": [19, -17], "marker_name": "SakuraTree_BBoxMarker_render_off", "support_rock_count": 6, "rendered": False},
        "camera": {"roblox_vertical_fov_degrees":48, "blender_lens_mm":22.741, "roblox_position": [-11, 28, 55], "roblox_focus": [-3, 27, -12], "blender_position": list(roblox_to_blender(-11, 28, 55)), "blender_focus": list(roblox_to_blender(-3, 27, -12))},
        "files": {"blend": str(BLEND), "review": str(REVIEW), "overview": str(OVERVIEW)},
        "constraints": ["no terrain", "no generated circular terraces", "no production changes", "source blend not overwritten"]
    }
    MANIFEST.write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    print(json.dumps({key: manifest[key] for key in ("placement_count", "native_draw_triangle_count", "river", "files")}, indent=2))


if __name__ == "__main__":
    main()
