"""Собирает редактируемую подложку лобби и кадр проверки растяжения."""
from pathlib import Path
import base64
import io
import resvg_py
from PIL import Image
import zstandard

ROOT = Path(__file__).resolve().parents[1]
svg = ROOT / "assets/ui/Ledger.svg"
face = Image.open(io.BytesIO(resvg_py.svg_to_bytes(svg_path=str(svg)))).convert("RGBA")
size = face.width
cut = 72
assert face.height == size and size > cut*2
raw = zstandard.ZstdCompressor(level=14).compress(face.tobytes())
payload = base64.b64encode(raw).decode()
(ROOT / "src/client/LedgerData.luau").write_text(f"""-- tools/build_ledger.py · assets/ui/Ledger.svg
return {{
    Size={size},Cut={cut},PanelScale=.65,RowScale=.30,PanelPad=6,
    Base=Color3.fromRGB(21,28,57),Mist=Color3.fromRGB(207,227,255),
    Progress=Color3.fromRGB(112,200,234),RowTint=Color3.fromRGB(245,248,255),
    ReadyTint=Color3.fromRGB(166,255,215),PanelTint=Color3.fromRGB(203,203,219),
    Screens={{quests=true,profile=true,shop=true,pass=true,portal=true}},
    Pixels="{payload}",
}}
""", encoding="utf-8")

def sample(w, h, scale):
    corner = min(round(cut*scale), w//2-1, h//2-1)
    src = [0,cut,size-cut,size]
    xx = [0,corner,w-corner,w]
    yy = [0,corner,h-corner,h]
    out = Image.new("RGBA",(w,h))
    for ix,x in enumerate(xx[:-1]):
        for iy,y in enumerate(yy[:-1]):
            crop = face.crop((src[ix],src[iy],src[ix+1],src[iy+1]))
            out.paste(crop.resize((xx[ix+1]-x,yy[iy+1]-y)),(x,y))
    return out

frame = Image.new("RGBA",(1180,590),"#100b15")
for x,w in [(12,812),(838,330)]:
    frame.alpha_composite(sample(w,572,.65),(x,8))
    for y in range(125,429,76):
        frame.alpha_composite(sample(w-64,70,.30),(x+32,y))
frame.save(ROOT / "qa/LedgerSlices.png")
