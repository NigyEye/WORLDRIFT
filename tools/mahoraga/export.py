# blender -b Mahoraga_Anim.blend --python export.py -- out_dir
import bpy, sys, json, os
out = sys.argv[sys.argv.index("--") + 1]
os.makedirs(out, exist_ok=True)
arm = bpy.data.objects["MahoragaRig"]
clips = {}
for a in bpy.data.actions:
    clips[a.name] = {"fps": 24, "frames": int(a.frame_range[1] - a.frame_range[0]),
                     "seconds": round((a.frame_range[1] - a.frame_range[0]) / 24, 3),
                     "markers": {m.name: round((m.frame - 1) / 24, 3) for m in a.pose_markers}}
clips["ult_wheel_close"]["audio"] = "assets/audio/mahoraga_wheel_ult_synced.wav"
clips["ult_wheel_close"]["audio_note"] = "удар фиксации в файле на 2.8 с = маркер Impact"
clips["ult_wheel_close"]["ring_scale_max"] = 3.7
clips["ult_wheel_close"]["ring_scale_hold"] = 3.5
clips["ult_wheel_close"]["shield_seconds"] = "Config.Adaptation.UltFullDuration (5)"
json.dump(clips, open(os.path.join(out, "Mahoraga_clips.json"), "w"), ensure_ascii=False, indent=1)
bpy.ops.export_scene.gltf(filepath=os.path.join(out, "Mahoraga_Animated.glb"), export_format="GLB",
                          export_animations=True, export_animation_mode="ACTIONS", export_skins=True,
                          use_selection=False, export_cameras=False, export_lights=False)
print("EXPORTED")
