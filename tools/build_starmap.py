"""Editable resonance chart. Run with --layout to regenerate the SVG from knots."""
from pathlib import Path
import base64, io, sys, resvg_py, zstandard
from PIL import Image
root=Path(__file__).resolve().parents[1]
svg=root/"assets/ui/Resonance.svg"
rows=[
 ([(23,10),(47,24),(80,9),(99,13)],[(30,24),(52,9),(75,14),(89,25)]),
 ([(24,22),(46,8),(63,16),(91,23)],[(20,10),(41,21),(74,8),(98,21)]),
 ([(19,13),(39,24),(53,8),(83,23),(104,13)],[(22,22),(54,8),(86,12),(99,23)]),
 ([(24,24),(54,10),(74,21),(97,8)],[(26,9),(45,24),(62,10),(84,24),(99,19)]),
 ([(17,21),(34,9),(68,23),(92,9)],[(28,24),(45,13),(73,8),(94,24)]),
 ([(24,9),(41,22),(61,8),(80,22),(99,9)],[(23,9),(48,24),(68,9),(90,22),(102,12)])]
links=[([],[(1,3)]), ([(1,3)],[(1,4)]), ([(1,3)],[(1,4)]), ([(1,3)],[(2,4)]), ([(2,4)],[(1,4)]), ([(1,3),(3,5)],[(1,3)])]
if "--layout" in sys.argv:
    parts=['<svg xmlns="http://www.w3.org/2000/svg" width="480" height="384" viewBox="0 0 240 192"><defs><radialGradient id="halo"><stop stop-color="#fff"/><stop offset=".23" stop-color="#a9dfff" stop-opacity=".68"/><stop offset="1" stop-color="#888fff" stop-opacity="0"/></radialGradient></defs>']
    for i,pair in enumerate(rows):
        for side,points in enumerate(pair):
            pts=[(4,16),*points,(116,16)]
            parts.append(f'<g id="tier{i+1}_{side}" transform="translate({120*side} {32*i})">')
            for path in [pts]+[[pts[a],pts[b]] for a,b in links[i][side]]:
                xy=" ".join(f"{x},{y}" for x,y in path)
                parts.append(f'<polyline points="{xy}" stroke="#c0dfff" stroke-opacity=".78" stroke-width=".92" fill="none"/>')
            for j,(x,y) in enumerate(pts):
                k=1 if j==1+(i+side)%len(points) else .62 if j%2 else .41
                parts.append(f'<g transform="translate({x} {y}) scale({k})"><circle r="10" fill="url(#halo)"/><path d="M0 -7L1.3 -1.3 6 0 1.3 1.3 0 7 -1.3 1.3 -6 0 -1.3 -1.3Z" fill="white"/><circle r="1.85" fill="white"/></g>')
            parts.append('</g>')
    svg.write_text(chr(10).join(parts+["</svg>"]))
im=Image.open(io.BytesIO(resvg_py.svg_to_bytes(svg_string=svg.read_text()))).convert("RGBA")
assert im.size==(480,384)
packed=base64.b64encode(zstandard.ZstdCompressor().compress(im.tobytes())).decode()
(root/"src/client/StarMapData.luau").write_text('return {Tile=Vector2.new(240,64),Rows=6,Gap=14,Height=32,Compact=76,Pixels="'+packed+'"}')
