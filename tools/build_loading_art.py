"""Editable night landscape and rift crest for the boot screen."""
import io, base64, random, math
from pathlib import Path
import resvg_py, zstandard
from PIL import Image

root=Path(__file__).resolve().parents[1]
rng=random.Random(921)
u=rng.uniform
def export(name,w,h,body):
    svg=f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">{body}</svg>'
    (root/f"assets/ui/{name}.svg").write_text(svg)
    pixels=Image.open(io.BytesIO(resvg_py.svg_to_bytes(svg_string=svg))).convert("RGBA").tobytes()
    packed=base64.b64encode(zstandard.ZstdCompressor(level=17).compress(pixels)).decode()
    print(name,len(packed))
    assert len(packed)<180000
    (root/f"src/client/{name}Data.luau").write_text(f'return {{size=Vector2.new({w},{h}),pixels="{packed}"}}')

s="""<defs><linearGradient id="d" x2="0" y2="1">
<stop stop-color="#060819"/><stop offset=".34" stop-color="#231c47"/><stop offset=".56" stop-color="#584171"/><stop offset=".665" stop-color="#f79999"/><stop offset=".67" stop-color="#5a456d"/><stop offset="1" stop-color="#080c21"/></linearGradient>
<radialGradient id="gl"><stop stop-color="#6548ae"/><stop offset="1" stop-color="#412078" stop-opacity="0"/></radialGradient></defs>
<rect width="960" height="540" fill="url(#d)"/><circle cx="480" cy="170" r="205" fill="url(#gl)" opacity=".51"/>"""
for i in range(590):
    x,y=u(0,960),u(0,292)
    r=u(.16,.85)
    s+=f'<circle cx="{x:.1f}" cy="{y:.1f}" r="{r:.2f}" fill="#f3edff" opacity="{u(.22,.96):.2f}"/>'
    if i%29==0:
        s+=f'<path transform="translate({x} {y})" d="M0 -4L.55 -.6 3 0 .55 .6 0 4 -.55 .6 -3 0 -.55 -.6Z" fill="#ffddab"/>'
for i in range(300):
    x,y=u(0,960),u(363,525)
    s+=f'<path d="M{x} {y}h{u(2,42)}" stroke="#ffb5ad" opacity="{u(.02,.23)}"/>'
for k,color in enumerate(["#393058","#242244","#141932","#080c20"]):
    pts=[]
    for x in range(0,961,4):
        t=abs(x-480)/480
        y=330+33*k-(135+15*k)*t+math.sin(x*.029+k*3)*24*t+math.sin(x*.091+k)*10*t+u(-6,6)
        pts.append(f"{x},{y:.1f}")
        if k>=2 and t>.35:
            h=(u(18,73) if k==3 else u(9,34))*t**2
            s+=f'<path fill="{color}" transform="translate({x} {y+10}) scale({h/100})" d="M0 -100L9 -67 5 -69 15 -47 9 -49 20 -25 13 -27 25 0 -25 0 -14 -27 -21 -25 -8 -49 -14 -47 -4 -69 -8 -67Z"/>'
    s+=f'<polygon fill="{color}" points="0,550 {" ".join(pts)} 960,550"/>'
for side in [-1,1]:
    for j in range(16):
        x=480+side*u(310,500)
        h=u(105,300)*(abs(x-480)/480)**2
        s+=f'<g transform="translate({x} 460) scale({h/100})" fill="#050817"><path d="M0 -100L2 0H-2Z"/>'
        for i in range(27):
            y=-94+3.4*i
            w=(i+3)*u(.42,.85)
            s+=f'<path d="M0 {y-5}L{w} {y+8} 0 {y+3} {-w} {y+7}Z"/>'
        s+='</g>'
s+='<path d="M0 416 Q160 412 390 486 L615 486 Q766 432 960 420V540H0Z" fill="#050817"/>'
export("RiftNight",960,540,s)
s="""<defs><linearGradient id="blade" x2=".8" y2="1"><stop stop-color="#fff5c3"/><stop offset=".48" stop-color="#ffa5c3"/><stop offset="1" stop-color="#9987ff"/></linearGradient></defs>
<g fill="none" stroke="#ffdcaa"><circle cx="160" cy="160" r="113" opacity=".38"/><circle cx="160" cy="160" r="101" stroke-dasharray="2 12" stroke-width="4"/>
<path stroke-width="4" d="M132 78A87 87 0 1 0 188 78" /></g>"""
for a in range(0,360,45):
    s+=f'<path transform="rotate({a} 160 160)" d="M160 20L166 47 160 64 154 47Z" fill="#ffdfa4"/>'
s+="""<path d="M160 41L185 130 224 160 174 180 160 269 135 187 96 160 146 139Z" fill="url(#blade)"/>
<path d="M160 80L166 150 197 160 162 169 160 225 152 171 122 160 155 150Z" fill="#241740"/>
<path d="M160 131L168 160 160 189 152 160Z" fill="#fff3cd"/>"""
export("RiftCrest",320,320,s)
