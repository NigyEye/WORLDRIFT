import bpy, math, json, os
from mathutils import Vector
from collections import defaultdict, deque
root = r'C:/Users/iliam/Documents/Codex/2026-11-12/djn/CombatCore'
glb = root + '/assets/meshy/ash_equipment/bracer_v2/preview/model.glb'
out = root + '/assets/meshy/ash_equipment/bracer_v2/qa'
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=glb)
meshes=[o for o in bpy.context.scene.objects if o.type=='MESH']
# mesh stats and connected components by vertex graph
stats=[]
for o in meshes:
    me=o.data; adj=[[] for _ in me.vertices]
    for e in me.edges:
        a,b=e.vertices; adj[a].append(b); adj[b].append(a)
    seen=set(); comps=[]
    for i in range(len(adj)):
        if i in seen: continue
        q=[i]; seen.add(i); n=0
        while q:
            u=q.pop(); n+=1
            for v in adj[u]:
                if v not in seen: seen.add(v); q.append(v)
        comps.append(n)
    edgeface=defaultdict(int)
    for p in me.polygons:
        for k,a in enumerate(p.vertices):
            b=p.vertices[(k+1)%len(p.vertices)]; edgeface[tuple(sorted((a,b)))]+=1
    boundary=sum(1 for n in edgeface.values() if n==1); nonmanifold=sum(1 for n in edgeface.values() if n!=2)
    coords=[o.matrix_world @ v.co for v in me.vertices]
    mins=[min(v[i] for v in coords) for i in range(3)]; maxs=[max(v[i] for v in coords) for i in range(3)]
    stats.append({'name':o.name,'vertices':len(me.vertices),'faces':len(me.polygons),'components':len(comps),'component_vertex_counts':sorted(comps,reverse=True)[:20],'boundary_edges':boundary,'nonmanifold_edges':nonmanifold,'bbox_min':mins,'bbox_max':maxs,'dimensions':[maxs[i]-mins[i] for i in range(3)],'materials':[m.name if m else None for m in me.materials]})
# aggregate bounds
allv=[o.matrix_world@v.co for o in meshes for v in o.data.vertices]
mins=[min(v[i] for v in allv) for i in range(3)]; maxs=[max(v[i] for v in allv) for i in range(3)]
# configure studio render
scene=bpy.context.scene
scene.render.engine='BLENDER_EEVEE'; scene.render.resolution_x=900; scene.render.resolution_y=900; scene.render.resolution_percentage=100
scene.render.image_settings.file_format='PNG'; scene.render.film_transparent=False
scene.world=bpy.data.worlds.new('QAWorld'); scene.world.color=(0.12,0.12,0.12)
# keep original imported materials/textures
# center target
center=Vector([(mins[i]+maxs[i])/2 for i in range(3)]); dims=[maxs[i]-mins[i] for i in range(3)]; radius=max(dims)*1.8
# lighting
for ob in list(scene.objects):
    if ob.type=='LIGHT': bpy.data.objects.remove(ob,do_unlink=True)
def area(name,loc,power,size):
    data=bpy.data.lights.new(name,'AREA'); data.energy=power; data.shape='DISK'; data.size=size
    ob=bpy.data.objects.new(name,data); scene.collection.objects.link(ob); ob.location=loc; ob.rotation_euler=(center-ob.location).to_track_quat('-Z','Y').to_euler()
area('Key',center+Vector((3,-4,5))*radius/5,1800,radius*0.8); area('Fill',center+Vector((-4,-1,2))*radius/5,1000,radius*0.9); area('Rim',center+Vector((0,4,3))*radius/5,2000,radius*0.6)
def camera(name, direction):
    data=bpy.data.cameras.new(name); cam=bpy.data.objects.new(name,data); scene.collection.objects.link(cam); cam.location=center+Vector(direction)*radius; cam.rotation_euler=(center-cam.location).to_track_quat('-Z','Y').to_euler(); data.type='ORTHO'; data.ortho_scale=max(dims)*1.75; scene.camera=cam; return cam
views=[]
for label,direction in [('front',(0,-1,0)),('side',(1,0,0)),('back',(0,1,0))]:
    camera('QA_'+label,direction); scene.render.filepath=out+'/'+label+'.png'; bpy.ops.render.render(write_still=True); views.append(label)
# save native scene for inspection
bpy.ops.wm.save_as_mainfile(filepath=out+'/Review.blend')
report={'source':glb,'mesh_count':len(meshes),'aggregate_bbox_min':mins,'aggregate_bbox_max':maxs,'aggregate_dimensions':[maxs[i]-mins[i] for i in range(3)],'meshes':stats,'views':views,'note':'Connected component counts are per imported mesh object; watertight estimate counts edges with exactly two incident faces. Visual cavity assessment requires rendered views and manual review.'}
with open(out+'/Geometry.json','w') as f: json.dump(report,f,indent=2)


