"""Conservative, material-only shoreline variation on an already-open study.

No render/save, geometry edits, UV rewrites or external requests. Call apply().
"""
from pathlib import Path
import sys

import bpy

sys.path.insert(0, str(Path(__file__).parent))
import river_bank_geometry as ground

ROOT = Path(__file__).resolve().parents[2]
SETTINGS = {
    "large_noise_scale": .045,
    "small_noise_scale": .17,
    "large_noise_weight": .72,
    "distance_offset_bound_studs": 4.,
    "distance_offset_peak_to_peak_bound_studs": 8.,
    "waterline_fade_distance_studs": 8.,
    "gravel_to_sand_distance": [1.5, 6.5],
    "sand_to_grass_distance": [6., 13.],
}


def _math(nodes, links, name, operation, a, b):
    node = nodes.new("ShaderNodeMath")
    node.name = name
    node.operation = operation
    for index, value in enumerate((a, b)):
        if isinstance(value, (int, float)):
            node.inputs[index].default_value = value
        else:
            links.new(value, node.inputs[index])
    return node.outputs[0]


def _shore(gravel, sand, grass):
    material = bpy.data.materials.new("Shore variation — centered two-scale scan transitions")
    material.use_nodes = True
    nodes, links = material.node_tree.nodes, material.node_tree.links
    shader = nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value = .88
    geometry = nodes.new("ShaderNodeNewGeometry")
    mapping = ground.ground_mapping(nodes, links)
    samples = [ground.ground_samples(nodes, links, source, mapping) for source in (gravel, sand, grass)]
    distance = nodes.new("ShaderNodeAttribute")
    distance.attribute_name = "ShoreDistance"
    distance.name = "ShoreVariation_Distance"
    noise_outputs = []
    for label, scale in (("Large", SETTINGS["large_noise_scale"]), ("Small", SETTINGS["small_noise_scale"])):
        noise = nodes.new("ShaderNodeTexNoise")
        noise.name = "ShoreVariation_" + label + "WorldNoise"
        noise.noise_dimensions = "3D"
        noise.inputs["Scale"].default_value = scale
        noise.inputs["Detail"].default_value = 2.5
        noise.inputs["Roughness"].default_value = .65
        links.new(geometry.outputs["Position"], noise.inputs["Vector"])
        centered = _math(nodes, links, label + "Centered", "SUBTRACT", noise.outputs["Fac"], .5)
        centered = _math(nodes, links, label + "SignedUnit", "MULTIPLY", centered, 2.)
        weight = SETTINGS["large_noise_weight"] if label == "Large" else 1 - SETTINGS["large_noise_weight"]
        noise_outputs.append(_math(nodes, links, label + "Weighted", "MULTIPLY", centered, weight))
    combined = _math(nodes, links, "ShoreVariation_Combined", "ADD", *noise_outputs)
    # Explicit bound makes the distance policy independent of fractal settings.
    combined = _math(nodes, links, "ShoreVariation_LowerBound", "MAXIMUM", combined, -1.)
    combined = _math(nodes, links, "ShoreVariation_UpperBound", "MINIMUM", combined, 1.)
    displacement = _math(nodes, links, "ShoreVariation_Amplitude", "MULTIPLY", combined, SETTINGS["distance_offset_bound_studs"])
    fade = nodes.new("ShaderNodeMapRange")
    fade.name = "ShoreVariation_WaterlineFade"
    fade.clamp = True
    fade.interpolation_type = "SMOOTHERSTEP"
    fade.inputs["From Min"].default_value = 0.
    fade.inputs["From Max"].default_value = SETTINGS["waterline_fade_distance_studs"]
    fade.inputs["To Min"].default_value = 0.
    fade.inputs["To Max"].default_value = 1.
    links.new(distance.outputs["Fac"], fade.inputs["Value"])
    displacement = _math(nodes, links, "ShoreVariation_FadedOffset", "MULTIPLY", displacement, fade.outputs["Result"])
    varied = _math(nodes, links, "ShoreVariation_DisturbedDistance", "ADD", distance.outputs["Fac"], displacement)
    previous = samples[0]
    for label, channels, bounds in (("Sand", samples[1], SETTINGS["gravel_to_sand_distance"]),
                                    ("Grass", samples[2], SETTINGS["sand_to_grass_distance"])):
        ramp = nodes.new("ShaderNodeMapRange")
        ramp.name = "ShoreVariation_" + label + "Mix"
        ramp.clamp = True
        ramp.interpolation_type = "SMOOTHERSTEP"
        ramp.inputs["From Min"].default_value, ramp.inputs["From Max"].default_value = bounds
        links.new(varied, ramp.inputs["Value"])
        # Identical mask for albedo, encoded normal and roughness. Noise never
        # substitutes colour, height or normal data from the real scan maps.
        previous = [ground.ground_mix(nodes, links, ramp.outputs["Result"], a, b)
                    for a, b in zip(previous, channels)]
    links.new(previous[0], shader.inputs["Base Color"])
    links.new(ground.ground_normal(nodes, links, previous[1]), shader.inputs["Normal"])
    links.new(previous[2], shader.inputs["Roughness"])
    return material


def apply():
    shores = sorted((obj for obj in bpy.context.scene.objects if obj.type == "MESH" and obj.name.startswith("ShoreLoft_")), key=lambda o: o.name)
    outer = sorted((obj for obj in bpy.context.scene.objects if obj.type == "MESH" and obj.name.startswith("OuterSoil_")), key=lambda o: o.name)
    if len(shores) != 2 or len(outer) != 2:
        raise ValueError("Expected two ShoreLoft and two OuterSoil meshes")
    uv_errors = {}
    for obj in shores + outer:
        uv = obj.data.uv_layers.get("GroundUV")
        if uv is None or obj.data.attributes.get("ShoreDistance") is None:
            raise ValueError(f"Missing existing GroundUV/ShoreDistance: {obj.name}")
        if obj in outer and obj.data.attributes.get("MainlandBlend") is None:
            raise ValueError(f"Missing existing MainlandBlend: {obj.name}")
        if any(polygon.material_index != 0 for polygon in obj.data.polygons):
            raise ValueError(f"Cannot replace a multi-material ground mesh without changing indices: {obj.name}")
        error = 0.
        for loop in obj.data.loops:
            position = obj.matrix_world @ obj.data.vertices[loop.vertex_index].co
            coord = uv.data[loop.index].uv
            error = max(error, abs(coord.x - position.x), abs(coord.y - position.y))
        if error > 1e-4:
            raise ValueError(f"Existing GroundUV is not world XY: {obj.name} / {error}")
        uv_errors[obj.name] = error
    kit = ROOT / "assets/environment/river_kit"
    gravel = ground.pbr("Variation local river gravel PBR", kit / "gravel", "river_small_rocks", "_diff_1k.jpg", "_nor_gl_1k.jpg", "_rough_1k.jpg")
    sand = ground.pbr("Variation local damp sand PBR", kit / "sand", "damp_sand", "_diff_1k.jpg", "_nor_gl_1k.jpg", "_rough_1k.jpg", .24)
    grass = ground.pbr("Variation local grass scan PBR", ROOT / "assets/textures/scene/ground/Grass001", "Grass001_1K-JPG", "_Color.jpg", "_NormalGL.jpg", "_Roughness.jpg", .2)
    shore = _shore(gravel, sand, grass)
    # Copies the same shore shader at MainlandBlend=0, preserving the existing
    # world-coordinate/identical-ShoreDistance seam with the outer soil mesh.
    mainland = ground.mainland_material(grass, gravel, shore)
    for obj in shores + outer:
        obj.data.materials.clear()
        obj.data.materials.append(shore if obj in shores else mainland)
    return {
        "targets": {obj.name: {"material": obj.data.materials[0].name, "existing_ground_uv_error": uv_errors[obj.name]}
                    for obj in shores + outer},
        "settings": dict(SETTINGS), "normal_and_roughness": "existing local Non-Color scan maps",
        "geometry_uv_attributes_modified": False, "runtime_ready": False, "art_approval": False,
        "scope": "material masks only; waterline noise offset zero at ShoreDistance<=0; outer seam inherits same shader",
    }
