"""Letterpress sign. Keep all bevels, lettering, knots and nails editable in the SVG."""
import random
from pathlib import Path
root=Path(__file__).resolve().parents[2]
art=root/'art/armory'
rng=random.Random(292)
board="M18 45 L58 42 L144 45 L185 42 L306 43 L304 18 L417 94 L362 131 L355 129 L349 139 L302 168 L305 143 L151 141 L53 144 L18 138 L22 125 L13 111 L21 98 L15 80 L27 71 Z"
def curve(x,y,w,h):
    return f"M{x} {y} q{w*.36} {-h} {w*.55} 0 t{w*.45} 0"
ink=['''<svg width="432" height="184" viewBox="0 0 432 184" xmlns="http://www.w3.org/2000/svg">
<defs>
<linearGradient id="oak" x2="0" y2="100%"><stop stop-color="#6a4930"/><stop offset=".29" stop-color="#42291f"/><stop offset="1" stop-color="#211717"/></linearGradient>
<linearGradient id="metal" x2="100%" y2="35%"><stop stop-color="#b79758"/><stop offset=".22" stop-color="#6e5539"/><stop offset=".7" stop-color="#362b25"/><stop offset=".91" stop-color="#91734a"/><stop offset="1" stop-color="#a88e6b"/></linearGradient>
<linearGradient id="letters" x2="0" y2="100%"><stop stop-color="#fff5cf"/><stop offset=".55" stop-color="#e4bc83"/><stop offset="1" stop-color="#ac7543"/></linearGradient>
''',f'<path id="sign" d="{board}"/><clipPath id="cut"><use href="#sign"/></clipPath>']
ink.append('''<path id="word" fill-rule="evenodd" d="
M0 53 L7 49 L24 4 L30 0 L50 49 L56 53 L33 53 L39 48 L34 36 L16 36 L12 49 L18 53 Z M18 31 L32 31 L25 13 Z
M55 1 L79 1 Q99 1 98 15 Q97 26 85 28 L100 49 L107 53 L90 53 L74 29 L72 29 L72 48 L79 53 L55 53 L62 48 L62 6 Z M72 6 L72 25 Q88 25 88 15 Q88 5 72 6Z
M104 1 L121 1 L138 37 L153 1 L169 1 L163 7 L167 48 L173 53 L150 53 L156 47 L154 14 L136 55 L117 15 L115 47 L122 53 L103 53 L110 47 L112 7 Z
M201 0 Q227 -1 227 27 Q227 55 201 54 Q175 55 175 27 Q175 0 201 0 Z M202 5 Q185 5 186 27 Q187 50 202 49 Q217 49 216 27 Q216 4 202 5 Z
M230 1 L254 1 Q274 1 273 15 Q272 26 260 28 L275 49 L282 53 L265 53 L249 29 L247 29 L247 48 L254 53 L230 53 L237 48 L237 6 Z M247 6 L247 25 Q263 25 263 15 Q263 5 247 6 Z
M274 1 L296 1 L290 6 L301 27 L314 6 L308 1 L327 1 L320 6 L304 33 L304 47 L311 53 L287 53 L294 47 L294 33 L280 6 Z"/>
</defs>''')
for x in [71,280]:
    for y in range(-10,53,14):
        ink.append(f'<ellipse cx="{x}" cy="{y}" rx="{4 if y%4==0 else 8}" ry="11" fill="none" stroke="#181414" stroke-width="7"/><ellipse cx="{x}" cy="{y}" rx="{4 if y%4==0 else 8}" ry="11" stroke="url(#metal)" stroke-width="3" fill="none"/>')
ink.extend(['<use href="#sign" y="6" fill="#130f10" stroke="#100f12" stroke-width="7"/>',
    '<use href="#sign" stroke="#ac7745" stroke-width="4" fill="url(#oak)"/>','<g clip-path="url(#cut)">'])
for i in range(73):
    d=curve(rng.randrange(-52,352),rng.randrange(31,165),rng.randrange(55,244),rng.randrange(-9,9))
    ink.append(f'<path d="{d}" stroke="{rng.choice(["#120f0a","#d59550","#130a0b"])}" stroke-width="{rng.choice([1,1,1.8,2.4])}" fill="none" opacity=".34"/>')
ink.append('''<path d="M7 95 Q100 88 196 94 T412 93" stroke="#1b100d" stroke-width="4" fill="none"/><path d="M321 60 L372 94 L319 128 L348 94 Z" fill="#b48650" stroke="#221514" stroke-width="5"/><path d="M323 64 L348 94 L366 94 Z" fill="#e1bd89"/>''')
for x in [35,303]:
    ink.append(f'<rect x="{x-9}" y="33" width="18" height="125" fill="url(#metal)" stroke="#1c1716" stroke-width="3"/>')
    for y in (58,126):
        ink.append(f'<circle cx="{x}" cy="{y}" r="6.1" fill="#211814"/><circle cx="{x}" cy="{y-1}" r="4.3" fill="url(#metal)"/><circle cx="{x-1}" cy="{y-2}" r="1.7" fill="#cdad78"/>')
ink.append('''</g><g transform="translate(52 68) scale(.732 .9)">
<use href="#word" y="3" fill="#aa8351" opacity=".67"/><use href="#word" stroke="#120e0c" stroke-width="6" fill="#0b0809"/><use href="#word" y="1.5" fill="url(#letters)"/>
</g></svg>''')
svg=''.join(ink).replace('<svg ','<svg xmlns:xlink="http://www.w3.org/1999/xlink" ').replace(' href=',' xlink:href=')
(art/'ARMORY.svg').write_text(svg,encoding='utf8')
