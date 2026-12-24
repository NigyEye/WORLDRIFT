"""Подлесок для forest_floor.py. Отдельная сетка листа, общая точка роста у куста."""
import math
from math import sin, cos, pi
import random

import bpy
from mathutils.bvhtree import BVHTree

# Число листьев, поперечных сечений, длина, полуширина, высота, разброс цвета.
KINDS = {
    "CrownFern": (13, 18, 2.24, .39, 2.84, ((78,101,49),(105,123,59),(75,106,65))),
    "OakFern": (10, 22, 1.52, .365, 1.48, ((65,96,55),(99,120,67),(74,112,71))),
    "SplitLeaf": (7, 28, 1.97, .68, 2.19, ((55,92,62),(68,101,56),(63,105,73))),
    "RockLily": (14, 14, 1.85, .36, 1.61, ((86,112,63),(111,119,66),(78,98,57))),
}

def eyelet(batch, panel):
    """Сквозное овальное отверстие внутри сегмента листа."""
    # Рамка идёт против часовой стрелки. В середине кромки есть две общие вершины.
    rim=[panel[0][0],panel[1][0],panel[2][0],panel[2][1],panel[1][1],panel[0][1]]
    def interpolate(q,b):
        idx=0 if q<.5 else 1
        v=q*2-idx
        weights=((1-v)*(1-b),(1-v)*b,v*(1-b),v*b)
        points=panel[idx]+panel[idx+1]
        def blend(values):
            return tuple(sum(values[k][axis]*wt for k,wt in zip(points,weights)) for axis in range(3))
        x,y,h=blend(batch.v)
        return batch.vertex(x,-y,h,blend(batch.colors))
    inner=[]
    for j in range(12):
        a=pi*(j-4)/6
        inner.append(interpolate(.5+.393*cos(a),.5+.362*sin(a)))
    for i,k in enumerate(rim):
        j=2*i
        end=rim[(i+1)%6]
        batch.quad(k,end,inner[(j+1)%12],inner[j])
        batch.face(end,inner[(j+2)%12],inner[(j+1)%12])

def sculpt(batch, rng, tone):
    name = batch.name
    count, steps, reach, width, height, palette = KINDS[name]
    split = name == 'SplitLeaf'
    for i in range(count):
        age = i/(count-1)
        angle = i*2.39996+rng.uniform(-.17,.17)
        length = reach*rng.uniform(.85,1.12)*(1-.66*age**2)
        rise = height*(.15+.93*age**1.5)*rng.uniform(.86,1.12)
        arch = height*rng.uniform(.24,.38)*(1-.6*age)
        if split:
            length = reach*rng.uniform(.87,1.12)*(1-.36*age)
            rise = height*(.28+.58*age)
            arch = height*.38
        side = rng.uniform(-.32,.32)
        twist = rng.uniform(-.58,.58)
        w = width*rng.uniform(.82,1.13)*(1-.25*age)
        color = rng.choice(palette)
        scar = rng.randint(4,steps-3)
        sign = rng.choice((-1,1))
        previous = None
        rows = []
        for n in range(steps+1):
            t=(n*.075 if n<4 else .3+.7*(n-4)/(steps-4)) if split else n/steps
            # Стебель переходит в свод листа, с меняющимся наклоном края.
            r = (.07+.055*(1-age)) + length*(.53*t+.47*t*t)
            a = angle+side*t
            z = -.16+rise*t+arch*sin(pi*t)+.12*sin(2*pi*t)*age
            if split:
                q = max(0,(t-.3)/.7)
                profile = .061+sin(pi*q**.86)**.53
            else:
                q=t
                profile = .059+sin(pi*q**1.23)**.78
            if n in (0,steps): profile=.098
            cuts = {}
            for s in (-1,1):
                scale = rng.uniform(.96,1.04) if split else rng.uniform(.88,1.085)
                if name=='OakFern' and 2<n<steps-1:
                    scale *= .59 if (n+(s==1))%3==0 else 1.04
                if split and 7<n<25:
                    # Закруглённые лопасти разной глубины с двух сторон.
                    phase=(n+(s==sign))%6
                    scale *= (.26,.68,.94,1.02,.96,.78)[phase] if s==sign else (.39,.81,.97,1,.95,.74)[phase]
                if name=='CrownFern' and n in (scar,scar+2) and s==sign:
                    scale *= .71
                if name=='RockLily' and n==scar and s==sign:
                    scale *= .73
                cuts[s]=scale
            # Узкая жилка и два ската, у широкого листа отдельная полоса для просветов.
            columns = (-1,-.66,-.32,-.065,0,.065,.32,.66,1) if split else (-1,-.14,0,.14,1)
            row=[]
            for j,b in enumerate(columns):
                s=1 if b>=0 else -1
                offset=w*profile*b*cuts[s] if split else w*profile*b*(1+(cuts[s]-1)*abs(b)**1.5)
                out = r + .022*sin(n*.88+i)*abs(b)*profile
                if split: out += abs(offset)*(.13*q-.058)
                dip = w*profile*((-.09 if split else .2)*abs(b)**1.3+.039*(b==0))
                lift = offset*(twist*t+.17*sin(n*.79+angle)) + dip
                grade = (.45+.61*t**.62)*(.82+.21*age)
                if b==0: grade*=1.35
                elif abs(b)<.16: grade*=.88
                else: grade*=1+.073*s+.095*sin(n*1.68-abs(b)*2.1+i)
                if abs(b)==1 and (n+i)%5==0: grade*=1.13
                row.append(batch.vertex(out*cos(a)-offset*sin(a),-out*sin(a)-offset*cos(a),z+lift,
                                        tone(color,grade)))
            rows.append(row)
            if previous:
                for j in range(len(row)-1):
                    if split and ((j==1 and n in (9,10,20,21)) or (j==6 and n in (14,15) and i%2==0)):
                        if n in (10,15,21):
                            eyelet(batch, [line[j:j+2] for line in rows[-3:]])
                        continue
                    batch.quad(previous[j],row[j],row[j+1],previous[j+1])
            previous=row
        batch.pieces+=1

# Пятна на внешнем крае поворотов, в промежутках между камнями и на откосе к воде.
BEDS = [
    ('CrownFern',-29.8,8.2,1.05),('OakFern',-28.0,7.8,.89),
    ('SplitLeaf',-21.1,10.8,1.05),('RockLily',-19.4,11.9,.78),
    ('RockLily',-24.8,2.1,1.06),('OakFern',-26.9,1.2,.73),
    ('CrownFern',-16.7,7.9,.94),('OakFern',-15.5,6.6,.79),
    ('SplitLeaf',-17.5,-2.5,1.18),('RockLily',-14.9,-2.9,.83),
    ('CrownFern',-8.3,4.1,.96),('OakFern',-10.2,4.6,.68),
    ('RockLily',-6.1,-7.2,.91),('OakFern',-11.5,-5.7,.86),
    ('CrownFern',-34.6,-2.8,1.28),('RockLily',-32.2,-1.8,.82),
    ('SplitLeaf',-31.7,4.9,1.04),('OakFern',-33.8,6.7,.88),
    ('RockLily',-37.3,11.3,1.15),('CrownFern',-40.8,5.1,1.31),
    ('OakFern',-42.8,3.8,.97),('SplitLeaf',-41.4,-3.1,1.18),
    ('RockLily',-45.5,2.1,.98),('OakFern',-47.4,-3.4,.91),
]

def build(batch_type, tone, floor, stone, path, client, scene):
    rng=random.Random(236115)
    obstacles=BVHTree.FromPolygons(stone.v,stone.f,all_triangles=True)
    templates={}
    for name in KINDS:
        batch=batch_type(name)
        sculpt(batch,rng,tone)
        batch.finish('Herb')
        templates[name]=bpy.data.objects[name]
        scene.collection.objects.unlink(templates[name])
    layout=['-- Генератор tools/art/forest_understory.py. Название, координаты, масштаб, поворот, тон.','return {']
    roots=[]
    for name,x,z,size in BEDS:
        for i in range(65):
            angle=i*2.39996
            px,pz=x+.254*math.sqrt(i)*cos(angle),z+.254*math.sqrt(i)*sin(angle)
            y=floor(px,pz)
            hit=obstacles.ray_cast((px,-pz,80),(0,0,-1))[0]
            if hit and hit.z>y+.05: continue
            if any(math.hypot(px-xx,pz-zz)<.8*(size+s) for xx,zz,s in roots): continue
            if min(math.hypot(px-xx,pz-zz) for xx,zz in (path(k/2,0) for k in range(32)))<2.2+size: continue
            break
        else:
            raise ValueError(f'Нет места для {name} у {x},{z}')
        roots.append((px,pz,size))
        az=rng.uniform(-pi,pi)
        tint=rng.randint(1,3)
        obj=templates[name].copy()
        obj.name=f'Plant_{len(roots):02d}_{name}'
        obj.location=(px,-pz,y)
        obj.rotation_euler.z=az
        obj.scale=(size,)*3
        scene.collection.objects.link(obj)
        layout.append(f'\t{{"{name}", {px:.3f}, {y:.3f}, {pz:.3f}, {size:.2f}, {az:.3f}, {tint}}},')
    (client/'HerbLayoutData.luau').write_text('\n'.join(layout+['}','']),encoding='utf8')
    print('Understory',len(roots),'plants',sum(len(templates[n].data.polygons) for n,*_ in BEDS),'triangles')
