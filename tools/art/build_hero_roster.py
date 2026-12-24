"""Build the seven original CombatCore costumes in Blender, in bind pose facing -Y."""
from pathlib import Path
import math
import bpy
from mathutils import Vector

out = Path(__file__).resolve().parents[2] / "assets/heroes"
out.mkdir(parents=True, exist_ok=True)
profiles = {
    "pale_wanderer": ("261e34","792f41","f4bdad","ead5c2",.92),
    "lotus_healer": ("31746e","f1c2cb","f8cc79","a8654e",.89),
    "soul_reaper": ("242937","47405b","8ce1c4","c7b7a3",.98),
    "storm_duelist": ("17395c","578aaa","9ff4ee","915a46",.95),
    "void_binder": ("382f57","785588","dcadff","a57d91",.98),
    "ash_hunter": ("352e31","795044","ffa951","a67355",1.04),
}
def material(name, code):
    m = bpy.data.materials.new(name)
    rgb = [int(code[i:i+2],16)/255 for i in (0,2,4)]
    m.diffuse_color = tuple(((v+.055)/1.055)**2.4 if v>.04045 else v/12.92 for v in rgb)+(1,)
    return m

def loft(name, rings, mat, sides=12, smooth=True):
    # Elliptical cross sections offset around an anatomical or fabric centre line.
    verts = [(x+rx*math.cos(a*math.tau/sides), y+ry*math.sin(a*math.tau/sides), z)
             for x,y,z,rx,ry in rings for a in range(sides)]
    faces = [tuple(reversed(range(sides)))]
    for i in range(len(rings)-1):
        for j in range(sides):
            k=(j+1)%sides
            faces.append((i*sides+j,i*sides+k,(i+1)*sides+k,(i+1)*sides+j))
    faces.append(tuple(range(len(verts)-sides,len(verts))))
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],faces)
    obj=bpy.data.objects.new(rig+"__"+name,mesh)
    bpy.context.collection.objects.link(obj)
    obj["rig"]=rig
    mesh.materials.append(mat)
    for p in mesh.polygons: p.use_smooth=smooth and len(p.vertices)==4
    return obj

def stem(name, points, mat, sides=10):
    return loft(name,[(x,y,z,r,r*.85) for x,y,z,r in points],mat,sides)
def center(name, rows, mat, sides=16):
    return loft(name,[(0,0,z,x,y) for z,x,y in rows],mat,sides)
def blade(name, path, mat):
    return loft(name,[(x,y,z,w,.028) for x,y,z,w in path],mat,4,False)
def drop(name,x,y,z,w,h,d,mat):
    return loft(name,[(x,y,z-h, .006,.006),(x,y,z-h*.4,w*.84,d*.84),(x,y,z,w,d),(x,y,z+h*.55,w*.72,d*.72),(x,y,z+h,.005,.005)],mat)

for hero,(c1,c2,c3,skin,w) in profiles.items():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    coat=material("Dyed fabric",c1); trim=material("Mantle",c2); gem=material("Insignia",c3)
    face=material("Porcelain" if hero=="soul_reaper" else "Skin",skin)
    dark=material("Obsidian leather","231f2a"); steel=material("Tempered silver","c0c7c5")
    robe=hero in ("lotus_healer","soul_reaper","void_binder")
    for s,side in [(-1,"R"),(1,"L")]:
        rig="Leg"+side
        x=s*.29*w
        loft("Riding boot",[(x,-.10,.02,.20,.30),(x,-.08,.14,.21,.29),(x,.02,.32,.13,.15),(x,.02,.72,.19,.19),(x,.02,.84,.17,.15)],dark)
        stem("Trouser",[(x,0,.68,.16),(x,-.03,.94,.19),(x,0,1.29,.24),(s*.22,0,1.65,.22)],coat)
        drop("Knee guard",x,-.155,.87,.15,.21,.066,trim)
        rig="Arm"+side
        x=s*.53*w
        stem("Sleeve",[(x+.13*s,0,1.74,.13),(x+.12*s,0,2.05,.17),(x+.06*s,.01,2.26,.21),(x,0,2.42,.23),(x,0,2.5,.13)],coat)
        stem("Vambrace",[(x+s*.18,-.10,1.49,.12),(x+s*.16,-.08,1.65,.16),(x+s*.12,0,1.91,.17)],trim)
        drop("Grip",x+s*.18,-.11,1.44,.135,.17,.12,dark)
        drop("Mantle clasp",x,-.12,2.37,.21,.15,.16,trim)
    rig="Body"
    center("Fitted coat",[(1.40,.45*w,.23),(1.63,.44*w,.25),(1.85,.36*w,.22),(2.16,.52*w,.29),(2.38,.61*w,.27),(2.49,.29,.19)],coat)
    center("Wrapped sash",[(1.58,.45*w,.27),(1.67,.46*w,.27),(1.75,.41*w,.245)],trim)
    for s in [-1,1]:
        blade("Embroidered lapel",[(s*.07,-.25,1.74,.035),(s*.25,-.275,2.16,.052),(s*.32,-.18,2.44,.065)],gem)
    if robe or hero=="pale_wanderer":
        for i in range(10):
            a=i*math.tau/10; L=.27+.19*math.cos(3*a) if robe else .79+.26*math.sin(a)
            petal=loft("Split overskirt",[(.65*w*math.cos(a),.42*math.sin(a),L,.07,.04),(.56*w*math.cos(a),.35*math.sin(a),(L+1.55)/2,.215,.15),(.35*w*math.cos(a),.21*math.sin(a),1.61,.16,.12)],trim if i%3==0 else coat)
    rig="Head"
    center("Neck",[(2.37,.145,.14),(2.70,.15,.14)],face)
    center("Sculpted jaw",[(2.55,.09,.14),(2.63,.19,.20),(2.79,.255,.235),(2.99,.25,.23),(3.12,.18,.19),(3.16,.07,.07)],face)
    for s in [-1,1]:
        drop("Brow",s*.105,-.204,2.91,.096,.026,.025,dark)
        drop("Eye",s*.108,-.22,2.861,.060,.021,.018,gem)
        drop("Ear",s*.245,0,2.81,.043,.083,.054,face)
    stem("Nose bridge",[(0,-.23,2.74,.046),(0,-.246,2.79,.036),(0,-.217,2.87,.026)],face)
    center("Crown",[(2.96,.258,.24),(3.085,.247,.235),(3.179,.14,.15),(3.196,.055,.06)],dark)
    for i in range(7):
        a=.1+i*.49
        drop("Layered locks",.235*math.cos(a),.182*math.sin(a),2.86,.071,.26+.075*math.sin(i),.067,dark)
    if hero=="ash_hunter":
        center("Cinder mask",[(2.58,.13,.19),(2.74,.262,.247),(2.84,.254,.238)],coat)
        rig="ArmR"
        stem("Recurve bow",[(-.72,-.28,.56,.026),(-.98,-.3,.85,.05),(-1.11,-.30,1.38,.058),(-1.04,-.30,1.86,.066),(-.77,-.30,2.35,.019)],trim)
        stem("Bowstring",[(-.72,-.28,.56,.009),(-.77,-.30,2.35,.009)],gem,5)
    elif hero=="storm_duelist":
        blade("Wind plume",[(0,.12,3.06,.13),(.22,.12,3.34,.105),(.47,.16,3.47,.008)],gem)
        rig="ArmR"
        blade("Storm sabre",[(-.71,-.16,1.26,.033),(-.72,-.16,1.63,.048),(-.94,-.16,2.23,.10),(-1.31,-.16,2.72,.004)],steel)
    elif hero=="pale_wanderer":
        rig="Body"
        for s in [-1,1]:
            blade("Garnet standing collar",[(s*.24,-.04,2.26,.20),(s*.36,.012,2.63,.16),(s*.46,.03,2.91,.017)],trim)
        rig="ArmR"
        blade("Stiletto",[(-.69,-.14,1.30,.029),(-.69,-.14,1.59,.083),(-.82,-.14,2.23,.003)],steel)
    elif hero=="soul_reaper":
        rig="ArmR"
        stem("Reaper staff",[(-.71,-.17,.19,.037),(-.74,-.17,1.45,.05),(-.9,-.17,3.33,.048)],dark)
        blade("Harvest crescent",[(-1.97,-.17,2.58,.005),(-1.75,-.17,2.96,.074),(-1.39,-.17,3.23,.225),(-.95,-.17,3.36,.22),(-.89,-.17,3.48,.065)],steel)
    elif hero=="lotus_healer":
        rig="ArmL"
        stem("Lotus sceptre",[(.66,-.18,.29,.035),(.68,-.17,1.45,.046),(.78,-.17,2.59,.062)],trim)
        for i in range(8):
            a=i*math.tau/8
            blade("Lotus bloom",[(.78,-.17,2.52,.045),(.78+.16*math.cos(a),-.17+.16*math.sin(a),2.70,.10),(.78+.24*math.cos(a),-.17+.24*math.sin(a),2.87,.01)],gem if i%2 else trim)
    else:
        rig="ArmL"
        drop("Captured star",.88,-.23,1.98,.215,.34,.17,gem)
        for s in [-1,1]:
            blade("Astrolabe prong",[(.79,-.23,1.53,.07),(.88+s*.30,-.23,1.94,.05),(.88+s*.20,-.23,2.30,.03)],trim)
    # Distinct outer silhouettes and facial framing survive the small lobby cards.
    rig="Head"
    if hero in ("ash_hunter","soul_reaper"):
        # Hood cowl runs behind the face and folds down over each temple.
        for side in [-1,1]:
            loft("Folded hood",[(side*.22,.05,2.49,.14,.14),(side*.27,.015,2.78,.102,.20),(side*.20,.012,3.06,.145,.24),(side*.10,.048,3.22,.14,.21),(0,.09,3.32,.045,.07)],coat)
        rig="Body"
        for side in [-1,1]:
            blade("Travelling cloak",[(side*.60,.19,.57,.09),(side*.53,.19,1.14,.235),(side*.47,.15,1.86,.21),(side*.52,.13,2.41,.18),(side*.23,.11,2.56,.16)],trim)
        if hero=="ash_hunter":
            for i in range(4):
                x=.28+i*.085
                stem("Fletched arrow",[(x-.06,.25,1.95,.019),(x+.09,.25,2.69+.07*(i%2),.025),(x+.11,.25,2.84+.07*(i%2),.05)],gem,5)
    if hero=="lotus_healer":
        rig="Head"
        for side in [-1,1]:
            drop("Braided chignon",side*.27,.02,3.08,.14,.145,.14,dark)
            for j in range(4):
                blade("Hair blossom",[(side*.24,-.10,3.03,.028),(side*(.26+.055*j),-.1,3.12,.051),(side*(.23+.07*j),-.1,3.19+.03*math.sin(j),.008)],trim)
        rig="Body"
        for i in range(7):
            a=i*math.tau/7
            x=.39*math.cos(a); y=.24*math.sin(a)
            loft("Lotus collar",[(x*.5,y*.5,2.30,.076,.065),(x,y,2.43,.15,.11),(x*1.32,y*1.39,2.55,.035,.024)],trim)
    if hero=="pale_wanderer":
        rig="Head"
        for j in range(5):
            x=(j-2)*.088
            blade("Silver fringe",[(x-.07,-.208,2.82+.035*abs(j-2),.012),(x,-.21,3.02,.07),(x+.08,-.10,3.16,.06)],steel)
        rig="Body"
        for j in range(5):
            drop("Silver coat fastening",0,-.29,1.84+j*.10,.027,.025,.019,steel)
    if hero=="void_binder":
        rig="Head"
        for j in range(7):
            x=(j-3)*.083
            blade("Astral diadem",[(x,-.185,2.98,.035),(x*1.15,-.16,3.13,.055),(x*1.6,-.10,3.43-.07*abs(j-3),.003)],gem if j==3 else trim)
        rig="Body"
        for j in range(3):
            drop("Crystal focus",0,-.29,1.9+j*.16,.06,.085,.04,gem)
    if hero=="storm_duelist":
        rig="Body"
        for j in range(3):
            blade("Wind scarf",[(.76+j*.17,.14,1.67+j*.18,.009),(.66+j*.12,.15,2.09+j*.12,.09),(.38,.14,2.38+j*.05,.13),(.12,.12,2.5,.10)],trim)
        center("Folded scarf",[(2.36,.28,.21),(2.47,.32,.24),(2.55,.25,.22)],trim)
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(out/(hero+".blend")),compress=True)

