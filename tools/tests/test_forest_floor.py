"""Проверки упакованной геометрии тропы без запуска Blender и Studio."""
import base64
from pathlib import Path
import re
import struct
import unittest

CLIENT = Path(__file__).resolve().parents[2] / "src/client"


def layer(name, prefix="Trail"):
    source = (CLIENT / f"{prefix}{name}Data.luau").read_text("ascii")
    buf = base64.b64decode(source.split('"')[1], validate=True)
    count, triangles = struct.unpack_from("<HH", buf)
    start = 4 + 9 * count
    vertices = list(struct.iter_unpack("<hhh3x", buf[4:start]))
    indices = list(struct.iter_unpack("<HHH", buf[start:]))
    if len(indices) != triangles:
        raise ValueError(f"{name} повреждён")
    return vertices, indices


class ForestFloorTest(unittest.TestCase):
    def test_layers(self):
        config = (CLIENT / "ValleyGardenData.luau").read_text("utf8")
        names = re.findall(r"(\w+)\s*=\s*Enum\.Material\.", config.split("Layers = {")[1].split("}")[0])
        self.assertEqual(set(names), {p.stem[5:-4] for p in CLIENT.glob("Trail*Data.luau")})
        self.assertIn("Earth", names)
        for name in names:
            with self.subTest(name=name):
                vertices, faces = layer(name)
                self.assertTrue(faces)
                self.assertLess(max(max(f) for f in faces), len(vertices))
                self.assertTrue(all(len(set(f)) == 3 for f in faces))

    def test_forward_surface(self):
        vertices, faces = layer("Earth")
        for a,b,c in faces:
            x,_,z = vertices[a]
            u,_,v = vertices[b]
            s,_,t = vertices[c]
            self.assertGreater((v-z)*(s-x)-(u-x)*(t-z), 0, "Складка грунта")

    def test_understory_layout(self):
        layout = (CLIENT / "HerbLayoutData.luau").read_text("utf8")
        rows = re.findall(r'[{]"(\w+)", ([^}]+)[}]', layout)
        kinds = {"CrownFern", "OakFern", "SplitLeaf", "RockLily"}
        self.assertEqual({name for name, _ in rows}, kinds)
        self.assertEqual(len(rows), 24)
        roots = set()
        for name, values in rows:
            x, y, z, size, angle, tint = map(float, values.split(","))
            self.assertGreater(size, 0)
            self.assertIn(tint, (1, 2, 3))
            self.assertNotIn((x, z), roots)
            roots.add((x, z))

    def test_leaf_topology(self):
        # Эйлерова характеристика открытых листьев равна числу листьев минус число отверстий.
        for name, leaves, holes in [("CrownFern",13,0), ("OakFern",10,0),
                                     ("SplitLeaf",7,18), ("RockLily",14,0)]:
            with self.subTest(name=name):
                vertices, faces = layer(name, "Herb")
                edges = set()
                self.assertEqual(len(set(vertices)), len(vertices))
                self.assertEqual(set(range(len(vertices))), {v for f in faces for v in f})
                for a,b,c in faces:
                    for i,j in ((a,b),(b,c),(c,a)):
                        self.assertNotEqual(i,j)
                        edges.add((min(i,j),max(i,j)))
                self.assertEqual(len(vertices)-len(edges)+len(faces), leaves-holes)
