"""Pack the etched SVG source layers as one filtered UI atlas."""
import base64
import io
from pathlib import Path
import json
import resvg_py
from PIL import Image
import zstandard


root = Path(__file__).resolve().parents[1]
folder = root / "assets/ui/menu-icons"
target = root / "src/client/MenuLetterData.luau"
data = target.read_text(encoding="utf-8").split("-- SVG")[0].rstrip()
if data.endswith("}"):
    data = data[:-1].rstrip()
size=64
keys=("heroes", "resonance", "portal", "quests", "release", "weekend")
states=("", "-veil", "-eclipse", "-etch")
atlas = Image.new("RGBA",(len(keys)*size,len(states)*size))
review = Image.new("RGB",(len(keys)*128,len(states)*129), "#0e111e")
bounds={}
for row,stage in enumerate(states):
    for col,name in enumerate(keys):
        path = folder / f"{name}{stage}.svg"
        svg = path.read_text(encoding="utf-8-sig")
        image = Image.open(io.BytesIO(resvg_py.svg_to_bytes(svg_string=svg,width=216,height=216))).convert("RGBA")
        tile=image.resize((size,size),Image.Resampling.LANCZOS)
        bounds[path.name] = box=tile.getchannel("A").point(lambda v: 255 if v>22 else 0).getbbox()
        assert box[0]>=1 and box[1]>=1 and box[2]<size and box[3]<size,(path,box)
        atlas.paste(tile,(col*size,row*size))
        for x,y,d in ((22,7,84),(28,98,20),(71,94,27)):
            a=image.resize((d,d),Image.Resampling.LANCZOS)
            review.paste(a,(col*128+x,row*129+y),a)
# Split at source-file boundaries only. Studio uses one immutable texture.
plane = atlas.width*size*4
packed = zstandard.ZstdCompressor(level=15).compress(atlas.tobytes()[:3*plane])
mid = zstandard.ZstdCompressor(level=15).compress(atlas.tobytes()[3*plane:])
patina = 'return {\n    Duration = 1.18, Crest = .52,\n    Relief = "'+base64.b64encode(mid).decode()+'",\n}\n'
target.with_name("MenuPatinaData.luau").write_text(patina,encoding="utf-8",newline="\n")
data=data.replace("IconSize = Vector2.new(72,72), Display = 25","IconSize = Vector2.new(64,64), Display = 29")
rows = [data,"-- SVG", "    Icons = {"+", ".join(f"{key}={i}" for i,key in enumerate(keys))+"},",
        f"    Plate = Vector2.new({atlas.width},{atlas.height}),",
        '    Relief = "'+base64.b64encode(packed).decode()+'",',"}"]
target.write_text("\n".join(rows)+"\n", encoding="utf-8",newline="\n")
review.save(folder/"relics.png")
(folder/"manifest.json").write_text(json.dumps({"scope":"CombatCore","origin":"Original project SVG sources from tools/art/relic_signs.py","license":"project artwork, no third-party assets","frames":list(atlas.size),"tile":size,"pivot":[0.5,0.5],"states":states,"bounds":bounds},indent=2)+"\n",encoding="utf-8")
print(len(bounds), "symbols verified,",len(packed),"compressed bytes")
