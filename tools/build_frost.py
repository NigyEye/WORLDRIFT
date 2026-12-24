from pathlib import Path
import base64, io, resvg_py, zstandard
from PIL import Image

root = Path(__file__).resolve().parents[1]
svg = (root/'assets/ui/KingIce.svg').read_text(encoding='utf8')
image = Image.open(io.BytesIO(resvg_py.svg_to_bytes(svg_string=svg))).convert('RGBA')
assert image.width == image.height and image.getpixel((19, 17))[3] > 0
packed = base64.b64encode(zstandard.ZstdCompressor().compress(image.tobytes())).decode()
(root/'src/client/FrostData.luau').write_text('return {Size=%d,Span=75,Margin=28,MinWidth=326,Inset=12,Stroke=1.5,Pixels="%s"}' % (image.width, packed))
