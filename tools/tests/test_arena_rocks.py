"""Проверка геометрии, которую получит клиент после декодирования в Roblox."""
import base64
from collections import Counter
from pathlib import Path
import struct
import unittest


class ArenaRockTest(unittest.TestCase):
    def check_pack(self, folder, count, limit):
        root = Path(__file__).resolve().parents[2] / "src" / "client" / folder
        for index in range(1, count+1):
            with self.subTest(folder=folder, index=index):
                source = (root / f"Rock{index}.luau").read_text(encoding="utf-8")
                raw = base64.b64decode(source.split('"')[1], validate=True)
                n, triangles = struct.unpack_from("<HH", raw)
                self.assertEqual(len(raw), 4+12*n+6*triangles)
                self.assertLessEqual(triangles, limit)
                self.assertGreater(triangles, 0)
                points = [struct.unpack_from("<hhh",raw,4+12*i) for i in range(n)]
                edges = Counter()
                for face in range(triangles):
                    ids = struct.unpack_from("<HHH", raw, 4+12*n+6*face)
                    a,b,c = (points[i] for i in ids)
                    self.assertEqual(len({a,b,c}),3)
                    edges.update(((a,b),(b,c),(c,a)))
                for (a,b), uses in edges.items():
                    self.assertEqual(uses, 1)
                    self.assertEqual(edges[b,a], 1, (a,b))

    def test_desktop(self):
        self.check_pack("RiverRockData",6,1600)

    def test_mobile(self):
        self.check_pack("ArenaRockLodData",4,460)

