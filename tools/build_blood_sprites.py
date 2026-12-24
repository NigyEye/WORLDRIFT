"""Запекает три силуэта сгустков и мелкие брызги на прозрачном фоне."""
from pathlib import Path
import base64, io
import resvg_py, zstandard
from PIL import Image

root = Path(__file__).resolve().parents[1]
paths = [
    "M31 7C48 6 55 27 42 39Q32 47 29 62Q27 42 20 38C7 29 16 8 31 7Z",
    "M35 3C51 3 54 21 41 30Q25 37 33 49Q20 46 20 33C18 22 17 6 35 3Z",
    "M29 9C41 4 54 17 46 32Q39 40 39 55L33 41Q25 37 16 51Q24 35 17 27Q13 14 29 9Z",
]
rows = ["return {"]
for i, path in enumerate(paths):
    svg = f"""<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64">
    <defs><radialGradient id="red" cx=".35" cy=".24" r=".72">
    <stop stop-color="#ff5140"/><stop offset=".38" stop-color="#ea0816"/>
    <stop offset=".72" stop-color="#940016"/><stop offset="1" stop-color="#420010"/>
    </radialGradient></defs>
    <path d="{path}" fill="url(#red)" stroke="#fa1126" stroke-width="1.5"/>
    <path d="M22 22 Q22 12 33 11 Q25 15 22 22" fill="#ffb28e"/>
    <g fill="#ff1326"><circle cx="11" cy="{34+i*6}" r="3"/>
    <circle cx="51" cy="{42-i*4}" r="2"/><circle cx="{24+i*6}" cy="57" r="2.4"/></g>
    </svg>"""
    image = Image.open(io.BytesIO(resvg_py.svg_to_bytes(svg_string=svg))).convert("RGBA")
    assert image.size == (64, 64)
    packed = zstandard.ZstdCompressor().compress(image.tobytes())
    rows.append('    "' + base64.b64encode(packed).decode() + '",')
rows.append("}")
(root / "src/client/BloodSpriteData.luau").write_text(chr(10).join(rows) + chr(10))

# Domain-warped density fields for the rising vapour, packed once for all flows.
import numpy as np
rng = np.random.default_rng(705)
n = 96
y, x = np.mgrid[-1:1:complex(n), -1:1:complex(n)]
def cloud(a,b):
    noise = np.zeros_like(a)
    for step in (3,6,12,24,48):
        grid = rng.normal(size=(step,step))
        u,v = a*step*.5,b*step*.5
        i,j = np.floor(u).astype(int),np.floor(v).astype(int)
        f,g = u-i,v-j
        f,g = f*f*(3-2*f),g*g*(3-2*g)
        for dx in (0,1):
            for dy in (0,1):
                noise += grid[(i+dx)%step,(j+dy)%step]*(f if dx else 1-f)*(g if dy else 1-g)/step**.54
    return noise
rows = ["return {size=96, sprites={"]
for i in range(3):
    u,v = x+.31*cloud(x,y), y+.28*cloud(x,y)
    density = cloud(u,v)
    mask = np.clip(1-x*x-y*y,0,1)**1.55
    body = np.clip(.55+.55*density-.22*(u*u+v*v),0,1)
    rim = np.exp(-13*(density-.24)**2)
    rgba = np.stack((91+102*body+55*rim, 2+21*rim, 16+18*rim, 255*mask*body),axis=-1)
    pixels = rgba.astype(np.uint8)
    pixels[pixels[:,:,3]<2]=0
    packed = zstandard.ZstdCompressor().compress(pixels.tobytes())
    rows.append('    "'+base64.b64encode(packed).decode()+'",')
rows.append("}}")
(root / "src/client/BloodMistData.luau").write_text(chr(10).join(rows)+chr(10))
