"""Collect Meshy previews, then texture, rig and animate original CombatCore heroes."""
import json
import os
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import subprocess
import sys

ASSETS = Path(__file__).resolve().parents[2] / "assets" / "meshy"
HEROES = {
    "ash_hunter": ("01a221cb-d819-77c2-9a1d-46ec8757a841", [
        "Mime raising a shortbow, drawing its string to the cheek, then releasing and lowering it.",
        "Draw and release one precise marked shot, then hold the aiming arm out briefly.",
        "Fire three rapid ascending imaginary arrows with progressively higher aim.",
        "Wind up with both arms, aim an imaginary bow high and loose a powerful arrow into the sky.",
    ]),
    "storm_duelist": ("01a221cb-e7b1-74b8-bc71-719ac5687fe6", [
        "Quick one-handed fencer slash, right arm from low outside guard through the center and back to guard.",
        "Briefly gather a storm into the right hand, then pull the right hand back into a ready stance.",
        "Strong horizontal sweeping right-handed sabre motion with the left hand balancing the torso.",
        "High winding preparation, cut overhead diagonally and finish with the right arm outstretched.",
    ]),
    "pale_wanderer": ("01a221cb-f609-7393-97bf-d15b75d99eee", [
        "Elegant compact one-handed dagger strike from chest height, then return to guard.",
        "Right-handed downward strike then pull the right hand back toward the chest as if drawing energy.",
        "Sink slightly, sweep the left hand across the face and slip sideways before settling into guard.",
        "Sweep both arms open slowly, gather them with a sudden inward twist and end in a dominant upright pose.",
    ]),
    "soul_reaper": ("01a221cc-052c-7717-bf04-099ab01776a7", [
        "Two-handed imaginary staff sweep from low left to high right with controlled torso rotation.",
        "Slow lift of the left hand as a curse seal, followed by a precise downward point.",
        "Pull both hands inward as if drawing a spirit into the chest, with a firm planted stance.",
        "Circle an imaginary long scythe overhead and sweep it in one large horizontal arc.",
    ]),
    "lotus_healer": ("01a221cc-1430-7321-9049-a3715b6e55bd", [
        "Soft forward right palm strike from a defensive stance, then return to guard.",
        "Bring wrists together near chest and unfold both palms outward as if raising a protective barrier.",
        "Gentle slow pulses of both hands outward from center with a flowing shoulder motion.",
        "Sweep both arms up and out as if opening a giant flower, lower the palms into a sustained blessing.",
    ]),
    "void_binder": ("01a221cc-2273-7468-a0d4-d69f0d1158a5", [
        "Precise forward open palm push followed by a quick reset into a casting stance.",
        "Draw a loop in the air and sharply pull the hands apart as if tightening an invisible tether.",
        "Reach one hand out, grasp an imaginary light, and pull it firmly toward the sternum.",
        "Raise both hands; cross and uncross the forearms to form three imaginary restraint rings, then close both hands.",
    ]),
    "iron_warden": ("", [
        "Heavy right-handed war hammer blow, with a short hip turn and both feet staying planted.",
        "Raise the left forearm like a shield in front of the torso and brace both legs.",
        "Drive the left forearm forward like a shield bash, then lower it to guard.",
        "Raise the right hand high and drive an imaginary heavy hammer down. Brace with the left forearm.",
    ]),
    "mahoraga": ("", [
        "Strong right arm sweeping fantasy strike, guarding with the opposite hand.",
        "Cross both forearms tightly in front of the chest, then expand the arms in a defensive gesture.",
        "Deflect with the left forearm, then deliver a powerful right arm counter with a sharp torso turn.",
        "Lift the arms to either side as if turning a mechanism overhead, pause, then drive both palms forward.",
    ]),
}
NEW_BRIEFS = {
    "iron_warden": "Original Iron Warden, stocky fortress champion with closed bascinet, amber eye slit, stacked blue-steel pauldrons, battered steel plates, oxblood front tabard and brass rivets. Broad silhouette and visibly separate limbs. Empty hands; shield and hammer are equipped separately.",
    "mahoraga": "Original CombatCore guardian of adaptation, tall muscular ivory-hided fantasy humanoid with small dark swept horns, narrow cyan eyes, golden etched basalt right forearm, layered crimson linen kilt over separated legs and wrapped shins. Empty hands. Bare back for detached wings and orbital hardware to be attached separately.",
}
ACTIONS = ("attack", "skill_1", "skill_2", "ultimate")


def run(*args):
    completed = subprocess.run(
        [os.environ["COMBATCORE_MESHY_NODE"], os.environ["COMBATCORE_MESHY_ENTRY"],
         "--no-update-check", "--json", *map(str, args)],
        capture_output=True, text=True, encoding="utf-8", errors="replace",
    )
    try:
        payload = json.loads(completed.stdout)
    except json.JSONDecodeError as exc:
        raise RuntimeError(completed.stderr[-700:] or "Meshy returned no JSON") from exc
    if not payload["ok"]:
        raise RuntimeError(str(payload.get("error")))
    return payload["result"]


def process(hero, preview, prompts):
    target = ASSETS / hero
    target.mkdir(exist_ok=True)
    record_path = target / "tasks.json"
    record = json.loads(record_path.read_text("utf-8")) if record_path.exists() else {}
    def keep(name, value):
        record[name] = value
        record_path.write_text(json.dumps(record, indent=2), encoding="utf-8")
    def submit(name, resource, *args):
        if name not in record:
            result = run(resource, "create", *args, "--async", "--operation-id", f"combatcore-v{2 if name == 'rig' else 1}-{name}-{hero}")
            keep(name, result["task_id"])
        return record[name]
    if not preview:
        preview = submit("preview", "text-to-3d", "--mode", "preview", "--pose-mode", "a-pose",
                         "--prompt", NEW_BRIEFS[hero] + " Single original character in a symmetrical neutral A-pose, clear hands and legs, one body, realistic PBR, no base, scenery or text.")
    keep("preview", preview)
    run("text-to-3d", "wait", preview, "--timeout", 600)
    refined = submit("refined", "text-to-3d", "--mode", "refine", "--preview-task-id", preview,
                     "--enable-pbr", "true", "--target-formats", "glb,fbx")
    if not (target / "textured" / "meta.json").exists():
        run("text-to-3d", "wait", refined, "--timeout", 600)
    print(f"{hero} textured", flush=True)
    remesh = submit("remesh", "remesh", "--input-task-id", refined, "--topology", "triangle",
                    "--target-polycount", 15500, "--target-formats", "glb,fbx")
    if not (target / "game_mesh" / "meta.json").exists():
        run("remesh", "wait", remesh, "--timeout", 600)
    rig = submit("rig", "rigging", "--input-task-id", remesh)
    if not (target / "rigged" / "meta.json").exists():
        run("rigging", "wait", rig, "--timeout", 600, "--all-assets", "-o", target / "rigged")
    print(f"{hero} rigged", flush=True)
    for action, prompt in zip(ACTIONS, prompts):
        if (target / "animations" / action / "meta.json").exists():
            continue
        duration = 3.5 if action == "ultimate" else 2
        motion = submit(action + "_motion", "text-to-motion", "--mode", "swift", "--duration", duration,
                        "--prompt", prompt + " One action only, stay facing forward, no travelling or jump.")
        run("text-to-motion", "wait", motion, "--timeout", 600)
        clip = submit(action, "animate", "--rig-task-id", rig, "--motion-task-id", motion)
        run("animate", "wait", clip, "--timeout", 600, "--all-assets", "-o", target / "animations" / action)
        print(f"{hero} {action}", flush=True)


def run_hero(hero):
    try:
        process(hero, *HEROES[hero])
        return True
    except (KeyError, OSError, RuntimeError) as exc:
        print(f"{hero} failed: {exc}", flush=True)
        return False


if __name__ == "__main__":
    with ThreadPoolExecutor(max_workers=3) as pool:
        finished = list(pool.map(run_hero, sys.argv[1:] or HEROES))
    sys.exit(0 if all(finished) else 1)

