import bpy, json, math, os
from mathutils import Vector
from bpy_extras.object_utils import world_to_camera_view

ROOT = r'C:\Users\iliam\Documents\Codex\2026-11-12\djn\CombatCore'
ASSET = os.path.join(ROOT, 'assets', 'environment', 'user_sakura_v2')
REPORT = os.path.join(ASSET, 'RootAudit.json')
RENDER = os.path.join(ASSET, 'RootBefore.png')

def mesh_world_points(obj):
    return [obj.matrix_world @ v.co for v in obj.data.vertices]

def stats(obj):
    pts=mesh_world_points(obj)
    mn=[min(p[i] for p in pts) for i in range(3)]
    mx=[max(p[i] for p in pts) for i in range(3)]
    z0=mn[2]
    bands={}
    for height in (0.15,0.30,0.50,0.80,1.0):
        q=[p for p in pts if p.z <= z0+height]
        bands[str(height)]={
            'vertex_count':len(q),
            'max_xy_radius':max((math.hypot(p.x,p.y) for p in q),default=0),
            'z_range':[min((p.z for p in q),default=None),max((p.z for p in q),default=None)]
        }
    return {'vertices':len(pts),'faces':len(obj.data.polygons),'bbox_min':mn,'bbox_max':mx,'dimensions':[mx[i]-mn[i] for i in range(3)],'radial_histogram_from_bbox_min_z':bands}

report={'source_blend':os.path.join(ASSET,'Sakura.blend'),'analysis':'Object world-space mesh vertex bounds; radial histogram from each object bbox minimum Z, XY radius about local/world origin.', 'objects':{}}
for name in ('Trunk','Branch_0'):
    obj=bpy.data.objects.get(name)
    if not obj or obj.type!='MESH': raise RuntimeError('Missing mesh object '+name)
    report['objects'][name]=stats(obj)
report['interpretation']={
 'trunk_contains_wide_lower_flare': report['objects']['Trunk']['radial_histogram_from_bbox_min_z']['0.3']['max_xy_radius'] > 1.5,
 'branch0_has_radial_spokes': report['objects']['Branch_0']['radial_histogram_from_bbox_min_z']['0.15']['max_xy_radius'] > 2.0,
 'recommendation':'Do not sink the whole trunk. Stage a localized lower-mesh root relief edit and inspect UV/material preservation before production.'
}
with open(REPORT,'w',encoding='utf-8') as f: json.dump(report,f,ensure_ascii=False,indent=2)

# Isolate only Trunk for a focused before render; save a separate staged blend first.
for obj in list(bpy.context.scene.objects):
    if obj.name!='Trunk': obj.hide_render=True
trunk=bpy.data.objects['Trunk']
trunk.hide_render=False
# Temporarily use a camera looking down at root collar from a low front angle.
center=Vector((0.0,0.0,0.20))
cam_data=bpy.data.cameras.new('RootAuditCamera')
cam=bpy.data.objects.new('RootAuditCamera',cam_data); bpy.context.scene.collection.objects.link(cam)
cam.location=Vector((4.8,-7.5,2.2)); cam.rotation_euler=(center-cam.location).to_track_quat('-Z','Y').to_euler(); cam.data.lens=58
bpy.context.scene.camera=cam
scene=bpy.context.scene
scene.render.engine='BLENDER_EEVEE'
scene.render.resolution_x=1200; scene.render.resolution_y=900; scene.render.resolution_percentage=100
scene.render.image_settings.file_format='PNG'; scene.render.filepath=RENDER
scene.render.film_transparent=False
if scene.world is None: scene.world=bpy.data.worlds.new('RootAuditWorld')
scene.world.color=(0.12,0.12,0.12)
# Keep original materials and object untouched; hide other renderables only in staged copy.
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ASSET,'RootStudy.blend'))
bpy.ops.render.render(write_still=True)
print(json.dumps({'report':REPORT,'render':RENDER,'study':os.path.join(ASSET,'RootStudy.blend'),'trunk':report['objects']['Trunk']},ensure_ascii=False))




