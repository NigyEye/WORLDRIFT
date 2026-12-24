"""Negative fixtures for corruption that a Guardian export must not accept."""
import copy
import importlib.util
from pathlib import Path
import struct
import sys
import unittest

ART = Path(__file__).resolve().parents[1] / "art"
sys.path.insert(0, str(ART))
try:
    spec = importlib.util.spec_from_file_location("guardian_verifier", ART / "verify_guardian_animations.py")
    verifier = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(verifier)
finally:
    sys.path.remove(str(ART))


def fixture():
    doc = {"nodes": [{"name": "Hips" if i == 0 else f"Bone{i}"} for i in range(24)],
           "bufferViews": [], "accessors": [], "materials": [{"name": "test"}], "animations": []}
    binary = bytearray()

    def add(rows, kind, component=5126):
        code = verifier.TYPES[component][0]
        width = verifier.KINDS[kind]
        binary.extend(b"\0" * (-len(binary) % 4))
        start = len(binary)
        for row in rows:
            binary.extend(struct.pack("<" + code * width, *row))
        view = len(doc["bufferViews"])
        doc["bufferViews"].append({"buffer": 0, "byteOffset": start, "byteLength": len(binary) - start})
        index = len(doc["accessors"])
        doc["accessors"].append({"bufferView": view, "count": len(rows), "componentType": component, "type": kind})
        return index

    position = add([[0, 0, 0], [1, 0, 0], [0, 1, 0]], "VEC3")
    normal = add([[0, 0, 1]] * 3, "VEC3")
    joints = add([[0, 0, 0, 0]] * 3, "VEC4", 5123)
    weights = add([[1, 0, 0, 0]] * 3, "VEC4")
    uv = add([[0, 0], [1, 0], [0, 1]], "VEC2")
    indices = add([[0], [1], [2]], "SCALAR", 5123)
    doc["meshes"] = [{"primitives": [{"attributes": {"POSITION": position, "NORMAL": normal,
                        "JOINTS_0": joints, "WEIGHTS_0": weights, "TEXCOORD_0": uv}, "indices": indices, "material": 0}]}]
    identity = [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]
    inverse = add([identity] * 24, "MAT4")
    doc["skins"] = [{"joints": list(range(24)), "inverseBindMatrices": inverse}]
    times = add([[0], [.5], [1]], "SCALAR")
    translation = add([[0, 2, 0]] * 3, "VEC3")
    rotation = add([[0, 0, 0, 1]] * 3, "VEC4")
    scale = add([[1, 1, 1]] * 3, "VEC3")
    for name in sorted(verifier.EXPECTED_CLIPS):
        doc["animations"].append({"name": name,
            "samplers": [{"input": times, "output": index} for index in (translation, rotation, scale)],
            "channels": [{"sampler": sampler, "target": {"node": joint, "path": field}}
                         for joint in range(24) for sampler, field in enumerate(("translation", "rotation", "scale"))]})
    return doc, binary


def change_float(doc, binary, accessor, scalar_index, value):
    view = doc["bufferViews"][doc["accessors"][accessor]["bufferView"]]
    struct.pack_into("<f", binary, view["byteOffset"] + scalar_index * 4, value)


class GuardianVerifierTests(unittest.TestCase):
    def test_complete_fixture_and_unchanged_skin(self):
        doc, binary = fixture()
        self.assertEqual(len(verifier.animations(doc, binary)), 5)
        self.assertEqual(verifier.preserved_rig(doc, binary, copy.deepcopy(doc), bytes(binary)), 6)

    def test_changed_skin_weight_is_rejected(self):
        doc, binary = fixture()
        changed = bytearray(binary)
        weights = doc["meshes"][0]["primitives"][0]["attributes"]["WEIGHTS_0"]
        change_float(doc, changed, weights, 0, .75)
        with self.assertRaisesRegex(ValueError, "Accessor values changed"):
            verifier.preserved_rig(doc, binary, doc, changed)

    def test_duplicate_time_and_channel_are_rejected(self):
        doc, binary = fixture()
        times = doc["animations"][0]["samplers"][0]["input"]
        change_float(doc, binary, times, 1, 0)
        with self.assertRaisesRegex(ValueError, "animation times"):
            verifier.animations(doc, binary)
        doc, binary = fixture()
        doc["animations"][0]["channels"].append(copy.deepcopy(doc["animations"][0]["channels"][0]))
        with self.assertRaisesRegex(ValueError, "duplicate"):
            verifier.animations(doc, binary)

    def test_root_drift_and_nonunit_rotation_are_rejected(self):
        doc, binary = fixture()
        translation = doc["animations"][0]["samplers"][0]["output"]
        change_float(doc, binary, translation, 3, 1)
        with self.assertRaisesRegex(ValueError, "root motion"):
            verifier.animations(doc, binary)
        doc, binary = fixture()
        rotation = doc["animations"][0]["samplers"][1]["output"]
        change_float(doc, binary, rotation, 3, 2)
        with self.assertRaisesRegex(ValueError, "quaternion"):
            verifier.animations(doc, binary)

    def test_nonfinite_and_out_of_bounds_are_rejected(self):
        doc, binary = fixture()
        translation = doc["animations"][0]["samplers"][0]["output"]
        change_float(doc, binary, translation, 1, float("nan"))
        with self.assertRaisesRegex(ValueError, "Nonfinite"):
            verifier.animations(doc, binary)
        doc, binary = fixture()
        doc["bufferViews"][0]["byteLength"] = 1
        with self.assertRaisesRegex(ValueError, "exceeds"):
            verifier.accessor(doc, binary, 0)


if __name__ == "__main__":
    unittest.main()
