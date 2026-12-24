"""Small art workshop for intact, chipped and fluted solids.
Right-handed Y-up space, +Z faces the room's camera. The pieces retain
their origin and name in Blender, before batching by game material.
"""
import numpy as np
from atmosphere_kit import A,UP,rgb,unit,polar,tau,sin,cos,quad,random
X=A([1.,0.,0.])
Z=A([0.,0.,1.])

def plane(t):
    return polar(t),UP,polar(t+tau/4)
def upright(t=0):
    return (cos(t)*X+sin(t)*UP,Z,sin(t)*X-cos(t)*UP)
def pinned(normal, tangent=X):
    y=unit(A(normal))
    z=unit(np.cross(tangent,y))
    return unit(np.cross(y,z)),y,z

class Craft:
    def __init__(self,art,seed=3601):
        self.art=art
        self.r=random.Random(seed)
        self.u=self.r.uniform
    def line(self,g,name,points,w,tone,n=7,**kw):
        if not isinstance(w,(list,tuple,np.ndarray)): w=[w]*len(points)
        assert len(w)==len(points)
        return self.art.pipe(g,name,[(*p,s) for p,s in zip(points,w)],tone,n,**kw)
    def rod(self,g,name,a,b,w,col,end=None,n=9):
        return self.line(g,name,[a,b],[w,w if end is None else end],col,n,rough=.016,flutes=5)
    def skin(self,g,name,rings,tones,cap=True,smooth=False):
        n=len(rings[0]);f=[]
        for i in range(len(rings)-1):
            for j in range(n):
                a=i*n+j;b=i*n+(j+1)%n
                quad(f,a,a+n,b+n,b)
        if cap:
            k=(len(rings)-1)*n
            for j in range(1,n-1):f.extend([(0,j,j+1),(k,k+j+1,k+j)])
        return self.art.add(g,name,np.vstack(rings),f,np.vstack(tones),smooth)
    def edge(self,g,name,at,loop,profile,col,axes=(X,UP,Z),smooth=False,noise=0,cap=True):
        x,y,z=axes
        pos=np.asarray(at)
        verts=np.array([xx*x+zz*z for xx,zz in loop])
        rings=[];tones=[]
        for h,s,light in profile:
            ring=pos+verts*s+y*h
            tone=np.tile(rgb(col)*light,(len(loop),1))
            if noise:
                for j,pt in enumerate(ring):
                    pt+=noise*self.u(-.06,.06)*y
                    tone[j]*=1+self.u(-.18,.19)
            rings.append(ring);tones.append(tone)
        return self.skin(g,name,rings,tones,cap,smooth)
    def block(self,g,name,p,size,col,a=0,ch=.14,wear=0,basis=None):
        rx,h,rz=A(size)*.5
        w=min(rx,rz)*ch
        b=min(.85*h,w*.58)
        contour=[(rx,rz-w),(rx-w,rz),(-rx+w,rz),(-rx,rz-w),(-rx,-rz+w),(-rx+w,-rz),(rx-w,-rz),(rx,-rz+w)]
        if wear:contour=[(l+self.u(-w,w)*.44*wear,d+self.u(-w,w)*.45*wear) for l,d in contour]
        collar=1-.23*ch
        return self.edge(g,name,p,contour,[(-h,collar,.49),(-h+b,1,.75),(h-b,1,.91),(h,collar,1.08)],col,
                         basis or plane(a),False,wear*b)
    def billet(self,g,name,a,b,width,depth,col,ref=Z):
        a,b=A(a),A(b)
        return self.block(g,name,(a+b)*.5,(width,np.linalg.norm(b-a),depth),col,
                          ch=.17,wear=.64,basis=pinned(b-a,ref))
    def lathe(self,g,name,at,profile,col,n=48,rough=0,cap=True,axes=(X,UP,Z)):
        x,y,z=axes
        rings=[];tones=[]
        at=A(at)
        for i,(h,r,bright) in enumerate(profile):
            ring=[];tone=[]
            for j in range(n):
                t=tau*j/n
                k=1+rough*(.66*sin(t*9+.27*i)+.34*sin(t*19+.44*i))
                ring.append(at+(x*cos(t)+z*sin(t))*r*k+y*(h+rough*.13*sin(t*5+.09*i)))
                tone.append(rgb(col)*(bright*(1+.045*cos(t*5+i*.09)+.055*cos(t*7))+rough*.7*sin(t*17)))
            rings.append(ring);tones.append(tone)
        return self.skin(g,name,rings,tones,cap,True)
    def loop(self,g,name,p,rad,w,col,sides=20,n=6,axes=(X,UP,Z)):
        x,y,z=axes
        rx,rz=rad if isinstance(rad,tuple) else (rad,rad)
        rings=[];tones=[]
        for j in range(sides):
            angle=j*tau/sides
            d=cos(angle)*rx*x+sin(angle)*rz*z
            radial=unit(cos(angle)*rz*x+sin(angle)*rx*z)
            ring=[];tone=[]
            for i in range(n):
                t=i*tau/n
                ring.append(A(p)+d+(sin(t)*y+cos(t)*radial)*w)
                tone.append(rgb(col)*(.86+.17*sin(t)+.058*cos(angle*3)))
            rings.append(ring);tones.append(tone)
        f=[]
        for j in range(sides):
            i=(j+1)%sides
            for k in range(n):
                l=(k+1)%n
                quad(f,j*n+k,j*n+l,i*n+l,i*n+k)
        return self.art.add(g,name,np.vstack(rings),f,np.vstack(tones),True)
    def nail(self,g,p,axis,w,col,name='Hammered stud'):
        axis=unit(A(axis))
        return self.line(g,name,[p-axis*w*.23,p+axis*w*.39,p+axis*w*.63],[w,w*.86,w*.62],col,6)
    def chain(self,g,p,count,link,tone,lean=.0):
        for i in range(count):
            angle=i*tau/4+.37+lean
            self.loop(g,'Oblong chain link',A(p)+UP*(i*link*1.52),(link*.53,link),link*.127,tone,10,5,(polar(angle),polar(angle-tau/4),UP))
