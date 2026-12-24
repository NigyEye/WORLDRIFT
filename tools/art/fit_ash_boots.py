"""Fit the Meshy Ash Hunter's boots and trousers to the classic R15 rig."""

import json
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import barycentric_transform, closest_point_on_tri

sys.path.insert(0, str(Path(__file__).resolve().parent))
from export_meshy_armor import base_color, encode

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "assets/meshy/ash_hunter/game_mesh/model.glb"
REVIEW = ROOT / "assets/meshy/ash_hunter/classic_armor/boots"
OUTPUT = ROOT / "qa/build/ash_boots"
BOOT_TOP = -.65
ANKLE_CUT = -.845
THIGH_TOP = -.284
SOCKET_CENTERS = {"UpperLeg": (-.88, 0), "LowerLeg": (-1.94, 0), "Foot": (-2.78, -.13)}


def bound(vectors):
    low = Vector(min(value[axis] for value in vectors) for axis in range(3))
    high = Vector(max(value[axis] for value in vectors) for axis in range(3))
    return low, high


def cut(mesh, axis, coordinate, sign):
    position = [0, 0, 0]
    normal = [0, 0, 0]
    position[axis] = coordinate
    normal[axis] = sign
    bmesh.ops.bisect_plane(
        mesh, geom=[*mesh.verts, *mesh.edges, *mesh.faces], dist=1e-6,
        plane_co=position, plane_no=normal, clear_outer=True,
    )


def remove_nonmanifold_faces(mesh):
    for edge in list(mesh.edges):
        faces = list(edge.link_faces)
        if len(faces) > 2:
            faces.sort(key=lambda face: face.calc_area())
            for face in faces[:-2]:
                mesh.faces.remove(face)
    loose = [edge for edge in mesh.edges if not edge.link_faces]
    bmesh.ops.delete(mesh, geom=loose, context="EDGES")


def repair_shell(mesh):
    remove_nonmanifold_faces(mesh)
    rim = [edge for edge in mesh.edges if edge.is_boundary]
    caps = bmesh.ops.holes_fill(mesh, edges=rim, sides=0)["faces"]
    uv = mesh.loops.layers.uv.verify()
    for face in caps:
        face.material_index = 1
        for loop in face.loops:
            loop[uv].uv = Vector((.5 + loop.vert.co.x * .4, .5 + loop.vert.co.y * .4))
    for face in mesh.faces:
        for loop in face.loops:
            value = loop[uv].uv
            loop[uv].uv = Vector(min(1.0, max(0.0, component)) for component in value)
    bmesh.ops.triangulate(mesh, faces=list(mesh.faces))
    remove_nonmanifold_faces(mesh)
    bmesh.ops.recalc_face_normals(mesh, faces=list(mesh.faces))


def keep_main_shell(data):
    mesh = bmesh.new()
    mesh.from_mesh(data)
    remaining = set(mesh.verts)
    islands = []
    while remaining:
        seed = remaining.pop()
        island = [seed]
        for vertex in island:
            for edge in vertex.link_edges:
                other = edge.other_vert(vertex)
                if other in remaining:
                    island.append(other)
                    remaining.remove(other)
        islands.append(island)
    main = max(islands, key=len)
    bmesh.ops.delete(mesh, geom=[v for island in islands if island is not main for v in island], context="VERTS")
    bmesh.ops.recalc_face_normals(mesh, faces=list(mesh.faces))
    mesh.to_mesh(data)
    mesh.free()


def fitted_piece(shell, source, socket, xy_min, xy_max, samplers):
    mesh = shell.copy()
    foot = socket.endswith("Foot")
    thigh = socket.endswith("UpperLeg")
    if not thigh:
        cut(mesh, 2, ANKLE_CUT, 1 if foot else -1)
    bmesh.ops.delete(mesh, geom=[v for v in mesh.verts if not v.link_faces], context="VERTS")
    bmesh.ops.remove_doubles(mesh, verts=list(mesh.verts), dist=1e-5)
    original_low, original_high = bound([v.co for v in mesh.verts])
    if thigh:
        target_low, target_high = -1.465, -.295
    elif foot:
        target_low, target_high = -3.10, -2.461
    else:
        target_low, target_high = -2.493, -1.37
    side = -.43 if socket.startswith("Left") else .43
    for vertex in mesh.verts:
        x, y, z = vertex.co
        x = (x - xy_min.x) / (xy_max.x - xy_min.x)
        y = (y - xy_min.y) / (xy_max.y - xy_min.y)
        z = (z - original_low.z) / (original_high.z - original_low.z)
        if thigh:
            width = .74 + .08 * z
            depth = .79 + .15 * z
            forward = -.015 - .04 * z
        else:
            width = .76 if foot else .76 + .11 * (1 - z) ** 3
            depth = 1.10 if foot else 1.10 + .14 * (1 - z) ** 3
            forward = -.10
        vertex.co = Vector((-side + (x - .5) * width, forward + (y - .5) * depth,
                            target_low + z * (target_high - target_low)))

    obj = finish_piece(mesh, source, socket, samplers)
    # Keep the exported sole on the source rig's floor after voxel reconstruction.
    if foot:
        floor = min(vertex.co.z for vertex in obj.data.vertices)
        for vertex in obj.data.vertices:
            vertex.co.z += target_low - floor
    return obj


def finish_piece(mesh, source, socket, samplers, *, lining="Dark ankle lining", voxel_size=.015, triangle_limit=1050):
    bmesh.ops.dissolve_degenerate(mesh, edges=list(mesh.edges), dist=.00003)
    repair_shell(mesh)
    data = bpy.data.meshes.new(socket)
    mesh.to_mesh(data)
    mesh.free()

    obj = bpy.data.objects.new(socket, data)
    bpy.context.collection.objects.link(obj)
    data.materials.append(source.data.materials[0])
    data.materials.append(bpy.data.materials[lining])
    data.calc_loop_triangles()
    locations = [vertex.co.copy() for vertex in data.vertices]
    original_uv = data.uv_layers.active.data
    donor_triangles = [(tuple(triangle.vertices),
                        [Vector((*original_uv[i].uv, 0)) for i in triangle.loops],
                        triangle.material_index) for triangle in data.loop_triangles]
    donor_surface = BVHTree.FromPolygons(locations, [t[0] for t in donor_triangles], all_triangles=True)

    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    remesh = obj.modifiers.new("Closed shell", "REMESH")
    remesh.mode = "VOXEL"
    remesh.voxel_size = voxel_size
    bpy.ops.object.modifier_apply(modifier=remesh.name)
    decimate = obj.modifiers.new("Runtime mesh", "DECIMATE")
    decimate.ratio = min(1.0, triangle_limit / sum(max(1, len(p.vertices) - 2) for p in obj.data.polygons))
    decimate.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier=decimate.name)

    data = obj.data
    keep_main_shell(data)
    data.uv_layers.new(name="Meshy base color")
    uv = data.uv_layers.active.data
    for polygon in data.polygons:
        _, _, nearest, _ = donor_surface.find_nearest(polygon.center)
        vertices, original_corners, material = donor_triangles[nearest]
        polygon.material_index = material
        for loop_index in polygon.loop_indices:
            pos = data.vertices[data.loops[loop_index].vertex_index].co
            projected, _, index, _ = donor_surface.find_nearest(pos.lerp(polygon.center, .08))
            vert_ids, corners, corner_material = donor_triangles[index]
            if corner_material == material:
                supported = [locations[i] for i in vert_ids]
            else:
                supported = [locations[i] for i in vertices]
                corners = original_corners
                projected = closest_point_on_tri(pos, *supported)
            sample = barycentric_transform(projected, *supported, *corners)
            uv[loop_index].uv = Vector(min(1.0, max(0.0, value)) for value in sample[:2])
        polygon.use_smooth = True
    color = data.color_attributes.new(name="BootColor", type="BYTE_COLOR", domain="POINT")
    for vertex in data.vertices:
        projected, _, index, _ = donor_surface.find_nearest(vertex.co)
        vertices, corners, material = donor_triangles[index]
        sample = barycentric_transform(projected, *(locations[i] for i in vertices), *corners)
        # A single color per vertex prevents atlas-island seams reappearing as
        # stretched strips on the simplified mesh.
        srgb = samplers[material](Vector(tuple(min(1.0, max(0.0, value)) for value in sample[:2])))
        color.data[vertex.index].color_srgb = tuple(value / 255 for value in srgb) + (1.0,)
    data.color_attributes.active_color = color
    obj.select_set(False)
    return obj


def mirrored_boot(obj):
    right = obj.copy()
    right.name = obj.name.replace("Left", "Right", 1)
    right.data = obj.data.copy()
    right.data.transform(Matrix.Diagonal((-1, 1, 1, 1)))
    right.data.flip_normals()
    bpy.context.collection.objects.link(right)
    return right


def export_piece(obj, output, asset_name, socket_center=None):
    mesh = obj.data
    mesh.calc_loop_triangles()
    colors = mesh.color_attributes["BootColor"].data
    triangles = []
    for triangle in mesh.loop_triangles:
        corners = []
        for index in triangle.loops:
            vertex = mesh.loops[index].vertex_index
            position = mesh.vertices[vertex].co
            normal = mesh.corner_normals[index].vector
            corners.append(((-position.x, position.z, position.y),
                            (-normal.x, normal.z, normal.y),
                            tuple(round(value * 255) for value in colors[vertex].color_srgb[:3])))
        triangles.append(corners)
    low, high = bound([position for triangle in triangles for position, _, _ in triangle])
    size = high - low
    center = (low + high) / 2
    socket = obj.name
    if socket_center is None:
        suffix = socket[4:] if socket.startswith("Left") else socket[5:]
        height, depth = SOCKET_CENTERS[suffix]
        socket_center = Vector((-.43 if socket.startswith("Left") else .43, height, depth))
    piece_name = f"AshBoot{socket}" if asset_name == "ash_boots" else f"{asset_name}_{socket}"
    rows = []
    for index, payload in enumerate(encode(triangles, center, max(size), False)):
        name = f"{asset_name}_{socket}{index}"
        (output / f"{name}.luau").write_text(f'return "{payload}"\n', encoding="utf-8")
        dims = ",".join(f"{value:.6f}" for value in size)
        offset = ",".join(f"{value:.6f}" for value in center - socket_center)
        rows.append(f'\t{{"{socket}", script.Parent.{name}, "{piece_name}", '
                    f'Vector3.new({dims}), CFrame.new({offset}), true}},')
    return rows, {"triangles": len(triangles), "low": list(low), "high": list(high)}


def main():
    thighs = "--thighs" in sys.argv
    asset_name = "ash_trousers" if thighs else "ash_boots"
    output = OUTPUT.with_name(asset_name)
    review = REVIEW.with_name("trousers") if thighs else REVIEW
    output.mkdir(parents=True, exist_ok=True)
    review.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(SOURCE))
    source = next(obj for obj in bpy.context.scene.objects if obj.type == "MESH")
    lining = bpy.data.materials.new("Dark ankle lining")
    lining.use_nodes = True
    lining.diffuse_color = (.085, .047, .028, 1)
    lining.node_tree.nodes.get("Principled BSDF").inputs["Base Color"].default_value = lining.diffuse_color
    samplers = [base_color(source.data.materials[0]), base_color(lining)]
    rows, report = [], {}
    boot = bmesh.new()
    boot.from_mesh(source.data)
    boot.transform(source.matrix_world)
    cut(boot, 0, .092 if thighs else .115, -1)
    if thighs:
        cut(boot, 2, BOOT_TOP, -1)
        cut(boot, 2, THIGH_TOP, 1)
    else:
        cut(boot, 2, BOOT_TOP, 1)
    bmesh.ops.delete(boot, geom=[v for v in boot.verts if not v.link_faces], context="VERTS")
    low, high = bound([v.co for v in boot.verts])
    for suffix in ("UpperLeg",) if thighs else ("LowerLeg", "Foot"):
        left = fitted_piece(boot, source, "Left" + suffix, low, high, samplers)
        for obj in (left, mirrored_boot(left)):
            pieces, metrics = export_piece(obj, output, asset_name)
            rows.extend(pieces)
            report[obj.name] = metrics
    boot.free()
    bpy.data.objects.remove(source, do_unlink=True)
    review_material = bpy.data.materials.new("Baked boot leather")
    review_material.use_nodes = True
    vertex_color = review_material.node_tree.nodes.new("ShaderNodeVertexColor")
    vertex_color.layer_name = "BootColor"
    shader = review_material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value = .83
    review_material.node_tree.links.new(vertex_color.outputs["Color"], shader.inputs["Base Color"])
    for obj in bpy.context.scene.objects:
        if obj.type != "MESH":
            continue
        obj.data.materials.clear()
        obj.data.materials.append(review_material)
        for polygon in obj.data.polygons:
            polygon.material_index = 0
    (output / f"{asset_name}.luau").write_text(
        "return {version = 2, sections = {\n" + "\n".join(rows) + "\n}}\n", encoding="utf-8")
    (review / "fitting.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    bpy.ops.file.pack_all()
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(review / ("AshTrousers.blend" if thighs else "AshBoots.blend")))


if __name__ == "__main__":
    main()
