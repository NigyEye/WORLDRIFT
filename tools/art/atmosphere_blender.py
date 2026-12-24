"""Blender 5.2 source scene and contact proofs for the environment kits.
Run blender -b --python tools/art/atmosphere_blender.py -- DeepGrove [--proof].
Run blender -b --python tools/art/atmosphere_blender.py -- FaultGrotto [--proof].
Run blender -b --python tools/art/atmosphere_blender.py -- DuskOrchard [--proof].
"""
import bpy
import sys,math,json
from pathlib import Path
from mathutils import Vector

args=sys.argv[sys.argv.index('--')+1:]
root=Path(__file__).resolve().parents[2]
art=root/'art/atmosphere'/args[0]
sceneData=json.loads((art/'objects.json').read_text())
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
scene=bpy.context.scene
scene.unit_settings.system='NONE'
scene.render.engine='CYCLES'
scene.cycles.samples=6
scene.cycles.use_denoising=True
scene.cycles.max_bounces=4
scene.render.resolution_x=1024
scene.render.resolution_y=576
scene.render.resolution_percentage=100
scene.render.image_settings.file_format='PNG'
scene.world=bpy.data.worlds.new("Overcast studio")
scene.world.use_nodes=True
is_wood=args[0]=='DeepGrove'
scene.world.node_tree.nodes.get('Background').inputs['Strength'].default_value=.31 if is_wood else .026
scene.world.node_tree.nodes.get('Background').inputs['Color'].default_value=(.24,.32,.49,1.)
def coordinate(pt):
    return Vector((pt[0],-pt[2],pt[1]))
def link(name,data,collection):
    obj=bpy.data.objects.new(name,data)
    collection.objects.link(obj)
    return obj
groups={}
def group(name):
    if name not in groups:
        groups[name]=bpy.data.collections.new(name)
        scene.collection.children.link(groups[name])
    return groups[name]
def linear(q):
    u=q/255.
    return u/12.92 if u<.04045 else ((u+.055)/1.055)**2.4
def color(triplet):
    return (*tuple(linear(q) for q in triplet),1)
mats={}
def material(name):
    if name in mats:return mats[name]
    m=mats[name]=bpy.data.materials.new(name)
    m.use_nodes=True
    nodes=m.node_tree.nodes; links=m.node_tree.links
    bs=nodes.get('Principled BSDF')
    bs.inputs['Roughness'].default_value=.21 if name in ('Shale','Puddles','Seep','Glass','Crystal','Pool','Cascade','Facet','Mineral','Lustre') else .68
    attr=nodes.new('ShaderNodeVertexColor')
    attr.layer_name='Pigment';attr.location=(-470,212)
    links.new(attr.outputs['Color'],bs.inputs['Base Color'])
    if args[0]=='FaultGrotto':
        if name in ('Pool','Seep','WetCut','Veil','Crystal','Facet','VeilShard'):
            bs.inputs['Roughness'].default_value=.159 if name in ('Pool','WetCut') else .24
            bs.inputs['Coat Weight'].default_value=.48
            bs.inputs['IOR'].default_value=1.332 if name in ('Pool','Seep','Veil') else 1.53
            if name in ('Veil','Seep','Facet','VeilShard','Crystal'):
                bs.inputs['Transmission Weight'].default_value=.71 if name=='Veil' else .32
        if name in ('Inclusion','Spindrift','Ripple','Pearl'):
            links.new(attr.outputs['Color'],bs.inputs['Emission Color'])
            bs.inputs['Emission Strength'].default_value=.31
    if args[0]=='SilkLamp':
        if name=='RicePaper':
            links.new(attr.outputs['Color'],bs.inputs['Emission Color'])
            bs.inputs['Emission Strength'].default_value=1.77
        elif name=='Case':
            bs.inputs['Metallic'].default_value=.58
            bs.inputs['Roughness'].default_value=.354
    if args[0]=='TideGate':
        bs.inputs['Metallic'].default_value=.67 if name in ('Engraving','Rotor','Astrolabe') else .1
        bs.inputs['Roughness'].default_value=.59 if name=='Jambs' else .241
        if name in ('Current','Iris','Astrolabe'):
            links.new(attr.outputs['Color'],bs.inputs['Emission Color'])
            bs.inputs['Emission Strength'].default_value=1.52 if name=='Iris' else .67
    if args[0]=='Frazil':
        bs.inputs['Roughness'].default_value=.137
        bs.inputs['Coat Weight'].default_value=.698
        bs.inputs['Transmission Weight'].default_value=.47
        bs.inputs['IOR'].default_value=1.309
        links.new(attr.outputs['Color'],bs.inputs['Emission Color'])
        bs.inputs['Emission Strength'].default_value=.29
    if args[0]=='AstralBough':
        bark=name.startswith("Graft") or name=="Bough"
        bs.inputs['Metallic'].default_value=.42 if bark else .73
        bs.inputs['Roughness'].default_value=.347 if bark else .265
        bs.inputs['Coat Weight'].default_value=.26 if bark else .15
        links.new(attr.outputs['Color'],bs.inputs['Emission Color'])
        bs.inputs['Emission Strength'].default_value=.18 if bark else .51
    if args[0] in ('HeartAltars','HeartGallery'):
        # The wood's tooth follows the fibre direction. The silhouette and
        # growth rings are geometry so the colour remains visible in Studio.
        bs.inputs['Metallic'].default_value=.79 if name=='OldGold' else .0
        bs.inputs['Roughness'].default_value={'OldGold':.305,'Lacquer':.14,'Sapwood':.47,'Cork':.81}.get(name,.5)
        if name in ('Sapwood','Cork','OldGold'):
            tex=nodes.new('ShaderNodeTexCoord');tex.location=(-935,-270)
            stretch=nodes.new('ShaderNodeVectorMath');stretch.operation='MULTIPLY'
            stretch.inputs[1].default_value=(31,31,3.8) if name=='Cork' else (7,34,4) if name=='Sapwood' else (21,21,21)
            stretch.location=(-733,-221)
            noise=nodes.new('ShaderNodeTexNoise');noise.location=(-550,-275)
            noise.inputs['Scale'].default_value=1.3
            noise.inputs['Detail'].default_value=3.0
            bump=nodes.new('ShaderNodeBump');bump.location=(-225,-245)
            bump.inputs["Strength"].default_value=.23
            bump.inputs["Distance"].default_value=.03 if name!='OldGold' else .005
            links.new(tex.outputs['Object'],stretch.inputs[0])
            links.new(stretch.outputs[0],noise.inputs['Vector'])
            links.new(noise.outputs['Fac'],bump.inputs['Height'])
            links.new(bump.outputs['Normal'],bs.inputs['Normal'])
    if name.startswith(('Pith','Crack','FireL','FireR')) or name in ('Frozen','Firefly','Sap','Seeds','Lustre','Veins','Fissure','Glint','Light','ShardLight','Glow','Refraction','DeepField','HalfLight','Dew','FirstThree','Orrery','Droplets','Interior'):
        links.new(attr.outputs['Color'],bs.inputs['Emission Color'])
        bs.inputs['Emission Strength'].default_value=1.28
    return m
problems=[];areas=0;bad=0;counter=0
for raw in sceneData['objects']:
    name=raw['name'];layer=raw['layer']
    pts=[coordinate(pt) for pt in raw['p']]
    center=sum(pts,Vector())/len(pts)
    m=bpy.data.meshes.new(name)
    m.from_pydata([q-center for q in pts],[],raw['f'])
    if m.validate():problems.append(name)
    m.materials.append(material(layer))
    attrs=m.color_attributes.new(name='Pigment',type='BYTE_COLOR',domain='POINT')
    for cell,c in zip(attrs.data,raw['c']):cell.color=color(c)
    for p in m.polygons:
        p.use_smooth=raw['smooth']
        counter+=1
        if p.area<=1e-10:bad+=1
        areas+=p.area
    m.update()
    obj=link(name,m,group(layer))
    obj.location=center
    obj['Export material']=layer
    obj['Local origin in studs']=list((center.x,center.z,-center.y))
rig=group('Inspection cameras and illumination')
cameras=[]
for name,eye,aim,fov in sceneData['views']:
    c=bpy.data.cameras.new(name)
    c.angle=2*math.atan(math.tan(math.radians(fov)/2)*scene.render.resolution_x/scene.render.resolution_y)
    c.clip_start=.035;c.clip_end=1600
    camera=link(name,c,rig)
    camera.location=coordinate(eye)
    camera.rotation_euler=(coordinate(aim)-camera.location).to_track_quat('-Z','Y').to_euler()
    cameras.append(camera)
for i,(coord,rgb,brightness,span) in enumerate(sceneData["lights"]):
    data=bpy.data.lights.new("Bounce %02d"%i,type='POINT')
    data.energy=brightness*span**2*6.7
    data.color=color(rgb)[:3]
    data.shadow_soft_size=span*.098
    light=link(data.name,data,rig);light.location=coordinate(coord)
if is_wood:
    data=bpy.data.lights.new("Low sun",type="SUN")
    data.energy=2.24
    data.angle=math.radians(9)
    light=link(data.name,data,rig)
    light.rotation_euler=(.63,-.44,-.15)
scene.camera=cameras[0]
if args[0]=='FaultGrotto' and 'Pearl' in groups:
    # Hidden prototypes feed the runtime pool. A 24-frame inspection strip
    # follows the exact same parabola as the spring at the edge of the shelf.
    import re
    scene.render.fps=60
    scene.frame_start=1;scene.frame_end=24
    for layer in ('Pearl','Ripple'):
        groups[layer].hide_render=groups[layer].hide_viewport=True
    with (root/'src/client/RillPathsData.luau').open(encoding='utf-8') as guide:
        for i,line in enumerate(l for l in guide if 'lip=' in l):
            values=[float(q) for q in re.findall(r'-?\d+\.\d+',line)]
            p=coordinate(values[:3]);v=coordinate(values[3:6]);g,period=values[6:8]
            for k in range(3):
                bead=link('Arc %d.%d'%(i+1,k+1),groups['Pearl'].objects[0].data.copy(),group('Trajectory review'))
                # Preserve native size on the rig. A shape key stretches the
                # moving drop as it accelerates through the arc.
                for vert in bead.data.vertices:
                    vert.co.x*=.044; vert.co.y*=.044; vert.co.z*=.058
                bead.shape_key_add(name="Round")
                filament=bead.shape_key_add(name="Stretch")
                for pt in filament.data:pt.co.z*=1+period*.132/.058
                for frame in range(1,26):
                    t=((frame-1)/24+k/3)%1*period
                    bead.location=p+v*t-Vector((0,0,g*.5*t*t))+Vector((k*.121-.121,0,.011))
                    bead.rotation_euler=(v-Vector((0,0,g*t))).to_track_quat('-Z','Y').to_euler()
                    filament.value=t/period
                    filament.keyframe_insert(data_path="value",frame=frame)
                    for prop in ('location','rotation_euler'):bead.keyframe_insert(data_path=prop,frame=frame)
    scene.frame_set(9)
if args[0]=='RootVault':
    scene.render.fps=60
    scene.frame_start=1
    scene.frame_end=241
    for i in range(6):
        hinge=Vector((4.15*math.cos(i*math.tau/6),0,4.15*math.sin(i*math.tau/6)))
        pivot=link('Buried heel '+str(i+1),None,rig)
        pivot.empty_display_type='SPHERE';pivot.empty_display_size=.143
        pivot.location=hinge
        for layer in ('Bud','Pith'):
            for obj in groups[layer+str(i+1)].objects:
                obj.parent=pivot
                obj.location-=hinge
        stagger=(0,2,1,4,0,3)[i]
        for frame,strength in ((1,0),(109+stagger,0),(115+stagger,.114),(126+stagger,.65),(137+stagger,1),(182,1),(201,.4),(220,0),(241,0)):
            scene.frame_set(frame)
            pivot.rotation_euler=(0,math.radians(79)*strength,0)
            pivot.keyframe_insert(data_path='rotation_euler',frame=frame,group='Calyx')
    for layer in ('Ice','Iron'):
        for index,side in enumerate(('Left','Right')):
            sign=2*index-1
            base=Vector((sign*3.47,0,0))
            control=link(layer+' '+side+' heel',None,rig)
            control.location=base
            for key in (layer,'Fire' if layer=='Iron' else 'Crack'):
                for obj in groups[key+side].objects:
                    obj.parent=control
                    obj.location-=base
            for frame,u in [(1,0),(109,0),(137,1),(182,1),(220,0),(241,0)]:
                scene.frame_set(frame)
                if layer=='Ice':
                    control.location=base+Vector((sign*u*2.85,u*.75,-sign*u*1.23))
                    control.rotation_euler=(0,math.radians(-sign*4)*u,math.radians(sign*39)*u)
                else:
                    control.rotation_euler=(0,0,math.radians(sign*91)*u)
                control.keyframe_insert(data_path='rotation_euler',frame=frame,group='Passage')
                control.keyframe_insert(data_path='location',frame=frame,group='Passage')
    def vault_view(lens):
        for name,collection in groups.items():
            ice=name.startswith(('Ice','Crack')) or name in ('Flint','Frozen')
            metal=name.startswith(('Iron','FireL','FireR')) or name in ('Forge','Bronze')
            whorl=name.startswith(('Bud','Pith'))
            skip=(ice and lens!='Glacier') or (metal and lens!='Furnace') or (whorl and lens in ('Glacier','Furnace'))
            if ice or metal or whorl:
                for obj in collection.objects:
                    obj.hide_render=skip
                    obj.hide_set(skip)
    vault_view('RootGarden')
    scene.frame_set(1)
    for name,i in [('Portal',1),('At the seam',109),('Shed',141),('Return',201)]:
        scene.timeline_markers.new(name,frame=i)

if args[0]=='CourtSkyline':
    def court_view(lens):
        for layer,batch in groups.items():
            disabled=layer.startswith('Lot' if lens in ('Solstice','Sundial') else 'Sol')
            batch.hide_render=batch.hide_viewport=disabled
    court_view(cameras[0].name)

metrics=json.loads((art/'metrics.json').read_text())
assert len(sceneData["objects"])==metrics["objects"]
assert counter==metrics['triangles'] and areas>0 and not bad and not problems,(counter,bad,problems[:12])
bpy.context.view_layer.update()
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type=='VIEW_3D':
            area.spaces.active.region_3d.view_perspective='CAMERA'
            area.spaces.active.shading.color_type='VERTEX'
bpy.ops.wm.save_as_mainfile(filepath=str(art/(args[0]+'.blend')),compress=True)
report={'version':bpy.app.version_string,'unit':scene.unit_settings.system,'cameras':len(cameras),'tris':counter,'degenerate':bad,'adjusted':problems,'area':areas,'layers':len(mats),'object_count':metrics['objects']}
(art/'blender_check.json').write_text(json.dumps(report,indent=2))
print('Verified',report)
if '--proof' in args:
    scene.render.resolution_percentage=78
    for camera in cameras:
        scene.camera=camera
        if args[0]=='RootVault':vault_view(camera.name)
        if args[0]=='CourtSkyline':court_view(camera.name)
        scene.render.filepath=str(art/(camera.name+'.png'))
        bpy.ops.render.render(write_still=True)
