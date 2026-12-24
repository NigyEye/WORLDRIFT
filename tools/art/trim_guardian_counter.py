"""Stage the first physical counterstrike for Studio without the second hit."""
import json

import numpy as np

from ground_guardian_physical_attack import animation_channels
from pack_user_guardian_animations import OUT, append, compact, read_glb, values, write
from verify_guardian_animations import animations, preserved_rig, sha

SOURCE = OUT / "foot_contact/physical_playback_candidate/GuardianPhysicalGrounded.glb"
OUTPUT = SOURCE.parent / "timing_review"
CLIP = "CounterPhysical"
RATE = 30
START, CONTACT, END = 159, 169, 172


def two_key_slice(times, track, start, end, interpolation, path):
    if interpolation == "STEP":
        return np.repeat(track[:1], 2, axis=0)
    if interpolation != "LINEAR":
        raise ValueError(f"Unexpected interpolation: {interpolation}")
    fraction = (np.array([start, end]) - times[0]) / (times[-1] - times[0])
    a, b = track.astype(np.float64)
    if path == "rotation":
        a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
        if np.dot(a, b) < 0:
            b = -b
        angle = np.arccos(np.clip(np.dot(a, b), -1, 1))
        if angle > 1e-4:
            left = np.sin((1 - fraction) * angle) / np.sin(angle)
            right = np.sin(fraction * angle) / np.sin(angle)
            return left[:, None] * a + right[:, None] * b
    result = a + fraction[:, None] * (b - a)
    if path == "rotation":
        result /= np.linalg.norm(result, axis=1, keepdims=True)
    return result


def main():
    source_hash = sha(SOURCE)
    original, source_binary = read_glb(SOURCE)
    candidate, _ = read_glb(SOURCE)
    binary = bytearray(source_binary)
    clip = next(clip for clip in candidate["animations"] if clip["name"] == CLIP)
    expected = {}
    for channel in clip["channels"]:
        sampler = clip["samplers"][channel["sampler"]]
        mode = sampler.get("interpolation", "LINEAR")
        times = values(candidate, binary, sampler["input"])[:, 0]
        track = values(candidate, binary, sampler["output"])
        start, end = START / RATE, END / RATE
        if not times[0] < start < end < times[-1]:
            raise ValueError("Selected frames are outside the source clip")
        if len(times) == 2:
            cropped_times = np.array([0, (END - START) / RATE])
            cropped = two_key_slice(times, track, start, end, mode, channel["target"]["path"])
        else:
            if not np.allclose(times, np.arange(len(times)) / RATE, atol=1e-6, rtol=0):
                raise ValueError("Expected 30 Hz source keys")
            cropped_times = np.arange(END - START + 1) / RATE
            cropped = track[START:END + 1]
        kind = candidate["accessors"][sampler["output"]]["type"]
        sampler["input"] = append(candidate, binary, cropped_times, "SCALAR")
        sampler["output"] = append(candidate, binary, cropped, kind)
        expected[(CLIP, channel["target"]["node"], channel["target"]["path"])] = (
            mode, cropped_times.astype("float32")[:, None], cropped.astype("float32"))

    filename = OUTPUT / "GuardianCounterTrimmed.glb"
    if filename.exists():
        raise FileExistsError(filename)
    candidate, binary = compact(candidate, binary)
    write(filename, candidate, binary)
    exported, exported_binary = read_glb(filename)
    rig = preserved_rig(original, source_binary, exported, exported_binary)
    animations(exported, exported_binary)
    all_channels = animation_channels(original, source_binary)
    all_channels.update(expected)
    actual = animation_channels(exported, exported_binary)
    if actual.keys() != all_channels.keys():
        raise ValueError("Animation channel set changed")
    for key, (mode, times, track) in all_channels.items():
        new_mode, new_times, new_track = actual[key]
        if new_mode != mode or not np.array_equal(new_times, times) or not np.array_equal(new_track, track):
            raise ValueError(f"Unexpected exported animation data: {key}")
    if sha(SOURCE) != source_hash:
        raise ValueError("Source GLB changed")
    report = {
        "source_sha256": source_hash,
        "candidate_sha256": sha(filename),
        "source_window_seconds": [START / RATE, END / RATE],
        "source_contact_seconds": CONTACT / RATE,
        "candidate_duration_seconds": (END - START) / RATE,
        "candidate_impact_seconds": (CONTACT - START) / RATE,
        "candidate_attributes": {
            "Skill2Clip_Physical": CLIP,
            "CounterPhysicalImpactTime": (CONTACT - START) / RATE,
        },
        "checked_counter_channels": len(expected),
        "checked_unchanged_channels": len(actual) - len(expected),
        "preserved_rig": rig,
    }
    (OUTPUT / "CounterTrimQA.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(json.dumps(report))


if __name__ == "__main__":
    main()
