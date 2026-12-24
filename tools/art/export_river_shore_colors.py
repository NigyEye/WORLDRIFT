"""Sample the included Poly Haven shoreline maps into small Roblox tint grids."""
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
KIT = ROOT / "assets" / "environment" / "river_kit"
OUTPUT = ROOT / "src" / "client" / "RiverShoreColors.luau"
SIZE = 16
SOURCES = {
    "Sand": KIT / "sand" / "damp_sand_diff_1k.jpg",
    "Gravel": KIT / "gravel" / "river_small_rocks_diff_1k.jpg",
}

lines = ["-- 16 x 16 color grids sampled from the CC0 Poly Haven albedo maps.", "return {"]
for name, path in SOURCES.items():
    with Image.open(path) as image:
        rows = image.convert("RGB").resize((SIZE, SIZE), Image.Resampling.BOX)
        lines.append(f"\t{name} = {{")
        for y in range(SIZE):
            samples = (rows.getpixel((x, y)) for x in range(SIZE))
            row = ",".join(str(r * 65536 + g * 256 + b) for r, g, b in samples)
            lines.append(f"\t\t{row},")
        lines.append("\t},")
lines.append("}")
OUTPUT.write_text("\n".join(lines) + "\n", encoding="utf-8")
