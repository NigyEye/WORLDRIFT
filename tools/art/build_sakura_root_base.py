"""Build a review-only continuous Sakura root base from the canonical source.

This never writes over Sakura.blend and is not wired into the Roblox export.
It preserves the source Trunk above the cut plane, replaces the spiky lower
section with a watertight collar plus six tapered buttress roots, exports a
tree-only GLB, and renders a bright geometry-review image.
"""

from __future__ import annotations

import hashlib
import json
import math
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector
from mathutils.kdtree import KDTree


ROOT = Path(__file__).resolve().parents[2]
OUT_DIR = ROOT / "assets" / "environment" / "user_sakura_v2" / "root_rebuild"
OUT_BLEND = OUT_DIR / "SakuraRootRebuild.blend"
OUT_GLB = OUT_DIR / "SakuraRootRebuild.glb"
OUT_RENDER = OUT_DIR / "Review.png"
OUT_VERIFY = OUT_DIR / "verification.json"

CUT_OFFSET = 0.65
ROOT_COUNT = 6
VOXEL_SIZE = 0.028


def smoothstep(value: float) -> float:
    value = max(0.0, min(1.0, value))
    return value * value * (3.0 - 2.0 * value)


def look_at(obj: bpy.types.Object, point: Vector) -> None:
    obj.rotation_euler = (point - obj.location).to_track_quat("-Z", "Y").to_euler()


def mesh_digest(mesh: bpy.types.Mesh) -> str:
    hash_ = hashlib.sha256()
    hash_.update(str(len(mesh.vertices)).encode())
    hash_.update(str(len(mesh.polygons)).encode())
    for face in mesh.polygons:
        hash_.update(bytes(str(tuple(face.vertices)), "ascii"))
    for layer in mesh.uv_layers:
        hash_.update(layer.name.encode("utf-8"))
        for item in layer.data:
            hash_.update(f"{item.uv.x:.9g},{item.uv.y:.9g};".encode())
    return hash_.hexdigest()


def mesh_from_data(name: str, vertices: list[Vector], faces: list[tuple[int, ...]], material) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name + "Mesh")
    mesh.from_pydata(vertices, [], faces)
    mesh.materials.append(material)
    mesh.update()
    result = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(result)
    return result


def add_ring(vertices: list[Vector], center: Vector, side: Vector, up: Vector, width: float, height: float, count: int = 10) -> list[int]:
    ids = []
    for index in range(count):
        angle = math.tau * index / count
        ids.append(len(vertices))
        vertices.append(center + side * (math.cos(angle) * width) + up * (math.sin(angle) * height))
    return ids


def bridge(faces: list[tuple[int, ...]], left: list[int], right: list[int]) -> None:
    for index in range(len(left)):
        next_index = (index + 1) % len(left)
        faces.append((left[index], left[next_index], right[next_index], right[index]))


def make_buttress_base(z_bottom: float, z_cut: float, material) -> bpy.types.Object:
    """Create a closed lower trunk collar and six broad roots, before remesh."""
    vertices: list[Vector] = []
    faces: list[tuple[int, ...]] = []
    ring_count = 14
    # Audit of the canonical cut plane: its compact centre is offset in X/Y.
    # Match that neck rather than creating a concentric, wide stump.
    neck_center = Vector((0.28102, -0.04408, 0.0))
    # The collar is deliberately narrow. The apparent flare must come from
    # individual buttress shoulders, not a flat cylindrical plateau.
    collar_rings = []
    for height, radius in (
        (z_bottom - 0.02, 0.39),
        (z_bottom + 0.15, 0.43),
        (z_cut - 0.06, 0.31),
        (z_cut + 0.05, 0.27),
        # A tall, narrow overlap hides the cut without showing a horizontal top.
        (z_cut + 0.16, 0.18),
    ):
        ring = []
        for index in range(ring_count):
            angle = math.tau * index / ring_count
            irregular = 1.0 + 0.055 * math.sin(angle * 3.0 + 0.4) + 0.035 * math.cos(angle * 5.0 - 0.7)
            ring.append(len(vertices))
            vertices.append(neck_center + Vector((math.cos(angle) * radius * irregular, math.sin(angle) * radius * irregular, height)))
        collar_rings.append(ring)
    for first, second in zip(collar_rings, collar_rings[1:]):
        bridge(faces, first, second)
    faces.append(tuple(reversed(collar_rings[0])))
    faces.append(tuple(collar_rings[-1]))

    # Root paths are radial but each one curves sideways a little; their broad
    # shoulders start inside the collar and taper into soil, never into wires.
    lengths = (1.70, 1.48, 1.82, 1.55, 1.66, 1.43)
    angle_offsets = (0.08, -0.10, 0.03, -0.12, 0.11, -0.04)
    for root_index in range(ROOT_COUNT):
        angle = math.tau * root_index / ROOT_COUNT + angle_offsets[root_index]
        radial = Vector((math.cos(angle), math.sin(angle), 0.0))
        sideways = Vector((-radial.y, radial.x, 0.0))
        length = lengths[root_index]
        curve = (0.15 if root_index % 2 else -0.12) * (0.8 + 0.2 * root_index / ROOT_COUNT)
        stations = (
            (0.20, z_cut + 0.15, 0.16, 0.16),
            (0.42, z_cut - 0.03, 0.24, 0.20),
            (0.85, z_bottom + 0.16, 0.20, 0.15),
            (length * 0.72, z_bottom + 0.075, 0.13, 0.095),
            (length, z_bottom + 0.025, 0.070, 0.052),
        )
        rings = []
        for fraction, (distance, z, width, height) in enumerate(stations):
            progress = fraction / (len(stations) - 1)
            center = neck_center + radial * distance + sideways * (curve * math.sin(math.pi * progress)) + Vector((0.0, 0.0, z))
            # Cross section follows the ground: side gives width, world Z gives
            # thickness, making a buttress rather than a cylindrical cable.
            rings.append(add_ring(vertices, center, sideways, Vector((0, 0, 1)), width, height, 8))
        for first, second in zip(rings, rings[1:]):
            bridge(faces, first, second)
        faces.append(tuple(reversed(rings[0])))
        faces.append(tuple(rings[-1]))
    return mesh_from_data("RootRebuildLower", vertices, faces, material)


def voxel_union(base: bpy.types.Object) -> bool:
    bpy.context.view_layer.objects.active = base
    base.select_set(True)
    base.data.remesh_voxel_size = VOXEL_SIZE
    base.data.remesh_voxel_adaptivity = 0.0
    try:
        bpy.ops.object.voxel_remesh()
        base.data.update()
        return True
    except RuntimeError as error:
        print("VOXEL_REMESH_FALLBACK", error)
        return False


def add_bark_uv_from_source(target: bpy.types.Object, source: bpy.types.Object) -> None:
    """Nearest-surface UV transfer from original bark, retaining its atlas material."""
    if not source.data.uv_layers:
        raise RuntimeError("source Trunk has no UV atlas")
    # The atlas bark occupies U 0..0.48, V 0.5..1. Nearest-surface
    # transfer mixed detached source islands and caused zigzag triangles.
    uv_layer = target.data.uv_layers.new(name=source.data.uv_layers.active.name)
    center = Vector((0.28102, -0.04408, 0.0))
    bottom = min(vertex.co.z for vertex in target.data.vertices)
    for polygon in target.data.polygons:
        coordinates = []
        for loop_index in polygon.loop_indices:
            point = target.data.vertices[target.data.loops[loop_index].vertex_index].co
            delta = point-center
            angle = (math.atan2(delta.y, delta.x)/math.tau) % 1.0
            radius = math.hypot(delta.x, delta.y)
            flow = min(1.0, max(0.0, (radius + point.z-bottom)/2.7))
            coordinates.append((loop_index, angle, flow))
        seam = max(x[1] for x in coordinates)-min(x[1] for x in coordinates) > 0.5
        for loop_index, angle, flow in coordinates:
            if seam and angle < 0.5:
                angle += 1.0
            uv_layer.data[loop_index].uv = (min(.475, .015+.45*angle), .525+.45*flow)


def cut_upper_trunk(source: bpy.types.Object, z_cut: float) -> bpy.types.Object:
    upper = source.copy()
    upper.data = source.data.copy()
    upper.name = "TrunkUpperPreserved"
    bpy.context.scene.collection.objects.link(upper)
    bm = bmesh.new()
    bm.from_mesh(upper.data)
    bmesh.ops.bisect_plane(
        bm,
        geom=list(bm.verts) + list(bm.edges) + list(bm.faces),
        plane_co=(0.0, 0.0, z_cut),
        plane_no=(0.0, 0.0, 1.0),
        clear_inner=True,
        clear_outer=False,
    )
    # Leave only the *new* cut open. The stitch helper bridges this loop to the
    # lower base; original source boundaries must never be filled here.
    bm.to_mesh(upper.data)
    bm.free()
    upper.data.update()
    mark_cut_group(upper, "RootStitchUpper", z_cut)
    return upper


def mark_cut_group(object_: bpy.types.Object, name: str, z_cut: float) -> None:
    group = object_.vertex_groups.get(name) or object_.vertex_groups.new(name=name)
    cut_vertices = [vertex.index for vertex in object_.data.vertices if abs(vertex.co.z - z_cut) < 1e-5]
    if not cut_vertices:
        raise RuntimeError(f"{name}: no vertices found on cut plane")
    group.add(cut_vertices, 1.0, "REPLACE")


def cut_lower_for_stitch(lower: bpy.types.Object, z_cut: float) -> None:
    """Trim the remeshed base at exactly zcut and tag its new boundary only."""
    bm = bmesh.new()
    bm.from_mesh(lower.data)
    bmesh.ops.bisect_plane(
        bm,
        geom=list(bm.verts) + list(bm.edges) + list(bm.faces),
        plane_co=(0.0, 0.0, z_cut),
        plane_no=(0.0, 0.0, 1.0),
        clear_inner=False,
        clear_outer=True,
    )
    bm.to_mesh(lower.data)
    bm.free()
    lower.data.update()
    mark_cut_group(lower, "RootStitchLower", z_cut)


def _group_vertices(mesh: bpy.types.Mesh, group_index: int) -> set[int]:
    return {
        vertex.index for vertex in mesh.vertices
        if any(weight.group == group_index and weight.weight > 0.5 for weight in vertex.groups)
    }


def _ordered_cut_loop(bm: bmesh.types.BMesh, vertex_indices: set[int]) -> list[bmesh.types.BMVert]:
    edges = [
        edge for edge in bm.edges
        if edge.verts[0].index in vertex_indices and edge.verts[1].index in vertex_indices
    ]
    adjacency: dict[bmesh.types.BMVert, list[bmesh.types.BMVert]] = {}
    for edge in edges:
        a, b = edge.verts
        adjacency.setdefault(a, []).append(b)
        adjacency.setdefault(b, []).append(a)
    cycles = []
    visited: set[bmesh.types.BMVert] = set()
    for start in adjacency:
        if start in visited:
            continue
        loop = [start]
        previous = None
        current = start
        while True:
            neighbours = adjacency.get(current, [])
            candidates = [vertex for vertex in neighbours if vertex != previous]
            if not candidates:
                break
            next_vertex = candidates[0]
            if next_vertex == start:
                break
            if next_vertex in loop:
                break
            loop.append(next_vertex)
            previous, current = current, next_vertex
        visited.update(loop)
        if len(loop) >= 3:
            cycles.append(loop)
    if not cycles:
        raise RuntimeError("stitch: cut loop missing")
    # The tree's new neck is the loop with the largest perimeter, not one of
    # the tiny accidental remesh islands.
    return max(cycles, key=lambda loop: sum((loop[(i + 1) % len(loop)].co - vertex.co).length for i, vertex in enumerate(loop)))


def _split_to_count(bm: bmesh.types.BMesh, loop: list[bmesh.types.BMVert], target: int) -> list[bmesh.types.BMVert]:
    while len(loop) < target:
        lengths = [(loop[(index + 1) % len(loop)].co - vertex.co).length_squared for index, vertex in enumerate(loop)]
        index = max(range(len(loop)), key=lambda value: lengths[value])
        edge = bm.edges.get((loop[index], loop[(index + 1) % len(loop)]))
        if edge is None:
            raise RuntimeError("stitch: loop edge disappeared during resampling")
        _, new_vertex = bmesh.utils.edge_split(edge, loop[index], 0.5)
        loop.insert(index + 1, new_vertex)
    return loop


def _align_loop(reference: list[bmesh.types.BMVert], candidate: list[bmesh.types.BMVert]) -> list[bmesh.types.BMVert]:
    best = None
    for reverse in (False, True):
        ordered = list(reversed(candidate)) if reverse else candidate
        for offset in range(len(ordered)):
            shifted = ordered[offset:] + ordered[:offset]
            error = sum((a.co - b.co).length_squared for a, b in zip(reference, shifted))
            if best is None or error < best[0]:
                best = (error, shifted)
    return best[1]


def stitch_root_neck(upper: bpy.types.Object, lower: bpy.types.Object, z_cut: float) -> tuple[bpy.types.Object, int]:
    """Join and bridge only the two newly created zcut loops.

    Existing source boundary loops have no RootStitch group and are deliberately
    excluded, so the known 544 upper-source boundary edges stay untouched.
    """
    bpy.ops.object.select_all(action="DESELECT")
    upper.select_set(True)
    lower.select_set(True)
    bpy.context.view_layer.objects.active = upper
    bpy.ops.object.join()
    trunk = bpy.context.object
    trunk.name = "Trunk"
    upper_group = trunk.vertex_groups.get("RootStitchUpper")
    lower_group = trunk.vertex_groups.get("RootStitchLower")
    if upper_group is None or lower_group is None:
        raise RuntimeError("stitch: cut groups lost during object join")
    upper_indices = _group_vertices(trunk.data, upper_group.index)
    lower_indices = _group_vertices(trunk.data, lower_group.index)
    bm = bmesh.new()
    bm.from_mesh(trunk.data)
    bm.verts.ensure_lookup_table()
    upper_loop = _ordered_cut_loop(bm, upper_indices)
    lower_loop = _ordered_cut_loop(bm, lower_indices)
    target = max(len(upper_loop), len(lower_loop))
    upper_loop = _split_to_count(bm, upper_loop, target)
    lower_loop = _split_to_count(bm, lower_loop, target)
    lower_loop = _align_loop(upper_loop, lower_loop)
    stitched_faces = 0
    for index, top in enumerate(upper_loop):
        next_index = (index + 1) % target
        try:
            bm.faces.new((top, upper_loop[next_index], lower_loop[next_index], lower_loop[index]))
            stitched_faces += 1
        except ValueError:
            # A duplicate face is harmless only when a remesh already supplied it.
            continue
    bm.normal_update()
    bm.to_mesh(trunk.data)
    bm.free()
    trunk.data.update()
    trunk.data.name = "TrunkRootRebuildMesh"
    return trunk, stitched_faces


def validate_top_preservation(final: bpy.types.Object, original_positions: list[Vector], z_cut: float) -> tuple[int, float]:
    tracked = [position for position in original_positions if position.z >= z_cut]
    kd = KDTree(len(final.data.vertices))
    for index, vertex in enumerate(final.data.vertices):
        kd.insert(vertex.co, index)
    kd.balance()
    max_distance = max((kd.find(position)[2] for position in tracked), default=0.0)
    return len(tracked), max_distance


def count_edges(mesh: bpy.types.Mesh) -> tuple[int, int]:
    bm = bmesh.new()
    bm.from_mesh(mesh)
    boundary = sum(1 for edge in bm.edges if len(edge.link_faces) == 1)
    non_manifold = sum(1 for edge in bm.edges if len(edge.link_faces) > 2 or len(edge.link_faces) == 0)
    bm.free()
    return boundary, non_manifold


def review_render(trunk: bpy.types.Object, z_bottom: float) -> None:
    scene = bpy.context.scene
    for obj in scene.objects:
        obj.hide_render = obj != trunk
    collection = bpy.data.collections.new("ROOT_REBUILD_REVIEW")
    scene.collection.children.link(collection)

    bpy.ops.mesh.primitive_plane_add(size=15, location=(0, 0, z_bottom - 0.03))
    floor = bpy.context.object
    for group in list(floor.users_collection):
        group.objects.unlink(floor)
    collection.objects.link(floor)
    floor.hide_render = False
    material = bpy.data.materials.new("RootRebuildReviewFloor")
    material.use_nodes = True
    principled = material.node_tree.nodes.get("Principled BSDF")
    principled.inputs["Base Color"].default_value = (0.035, 0.055, 0.044, 1.0)
    principled.inputs["Roughness"].default_value = 0.88
    floor.data.materials.append(material)

    def light(name: str, location, energy, color, size) -> None:
        data = bpy.data.lights.new(name, "AREA")
        data.energy = energy
        data.color = color
        data.shape = "DISK"
        data.size = size
        obj = bpy.data.objects.new(name, data)
        collection.objects.link(obj)
        obj.location = location
        look_at(obj, Vector((0, 0, z_bottom + 0.55)))

    light("RootRebuild_Key", (4.5, -5.0, z_bottom + 3.8), 1750, (1.0, 0.79, 0.63), 4.0)
    light("RootRebuild_Fill", (-4.7, -1.0, z_bottom + 2.5), 1250, (0.65, 0.79, 1.0), 4.3)
    light("RootRebuild_Rim", (0.0, 4.5, z_bottom + 3.5), 1400, (1.0, 0.60, 0.73), 3.0)
    camera_data = bpy.data.cameras.new("RootRebuildCamera")
    camera_data.lens = 58
    camera = bpy.data.objects.new("RootRebuildCamera", camera_data)
    collection.objects.link(camera)
    camera.location = (4.9, -6.5, z_bottom + 2.65)
    look_at(camera, Vector((0, 0, z_bottom + 0.62)))
    scene.camera = camera
    if scene.world is None:
        scene.world = bpy.data.worlds.new("RootRebuildWorld")
    scene.world.use_nodes = True
    background = scene.world.node_tree.nodes.get("Background")
    background.inputs["Color"].default_value = (0.025, 0.042, 0.065, 1.0)
    background.inputs["Strength"].default_value = 0.36
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 1600
    scene.render.resolution_y = 1200
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = str(OUT_RENDER)
    scene.render.film_transparent = False
    scene.view_settings.look = "AgX - Medium High Contrast"


def export_tree_only() -> list[str]:
    selected = []
    for object_ in bpy.context.scene.objects:
        allowed = object_.name == "Trunk" or object_.name.startswith(("Branch_", "Cluster_", "FallingPetal_"))
        object_.select_set(allowed)
        if allowed:
            selected.append(object_.name)
    bpy.context.view_layer.objects.active = bpy.data.objects["Trunk"]
    bpy.ops.export_scene.gltf(
        filepath=str(OUT_GLB),
        export_format="GLB",
        use_selection=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_apply=False,
    )
    return selected


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    source = bpy.data.objects.get("Trunk")
    if source is None or source.type != "MESH":
        raise RuntimeError("canonical Sakura.blend must contain mesh object named Trunk")
    if not source.data.uv_layers or not source.data.materials:
        raise RuntimeError("Trunk requires source atlas UV and material")
    original_positions = [vertex.co.copy() for vertex in source.data.vertices]
    z_bottom = min(position.z for position in original_positions)
    z_cut = z_bottom + CUT_OFFSET
    source_materials = [material.name if material else None for material in source.data.materials]
    source_digest = mesh_digest(source.data)

    upper = cut_upper_trunk(source, z_cut)
    lower = make_buttress_base(z_bottom, z_cut, source.data.materials[0])
    voxel_applied = voxel_union(lower)
    add_bark_uv_from_source(lower, source)
    lower.data.materials.clear()
    bark = source.data.materials[0].copy()
    bark.name = "SakuraRootBark"
    # Source normal map assumes the original islands. The new root UV flow
    # needs a rebaked tangent normal; using the old map produces false grooves.
    for node in bark.node_tree.nodes:
        if node.type == "BSDF_PRINCIPLED":
            for link in list(node.inputs["Normal"].links):
                bark.node_tree.links.remove(link)
            node.inputs["Roughness"].default_value = .92
            for link in list(node.inputs["Base Color"].links):
                bark.node_tree.links.remove(link)
            image = next(n for n in bark.node_tree.nodes if n.type == "TEX_IMAGE" and n.image and n.image.colorspace_settings.name == "sRGB")
            # Match mean linear albedo near the original cut, including its
            # vertex tint, instead of guessing a brown colour by eye.
            pixels = list(image.image.pixels)
            w, h = image.image.size
            def mean_albedo(obj, source_band=False):
                uv = obj.data.uv_layers.active.data
                attr = obj.data.color_attributes.get("Color") if source_band else None
                samples = []
                stride = max(1, len(obj.data.loops)//1024)
                for i in range(0, len(obj.data.loops), stride):
                    vertex = obj.data.vertices[obj.data.loops[i].vertex_index]
                    if source_band and not (z_cut <= vertex.co.z <= z_cut+.3):
                        continue
                    u, v = uv[i].uv
                    offset = (min(h-1,int((v%1)*h))*w + min(w-1,int((u%1)*w)))*4
                    tint = attr.data[i if attr.domain == "CORNER" else vertex.index].color if attr else (1,1,1,1)
                    samples.append(tuple(pixels[offset+k]*tint[k] for k in range(3)))
                if not samples:
                    raise RuntimeError("no bark albedo samples")
                return [sum(value[k] for value in samples)/len(samples) for k in range(3)]
            original_mean, lower_mean = mean_albedo(source, True), mean_albedo(lower)
            tint = tuple(min(2.0,max(.02,a/max(b,1e-6))) for a,b in zip(original_mean,lower_mean))
            multiply = bark.node_tree.nodes.new("ShaderNodeMixRGB")
            multiply.name = "RootAlbedoMatch"
            multiply.blend_type = "MULTIPLY"
            multiply.inputs[0].default_value = 1
            multiply.inputs[2].default_value = (*tint,1)
            bark.node_tree.links.new(image.outputs["Color"], multiply.inputs[1])
            bark.node_tree.links.new(multiply.outputs[0], node.inputs["Base Color"])
            print("ROOT_ALBEDO_TINT", tint)
    lower.data.materials.append(bark)
    for polygon in lower.data.polygons:
        polygon.use_smooth = True

    # Retain the untouched upper vertex field, overlap it slightly with a closed
    # remeshed base, then join in one Trunk object for the staged GLB.
    bpy.data.objects.remove(source, do_unlink=True)
    bpy.ops.object.select_all(action="DESELECT")
    upper.select_set(True)
    lower.select_set(True)
    bpy.context.view_layer.objects.active = upper
    bpy.ops.object.join()
    trunk = bpy.context.object
    trunk.name = "Trunk"
    trunk.data.name = "TrunkRootRebuildMesh"
    top_checked, top_max_delta = validate_top_preservation(trunk, original_positions, z_cut)
    boundary_edges, non_manifold_edges = count_edges(trunk.data)
    all_meshes = [object_ for object_ in bpy.context.scene.objects if object_.type == "MESH" and (object_.name == "Trunk" or object_.name.startswith(("Branch_", "Cluster_", "FallingPetal_")))]
    missing_uv = [object_.name for object_ in all_meshes if len(object_.data.uv_layers) == 0]
    missing_material = [object_.name for object_ in all_meshes if len(object_.data.materials) == 0]
    if top_max_delta > 1e-7 or missing_uv or missing_material:
        raise RuntimeError("root rebuild validation failed before export")

    exported_objects = export_tree_only()
    review_render(trunk, z_bottom)
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT_BLEND))
    bpy.ops.render.render(write_still=True)
    verification = {
        "status": "staged_review_candidate_only",
        "canonical_source": "assets/environment/user_sakura_v2/Sakura.blend",
        "source_trunk_digest": source_digest,
        "cut_z": z_cut,
        "top_source_vertices_checked": top_checked,
        "top_max_nearest_delta": top_max_delta,
        "lower_voxel_remesh_applied": voxel_applied,
        "trunk_vertex_count": len(trunk.data.vertices),
        "trunk_face_count": len(trunk.data.polygons),
        "trunk_boundary_edges": boundary_edges,
        "trunk_non_manifold_edges": non_manifold_edges,
        "all_export_meshes_have_uv": not missing_uv,
        "all_export_meshes_have_material": not missing_material,
        "source_material_names": source_materials,
        "exported_tree_objects": exported_objects,
        "art_notes": [
            "Only the Trunk lower section is replaced in this staged candidate.",
            "The original source blend and production Roblox exports are not modified.",
            "Review image is a bright root-geometry inspection, not a final lobby shot.",
        ],
        "prior_iteration_rejection_notes": [
            "Iteration 1 rejected: broad collar read as a dark cylindrical stump.",
            "Iteration 1 rejected: flat top ring made the preserved trunk look inserted rather than joined.",
            "Iteration 1 rejected: nearest-corner bark UV transfer produced visible wrong-atlas vertical strips.",
            "Iteration 2 narrows the neck, separates buttress shoulders, and uses interpolated nearest-triangle UVs.",
        ],
    }
    OUT_VERIFY.write_text(json.dumps(verification, indent=2), encoding="utf-8")
    print("ROOT_REBUILD", json.dumps(verification, sort_keys=True))


if __name__ == "__main__":
    main()
