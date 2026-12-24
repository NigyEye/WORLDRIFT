"""Rebuild editable object stacks and two camera proofs in a fresh Blender process."""
import bpy, json, math
from mathutils import Vector
from pathlib import Path
art = Path(__file__).resolve().parents[2]/'art'/'armory'
scene=bpy.context.scene
bpy.ops.wm.read_factory_settings(use_empty=True)
scene=bpy.context.scene
bpy.context.preferences.filepaths.save_version=0
def pos(v): return Vector((v[0],-v[2],v[1]))
def new(name,data,collection):
    o=bpy.data.objects.new(name,data)
    collection.objects.link(o)
    return o
def aim(o,target): o.rotation_euler=(pos(target)-o.location).to_track_quat('-Z','Y').to_euler()
groups={}
mats={}
pivots={'Lid':(.285,4.23,1.006),'Head':(0,3.8,-.4),'Mallet':(-1.78,3,.48),'Master':(0,1.67,-.71)}
controls={}
def group(n):
    if n not in groups:
        groups[n]=bpy.data.collections.new(n)
        scene.collection.children.link(groups[n])
        if n in pivots:
            obj=controls[n]=new(n+' | Pivot',None,groups[n])
            obj.location=pos(pivots[n])
            obj.empty_display_size=.22
    return groups[n]
def material(rgb,kind):
    metallic= .61 if kind in ('Plate','Blades','Mallet','Pool') else (.27 if kind=='Hearth' else .04)
    roughness=.16 if kind=='Pool' else (.3 if metallic>.3 else .68)
    key=(tuple(rgb),roughness,metallic)
    if key not in mats:
        m=mats[key]=bpy.data.materials.new(kind+' | '+bytes(rgb).hex())
        m.use_nodes=True
        m.diffuse_color=(*(pow(c/255,2.2) for c in rgb),1)
        p=m.node_tree.nodes.get('Principled BSDF')
        p.inputs['Base Color'].default_value=m.diffuse_color
        p.inputs['Metallic'].default_value=metallic
        p.inputs['Roughness'].default_value=roughness
        if rgb[0]>215 and kind in ('Hearth','Head') and rgb[2]<100:
            p.inputs['Emission Color'].default_value=m.diffuse_color
            p.inputs['Emission Strength'].default_value=3
    return mats[key]

def surface(finish):
    if finish in mats:return mats[finish]
    m=mats[finish]=bpy.data.materials.new('Tidekeeper | '+finish)
    m.use_nodes=True
    links=m.node_tree.links
    nodes=m.node_tree.nodes
    shader=nodes.get('Principled BSDF')
    shader.inputs['Metallic'].default_value={'Steel':.58,'Bronze':.64}.get(finish,0)
    uv=nodes.new("ShaderNodeUVMap")
    uv.uv_map="Keeper256"
    uv.location=(-1050,220)
    for i,channel in enumerate(('ColorMap','NormalMap','RoughnessMap')):
        im=bpy.data.images.load(str(art/'finishes'/(finish+'_'+channel+'.png')))
        if channel!='ColorMap':im.colorspace_settings.name='Non-Color'
        im.pack()
        node=nodes.new("ShaderNodeTexImage")
        node.name=finish+' | '+channel
        node.location=(-810,390-i*321)
        node.image=im
        node.extension='REPEAT'
        links.new(uv.outputs['UV'],node.inputs['Vector'])
        if channel=='NormalMap':
            normal=nodes.new('ShaderNodeNormalMap')
            normal.location=(-432,74)
            normal.uv_map='Keeper256'
            links.new(node.outputs['Color'],normal.inputs['Color'])
            links.new(normal.outputs['Normal'],shader.inputs['Normal'])
        else:
            links.new(node.outputs['Color'],shader.inputs['Base Color' if channel=='ColorMap' else 'Roughness'])
    return m

data=json.loads((art/'editable.json').read_text(encoding='utf8'))
validated=0
for kind,name,points,faces,rgb,smooth,finish,coords in data:
    pts=[pos(q) for q in points]
    pivot=sum(pts,Vector())/len(pts)
    m=bpy.data.meshes.new(name)
    m.from_pydata([q-pivot for q in pts],[],faces)
    if m.validate(): validated+=1
    if finish:
        layer=m.uv_layers.new(name="Keeper256")
        for p,values in zip(m.polygons, coords):
            for k,uv in zip(p.loop_indices,values):
                layer.data[k].uv=uv
        m.materials.append(surface(finish))
    else:m.materials.append(material(rgb,kind))
    if smooth:
        for p in m.polygons:p.use_smooth=True
    o=new(name,m,group(kind))
    if kind in ('Sign','Inlay','Bracket'): pivot+=Vector((16,0,4))
    if kind in pivots:
        o.parent=controls[kind]
        o.location=pivot-pos(pivots[kind])
    else:o.location=pivot
for k in ('Head','Mallet'):
    o=controls[k]
    o.parent=controls['Master']
    o.location-=controls['Master'].location
lid=controls['Lid']
lid.parent=controls['Head']
lid.location-=pos(pivots['Head'])
for frame,angle in [(1,0),(12,-.57),(17,.052),(20,-.04),(33,0)]:
    o=controls['Mallet']
    o.rotation_euler[0]=angle
    o.rotation_euler[1]=angle*.47
    o.keyframe_insert('rotation_euler',frame=frame)
    controls['Head'].rotation_euler[0]=angle*.17
    controls['Head'].keyframe_insert('rotation_euler',frame=frame)
rest=lid.location.copy()
for frame,t in [(1,0),(13,0),(15,1),(16,1),(19,0),(33,0)]:
    lid.location=rest+Vector((0,-.021*t,-.101*t))
    lid.keyframe_insert('location',frame=frame)
scene.frame_end=33
scene.frame_set(1)
scene.render.engine='CYCLES'
scene.cycles.samples=10
scene.cycles.use_denoising=True
scene.cycles.max_bounces=4
scene.render.resolution_x=1120
scene.render.resolution_y=630
scene.render.resolution_percentage=100
scene.render.image_settings.file_format='PNG'
sky=scene.world=bpy.data.worlds.new('After rain')
sky.use_nodes=True
sky.node_tree.nodes.get('Background').inputs[0].default_value=(.032,.048,.077,1)
def light(n,p,c,energy,size,t=None):
    data=bpy.data.lights.new(n,'AREA' if t else 'POINT')
    data.energy=energy
    data.color=c
    o=new(n,data,group('Lookdev'))
    o.location=pos(p)
    if t:
        data.shape='DISK'
        data.size=size
        aim(o,t)
    else:data.shadow_soft_size=size
light('Forge',(2.15,2.03,.12),(1,.246,.041),734,.44)
light('Tablet',(-.25,2.46,1.35),(1,.294,.051),98,.31)
light('Door',(0,6.65,-4.36),(.44,.744,1),1238,2.94,(0,1.9,1))
light('Forest',(0,9,-14),(.32,.54,.79),850,4,(0,3,-7))
light('Aisle',(0,6.74,7.56),(.648,.741,1),436,3,(0,2.7,.26))
for s in (-1,1):
    light('Stand',(s*5.45,5.51,1.84),(.62,.85,1),454,1.18,(s*5.91,1,.04))
def camera(n,p,t,fov):
    c=bpy.data.cameras.new(n)
    c.sensor_fit='VERTICAL'
    c.angle=math.radians(fov)
    o=new(n,c,group('Lookdev'))
    o.location=pos(p)
    aim(o,t)
    return o
a=camera('Aisle',(0,4.27,14.4),(0,3.24,0),39)
b=camera('Table',(-1.87,3.85,8.52),(1.44,2.99,.23),39)
c=camera('Inspection',(-1.35,4.57,5.14),(.02,3.93,.44),33)
scene.camera=a
scene.render.filepath='//proof.png'
print('EDITABLE',len(data),'validated changes',validated,'materials',len(mats))
bpy.ops.wm.save_as_mainfile(filepath=str(art/'Tidekeeper.blend'),compress=True)
for label,cam in [('portrait',c),('detail',b),('proof',a)]:
    scene.camera=cam
    scene.render.filepath=str(art/(label+'.png'))
    bpy.ops.render.render(write_still=True)
