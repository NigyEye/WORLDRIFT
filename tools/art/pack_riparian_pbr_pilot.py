"""Prepare the authored bank, river and grass for a local Roblox comparison."""

import base64
import io
import json
from pathlib import Path
import struct
import subprocess

import numpy as np
from PIL import Image

from preview_riparian_in_studio import OUT, PARTS, accessor, read_glb, sha
from riparian_ground_detail import detail_color, source_grain


MAP_SIZE = 512
SURFACES = {
    "WestShore": "ShoreLoft_-1",
    "WestSoil": "OuterSoil_-1",
    "EastShore": "ShoreLoft_1",
    "EastSoil": "OuterSoil_1",
    "RiverBed": "RiverBed_Gravel",
    "SakuraSoil": "SakuraSoil_AuthoredCap",
    "RiverWater": "RiverRibbon_SCurve_DepthStudy",
}
CHUNK_SIZE = 40_000


def compress(payload):
    return subprocess.run(
        ["node", "-e", "const f=require('node:fs');const z=require('node:zlib');"
         "process.stdout.write(z.zstdCompressSync(f.readFileSync(0)));"],
        input=payload, check=True, capture_output=True,
    ).stdout


def store_payload(destination, name, payload):
    packed = compress(payload)
    encoded = base64.b64encode(packed).decode("ascii")
    chunks = [encoded[i:i + CHUNK_SIZE] for i in range(0, len(encoded), CHUNK_SIZE)]
    restored = subprocess.run(
        ["node", "-e", "const f=require('node:fs');const z=require('node:zlib');"
         "process.stdout.write(z.zstdDecompressSync(f.readFileSync(0)));"],
        input=base64.b64decode("".join(chunks)), check=True, capture_output=True,
    ).stdout
    assert restored == payload, name
    lua = ",\n".join(f'"{chunk}"' for chunk in chunks)
    (destination / f"{name}.luau").write_text(f"return table.concat({{\n{lua}\n}})\n", encoding="ascii")


def read_texture(doc, blob, index, channel=None, size=MAP_SIZE, crop=None):
    texture = doc["textures"][index]
    image = doc["images"][texture["source"]]
    view = doc["bufferViews"][image["bufferView"]]
    start = view.get("byteOffset", 0)
    with Image.open(io.BytesIO(blob[start:start + view["byteLength"]])) as image:
        rgb = image.convert("RGB")
        if channel is not None:
            rgb = rgb.getchannel(channel).convert("RGB")
        source_size = image.size
        if crop is not None:
            w, h = source_size
            crop = tuple(float(value * scale) for value, scale in zip(crop, (w, h, w, h), strict=True))
        pixels = rgb.resize((size, size), Image.Resampling.LANCZOS, box=crop).convert("RGBA")
    return pixels.tobytes(), source_size


def read_section(path, allow_tiled_uv=False):
    doc, blob = read_glb(path)
    node, = [node for node in doc["nodes"] if "mesh" in node]
    assert not set(node).intersection(("translation", "rotation", "scale", "matrix"))
    primitive, = doc["meshes"][node["mesh"]]["primitives"]
    assert primitive.get("mode", 4) == 4
    attributes = primitive["attributes"]
    positions = accessor(doc, blob, attributes["POSITION"])
    normals = accessor(doc, blob, attributes["NORMAL"])
    uv = accessor(doc, blob, attributes["TEXCOORD_0"])
    triangles = accessor(doc, blob, primitive["indices"]).reshape(-1, 3)
    assert len(positions) == len(normals) == len(uv) < 60_000
    assert len(triangles) < 20_000 and np.max(triangles) < len(positions)
    assert all(np.isfinite(array).all() for array in (positions, normals, uv))
    assert allow_tiled_uv or (np.min(uv) >= 0 and np.max(uv) <= 1)
    return doc, blob, primitive, positions, normals.copy(), uv, triangles


def align_seam(first, second):
    maps = []
    for _, _, _, positions, _, _, _ in (first, second):
        indexes = {}
        for index, key in enumerate(map(tuple, np.round(positions, 3))):
            indexes.setdefault(key, []).append(index)
        maps.append(indexes)
    first_normals, second_normals = first[4], second[4]
    angles = []
    for key in maps[0].keys() & maps[1].keys():
        a, b = maps[0][key], maps[1][key]
        left, right = first_normals[a].mean(axis=0), second_normals[b].mean(axis=0)
        left /= np.linalg.norm(left)
        right /= np.linalg.norm(right)
        angles.append(float(np.degrees(np.arccos(np.clip(left @ right, -1, 1)))))
        combined = left + right
        combined /= np.linalg.norm(combined)
        first_normals[a] = combined
        second_normals[b] = combined
    assert angles, "the two source meshes have no shared seam"
    return {"shared_positions": len(angles), "original_median_angle": float(np.median(angles)),
            "original_max_angle": max(angles), "preview_boundary_normals_identical": True}


def flow_uv(source):
    doc, blob, primitive, positions, normals, _, triangles = source
    assert len(positions) % 2 == 0
    pairs = positions.reshape(-1, 2, 3)
    centers = pairs.mean(axis=1)
    length = np.linalg.norm(np.diff(centers, axis=0), axis=1)
    assert np.min(length) > 0
    # Each triangle connects the two sides of one span of the authored ribbon.
    rows = triangles // 2
    assert np.max(np.ptp(rows, axis=1)) == 1
    assert np.all((triangles % 2).min(axis=1) == 0)
    assert np.all((triangles % 2).max(axis=1) == 1)
    total = length.sum()
    along = np.concatenate(([0], np.cumsum(length))) / total
    uv = np.column_stack((np.tile([0, 1], len(along)), np.repeat(along, 2)))
    return (doc, blob, primitive, positions, normals, uv, triangles), float(total)


def section(destination, name, path, source, map_size=MAP_SIZE, crop=None, grain_maps=None):
    doc, blob, primitive, positions, normals, uv, triangles = source
    low, high = positions.min(axis=0), positions.max(axis=0)
    center = (low + high) / 2
    if crop is not None:
        minimum, maximum = np.asarray(crop).reshape(2, 2)
        uv = (uv - minimum) / (maximum - minimum)
        assert np.min(uv) >= 0 and np.max(uv) <= 1
    vertex_data = np.column_stack((positions - center, normals, uv)).astype("<f4")
    max_error = np.abs(vertex_data[:, :3] + center - positions).max()
    assert max_error < 0.0001
    data = struct.pack("<HHfff", len(positions), len(triangles), *center)
    store_payload(destination, name + "Geometry", data + vertex_data.tobytes() + triangles.astype("<u2").tobytes())

    material = doc["materials"][primitive["material"]]
    pbr = material["pbrMetallicRoughness"]
    maps = {}
    detail = None
    for label, texture, channel in (
        ("ColorMap", pbr.get("baseColorTexture"), None),
        ("NormalMap", material.get("normalTexture"), None),
        ("RoughnessMap", pbr.get("metallicRoughnessTexture"), "G"),
    ):
        if texture is None:
            continue
        pixels, source_size = read_texture(doc, blob, texture["index"], channel, map_size, crop)
        if grain_maps is not None and label == "ColorMap":
            pixels, detail = detail_color(pixels, positions, uv, triangles, grain_maps)
        store_payload(destination, name + label, pixels)
        maps[label] = {"original_dimensions": source_size, "preview_dimensions": [map_size, map_size]}
    return {
        "source": path.name, "sha256": sha(path), "vertices": len(positions), "triangles": len(triangles),
        "bounds_glb_y_up": [low.tolist(), high.tolist()], "center": center.tolist(),
        "max_position_error": float(max_error), "maps": maps, "ground_detail": detail,
        "atlas_crop": crop,
    }


def blade_weights(positions, colors, triangles):
    unique, remap = np.unique(positions, axis=0, return_inverse=True)
    parent = list(range(len(unique)))

    def find(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    for a, b, c in remap[triangles]:
        parent[find(b)] = find(a)
        parent[find(c)] = find(a)
    blades = {}
    for vertex, merged in enumerate(remap):
        blades.setdefault(find(merged), []).append(vertex)
    weights = np.zeros(len(positions), dtype=np.float32)
    for indexes in blades.values():
        assert len(indexes) == 9
        # The source colors ramp with local blade height before slope tilt.
        height_color = colors[indexes, 0]
        growth = (height_color - height_color.min()) / (height_color.max() - height_color.min())
        assert np.count_nonzero(growth == 0) == 2
        height = np.ptp(positions[indexes, 1])
        weights[indexes] = growth ** 2 * height
    return weights, len(blades)


def pack_grass(destination, path):
    doc, blob = read_glb(path)
    stats = {}
    blade_count = 0
    lobes = []
    for node in doc["nodes"]:
        name = node["name"]
        assert not set(node).intersection(("rotation", "matrix", "scale", "children"))
        primitive, = doc["meshes"][node["mesh"]]["primitives"]
        assert primitive.get("mode", 4) == 4
        attrs = primitive["attributes"]
        positions = accessor(doc, blob, attrs["POSITION"])
        normals = accessor(doc, blob, attrs["NORMAL"])
        colors = accessor(doc, blob, attrs["COLOR_0"])
        triangles = accessor(doc, blob, primitive["indices"]).reshape(-1, 3)
        assert len(positions) == len(colors) == len(normals)
        assert colors.shape[1] == 3 and np.min(colors) >= 0 and np.max(colors) <= 1
        assert len(triangles) < 20_000 and np.max(triangles) < len(positions) < 60_000
        pivot = np.array(node.get("translation", [0, 0, 0]), dtype=np.float32)
        center = (positions.min(axis=0) + positions.max(axis=0)) / 2
        weights, blades = blade_weights(positions, colors, triangles)
        blade_count += blades
        vertices = np.column_stack((positions + pivot, normals, colors, weights)).astype("<f4")
        lobes.append((vertices, triangles))
        stats[name] = len(triangles)
    assert len(stats) == 12 and sum(stats.values()) == 6111 and blade_count == 873
    tiles = []
    for first in range(0, len(lobes), 4):
        tile_name = f"RiparianGrassTile{len(tiles) + 1}"
        batch = lobes[first:first + 4]
        vertices = np.vstack([v for v, _ in batch])
        indices = []
        cursor = 0
        for points, triangles in batch:
            indices.append(triangles.astype(np.int32) + cursor)
            cursor += len(points)
        triangles = np.vstack(indices).astype("<u2")
        positions = vertices[:, :3].copy()
        center = (positions.min(axis=0) + positions.max(axis=0)) / 2
        vertices[:, :3] -= center
        assert np.max(np.abs(vertices[:, :3] + center - positions)) < 0.0001
        data = struct.pack("<HHfff", len(vertices), len(triangles), *center)
        store_payload(destination, tile_name, data + vertices.tobytes() + triangles.tobytes())
        tiles.append(tile_name)
    for name in stats:
        (destination / f"{name}.luau").unlink(missing_ok=True)
    return stats, blade_count, tiles


def pack_rocks(destination):
    directory = PARTS.parents[1] / "obstacles"
    original = json.loads((directory / "ExportQA.json").read_text(encoding="utf-8"))
    templates = {}
    for spec in original["templates"]:
        name, path = spec["name"], directory / spec["file"]
        assert sha(path) == spec["sha256"]
        source = read_section(path, allow_tiled_uv=True)
        uv = source[5]
        crop = None
        if 0 <= np.min(uv) and np.max(uv) <= 1:
            low, high = np.clip(uv.min(axis=0) - 0.008, 0, 1), np.clip(uv.max(axis=0) + 0.008, 0, 1)
            if np.min(high - low) < 0.8:
                crop = [*low.astype(float).tolist(), *high.astype(float).tolist()]
        size = 512 if name in {"ObstacleTemplate_1", "ObstacleTemplate_3", "ObstacleTemplate_5"} else 256
        templates[name] = section(destination, name, path, source, map_size=size, crop=crop)

    basis = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]])
    placement = []
    max_error = 0
    for spec in original["placements"]:
        source = np.array(spec["world_matrix"])
        transform = basis @ source[:3, :3] @ basis.T
        scale = np.linalg.norm(transform, axis=0)
        rotation = transform / scale
        assert np.linalg.det(rotation) > 0
        assert np.max(np.abs(rotation.T @ rotation - np.eye(3))) < 0.00001
        # MeshPart pivots at the centered buffer, while the placement is expressed
        # at the original Blender object origin.
        center = templates[spec["template"]]["center"]
        position = basis @ source[:3, 3] + transform @ center
        record = [spec["name"], spec["template"], *position.tolist(), *rotation.flatten().tolist(), *scale.tolist()]
        error = float(np.max(np.abs(rotation @ np.diag(scale) - transform)))
        max_error = max(max_error, error)
        placement.append(record)
    assert len(templates) == 7 and len(placement) == 72
    return templates, placement, max_error


def main():
    destination = OUT / "pbr_pilot"
    destination.mkdir(parents=True, exist_ok=True)
    paths = {name: PARTS / f"{original}.glb" for name, original in SURFACES.items()}
    sources = {name: read_section(path) for name, path in paths.items()}
    sources["RiverWater"], water_length = flow_uv(sources["RiverWater"])
    seams = {
        side: align_seam(sources[side + "Shore"], sources[side + "Soil"])
        for side in ("West", "East")
    }
    grain_maps = [source_grain("Grass001"), source_grain("Ground014")]
    sections = {
        name: section(destination, name, path, sources[name], grain_maps=grain_maps if name != "RiverWater" else None)
        for name, path in paths.items()
    }
    export = PARTS.parents[2]
    grass_path = export / "RiparianSubclusters.glb"
    grass, blades, tiles = pack_grass(destination, grass_path)
    root_data = json.loads((export / "RootMetadata.json").read_text(encoding="utf-8"))
    points = [[x, z, -y] for patch in root_data["patches"] for x, y, z in patch["root_anchors_world"]]
    assert len(points) == 97
    rocks, placements, rock_matrix_error = pack_rocks(destination)
    map_sizes = ", ".join(f"{name} = {entry['maps']['ColorMap']['preview_dimensions'][0]}"
                          for name, entry in rocks.items())
    as_lua_table = lambda value: json.dumps(value).replace("[", "{").replace("]", "}")
    (destination / "Layout.luau").write_text(
        "return {\n"
        f"Surfaces = {as_lua_table(list(sections))},\n"
        f"Grass = {as_lua_table(tiles)},\n"
        f"Roots = {as_lua_table(points)},\n"
        f"RockTemplates = {as_lua_table(list(rocks))},\n"
        f"RockMapSizes = {{{map_sizes}}},\n"
        f"Rocks = {as_lua_table(placements)},\n"
        "}\n", encoding="ascii",
    )
    report = {
        "scope": "Local preview data only. Runtime, tangent reconstruction and visual seam require Studio.",
        "axis": "glTF Y-up, already in the lobby's relative coordinate convention; only add lobby origin.",
        "sections": sections,
        "seams": seams,
        "grass": {"sha256": sha(grass_path), "triangles_by_mesh": grass, "root_count": len(points),
                  "blades": blades, "pinned_base_vertices": blades * 2, "runtime_tiles": tiles},
        "rocks": {"templates": rocks, "placements": len(placements), "max_matrix_error": rock_matrix_error},
        "water": {"centerline_studs": water_length, "uv": "U across the ribbon, V along arc length"},
    }
    (destination / "PackQA.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
