"""Pack Meshy's four retargeted clips onto one textured GLB for Studio import."""
import copy
import json
from pathlib import Path
import struct
import sys

ACTIONS = {"attack": "Attack", "skill_1": "Skill1", "skill_2": "Skill2", "ultimate": "Cutscene"}


def read_glb(path):
    data = path.read_bytes()
    magic, version, length = struct.unpack_from("<4sII", data)
    if (magic, version, length) != (b"glTF", 2, len(data)):
        raise ValueError(f"Not a complete GLB: {path}")
    json_length, tag = struct.unpack_from("<I4s", data, 12)
    stop = 20 + json_length
    bin_length, bin_tag = struct.unpack_from("<I4s", data, stop)
    if tag != b"JSON" or bin_tag != b"BIN\0" or stop + 8 + bin_length != length:
        raise ValueError(f"Unexpected GLB layout: {path}")
    doc = json.loads(data[20:stop])
    if len(doc["buffers"]) != 1 or "uri" in doc["buffers"][0]:
        raise ValueError(f"Expected one embedded buffer: {path}")
    return doc, data[stop + 8:]


def pad(data, fill):
    return data + fill * (-len(data) % 4)


def pack(hero_folder):
    base, payload = read_glb(hero_folder / "rigged" / "rigged_character.glb")
    binary = bytearray(payload)
    base["animations"] = []
    for folder, action in ACTIONS.items():
        source, contents = read_glb(hero_folder / "animations" / folder / "animation_glb.glb")
        clip, = copy.deepcopy(source["animations"])
        if len(base["nodes"]) != len(source["nodes"]) or any(
            (old.get("name"), old.get("children")) != (new.get("name"), new.get("children"))
            for old, new in zip(base["nodes"], source["nodes"])
        ):
            raise ValueError(f"Clip {action} uses a different skeleton")
        remapped_accessors = {}
        for sampler in clip["samplers"]:
            for field in ("input", "output"):
                old_index = sampler[field]
                if old_index in remapped_accessors:
                    sampler[field] = remapped_accessors[old_index]
                    continue
                accessor = copy.deepcopy(source["accessors"][old_index])
                if "sparse" in accessor:
                    raise ValueError(f"Sparse animation data in {action}")
                view = copy.deepcopy(source["bufferViews"][accessor["bufferView"]])
                offset = view.get("byteOffset", 0)
                count = view["byteLength"]
                binary.extend(b"\0" * (-len(binary) % 4))
                view["byteOffset"] = len(binary)
                binary.extend(contents[offset:offset + count])
                accessor["bufferView"] = len(base["bufferViews"])
                base["bufferViews"].append(view)
                sampler[field] = remapped_accessors[old_index] = len(base["accessors"])
                base["accessors"].append(accessor)
        clip["name"] = action
        base["animations"].append(clip)
    base["buffers"][0]["byteLength"] = len(binary)
    json_bytes = pad(json.dumps(base, separators=(",", ":")).encode("utf-8"), b" ")
    bin_bytes = pad(bytes(binary), b"\0")
    output = hero_folder / "Roblox.glb"
    temp = output.with_suffix(".tmp")
    with temp.open("wb") as stream:
        stream.write(struct.pack("<4sII", b"glTF", 2, 28+len(json_bytes)+len(bin_bytes)))
        stream.write(struct.pack("<I4s", len(json_bytes), b"JSON"))
        stream.write(json_bytes)
        stream.write(struct.pack("<I4s", len(bin_bytes), b"BIN\0"))
        stream.write(bin_bytes)
    temp.replace(output)
    print(output)


if __name__ == "__main__":
    for path in sys.argv[1:]:
        pack(Path(path))
