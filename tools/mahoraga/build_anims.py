# Клипы Махораги. Запуск: blender -b Mahoraga_Rigged.blend --python build_anims.py -- out.blend
# 24 fps. Углы в градусах. Руки/ноги: +X вперёд; руки: ±Y отведение (L +, R -); Spine/Neck/Head: Z поворот.
# Крылья: Z раскрытие (L +, R -); кольцо: RingRoot scale/rotX, RingSpin Z — вращение.
import bpy, math, sys

out = sys.argv[sys.argv.index("--") + 1]
arm = bpy.data.objects["MahoragaRig"]
bpy.context.view_layer.objects.active = arm
arm.animation_data_create()
FPS = 24
R = math.radians

def clip(name, length, keys, markers=None, loop=False):
    """keys: {frame: {bone: (rx,ry,rz) | dict(rot=..., loc=..., scale=...)}} ; frame в кадрах от 0."""
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    arm.animation_data.action = act
    used = set()
    for f in keys.values(): used |= set(f)
    for pb in arm.pose.bones:
        pb.rotation_mode = "XYZ"; pb.rotation_euler = (0, 0, 0); pb.location = (0, 0, 0); pb.scale = (1, 1, 1)
    frames = sorted(set(keys) | {0, length})
    if loop: keys = dict(keys); keys[length] = keys[0]
    for fr in frames:
        spec = keys.get(fr, {})
        for b in used:
            pb = arm.pose.bones[b]
            v = spec.get(b)
            if v is None:
                if fr in (0, length): v = (0, 0, 0)
                else: continue
            if not isinstance(v, dict): v = {"rot": v}
            rot = list(v.get("rot", (0, 0, 0)))
            if b not in ("RingRoot", "RingSpin"): rot[0] = -rot[0]  # проверено рендером: +X кости = назад, в клипах +X = вперёд
            pb.rotation_euler = [R(a) for a in rot]
            pb.location = v.get("loc", (0, 0, 0))
            s = v.get("scale", 1.0)
            pb.scale = (s, s, s) if not isinstance(s, tuple) else s
            pb.keyframe_insert("rotation_euler", frame=fr + 1, group=b)
            pb.keyframe_insert("location", frame=fr + 1, group=b)
            pb.keyframe_insert("scale", frame=fr + 1, group=b)
    for pb in arm.pose.bones:
        pb.rotation_euler = (0, 0, 0); pb.location = (0, 0, 0); pb.scale = (1, 1, 1)
    for m, fr in (markers or {}).items():
        act.pose_markers.new(m).frame = int(fr) + 1
    act.frame_range = (1, length + 1)
    if loop: act.use_cyclic = True
    return act

def spin_keys(total_frames, start_f, ramp):
    """накопленный угол вращения кольца: ramp(t)->скорость (оборотов/с)"""
    ang, keys = 0.0, {}
    for f in range(0, total_frames + 1, 3):
        keys[f] = ang
        ang += ramp(f / FPS) * 360.0 * 3 / FPS
    return keys

def merge(base, extra):
    for f, d in extra.items():
        base.setdefault(f, {}).update(d)
    return base

def ring_spin(total, speed):
    k = spin_keys(total, 0, speed)
    return {f: {"RingSpin": (0, a, 0)} for f, a in k.items()}

# ---------- idle (4 с, цикл) ----------
idle = {
    0: {"Chest": (0, 0, 0), "Head": (6, 0, 0), "WingRootL": (0, 0, 0), "WingRootR": (0, 0, 0), "Spine": (0, 0, 0),
        "UpperArmL": (2, 3, 0), "UpperArmR": (2, -3, 0), "Hips": (0, 0, 0)},
    24: {"Chest": (-1.5, 0, 0), "Head": (4, 0, 2), "WingRootL": (0, 0, -3), "WingRootR": (0, 0, 3), "Spine": (0, 0, 1),
         "UpperArmL": (1, 5, 0), "UpperArmR": (1, -5, 0), "Hips": (0, 0, 0)},
    48: {"Chest": (0, 0, 0), "Head": (6, 0, 0), "WingRootL": (0, 0, 2), "WingRootR": (0, 0, -2), "Spine": (0, 0, 0),
         "UpperArmL": (2, 3, 0), "UpperArmR": (2, -3, 0)},
    72: {"Chest": (-1.5, 0, 0), "Head": (4, 0, -2), "WingRootL": (0, 0, -3), "WingRootR": (0, 0, 3), "Spine": (0, 0, -1),
         "UpperArmL": (1, 5, 0), "UpperArmR": (1, -5, 0)},
}
idle = {f: dict(d) for f, d in idle.items()}
merge(idle, {f: {"RingRoot": (0, 0, 0)} for f in (0,)})
sp = ring_spin(96, lambda t: 0.08)
merge(idle, {f: v for f, v in sp.items() if f in (0, 24, 48, 72, 96)})
idle[96] = dict(idle[0]); idle[96]["RingSpin"] = (0, sp[96]["RingSpin"][1], 0)
clip("idle", 96, {k: v for k, v in idle.items() if k < 96}, loop=False)  # цикл по позе; кольцо крутится отдельно в движке

# ---------- осмотр: тёмная кисть перед лицом, сжатие, щелчок кольца ----------
clip("inspect", 120, {
    0: {}, 
    24: {"UpperArmR": (70, -10, 0), "ForearmR": (80, 0, 0), "HandR": (10, 0, 0), "Head": (10, 0, -8)},
    52: {"UpperArmR": (75, -8, 0), "ForearmR": (85, 0, 0), "HandR": (-25, 0, 0), "Head": (8, 0, -8), "RingSpin": (0, 0, 0)},
    60: {"HandR": (-25, 0, 0), "RingSpin": (0, 45, 0), "RingRoot": (0, 0, 0)},
    96: {"UpperArmR": (5, -3, 0), "ForearmR": (0, 0, 0), "HandR": (0, 0, 0), "Head": (6, 0, 0), "RingSpin": (0, 45, 0)},
}, {"CastAccepted": 0, "Impact": 60, "Recover": 96})

# ---------- обычные атаки (28 кадров ~ 1.2 с) ----------
clip("attack_magic", 30, {
    4: {"Spine": (0, 0, 10), "WingRootL": (0, 0, 14), "WingRootR": (0, 0, -14), "WingBL": (0, 0, 8), "WingBR": (0, 0, -8)},
    10: {"Spine": (0, 0, -8), "UpperArmR": (85, -5, 0), "ForearmR": (10, 0, 0), "HandR": (0, 0, 0),
         "WingRootL": (0, 0, 8), "WingRootR": (0, 0, -8)},
    14: {"UpperArmR": (88, -2, 0), "Spine": (0, 0, -10), "WingCR": (0, 0, -10)},
    18: {"UpperArmR": (90, 0, 0), "Spine": (0, 0, -6)},
    28: {"UpperArmR": (2, -3, 0), "Spine": (0, 0, 0), "WingRootL": (0, 0, -2), "WingRootR": (0, 0, 2)},
}, {"CastAccepted": 0, "Release": 14, "Impact": 18, "Recover": 22})

clip("attack_physical", 32, {
    6: {"Hips": (-6, 0, 0), "ThighL": (-12, 0, 0), "UpperArmR": (-35, -15, 0), "ForearmR": (30, 0, 0), "Spine": (0, 0, 14)},
    10: {"Hips": (-8, 0, 0), "UpperArmR": (-50, -20, 0), "ForearmR": (45, 0, 0), "Spine": (0, 0, 20), "ThighR": (20, 0, 0)},
    17: {"Hips": (12, 0, 0), "ThighR": (-30, 0, 0), "UpperArmR": (95, -5, 0), "ForearmR": (-10, 0, 0), "HandR": (-10, 0, 0),
         "Spine": (0, 0, -20), "Chest": (5, 0, 0)},
    19: {"Hips": (10, 0, 0), "UpperArmR": (90, -5, 0), "Spine": (0, 0, -18), "Chest": (-4, 0, 0), "ThighR": (-26, 0, 0)},
    32: {"Hips": (0, 0, 0)},
}, {"CastAccepted": 0, "Release": 15, "Impact": 17, "Recover": 22})

clip("attack_spirit", 34, {
    6: {"Spine": (0, 0, 8), "UpperArmR": (30, -10, 0), "ForearmR": (30, 0, 0)},
    14: {"UpperArmR": (60, -6, 0), "ForearmR": (25, 0, 0), "Spine": (0, 0, -6), "HandR": (0, 0, 0)},
    20: {"UpperArmR": (88, 0, 0), "ForearmR": (0, 0, 0), "Spine": (0, 0, -8), "HandR": (-12, 0, 0)},
    34: {"Spine": (0, 0, 0)},
}, {"CastAccepted": 0, "Release": 16, "Impact": 20, "Recover": 26})

# ---------- Навык 1: круг защиты ----------
cr = {f: {"RingRoot": {"rot": (0, 0, 0), "scale": 1.0}} for f in (0,)}
skill1 = {
    0: {},
    12: {"UpperArmL": (70, 18, 0), "UpperArmR": (70, -18, 0), "ForearmL": (95, 0, 0), "ForearmR": (95, 0, 0),
         "RingRoot": {"rot": (28, 0, 0), "scale": 1.15},
         "WingRootL": (0, 0, 14), "WingRootR": (0, 0, -14), "WingAL": (0, 0, 12), "WingAR": (0, 0, -12)},
    24: {"UpperArmL": (72, 18, 0), "UpperArmR": (72, -18, 0), "ForearmL": (98, 0, 0), "ForearmR": (98, 0, 0),
         "RingRoot": {"rot": (30, 0, 0), "scale": 1.2},
         "WingRootL": (0, 0, 28), "WingRootR": (0, 0, -28), "WingAL": (0, 0, 22), "WingAR": (0, 0, -22),
         "WingCL": (0, 0, -14), "WingCR": (0, 0, 14)},
    32: {"UpperArmL": (8, 6, 0), "UpperArmR": (8, -6, 0), "ForearmL": (6, 0, 0), "ForearmR": (6, 0, 0),
         "RingRoot": {"rot": (6, 0, 0), "scale": 1.05},
         "WingRootL": (0, 0, 8), "WingRootR": (0, 0, -8), "WingAL": (0, 0, 4), "WingAR": (0, 0, -4)},
    42: {"RingRoot": {"rot": (0, 0, 0), "scale": 1.0}},
}
merge(skill1, {f: {"RingSpin": (0, a, 0)} for f, a in spin_keys(42, 0, lambda t: 0.5).items() if f in (0, 12, 24, 33, 42)})
clip("skill1_circle", 42, skill1, {"CastAccepted": 0, "Impact": 24, "Recover": 33})

# ---------- Навык 2: ответ после парирования ----------
clip("parry", 18, {
    3: {"UpperArmR": (60, -25, 0), "ForearmR": (70, 0, 0), "Spine": (0, 0, 14), "Chest": (4, 0, 0)},
    6: {"UpperArmR": (50, -30, 0), "ForearmR": (75, 0, 0), "Spine": (0, 0, 18), "Hips": (-3, 0, 0)},
    18: {"UpperArmR": (50, -30, 0), "ForearmR": (75, 0, 0), "Spine": (0, 0, 18)},
}, {"CastAccepted": 0, "Impact": 4})
clip("skill2_riposte", 30, {
    0: {"UpperArmR": (50, -30, 0), "ForearmR": (75, 0, 0), "Spine": (0, 0, 18)},  # из позы парирования
    6: {"Spine": (0, 0, 22), "Hips": (-6, 0, 0), "UpperArmR": (-30, -25, 0), "ForearmR": (50, 0, 0), "WingRootL": (0, 0, 14)},
    11: {"Spine": (0, 0, -22), "Hips": (8, 0, 0), "UpperArmR": (95, -4, 0), "ForearmR": (0, 0, 0), "WingRootL": (0, 0, 20), "WingCL": (0, 0, -8)},
    14: {"UpperArmR": (92, -4, 0), "Spine": (0, 0, -18)},
    30: {},
}, {"CastAccepted": 0, "Release": 10, "Impact": 12, "Recover": 20})

# ---------- Ультимейт «Замыкание колеса» 3,5 с = 84 кадра ----------
def ringscale(f):
    return {"rot": (0, 0, 0), "scale": 1.0}
ult = {
    0: {"Head": (8, 0, 0), "RingRoot": {"rot": (0, 0, 0), "scale": 1.0}},
    17: {"Head": (-14, 0, 0), "Neck": (-8, 0, 0), "Chest": (-4, 0, 0), "RingRoot": {"rot": (8, 0, 0), "scale": 1.15},
         "Root": {"loc": (0, 0, 0)}},
    41: {"Head": (-8, 0, 0), "WingRootL": (0, 0, -28), "WingRootR": (0, 0, 28), "WingAL": (0, 0, -10), "WingAR": (0, 0, 10),
         "WingBL": (0, 0, -14), "WingBR": (0, 0, 14), "WingCL": (0, 0, -22), "WingCR": (0, 0, 22),
         "RingRoot": {"rot": (-6, 0, 0), "scale": 1.9, "loc": (0, 0.2, 0)},
         "Root": {"loc": (0, 0.4, 0)},
         "UpperArmL": (10, 12, 0), "UpperArmR": (10, -12, 0)},
    67: {"Head": (-4, 0, 0), "Neck": (0, 0, 0), "Chest": (-2, 0, 0),
         "UpperArmL": (18, 55, 0), "UpperArmR": (18, -55, 0), "ForearmL": (12, 0, 0), "ForearmR": (12, 0, 0),
         "RingRoot": {"rot": (-10, 0, 0), "scale": 3.7, "loc": (0, 0.4, 0)},
         "WingRootL": (0, 0, -34), "WingRootR": (0, 0, 34), "Root": {"loc": (0, 0.4, 0)}},
    72: {"RingRoot": {"rot": (-10, 0, 0), "scale": 3.5, "loc": (0, 0.4, 0)}},
    84: {"Head": (-4, 0, 0), "RingRoot": {"rot": (-10, 0, 0), "scale": 3.5, "loc": (0, 0.4, 0)},
         "WingRootL": (0, 0, -34), "WingRootR": (0, 0, 34), "Root": {"loc": (0, 0.4, 0)},
         "UpperArmL": (18, 55, 0), "UpperArmR": (18, -55, 0), "ForearmL": (12, 0, 0), "ForearmR": (12, 0, 0)},
}
def ult_speed(t):  # об/с: медленно -> очень быстро -> стоп на фиксации
    if t < 0.7: return 0.3 + (t / 0.7) * 1.2
    if t < 2.8: return 1.5 + ((t - 0.7) / 2.1) * 4.5
    return max(0.0, 6.0 - (t - 2.8) * 14.0)
merge(ult, {f: v for f, v in ring_spin(84, ult_speed).items()})
clip("ult_wheel_close", 84, ult, {"CastAccepted": 0, "Release": 41, "Impact": 67, "Recover": 84})

# удержание защиты 5 с (цикл), кольцо ×3.5 медленно вращается
hold = {0: {"RingRoot": {"rot": (-10, 0, 0), "scale": 3.5, "loc": (0, 0.4, 0)}, "WingRootL": (0, 0, -34), "WingRootR": (0, 0, 34),
            "Root": {"loc": (0, 0.4, 0)}, "UpperArmL": (18, 55, 0), "UpperArmR": (18, -55, 0)},
        60: {"RingRoot": {"rot": (-9, 0, 0), "scale": 3.55, "loc": (0, 0.4, 0)}, "WingRootL": (0, 0, -32), "WingRootR": (0, 0, 32),
             "Root": {"loc": (0, 0.38, 0)}, "UpperArmL": (18, 55, 0), "UpperArmR": (18, -55, 0)}}
merge(hold, {f: v for f, v in ring_spin(120, lambda t: 0.4).items() if f in (0, 60, 120)})
hold[120] = dict(hold[0]); hold[120]["RingSpin"] = hold.get(120, {}).get("RingSpin", (0, 0, 0))
clip("ult_hold", 120, hold)

clip("ult_end", 36, {
    0: {"RingRoot": {"rot": (-10, 0, 0), "scale": 3.5, "loc": (0, 0.4, 0)}, "WingRootL": (0, 0, -34), "WingRootR": (0, 0, 34),
        "Root": {"loc": (0, 0.4, 0)}, "UpperArmL": (18, 55, 0), "UpperArmR": (18, -55, 0)},
    10: {"Root": {"loc": (0, -0.05, 0)}, "ThighL": (6, 0, 0), "ThighR": (6, 0, 0), "ShinL": (-10, 0, 0), "ShinR": (-10, 0, 0),
         "RingRoot": {"rot": (8, 0, 0), "scale": 2.0}},
    36: {"RingRoot": {"rot": (0, 0, 0), "scale": 1.0}},
}, {"Recover": 10})

# ---------- реакции ----------
clip("hit", 14, {
    2: {"Chest": (-8, 0, 3), "Head": (-10, 0, 0), "Spine": (0, 0, -3), "WingRootL": (0, 0, 8), "WingRootR": (0, 0, -8)},
    14: {},
}, {"Impact": 2, "AdaptWave": 4})
clip("adapt_wave", 24, {
    4: {"RingRoot": {"rot": (0, 0, 0), "scale": 1.12}, "WingRootL": (0, 0, 10), "WingRootR": (0, 0, -10), "RingSpin": (0, 40, 0)},
    14: {"RingSpin": (0, 90, 0), "RingRoot": {"rot": (0, 0, 0), "scale": 1.05}, "WingRootL": (0, 0, 6), "WingRootR": (0, 0, -6)},
    24: {"RingSpin": (0, 90, 0)},
})
clip("death", 54, {
    10: {"Chest": (20, 0, 0), "Head": (20, 0, 0), "ThighL": (30, 0, 0), "ThighR": (30, 0, 0), "ShinL": (-60, 0, 0), "ShinR": (-60, 0, 0),
         "Root": {"loc": (0, -0.9, 0)}, "WingRootL": (0, 0, -20), "WingRootR": (0, 0, 20), "RingRoot": {"rot": (15, 0, 0), "scale": 1.0}},
    30: {"Chest": (35, 0, 4), "Head": (30, 0, 0), "Root": {"loc": (0, -1.1, 0)}, "UpperArmL": (25, 5, 0), "UpperArmR": (25, -5, 0),
         "ThighL": (35, 0, 0), "ThighR": (35, 0, 0), "ShinL": (-75, 0, 0), "ShinR": (-75, 0, 0),
         "WingRootL": (0, 0, -40), "WingRootR": (0, 0, 40), "RingRoot": {"rot": (30, 0, 0), "scale": 0.9}},
    54: {"Chest": (35, 0, 4), "Head": (30, 0, 0), "Root": {"loc": (0, -1.1, 0)},
         "ThighL": (35, 0, 0), "ThighR": (35, 0, 0), "ShinL": (-75, 0, 0), "ShinR": (-75, 0, 0),
         "WingRootL": (0, 0, -40), "WingRootR": (0, 0, 40), "UpperArmL": (25, 5, 0), "UpperArmR": (25, -5, 0),
         "RingRoot": {"rot": (30, 0, 0), "scale": 0.9}},
}, {"Recover": 54})
clip("revive", 30, {
    0: {"Chest": (35, 0, 4), "Head": (30, 0, 0), "Root": {"loc": (0, -1.1, 0)}, "ThighL": (35, 0, 0), "ThighR": (35, 0, 0),
        "ShinL": (-75, 0, 0), "ShinR": (-75, 0, 0), "WingRootL": (0, 0, -40), "WingRootR": (0, 0, 40),
        "UpperArmL": (25, 5, 0), "UpperArmR": (25, -5, 0), "RingRoot": {"rot": (30, 0, 0), "scale": 0.9}},
    30: {},
}, {"Recover": 30})

arm.animation_data.action = bpy.data.actions["idle"]
bpy.context.scene.render.fps = FPS
bpy.ops.wm.save_as_mainfile(filepath=out)
print("ACTIONS", [a.name for a in bpy.data.actions])



