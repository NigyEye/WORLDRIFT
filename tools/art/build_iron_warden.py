"""Build CombatCore's Iron Warden and render a Blender portrait."""
from pathlib import Path
import sys
from math import cos, sin, tau
import bpy
from mathutils import Vector

OUT = Path(__file__).resolve().parents[2] / "assets" / "heroes"
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
blend_path = Path(args[0]).resolve() if args else OUT / "iron_warden.blend"
bpy.ops.wm.read_factory_settings(use_empty=True)


def material(name, color, metal, roughness):
    surface = bpy.data.materials.new(name)
    surface.diffuse_color = (*color, 1)
    surface.use_nodes = True
    shader = surface.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = surface.diffuse_color
    shader.inputs["Metallic"].default_value = metal
    shader.inputs["Roughness"].default_value = roughness
    return surface


gunmetal = material("Blue steel", (.13, .21, .24), .67, .32)
edge = material("Burnished steel", (.28, .36, .37), .75, .30)
gold = material("Patinated brass", (.43, .235, .073), .56, .38)
leather = material("Blackened leather", (.024, .032, .039), .03, .74)
oxblood = material("Oxblood enamel", (.25, .039, .032), .12, .48)
light = material("Amber visor", (.95, .44, .065), .05, .30)


def mesh(name, rig, verts, faces, surface, bevel):
    data = bpy.data.meshes.new(name)
    data.from_pydata(verts, [], faces)
    data.update()
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    obj["rig"] = rig
    data.materials.append(surface)
    if bevel:
        modifier = obj.modifiers.new("Rolled edges", "BEVEL")
        modifier.width = bevel
        modifier.segments = 2
        modifier.harden_normals = True
    return obj


def plate(name, rig, outline, depth, surface, bevel=.023):
    # Outline runs clockwise as viewed from the front (-Y).
    n = len(outline)
    verts = outline + [(x,y+depth,z) for x,y,z in outline]
    faces = [tuple(reversed(range(n))), tuple(range(n,n*2))]
    faces += [(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
    return mesh(name, rig, verts, faces, surface, bevel)


def shell(name, rig, rows, surface, bevel=.018, sides=10):
    verts = [(x+rx*cos(a*tau/sides),y+ry*sin(a*tau/sides),z)
             for x,y,z,rx,ry in rows for a in range(sides)]
    faces = [tuple(reversed(range(sides)))]
    for j in range(len(rows)-1):
        for i in range(sides):
            k = (i+1)%sides
            faces.append((j*sides+i,j*sides+k,(j+1)*sides+k,(j+1)*sides+i))
    faces.append(tuple(range(len(verts)-sides,len(verts))))
    return mesh(name, rig, verts, faces, surface, bevel)


def bar(name, rig, a, b, radius, surface, sides=8, bevel=.007):
    a,b=Vector(a),Vector(b)
    length=(b-a).length
    rotation=(b-a).to_track_quat("Z","Y")
    obj=shell(name,rig,[(0,0,0,radius,radius),(0,0,length,radius,radius)],surface,bevel,sides)
    for v in obj.data.vertices:
        v.co=a+rotation@v.co
    return obj


def bolt(rig, x, y, z, radius=.043):
    return bar("Hex-head rivet",rig,(x,y+.016,z),(x,y-.021,z),radius,gold,6)


def joint(name, position):
    obj = bpy.data.objects.new("Joint "+name,None)
    bpy.context.collection.objects.link(obj)
    obj.location = position
    obj["export_joint"] = name


shell("Gambeson", "Body", [(0,0,1.36,.46,.26),(0,.02,1.77,.50,.29),
      (0,.05,2.18,.64,.36),(0,.05,2.65,.76,.39),(0,.03,2.82,.66,.30),
      (0,.02,2.93,.27,.22)], leather)
shell("Keel breastplate","Body",[(0,0,1.93,.49,.31),(0,0,2.14,.60,.39),
      (0,0,2.50,.71,.44),(0,.02,2.73,.74,.38),(0,.03,2.84,.35,.29)],gunmetal)
plate("Raised breastplate rib","Body",[(0,-.41,2.11),(-.50,-.35,2.47),(-.47,-.33,2.63),
      (0,-.45,2.48),(.47,-.33,2.63),(.50,-.35,2.47)],.075,edge)
for index in range(3):
    z=1.68+.13*index
    shell("Articulated waist lame","Body",[(0,0,z,.49+.035*index,.31),
          (0,0,z+.16,.53+.035*index,.33)],gunmetal)
    for side in (-1,1):
        bolt("Body",side*.25,-.275,z+.046,.028)
shell("Armoured belt","Body",[(0,0,1.48,.53,.31),(0,0,1.66,.56,.33)],gold)
plate("Oxblood tabard","Body",[(.22,-.351,.80),(-.21,-.35,.74),(-.30,-.303,1.60),
      (.27,-.303,1.60)],.036,oxblood,.009)

for side,label in [(-1,"R"),(1,"L")]:
    leg="Leg"+label
    x=side*.34
    shell("Armoured sabaton",leg,[(x,-.11,.02,.215,.365),(x,-.09,.13,.22,.34),
        (x,0,.24,.175,.19),(x,.035,.36,.159,.15)],gunmetal)
    shell("Bevelled greave",leg,[(x,.02,.25,.153,.166),(x,.044,.63,.198,.219),
        (x,.023,.92,.224,.208),(x,0,1.03,.199,.173)],edge)
    plate("Knee escutcheon",leg,[(x,-.243,.80),(x-.24,-.213,1.04),(x-.16,-.22,1.21),
        (x+.16,-.22,1.21),(x+.24,-.213,1.04)],.09,gunmetal)
    shell("Quilted thigh",leg,[(x,.016,.97,.20,.177),(x,.009,1.24,.245,.22),
        (side*.27,.02,1.64,.224,.21)],leather)
    for index in range(3):
        z=1.17+.14*index
        shell("Hinged tasset",leg,[(x,-.10,z,.25,.19),(x,-.08,z+.136,.245,.18)],gunmetal)
    arm="Arm"+label
    joint(arm,(side*.69,.02,2.67))
    shell("Armoured sleeve",arm,[(side*.89,.001,1.63,.147,.16),
        (side*.85,.022,2.18,.222,.235),(side*.73,.04,2.65,.245,.237)],leather)
    for index in range(3):
        z=2.35+index*.15
        cx=side*(.84-.038*index)
        shell("Layered pauldron",arm,[(cx,0,z,.31,.34),(cx,0,z+.17,.35,.33),
              (cx,0,z+.27,.28,.25)],edge if index==2 else gunmetal)
        bolt(arm,cx,-.323,z+.068)
    shell("Tapered gauntlet",arm,[(side*.92,-.047,1.44,.129,.14),
          (side*.91,-.035,1.66,.176,.185),(side*.87,0,2.14,.229,.21)],gunmetal)
    for index in range(4):
        cx=side*.91+(index-1.5)*.064
        bar("Knuckle plate",arm,(cx,-.184,1.49),(cx,-.19,1.65),.034,edge,6)

joint("Head",(0,.025,2.84))
shell("Gorget","Body",[(0,0,2.74,.29,.235),(0,0,2.97,.32,.28)],edge)
shell("Closed bascinet","Head",[(0,.035,2.85,.238,.235),(0,.032,3.00,.312,.276),
      (0,.04,3.24,.315,.286),(0,.06,3.42,.238,.218),
      (0,.08,3.55,.054,.082)],gunmetal)
visor = plate("Visor face","Head",[(0,-.39,2.94),(-.27,-.30,3.02),(-.32,-.26,3.20),
      (-.16,-.321,3.34),(.16,-.321,3.34),(.32,-.26,3.20),(.27,-.30,3.02)],.11,edge)
plate("Recessed eye slit","Head",[(.23,-.327,3.22),(-.23,-.327,3.22),
      (-.23,-.327,3.273),(.23,-.327,3.273)],.028,leather,.004)
bar("Amber inside visor","Head",(-.176,-.333,3.247),(.176,-.333,3.247),.007,light,6,bevel=.001)
for i in range(5):
    x=(i-2)*.063
    outline = []
    for dx, z in ((.010,3.068),(-.010,3.068),(-.010,3.127),(.010,3.127)):
        hit, point, _, _ = visor.ray_cast((x+dx,-1,z), (0,1,0))
        assert hit, "Visor vent is outside the faceplate"
        outline.append((x+dx,point.y-.006,z))
    plate("Vent in visor","Head",outline,.014,leather,.002)
for s in (-1,1):
    bolt("Head",s*.252,-.311,3.184,.038)
    bar("Helmet ridge","Head",(s*.246,-.113,3.29),(s*.114,-.036,3.46),.018,edge,bevel=.003)
bar("Keel of helmet","Head",(0,-.204,3.32),(0,.008,3.535),.020,edge)

# A gate-shaped shield with a split arch and individually modelled rivets.
cx=1.03
shape=[(0,.53),(-.48,.86),(-.63,1.30),(-.63,2.50),(-.42,2.70),
       (0,2.78),(.42,2.70),(.63,2.50),(.63,1.30),(.48,.86)]
plate("Bastion shield","ArmL",[(cx+x,-.415,z) for x,z in shape],.18,gold,.044)
plate("Enamelled shield inset","ArmL",[(cx+x*.89,-.467,1.65+(z-1.65)*.91)
      for x,z in shape],.068,oxblood,.023)
for side in (-1,1):
    points=[(cx+side*.315,-.495,1.06),(cx+side*.315,-.495,2.13),
            (cx+side*.245,-.495,2.32),(cx,-.495,2.48)]
    for a,b in zip(points,points[1:]):
        bar("Brass gate insignia","ArmL",a,b,.028,gold)
    for z in (1.27,1.67,2.10,2.45):
        bolt("ArmL",cx+side*.537,-.48,z,.039)
bar("Gate spine","ArmL",(cx,-.502,.91),(cx,-.502,2.43),.037,edge)
bar("War hammer ash handle","ArmR",(-.96,-.24,.65),(-.90,-.21,1.58),.061,leather)
plate("Hammer side plate","ArmR",[(-.85,-.43,.57),(-1.23,-.417,.58),
      (-1.30,-.40,.66),(-1.28,-.398,.84),(-1.201,-.42,.89),
      (-.84,-.43,.84),(-.68,-.433,.77),(-.68,-.43,.64)],.275,gunmetal,.035)
plate("Hammer striking face","ArmR",[(-1.26,-.46,.55),(-1.365,-.45,.57),
      (-1.36,-.442,.90),(-1.26,-.45,.92)],.34,edge,.017)
bolt("ArmR",-.977,-.447,.728,.065)

# Preserve large-scale finish variation in the Roblox vertex colours.
for obj in bpy.context.scene.objects:
    if obj.type != "MESH":
        continue
    tint = obj.data.color_attributes.new(name="Tint",type="FLOAT_COLOR",domain="POINT")
    obj.data.color_attributes.active_color = tint
    base=obj.data.materials[0].diffuse_color
    for v in obj.data.vertices:
        x,y,z=v.co
        variation=1+.12*sin(13*x+19*z)*cos(11*y-7*z)
        tint.data[v.index].color=(*(channel*variation for channel in base[:3]),1)

scene=bpy.context.scene
scene.world=bpy.data.worlds.new("Slate studio")
scene.world.color=(.10,.12,.15)
bpy.ops.object.camera_add(location=(-4.5,-11,4.3))
camera=bpy.context.object
camera.rotation_euler=(Vector((0,0,1.78))-camera.location).to_track_quat("-Z","Y").to_euler()
camera.data.type="ORTHO"
camera.data.ortho_scale=4.15
scene.camera=camera
for position,energy,color in [((-3,-5,6),550,(1,.86,.70)),((4,-2,4),340,(.71,.83,1)),((0,4,5),680,(.65,.79,1))]:
    bpy.ops.object.light_add(type="AREA",location=position)
    lamp=bpy.context.object
    lamp.rotation_euler=(Vector((0,0,1.7))-lamp.location).to_track_quat("-Z","Y").to_euler()
    lamp.data.energy=energy
    lamp.data.color=color
    lamp.data.size=4
scene.render.engine="CYCLES"
scene.cycles.samples=16
scene.cycles.use_denoising=True
scene.render.resolution_x=720
scene.render.resolution_y=810
scene.render.resolution_percentage=100
scene.render.filepath=str(OUT/"studies"/"Iron_Warden.png")
bpy.context.preferences.filepaths.save_version=0
blend_path.parent.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=str(blend_path),compress=True)
if not args:
    bpy.ops.render.render(write_still=True)
