"""Author a script-free sakura spray for Studio's 3D importer.

Uses actual curved petals and leaves, not alpha cards. OBJ + MTL are intermediate
art assets; importing and reviewing them is required before runtime integration.
"""
from __future__ import annotations

import math
import random
import argparse
import json
import struct
from pathlib import Path

OUT = Path(__file__).resolve().parents[2] / "assets/environment"
RNG = random.Random(1731)
MATERIALS = {"Bark": (.22, .11, .075), "Leaf": (.19, .35, .12), "Vein": (.35, .43, .18),
             "Petal0": (.94, .67, .75), "Petal1": (.98, .77, .82), "Petal2": (.88, .57, .69),
             "PetalHeart": (.79, .37, .49), "Filament": (.97, .88, .74), "Pollen": (.86, .64, .21)}


class Mesh:
    def __init__(self):
        self.vertices = []
        self.faces = []
        self.face_uvs = {}

    def vertex(self, p):
        self.vertices.append(p)
        return len(self.vertices)

    def triangle(self, a, b, c, material, uv=None):
        p, q, r = (self.vertices[i - 1] for i in (a, b, c))
        u, v = sub(q, p), sub(r, p)
        assert sum(x*x for x in cross(u, v)) > 1e-16, "degenerate face"
        if uv is not None:
            self.face_uvs[len(self.faces)] = uv
        self.faces.append((material, a, b, c))


def add(a, b):
    return tuple(x+y for x, y in zip(a, b))


def sub(a, b):
    return tuple(x-y for x, y in zip(a, b))


def mul(a, s):
    return tuple(x*s for x in a)


def cross(a, b):
    return (a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0])


def normalized(a):
    return mul(a, 1/math.sqrt(sum(x*x for x in a)))


def frame(normal):
    n = normalized(normal)
    u = normalized(cross(n, (0, 1, 0) if abs(n[1]) < .9 else (1, 0, 0)))
    return u, cross(n, u), n


def transform(center, basis, x, y, z):
    return add(center, add(mul(basis[0], x), add(mul(basis[1], y), mul(basis[2], z))))


def tube(mesh, points, radii, material, sides=6, fluting=0):
    rings = []
    lengths = [0.]
    direction = None
    for i, p in enumerate(points):
        tangent = sub(points[min(i+1, len(points)-1)], points[max(i-1, 0)])
        normal = normalized(tangent)
        if direction is None:
            direction = frame(tangent)[0]
        else:
            direction = normalized(sub(direction, mul(normal, sum(a*b for a,b in zip(direction,normal)))))
        basis = direction, cross(normal, direction), normal
        if i:
            lengths.append(lengths[-1] + math.dist(p, points[i-1]) / 3.8)
        ring = []
        for j in range(sides):
            angle = j * math.tau / sides
            taper = min(1, radii[i] / .42)
            profile = 1 + fluting * taper * (.66*math.cos(5*angle + .17*i) + .34*math.sin(3*angle - .27*i))
            radius = radii[i] * profile
            ring.append(mesh.vertex(transform(p, basis, radius*math.cos(angle), radius*math.sin(angle), 0)))
        rings.append(ring)
    for row, (previous, current) in enumerate(zip(rings, rings[1:])):
        v0, v1 = lengths[row:row+2]
        for j in range(sides):
            k = (j+1) % sides
            u0, u1 = j/sides, (j+1)/sides
            mesh.triangle(previous[j], previous[k], current[k], material, ((u0,v0),(u1,v0),(u1,v1)))
            mesh.triangle(previous[j], current[k], current[j], material, ((u0,v0),(u1,v1),(u0,v1)))
    for ring, reverse in ((rings[0], True), (rings[-1], False)):
        middle = mesh.vertex(tuple(sum(mesh.vertices[v-1][a] for v in ring)/sides for a in range(3)))
        for j in range(sides):
            a, b = ring[j], ring[(j+1) % sides]
            uv = tuple((.5+.42*math.cos(i*math.tau/sides), .5+.42*math.sin(i*math.tau/sides)) for i in (j,j+1))
            mesh.triangle(middle, b if reverse else a, a if reverse else b, material, ((.5,.5), *(uv[::-1] if reverse else uv)))


def flower(mesh, center, normal, scale, variant, lod=0, compact=False, rng=RNG):
    basis = frame(normal)
    turn = rng.uniform(0, math.tau)
    segments, radial_rows = ((16, 4), (10, 2), (8, 1))[lod]
    if compact:
        segments = 6
    # Each petal is an oval disk with its own rounded rim, shallow bowl and tip notch.
    for petal in range(5):
        angle = turn + petal*math.tau/5 + rng.uniform(-.055, .055)
        ca, sa = math.cos(angle), math.sin(angle)

        def point(radius, theta):
            side = .26*radius*math.sin(theta)
            forward = .31 + .32*radius*math.cos(theta)
            forward -= .055*radius**4*math.exp(-(math.sin(theta)/.18)**2)*max(0, math.cos(theta))**8
            bowl = .045 + .11*radius**2 + .045*forward
            return transform(center, basis, scale*(ca*forward-sa*side),
                scale*(sa*forward+ca*side), scale*bowl)

        middle = mesh.vertex(point(0, 0))
        previous = None
        for row in range(1, radial_rows+1):
            ring = [mesh.vertex(point(row/radial_rows, j*math.tau/segments)) for j in range(segments)]
            material = "PetalHeart" if row == 1 and radial_rows > 1 else "Petal"+str(variant)
            for j in range(segments):
                k = (j+1) % segments
                if previous is None:
                    mesh.triangle(middle, ring[j], ring[k], material)
                else:
                    mesh.triangle(previous[j], ring[j], ring[k], material)
                    mesh.triangle(previous[j], ring[k], previous[k], material)
            previous = ring
    # Slender filaments with small anther heads, visible in close hero shots.
    stamen_count = (9, 3, 0)[lod]
    for j in range(stamen_count):
        angle = j*math.tau/stamen_count
        root = transform(center, basis, .065*scale*math.cos(angle), .065*scale*math.sin(angle), .06*scale)
        tip = transform(center, basis, .14*scale*math.cos(angle), .14*scale*math.sin(angle), .21*scale)
        tube(mesh, [root, tip], [.009*scale, .007*scale], "Filament", 4)
        tube(mesh, [tip, add(tip, mul(basis[2], .025*scale))], [.022*scale, .012*scale], "Pollen", 4)


def leaf(mesh, center, direction, length):
    basis = frame(direction)
    rows = []
    # Single vertices at both tips avoid collapsed row triangles.
    root = mesh.vertex(center)
    for i in range(1, 10):
        t = i/10
        width = math.sin(math.pi*t)**.85*length*.19*(1 + (.055 if i % 2 else -.055))
        rows.append([mesh.vertex(transform(center, basis, u*width, length*.075*(1-u*u)*math.sin(math.pi*t), length*t)) for u in (-1, 0, 1)])
    tip = mesh.vertex(transform(center, basis, 0, 0, length))
    for j in range(2):
        mesh.triangle(root, rows[0][j], rows[0][j+1], "Leaf")
        mesh.triangle(rows[-1][j], tip, rows[-1][j+1], "Leaf")
    for a, b in zip(rows, rows[1:]):
        for j in range(2):
            mesh.triangle(a[j], b[j], b[j+1], "Leaf")
            mesh.triangle(a[j], b[j+1], a[j+1], "Leaf")
    tube(mesh, [center, transform(center, basis, 0, length*.07, length*.45),
        transform(center, basis, 0, 0, length*.94)], [length*.008, length*.005, length*.002], "Vein", 4)


def build(lod=0):
    RNG.seed(1731)
    mesh = Mesh()
    trunk = [(-3+i*.6, .13*math.sin(i*.38), .08*math.cos(i*.55)) for i in range(11)]
    tube(mesh, trunk, [.085-i*.006 for i in range(11)], "Bark", 8)
    for spray in range(7):
        root = trunk[spray+2]
        side = -1 if spray % 2 else 1
        end = add(root, (.32, side*(.65+RNG.random()*.4), RNG.uniform(-.3, .3)))
        middle = add(root, mul(sub(end, root), .55))
        tube(mesh, [root, middle, end], [.035, .023, .008], "Bark")
        for j in range(3):
            # Spread the three blossom heads along the twig rather than piling
            # coplanar petals into one intersecting rosette.
            phase = j*math.tau/3 + spray*.71
            center = add(end, (.4*math.cos(phase), .36*math.sin(phase), (j-1)*.22))
            tube(mesh, [middle, center], [.012, .005], "Bark", 5)
            flower(mesh, center, (.65*math.cos(phase), .65*math.sin(phase), 1), RNG.uniform(.48, .68), spray % 3, lod)
        if spray % 2 == 0:
            leaf(mesh, middle, (.5, side, .15), RNG.uniform(.65, .95))
    return mesh


def build_tree(filler=None, scaffold=None):
    RNG.seed(4721)
    mesh = Mesh()
    woody = scaffold if scaffold is not None else mesh
    spine = [(0, -.4, 0), (-.36, 1.45, .15), (-1.06, 4.5, .08), (-.6, 7.3, .58),
             (.42, 10.1, .3), (.6, 12.6, -.16), (.15, 14.7, -.53)]
    radii = [1.68, 1.32, .92, .68, .42, .23, .06]
    smooth_spine, smooth_radii = [], []
    for i, (a, b) in enumerate(zip(spine, spine[1:])):
        before, after = spine[max(0, i-1)], spine[min(i+2, len(spine)-1)]
        tangent_a, tangent_b = mul(sub(b, before), .5), mul(sub(after, a), .5)
        for t in (0, .25, .5, .75):
            t2, t3 = t*t, t*t*t
            smooth_spine.append(add(add(mul(a, 2*t3-3*t2+1), mul(b, -2*t3+3*t2)),
                                    add(mul(tangent_a, t3-2*t2+t), mul(tangent_b, t3-t2))))
            smooth_radii.append(radii[i]*(1-t) + radii[i+1]*t)
    tube(woody, smooth_spine+[spine[-1]], smooth_radii+[radii[-1]], "Bark", 20, fluting=.21)
    for index, angle in enumerate((.35, 1.25, 2.23, 3.35, 4.4, 5.65)):
        x, z = math.cos(angle), math.sin(angle)
        reach = (3.5, 2.3, 3.0, 4.1, 2.65, 3.75)[index]
        tube(woody, [spine[1], (x*1.08, .58, z), (x*reach*.62-z*.28, .02, z*reach*.62+x*.28),
                    (x*reach-z*.5, -.3, z*reach+x*.5)], [.61, .57, .31, .035], "Bark", 10, fluting=.12)

    # Main boughs have unequal elevation, reach and direction. Flowers attach
    # to secondary twigs along each bough rather than a radial stack of rings.
    boughs = [(2, 3.01, 9.4, 4.3), (2, .25, 8.1, 4.7), (3, 4.42, 7.2, 4.4),
              (3, 2.17, 6.2, 5.8), (3, 5.71, 7.7, 4.4), (4, .91, 5.8, 4.8),
              (4, 3.48, 5.1, 4.7), (5, 4.99, 3.8, 3.4), (5, 1.72, 3.4, 3.7)]
    for branch, (at, angle, reach, rise) in enumerate(boughs):
        origin = spine[at]
        basis = (math.cos(angle), 0, math.sin(angle))
        across = (-basis[2], 0, basis[0])
        bend = RNG.choice((-1, 1)) * RNG.uniform(1.2, 2.5)
        arc = 1.0 if branch in (0, 4, 6) else 2.1
        path = [add(origin, add(mul(basis, reach*t**1.27), add(mul(across, bend*math.sin(math.pi*.76*t)**2),
                (0, rise*t + arc*math.sin(math.pi*t), 0)))) for t in (0, .2, .42, .62, .81, 1)]
        root_radius = .64 if at < 4 else .34
        tube(woody, path, [root_radius, root_radius*.79, root_radius*.55, root_radius*.35,
                          root_radius*.19, .035], "Bark", 12, fluting=.12)
        for twig, base in enumerate(path[2:]):
            flank = -1 if (twig+branch) % 2 else 1
            tip = add(base, add(mul(across, flank*RNG.uniform(.65, 1.7)),
                                add(mul(basis, RNG.uniform(.35, 1.5)), (0, RNG.uniform(.28, 1.45), 0))))
            mid = add(base, mul(sub(tip, base), .48))
            tube(mesh, [base, mid, tip], [.1, .062, .018], "Bark", 6)
            for blossom in range(RNG.randint(11, 13)):
                phase = blossom*2.39996 + branch*.76
                spread = RNG.uniform(.32, 1.03)
                center = add(tip, (spread*math.cos(phase), RNG.uniform(-.66, .6), spread*math.sin(phase)))
                tube(mesh, [mid, center], [.016, .007], "Bark", 3)
                facing = (math.cos(phase), RNG.uniform(.25, 1.05), math.sin(phase))
                flower(mesh, center, facing, RNG.uniform(.52, .80), RNG.randrange(3), 2, compact=True)
            leaf(mesh, mid, add(mul(across, flank), (.2, .47, .15)), RNG.uniform(.55, .9))
        if filler is not None:
            # Secondary fans fill the gaps inside each main branch rather than
            # changing the silhouette into a uniform pink sphere.
            fill = random.Random(931 + branch)
            for fork, base in enumerate(path[1:5]):
                side = 1 if (branch + fork) % 2 else -1
                end = add(base, add(mul(across, side*fill.uniform(.75, 2.15)),
                                    add(mul(basis, fill.uniform(.35, 1.15)), (0, fill.uniform(.55, 1.5), 0))))
                elbow = add(base, mul(sub(end, base), .52))
                tube(filler, [base, elbow, end], [.095, .06, .015], "Bark", 6)
                for i in range(fill.randint(13, 15)):
                    phase = i*2.39996 + fork*.46
                    radius = fill.uniform(.36, 1.16)
                    center = add(end, (radius*math.cos(phase), fill.uniform(-.47, .54), radius*math.sin(phase)))
                    tube(filler, [elbow, center], [.014, .006], "Bark", 3)
                    facing = (math.cos(phase), fill.uniform(.45, 1.1), math.sin(phase))
                    flower(filler, center, facing, fill.uniform(.52, .74), fill.randrange(3), 2, compact=True, rng=fill)
                leaf(filler, elbow, add(mul(across, side), (.12, .52, .08)), fill.uniform(.5, .8))
    return mesh


def export_glb(mesh, materials, path, bark_dir=None):
    """Self-contained glTF: explicit smooth normals and embedded PBR colors."""
    normals = [(0., 0., 0.) for _ in mesh.vertices]
    for _, a, b, c in mesh.faces:
        p, q, r = (mesh.vertices[i-1] for i in (a, b, c))
        n = cross(sub(q, p), sub(r, p))
        for i in (a, b, c):
            normals[i-1] = add(normals[i-1], n)
    normals = [normalized(n) for n in normals]
    binary = bytearray()
    views, accessors = [], []

    def accessor(values, component, shape, target, bounds=False):
        while len(binary) % 4:
            binary.append(0)
        start = len(binary)
        fmt = "<" + ("f" if component == 5126 else "I") * len(values[0])
        for value in values:
            binary.extend(struct.pack(fmt, *value))
        view = len(views)
        views.append(dict(buffer=0, byteOffset=start, byteLength=len(binary)-start, target=target))
        entry = dict(bufferView=view, componentType=component, count=len(values), type=shape)
        if bounds:
            entry.update(min=[min(v[j] for v in values) for j in range(3)],
                         max=[max(v[j] for v in values) for j in range(3)])
        accessors.append(entry)
        return len(accessors)-1

    position = accessor(mesh.vertices, 5126, "VEC3", 34962, True)
    normal = accessor(normals, 5126, "VEC3", 34962)
    primitives, pbr, images, textures = [], [], [], []

    def texture(kind):
        binary.extend(b"\0" * (-len(binary) % 4))
        data = (bark_dir / f"Bark002_1K-JPG_{kind}.jpg").read_bytes()
        view = len(views)
        views.append(dict(buffer=0, byteOffset=len(binary), byteLength=len(data)))
        binary.extend(data)
        images.append(dict(bufferView=view, mimeType="image/jpeg"))
        textures.append(dict(source=len(images)-1))
        return {"index": len(textures)-1}

    for material, color in materials.items():
        faces = [(n, face[1:]) for n, face in enumerate(mesh.faces) if face[0] == material]
        if not faces:
            continue
        attrs = {"POSITION": position, "NORMAL": normal}
        use_bark = material == "Bark" and bark_dir is not None
        if use_bark:
            remap, positions, shading, coords, indices = {}, [], [], [], []
            for n, face in faces:
                for i, uv in zip(face, mesh.face_uvs[n]):
                    key = i, uv
                    if key not in remap:
                        remap[key] = len(positions)
                        positions.append(mesh.vertices[i-1])
                        shading.append(normals[i-1])
                        coords.append(uv)
                    indices.append((remap[key],))
            attrs = {"POSITION": accessor(positions, 5126, "VEC3", 34962, True),
                     "NORMAL": accessor(shading, 5126, "VEC3", 34962),
                     "TEXCOORD_0": accessor(coords, 5126, "VEC2", 34962)}
        else:
            indices = [(i-1,) for _, face in faces for i in face]
        index = accessor(indices, 5125, "SCALAR", 34963)
        primitives.append(dict(attributes=attrs,
                               indices=index, material=len(pbr)))
        # glTF factors use linear color, whereas the art palette is sRGB.
        linear = [c/12.92 if c <= .04045 else ((c+.055)/1.055)**2.4 for c in color]
        pbr.append(dict(name=material, doubleSided=True, pbrMetallicRoughness=dict(
            baseColorFactor=linear+[1], metallicFactor=0, roughnessFactor=.88)))
        if use_bark:
            pbr[-1]["pbrMetallicRoughness"].update(baseColorFactor=[.89,.81,.82,1], baseColorTexture=texture("Color"))
            pbr[-1]["normalTexture"] = {**texture("NormalGL"), "scale": .68}
    doc = dict(asset={"version": "2.0", "generator": "CombatCore authored sakura exporter"},
               scene=0, scenes=[{"nodes": [0]}], nodes=[{"mesh": 0, "name": path.stem}],
               meshes=[{"primitives": primitives}], materials=pbr,
               buffers=[{"byteLength": len(binary)}], bufferViews=views, accessors=accessors)
    if images:
        doc.update(images=images, textures=textures)
    header = json.dumps(doc, separators=(",", ":")).encode("utf-8")
    header += b" " * (-len(header) % 4)
    binary += b"\0" * (-len(binary) % 4)
    total = 12 + 8 + len(header) + 8 + len(binary)
    path.write_bytes(struct.pack("<III", 0x46546C67, 2, total)
                     + struct.pack("<II", len(header), 0x4E4F534A) + header
                     + struct.pack("<II", len(binary), 0x004E4942) + binary)


def export(lod=0):
    mesh = build(lod)
    name = "AuthoredSakuraSpray" + (f"_LOD{lod}" if lod else "")
    OUT.mkdir(parents=True, exist_ok=True)
    materials = MATERIALS
    lines = ["# Authored curved sakura flowers and leaves; intermediate art asset", f"mtllib {name}.mtl", "s 1"]
    lines.extend("v %.7f %.7f %.7f" % p for p in mesh.vertices)
    current = None
    for material, a, b, c in mesh.faces:
        if material != current:
            lines.append("usemtl " + material)
            current = material
        lines.append(f"f {a} {b} {c}")
    (OUT / f"{name}.obj").write_text("\n".join(lines)+"\n", encoding="utf-8")
    (OUT / f"{name}.mtl").write_text("\n".join(
        f"newmtl {name}\nKd {rgb[0]} {rgb[1]} {rgb[2]}\nKa 0 0 0\nKs 0.015 0.015 0.015\nNs 4\nillum 2\n"
        for name, rgb in materials.items()), encoding="utf-8")
    export_glb(mesh, materials, OUT / f"{name}.glb")
    print(f"{name}: {len(mesh.vertices)} vertices, {len(mesh.faces)} triangles; OBJ + MTL + GLB exported")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--all-lods", action="store_true")
    parser.add_argument("--tree", action="store_true", help="export the complete tree instead of a spray")
    args = parser.parse_args()
    if args.tree:
        filler = Mesh()
        tree = build_tree(filler)
        bark = OUT.parent / "textures/scene/bark"
        export_glb(tree, MATERIALS, OUT / "AuthoredSakuraTree.glb", bark)
        export_glb(filler, MATERIALS, OUT / "AuthoredSakuraTreeInnerCrown.glb", bark)
        print(f"AuthoredSakuraTree: {len(tree.vertices)} vertices, {len(tree.faces)} triangles")
        print(f"AuthoredSakuraTreeInnerCrown: {len(filler.vertices)} vertices, {len(filler.faces)} triangles")
    else:
        for level in range(3) if args.all_lods else (0,):
            export(level)
