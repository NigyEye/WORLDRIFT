"""Light, convection and fracture studies on the actual master paths, packed as a shared loop."""
import base64, io, math
from pathlib import Path
import xml.etree.ElementTree as ET
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
import resvg_py, zstandard

ROOT=Path(__file__).resolve().parents[2]
def paint(nameplate,preview):
    src=(ROOT/"assets/ui"/(nameplate+"Wordmark.svg")).read_text("utf-8")
    master=Image.open(io.BytesIO(resvg_py.svg_to_bytes(svg_string=src))).convert("RGBA")
    slices=[(g.get("id"),int(g.get("data-left")),int(g.get("data-width"))) for g in ET.fromstring(src) if g.get("data-left")]
    N,W,H=16,48,64
    padx,pady=12,24
    out=np.zeros((len(slices)*H,N*W,4),dtype=np.uint8)
    Y,X=np.mgrid[:H,:W]+.5
    v=(Y/H*(120+pady*2)-pady)/120
    sheet=Image.new("RGBA",(master.width+64,4*178),(17,19,30,255))
    frames=(0,5,10,14)
    for row,frame in enumerate(frames): sheet.alpha_composite(master,(32,178*row+24))
    def blend(a,b,f):
        return np.array(a)+np.clip(f,0,1)[:,:,None]*(np.subtract(b,a))
    def ring(r,radius,hardness):
        return np.exp(-abs(r-radius)*hardness)
    def smooth(t):
        t=np.clip(t,0,1)
        return t*t*(3-2*t)
    for row,(name,x0,w) in enumerate(slices):
        u=(X/W*(w+padx*2)-padx)/w
        mask=Image.new("RGBA",(w+padx*2,120+pady*2))
        mask.paste(master.crop((x0,0,x0+w,120)),(padx,pady))
        sample=np.array(mask.resize((W,H),Image.Resampling.LANCZOS)).astype(float)/255
        alpha=sample[:,:,3]
        face=alpha*smooth((sample[:,:,2]-.064)*10)
        bottom=face*smooth((v-.51)*2.8)
        for k in range(N):
            a=k*2*math.pi/N
            px=u-.5
            py=v-.473
            # The icy letters catch only a narrow reflected light moving along a bevel.
            t=np.cos(a+row*.88)
            bevel=face*(.39+.61*sample[:,:,2])
            f=bevel*ring(px+.34*py,.57*t,25)
            color=blend((108,118,163),(243,224,255),f*2.7)
            if name=="Flame":
                # The entire crossbar and both bevels feed the flame. Inward
                # convection follows the slant of the A before breaking into tips.
                sy,sx=np.mgrid[:4*H,:4*W]+.5
                fy=(sy/(H*4)*(120+2*pady)-pady)/120
                fx=(sx/(W*4)*(w+2*padx)-padx)/w
                hot=np.zeros_like(fx)
                strength=np.zeros_like(fx)
                z=np.clip((.83-fy)/.63,0,1)
                where=.5-.031*z
                width=.311-.285*z
                for sign in (-1,1):
                    wave=a*2+sign*2
                    arc=where+sign*width+.026*np.sin(fy*20+wave)
                    radius=.073+.025*np.cos(fy*13+wave)+.026*z
                    body=smooth((.95-fy)*9)*smooth((fy-.126)*12)*smooth((radius-np.abs(fx-arc))/.063+.28)
                    hot=np.maximum(hot,body*.66)
                    strength=np.maximum(strength,body*.7)
                for j,(xx,yy,span,width,bend) in enumerate([
                        (.465,.398,.526,.185,.126),(.389,.348,.362,.084,.144),(.531,.291,.239,.069,.086),
                        (.199,.917,.49,.108,.122),(.786,.914,.563,.121,.136),
                        (.126,.82,.22,.07,.07),(.66,.886,.322,.07,.083),(.838,.82,.267,.068,.106),
                        (.287,.663,.416,.078,.115),(.657,.603,.35,.091,.119),
                        (.341,.449,.321,.077,.131)]):
                    F=(yy-fy)/(span*(1+.133*np.sin(a*2+2.7*j)+.065*np.cos(a*3+9*j)))
                    curve=xx+np.clip(F,0,1)*(.46-xx)*(.157 if j<3 else .53)
                    curve+=bend*(np.sin(a*2-F*5.7+j*.82)+.41*np.sin(3*a-F*10+j))*np.maximum(0,F)**1.11
                    radius=width*np.maximum(.04,1-F)**.69*(1+.23*np.sin(4*a-8*F+.55*j))
                    tongue=1-np.abs(fx-curve)/radius
                    tongue=np.minimum(tongue,np.minimum((1-F)*13,7*(F+.19)))
                    hot=np.maximum(tongue,hot)
                    strength=np.maximum(strength,smooth((F+.076)*2.1)*smooth(tongue*4))
                rim=np.exp(-np.abs(hot-.235)*8)*smooth(hot*11)
                black=smooth((hot-.14)*3.1)
                glow=gaussian_filter(hot*strength,6)
                f=np.maximum(strength,.85*glow)
                color=blend((99,41,194),(3,0,11),black)
                color+=rim[:,:,None]*np.array([104,80,74])
                color+=glow[:,:,None]*np.array([27,3,44])
                small=Image.fromarray(np.clip(np.dstack((color,f*252)),0,255).astype('uint8')).resize((W,H),Image.Resampling.LANCZOS)
                color=np.array(small)[:,:,:3]
                f=np.array(small)[:,:,3]/255
            elif name=="Pyre":
                # Violet flames recede into the inside of the L and break off its upper serif.
                heat=np.zeros_like(u)
                for i,(cx,cy,length,radius) in enumerate((
                        (.28,.365,.466,.164),(.178,.318,.266,.102),(.348,.248,.199,.114),
                        (.30,.81,.62,.152),(.474,.798,.43,.115),(.625,.788,.289,.118),
                        (.767,.756,.494,.122),(.847,.706,.296,.071))):
                    length*=1+.168*np.sin(a*2+2.7*i)+.105*np.cos(a*3+9*i)
                    h=(cy-v)/length
                    s=np.clip(h,0,1)
                    neck=radius*np.power(1-s,.83)*(.95+.22*np.sin(3*a+9*i-7*s))
                    curl=.11*s*np.sin(a*2-s*5+i)+.046*s*np.sin(a*3-s*11+i*2)
                    flame=smooth((neck-abs(u-cx-curl))/.075+.39)*smooth(h*5+1)*smooth((1-h)*14)
                    heat=np.maximum(heat,flame)
                halo=gaussian_filter(heat,1.48)
                edgeFire=ring(heat,.43,5.1)*smooth(heat*13)
                f=np.maximum(heat*.66+.71*edgeFire,halo*.82)
                color=blend((105,51,191),(7,1,18),smooth(heat+.07))
                color+=edgeFire[:,:,None]*np.array([94,66,91])
            elif name=="Rift":
                seam=.92-.81*v+.027*np.sin(v*18+1)
                near=np.exp(-abs(u-seam)*4.3)
                gate=smooth((v+.175)*4)*smooth((1.18-v)*4)
                hot=ring(v,.52+.4*np.sin(a),6)
                f=gate*near*(.56+.3*hot+.11*np.sin(2*a-v*4))
                f+=alpha*hot*.6
                color=blend((121,0,21),(247,62,70),alpha*hot+.23*near)
            elif name=="Tide":
                r=np.hypot((px+py*.67)*.79,py*2.85)
                orbit=ring(r,.43,94)*(.47+.37*np.sin(a+2.1*px))
                q=np.hypot(px-.52*np.cos(a)+.11*np.sin(a),py-.15*np.sin(a))
                f+=orbit+np.exp(-q*27)+face*ring(v,.52+.078*np.sin(a+u*5),90)*.59
                color=blend((60,65,123),(175,214,255),f*1.58)
            elif name in ("Basalt","Opal"):
                d=1-u if name=="Basalt" else u
                r=d+.096*np.sin(18*v)-.118
                # Warm reflected edge, thin capillary glow under two chipped shoulders.
                heat=np.exp(-abs(r)*19)*(.65+.25*np.sin(a*2-6*v))
                f=face*(heat+np.exp(-d*6)*.44)
                color=blend((86,2,17),(228,42,60),heat)
            elif name=="Silver":
                f+=face*ring(v+u*.36,.67+.49*np.cos(a),57)*.86
            elif name=="Amethyst":
                f+=face*smooth(np.cos(u*7+v*22+a*2)-.37)*.47
                color=blend((74,32,119),(195,165,245),f*1.6)
            elif name=="Jade":
                f+=face*ring(u+v,1.02+.46*np.sin(a),33)*.73
            elif name=="Garnet":
                f+=bottom*ring(u-v*.15,.35+.24*np.sin(a),24)
                color=blend((90,58,107),(211,140,164),f*1.5)
            elif name=="Jelly":
                f+=face*ring(v-.06*np.sin(8*u-2*a),.51+.27*np.sin(a),47)*.76
            elif name in ("Frost","Diamond"):
                cx,cy=(.29,.21) if name=="Frost" else (.77,.19)
                q=np.hypot(u-cx,v-cy)
                ridge=np.minimum(abs(u-cx+(v-cy)*.39),abs(v-cy-(u-cx)*.21))
                f+=(np.exp(-q*12)+np.exp(-ridge*90)*np.exp(-q*5.8))*smooth(np.sin(a+.94)*1.3-.34)
                f+=face*ring(np.sin(v*12+u*7),np.sin(a),16)*.36
            edge=smooth(np.minimum(np.minimum(X,W-X),np.minimum(Y,H-Y))*.4)
            channels=np.clip(np.dstack((color,np.minimum(1,f*edge)*255)),0,255).astype('uint8')
            channels[:,:,:3]&=248
            channels[:,:,3]&=248
            channels[channels[:,:,3]<8,:]=0
            out[row*H:(row+1)*H,k*W:(k+1)*W]=channels
            if k in frames:
                fx=Image.fromarray(channels).resize((w+padx*2,120+pady*2),Image.Resampling.LANCZOS)
                sheet.alpha_composite(fx,(32+x0-padx,178*frames.index(k)))
    data=base64.b64encode(zstandard.ZstdCompressor(level=18).compress(out.tobytes())).decode()
    print(out.shape,len(data))
    assert len(data)<190000
    (ROOT/"src/client"/(nameplate+"LightData.luau")).write_text('-- Generated with tools/art/night_letters.py\nreturn {Size=Vector2.new('+str(N*W)+','+str(H*len(slices))+'), Cell=Vector2.new('+str(W)+','+str(H)+'), Count='+str(N)+', PadX='+str(padx)+', PadY='+str(pady)+', Pixels="'+data+'"}\n',encoding='utf8')
    path=ROOT/"qa/runtime"
    path.mkdir(parents=True,exist_ok=True)
    sheet.convert('RGB').save(path/preview)

if __name__=="__main__":
    paint("Rift","NightLetters.png")
    paint("Worldrift","WorldriftLetters.png")
