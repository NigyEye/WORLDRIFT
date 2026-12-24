"""Generate sculpted heartwood and two vertex-coloured Roblox mesh buffers."""
import bpy, random, struct, base64
from pathlib import Path
from math import sin, cos, tau
from mathutils import Vector as V

bpy.ops.wm.read_factory_settings(use_empty=True)
root = Path(__file__).resolve().parents[2]

def sweep(knots, n, steps, tint):
    controls = list(map(V, knots))
    p = [controls[0], *controls, controls[-1]]
    points = []
    for a,b,c,d in zip(p,p[1:],p[2:],p[3:]):
        for j in range(steps):
            t = j / steps
            points.append(b + ((c-a)*t + (2*a-5*b+4*c-d)*t*t + (3*(b-c)+d-a)*t**3)*.5)
    points.append(controls[-1])
    right = V((1,0,0))
    ridges = [rng.uniform(.52,1.15) for j in range(n)]
    for k,node in enumerate(points):
        tangent = (points[min(k+1,len(points)-1)].xyz-points[max(0,k-1)].xyz).normalized()
        up = tangent.cross(right).normalized()
        right = up.cross(tangent)
        first = len(verts)
        for j in range(n):
            angle = tau*j/n + .039*k + .14*sin(.18*k)
            ridge = ridges[j]+.13*sin(angle*4+.08*k)
            size = max(.022,node.w)*(.39+.67*ridge)
            verts.append(node.xyz + (cos(angle)*right+sin(angle)*up)*size)
            colors.append(tuple(int(c*max(.24,ridge*1.6-.42)) for c in tint))
            if k:
                a,b = first+j,first+(j+1)%n
                faces.extend([(a-n,b-n,a),(a,b-n,b)])
    return points

def foliage(point):
    for j in range(6):
        base = len(verts)
        a = rng.uniform(-3,3)
        tip = V((cos(a),sin(a)-.45,rng.random()))*rng.uniform(.45,1.06)
        w = V((-sin(a),cos(a),.25))*.16
        verts.extend([point,point+tip*.39+w,point+tip,point+tip*.43-w])
        colors.extend([(28,49,42),(57,104,89),(143,175,114),(78,142,107)])
        faces.extend([(base,base+1,base+2),(base,base+2,base+3)])

def export_mesh(name):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([(x,-z,y) for x,y,z in verts],[],faces)
    attr = mesh.color_attributes.new(name="Bark",type="BYTE_COLOR",domain="POINT")
    for item,c in zip(attr.data,colors):
        item.color_srgb = tuple(v/255 for v in c)+(1,)
    bpy.context.collection.objects.link(bpy.data.objects.new(name,mesh))
    data = bytearray(struct.pack("<HH",len(verts),len(faces)))
    for point,c in zip(verts,colors):
        data.extend(struct.pack("<hhhBBB",*(round(x*100) for x in point),*c))
    for f in faces:
        data.extend(struct.pack("<HHH",*f))
    encoded = base64.b64encode(data).decode()
    print(name,len(verts),len(encoded))
    assert len(encoded)<190000
    (root/"src/client"/(name+".luau")).write_text('return "'+encoded+'"')

for side,name in [(-1,"LeftBranchData"),(1,"RightBranchData")]:
    rng = random.Random(557+side)
    verts,colors,faces = [],[],[]
    for i,(x,y,z,r) in enumerate([(10,3,-6,3),(10,15,-18,2.4),(12,30,-32,3),(14,43,-46,2.45),(12,46,-60,3)]):
        if i:
            r *= .56 if i == 4 else .74
            x += side * 1.65 + sin(i*4)
        if side>0:
            z -= 2 if i else 0
            y += 3 if i else 0
            r *= .76
        tint = (117,73,55) if i==0 else (92,68,72)
        def local(dx,dy,dz,w):
            return ((x+dx)*side,y+dy,z+dz,w*r)
        bend = rng.uniform(-2,2)
        main = [local(7,-22,1,1.8),local(1,-10,0,1.42),local(bend,-3,1,1.15),
                local(-1,2,-1,.91),local(1,8,1,.75),local(5+bend,14,2,.56),
                local(3,22,-1,.32),local(10,32,-4,.02)]
        sweep(main,16,4,tint)
        fork = [main[2],local(2,1,2,.58),local(4,5,4,.45),local(9,8,5,.31),
                local(14,14,4,.12),local(21,16,3,.01)]
        sweep(fork,9,3,tint)
        arch = [main[3],local(-3,5,-2,.53),local(-6,7,-1,.42),
                local(-9,8+side,-.5,.28),local(-13,10+side,-4,.16),local(-17,15,-6,.01)]
        if i:
            reach = rng.uniform(.47,1.08)
            lift = rng.uniform(-3,4)
            arch = [main[3],local(-3,7,-2,.52),local(-7*reach,12+lift,-2,.34),
                    local(-6*reach+bend,17+lift,-4,.26),local(-11*reach,21+lift,-4,.12),
                    local(-13*reach,26+lift,-2,.01)]
            foliage(V(arch[4]).xyz)
            foliage(V(arch[5]).xyz)
        sweep(arch,9,3,tint)
        for h in range(4):
            a = h*1.57+side+i*.72
            vine = [main[1]]
            for j in range(9):
                f = a+j*.86
                vine.append(local((2.2+.65*h)*cos(f)+bend*.4+j*.34-1,-10+3*j,(2.5+.25*h)*sin(f),.21*(1-j/8)))
            if not i:
                vine[-1]=main[5]
                vine[-2]=local(4+bend,12,2,.08)
            sweep(vine,5,2,(88,58,47))
        for branch in [arch,fork,main]:
            base = V(branch[2]).xyz
            end = base+V((-side*rng.uniform(1,3),rng.uniform(-1,2),1.4))
            twig = [(*base,.26),(*(end+V((side,.55,-.7))),.14),(*end,.08),(*(end+V((-.4*side,-1,.3))),.02)]
            sweep(twig,5,2,tint)
            foliage(end)
            foliage(V(twig[-1]).xyz)
    export_mesh(name)
# Separate canopy layer. Forked branches anchor the hanging sprays at the sides.
rng=random.Random(1376)
verts,colors,faces=[],[],[]
def spray(point, scale):
    for k in range(7):
        a=k*tau/7+rng.random()*.42
        length=rng.uniform(.36,.9)*scale
        tip=V((cos(a),sin(a)-.74,rng.uniform(-.45,.65)))*length
        w=V((-sin(a),cos(a),.3))*length*.23
        base=len(verts)
        verts.extend([point,point+tip*.39+w,point+tip*.46+V((0,0,.085)),point+tip,point+tip*.39-w])
        tone=rng.choice([(92,157,129),(145,176,97),(68,153,122),(212,120,143)])
        colors.extend([tuple(round(c*f) for c in tone) for f in (.35,.64,1.15,.85,.82)])
        for tri in [(0,1,2),(1,3,2),(2,3,4),(2,4,0)]:
            faces.append(tuple(base+x for x in tri))
for side in [-1,1]:
    for level,(x,y,z) in enumerate([(10,3,-3),(12,4,-5),(9,14,-16),(11,27,-29),(13,42,-46)]):
        node=V((x*side,y,z))
        tint=(128,78,56) if level<2 else (95,76,88)
        reach=rng.uniform(3.2,5.4)
        knots=[]
        for j in range(7):
            t=j/6
            at=node+V((side*(1.9*sin(4*t+level)-reach*t),t*11-3,1.6*sin(t*5+side)))
            knots.append((*at,.42*(1-t)+.03))
        if level<2:
            knots[0]=(10*side,.5,-6.2,.69)
            knots[1]=(10*side,2,-4.8,.51)
        sweep(knots,7,3,tint)
        for j in (2,3,4,5):
            point=V(knots[j]).xyz
            tip=point+V((rng.uniform(1,3)*side*(-1 if j%2 else 1),rng.uniform(.2,1.7),rng.uniform(.4,1.7)))
            mid=point.lerp(tip,.5)+V((.15,.45,.25))
            drop=tip+V((.24*side,-rng.uniform(.4,1.7),.18))
            sweep([(*point,.13),(*mid,.086),(*tip,.046),(*drop,.012)],4,2,tint)
            spray(tip,1)
            spray(drop,.74)
            if level<2: spray(mid,.88)
export_mesh("CanopyData")
bpy.ops.wm.save_as_mainfile(filepath=str(root/"qa/build/Crown.blend"))
