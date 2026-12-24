"""Встраивает рисунки из assets/ui/surfaces в клиент Roblox."""
from pathlib import Path
import base64, io
import resvg_py, zstandard
import numpy as np
from scipy.ndimage import distance_transform_edt
from PIL import Image

root = Path(__file__).resolve().parents[1]
folder = root / "assets/ui/surfaces"
for group, names in {"Water": ["Wide","Slot","Card","Square"], "Rune": ["Stone","Tablet"]}.items():
    rows = ["return {"]
    for name in names:
        png = resvg_py.svg_to_bytes(svg_path=str(folder / (name+".svg")))
        image = Image.open(io.BytesIO(png)).convert("RGBA")
        (folder / (name+".png")).write_bytes(png)
        if group == "Water":
            mask = np.array(image)[:,:,3] > 127
            dist = distance_transform_edt(~mask)-distance_transform_edt(mask)
            w,h = image.width//4,image.height//4
            field = dist.reshape(h,4,w,4).mean(axis=(1,3))/4
            shade = np.array(image.resize((w,h)))
            shade[:,:,3] = np.clip(np.round(128+field*16),0,255)
            raw = shade.tobytes()
        else:
            w,h = image.size
            raw = image.tobytes()
        payload = base64.b64encode(zstandard.ZstdCompressor(level=14).compress(raw)).decode()
        rows.append(f'{name}={{size=Vector2.new({w},{h}),pixels="{payload}"}},')
    (root / f"src/client/{group}SurfaceData.luau").write_text(chr(10).join(rows+["}",""]),encoding="utf8")
