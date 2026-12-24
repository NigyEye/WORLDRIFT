"""Сборка редактируемых кнопок из assets/ui/heartwood в общий модуль Roblox."""
import base64
import io
from pathlib import Path

import resvg_py
import zstandard
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "assets/ui/heartwood"


def main():
    rows = ["-- Исходные SVG в assets/ui/heartwood. Пересборка через tools/build_wood_ui.py", "return {"]
    for name, width in (("vine", 560), ("bud", 112)):
        svg = (ART / (name + ".svg")).read_text(encoding="utf-8")
        png = resvg_py.svg_to_bytes(svg_string=svg, width=width, height=112)
        image = Image.open(io.BytesIO(png)).convert("RGBA")
        assert image.size == (width, 112) and image.getpixel((0, 0))[3] == 0
        assert image.getpixel((width // 2, 56))[3] > 200
        packed = zstandard.ZstdCompressor(level=16).compress(image.tobytes())
        assert zstandard.ZstdDecompressor().decompress(packed) == image.tobytes()
        data = base64.b64encode(packed).decode("ascii")
        rows.append(f'    {name} = {{size=Vector2.new({width},112), pixels="{data}"}},')
        (ART / (name + ".png")).write_bytes(png)
    rows.append("    Slice = Rect.new(70, 27, 490, 85),")
    rows.append("}")
    (ROOT / "src/client/WoodArtData.luau").write_text(chr(10).join(rows) + chr(10), encoding="utf-8")


if __name__ == "__main__":
    main()
