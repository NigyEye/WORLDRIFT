"""Векторный оригинал логотипа. --draw восстанавливает рисунок, обычный запуск упаковывает правки SVG."""
import base64
import io
from pathlib import Path
import sys
import xml.etree.ElementTree as ET

from PIL import Image
import resvg_py
import zstandard

ROOT = Path(__file__).resolve().parents[1]
MASTER = ROOT / 'assets/ui/RiftWordmark.svg'
OUT = ROOT / 'src/client'
# Чертёж в локальных координатах каждой буквы. Оптическая линия верха 4, низ 79.
GLYPHS = [
    ('Frost',76,'M0 -14 L13 -5 L8 -8 Q22 1 36 0 L58 -3 L76 16 L68 39 L37 54 L31 49 L31 74 L43 94 L4 86 L12 76 L10 8 Z M30 12 L31 40 L52 29 L57 17 L47 10 Z','b0bcd9 7985aa 434c70 1a1e35'),
    ('Flame',80,'M0 85 L13 66 L30 11 L22 2 L52 1 L70 65 L80 83 L48 77 L53 69 L49 56 L23 60 L20 72 L28 78 Z M28 46 L46 43 L37 19 Z','a893c8 756490 413564 170f2a'),
    ('Amethyst',66,'M0 23 L10 -3 L16 4 L44 0 L63 11 L61 27 L45 37 L66 49 L60 70 L34 84 L13 77 L3 83 L0 56 L14 65 L34 70 L47 59 L39 46 L13 41 L38 30 L44 17 L34 13 L14 16Z','baafd0 8379a1 4c446a 211733'),
    ('Silver',76,'M0 87 L13 65 L28 13 L15 2 L62 0 L50 12 L66 66 L76 86 L43 76 L47 69 L36 23 L25 70 L31 76Z','abb4c9 777e99 484b69 171c32'),
    ('Tide',74,'M37 -4 Q53 5 69 11 L74 45 Q73 66 37 85 Q4 71 0 46 L5 12 Q22 7 37 -4 Z M37 10 L21 21 Q10 54 37 71 Q63 54 53 21 Z','a8b7d3 7783a0 405071 172339'),
    ('Basalt',88,'M0 84 L10 70 L9 12 L1 0 L27 4 L44 39 L62 3 L87 -12 L79 17 L81 34 L76 42 L81 39 L76 52 L80 73 L88 96 L55 77 L62 69 L62 29 L43 68 L24 31 L25 70 L32 77Z','bdb2c5 786b85 453e5c 1a182b'),
    ('Opal',88,'M0 97 L9 69 L8 55 L14 45 L10 48 L11 19 L1 -12 L27 3 L44 40 L62 4 L88 0 L79 14 L78 68 L87 84 L56 77 L62 69 L62 31 L44 70 L25 29 L25 69 L33 77Z','c0b4ca 80718e 4b405e 1b142c'),
    ('Jade',80,'M0 85 L8 69 L8 14 L1 -1 L35 4 L26 13 L26 50 L54 10 L50 4 L80 -2 L71 14 L71 70 L79 84 L46 78 L53 68 L53 31 L24 74 L28 80Z','b7b7cf 777d99 434768 161d32'),
    ('Garnet',70,'M0 -3 L26 2 L50 0 L70 14 L63 38 L29 53 L29 71 L44 89 L1 81 L10 71 L10 12 Z M28 13 L29 39 L49 28 L51 17 L41 11 Z','aca5c2 766a89 494064 231a32'),
    ('Diamond',73,'M36 -5 L66 10 L73 43 L62 69 L36 85 L10 68 L0 42 L6 11 Z M36 10 L21 22 L19 45 L24 59 L36 70 L50 56 L54 36 L51 22 Z','acb7d5 7880a8 444d6e 141b30'),
    ('Jelly',79,'M0 -3 L23 1 L68 -13 L60 -6 L72 14 L66 29 L51 36 Q88 43 70 68 L52 80 Q36 79 5 95 L13 73 L10 12 Z M29 12 L29 33 Q56 28 51 9 Z M30 46 L31 70 Q56 65 55 54 Q54 41 30 46Z','b3a5cc 7e7599 474266 1d1830'),
]
# Fine engraving stays in the material. The live light pass uses the same silhouette.
ACCENTS={
    'Frost': 'M5 -4L22 22L17 39L23 45L15 69M22 22L11 17M17 39L10 34M30 3L41 8L36 24L48 44M41 8L55 7',
    'Flame': 'M11 70L19 51L19 65L26 49M58 62L59 43L63 55L71 45M41 47L31 54L45 55',
    'Amethyst': 'M18 5L39 8L52 22L54 9M6 62L37 74L49 67M24 39L54 34L43 43',
    'Silver': 'M13 55L57 21M2 75L68 38M31 11L13 69M50 12L65 67',
    'Tide': 'M-2 44Q14 31 33 41T76 35M2 53Q14 45 26 48M36 8L63 24L64 45',
    'Basalt': 'M0 3L13 21L9 36L19 45L10 73M12 21L24 15M74 2L66 25L75 39L67 51L78 62M67 51L59 48M30 28L46 42L39 66',
    'Opal': 'M-2 20L19 27L9 42L21 48L4 69M20 47L29 45M9 10L32 26L44 43L66 19M74 2L66 25L73 46L68 57L78 62',
    'Jade': 'M0 12L14 17L15 59L47 20M58 60L65 27L79 0M59 64L81 73',
    'Garnet': 'M2 2L12 18L9 42L21 49L15 78M41 3L57 11L56 32L34 44M65 15L54 13',
    'Diamond': 'M5 11L19 22L39 5L61 24L66 13M12 20L9 46L21 61L34 76L57 58L70 45M11 45L28 50',
    'Jelly': 'M0 5L12 11L24 10L51 6L68 20M41 38L59 43L64 52L57 68L29 74M17 25L18 60L12 81',
}
# New cuts for the international masthead. The D and R share a torn seam.
ENGLISH = [
    ('Frost',110,'M0 -12 Q13 -3 39 1 L29 11 L37 51 L50 18 L46 8 L64 3 L61 17 L75 52 L82 8 L75 0 L110 -10 L99 9 L85 70 L91 81 L71 78 L56 42 L36 86 L19 97 L24 77 L11 8Z','b9c9e6 7685ac 3f4e74 131b34'),
    ('Tide',80,'M40 -6 L71 10 L80 35 L74 63 L42 85 L10 70 L0 40 L7 11Z M39 9 L25 20 L19 40 L25 62 L42 70 L56 57 L60 34 L53 17Z','b9c7e4 8192ae 475578 172039'),
    ('Amethyst',86,'M0 -6 L36 1 L63 -1 L77 13 L72 34 L51 46 Q70 74 86 91 L55 79 L32 49 L29 72 L36 81 L0 86 L9 71 L10 9Z M28 13 L29 38 L53 29 L57 17 L47 11Z','bbbed9 857ca1 4e496a 211730'),
    ('Pyre',69,'M0 -2 L41 -5 L29 12 L28 65 L46 62 Q61 58 69 44 L62 74 L67 89 L34 79 L1 85 L10 72 L11 11Z','b6a9d2 786797 423360 170f28'),
    ('Basalt',88,'M0 -4 L24 1 L49 -2 L82 14 L86 -9 L85 22 L77 40 L84 37 L77 49 L81 70 L87 94 L60 73 L29 79 L0 84 L10 68 L9 12Z M29 13 L28 65 L47 61 L62 49 L62 25 L44 12Z','c4b8cb 82718e 493e5b 190f23'),
    ('Opal',88,'M2 -13 L31 2 L62 -2 L79 14 L72 35 L49 45 L88 89 L56 78 L31 49 L30 70 L38 81 L0 96 L10 69 L6 49 L13 41 L7 44 L11 27Z M30 12 L30 38 L53 28 L57 17 L48 10Z','c0b5cd 837690 4d415e 1b1229'),
    ('Silver',45,'M0 -6 L22 1 L45 -5 L33 12 L32 69 L44 85 L24 79 L1 85 L13 69 L13 12Z','aebad3 7984a7 454e70 191c32'),
    ('Diamond',73,'M0 -4 L36 1 L73 -7 L70 12 L73 26 L58 14 L29 13 L28 36 L51 34 L60 27 L55 55 L47 48 L28 49 L28 69 L43 81 L1 87 L10 70 L10 11Z','b9c8df 7c87a9 445079 14162d'),
    ('Jelly',90,'M0 -5 L39 1 L65 -2 L90 -14 L82 6 L81 27 L67 13 L53 15 L51 65 L61 82 L67 95 L29 81 L33 72 L33 14 L17 13 L2 27 L5 10Z','bbbedb 8680a6 4c476f 1b1833'),
]
CUTS = {
    'Frost':'M9 0L21 11L24 45L33 52L31 71L39 66M24 45L29 37M79 9L90 17L76 60L84 71M46 26L56 22L66 48M66 51L63 68',
    'Tide':'M8 32L18 19L38 4L58 17L71 16M14 18L9 46L19 52L17 68M52 67L71 48L69 27M69 27L57 34M21 61L42 78',
    'Amethyst':'M4 3L17 14L16 32L11 39L20 50L14 76M14 36L31 44L56 39L64 22L55 7M43 52L70 78M62 23L73 11',
    'Pyre':'M3 9L14 17L15 51L23 61L12 77L34 71L47 73L60 60M36 21L19 46M21 1L11 26M15 59L17 52',
    'Basalt':'M1 2L15 13L16 36L24 40L14 63L29 67L47 63L65 56M16 36L11 28M29 -2L45 8L55 6L72 21L66 40L71 51L65 64',
    'Opal':'M0 5L19 22L13 43L22 51L14 79M15 32L20 31M27 8L51 7L65 20L61 32L39 43L64 66M61 32L71 25M42 61L53 64L59 73',
    'Silver':'M6 -3L19 20L18 51L27 56L19 75M19 48L33 26M18 29L32 10',
    'Diamond':'M4 1L19 10L47 8L62 3L70 17M10 17L17 31L14 38L21 52L14 76M18 38L46 42L57 36M17 53L30 48',
    'Jelly':'M1 2L17 9L35 6L49 10L71 4L78 15M35 10L43 17L41 40L47 58L43 65L52 76M42 40L33 44M48 54L50 34',
}

def draw(glyphs, accents, destination, seam):
    x=9
    markup=[]
    for i,(name,w,shape,palette) in enumerate(glyphs):
        if i==seam:
            # The two torn edges of a single cut. Negative space above and below the baseline.
            markup.append(f'<g id="Rift" data-left="{x-4}" data-width="39" transform="translate({x-4} 0)">')
            markup.extend([
                '<path d="M37 0L23 26L14 32L15 39L0 62L11 56L9 84L2 119L19 90L19 81L37 61L26 64L32 30Z" fill="#060610"/>',
                '<path d="M36 2L14 46L6 54L14 52L11 80L4 116L23 73L34 63L22 68L29 31Z" fill="#670e27"/>',
                '<path d="M36 1L16 47L13 85L6 113L22 63L24 40Z" fill="#bd193e"/>',
                '<path d="M33 8L20 50L17 72L7 108L23 61L21 55Z" fill="#ff7880"/>',
                '<path d="M23 41L18 62L18 57L13 74L17 53Z" fill="#ffcdbe"/>',
                '<path d="M5 21L12 29L10 35ZM31 78L28 91L37 72ZM22 102L25 93L28 96Z" fill="#90203d"/>',
                '</g>'])
            x+=39
        hi,mid,lo,base=palette.split()
        y=17 if i in (0,seam-1,seam,len(glyphs)-1) else 19
        markup.append(f'<g id="{name}" data-left="{x-4}" data-width="{w+8}" transform="translate({x} {y})">')
        markup.append(f'<defs><path id="g{i}" fill-rule="evenodd" d="{shape}"/><clipPath id="c{i}"><path clip-rule="evenodd" fill-rule="evenodd" d="{shape}"/></clipPath><linearGradient id="t{i}" x1="0" x2="22%" y2="100%">')
        for at,col in [(0,hi),(10,mid),(35,lo),(46,mid),(50,lo),(76,base),(100,lo)]:
            markup.append(f'<stop offset="{at}%" stop-color="#{col}"/>')
        markup.append('</linearGradient></defs>')
        for dy,ink,outline,size in [(4,'#080914','#060712',7),(1,'#'+lo,'#141225',5),(0,f'url(#t{i})','#'+mid,1.35)]:
            markup.append(f'<use xlink:href="#g{i}" y="{dy}" fill="{ink}" stroke="{outline}" stroke-width="{size}" stroke-linejoin="round"/>')
        markup.append(f'<g clip-path="url(#c{i})">')
        for k,(d,col) in enumerate([('M0 0H43L13 28Z',hi),('M11 28L44 0L60 27Z',lo),('M-3 33L16 19L6 62Z',hi),('M34 33L73 8L59 52Z',hi),('M5 42L41 58L13 82Z',base),('M42 54L81 23L67 83Z',lo),('M2 84L32 62L46 84Z',hi),('M54 55L64 80L40 76Z',hi)]):
            markup.append(f'<path d="{d}" fill="#{col}" opacity="{.4 if name=="Diamond" else .17}"/>')
        markup.append(f'<path d="M0 -6L21 16L20 67L0 90 M{w} -5L{w-14} 16L{w-15} 68L{w} 90" fill="#{base}" opacity=".49"/>')
        markup.append(f'<path d="M0 0 L{w} 4 L19 12 Z M1 84 L{w} 74 L{w-13} 70 Z" fill="#{hi}" opacity=".57"/>')
        d=accents[name]
        markup.append(f'<path d="{d}" stroke="#111124" stroke-width="3.6" fill="none" opacity=".74"/>')
        markup.append(f'<path d="{d}" stroke="#{hi}" stroke-width="1.6" fill="none" transform="translate(0 1.4)" opacity=".72"/>')
        if i in (seam-1,seam):
            offset='translate(88 0) scale(-1 1)' if i==seam else ''
            markup.append(f'<path transform="{offset}" d="M92 -11L73 18L79 19L64 37L74 43L68 52L87 79 M76 21L61 14M73 44L79 34" stroke="#7a1428" fill="none" stroke-width="5"/>')
            markup.append(f'<path transform="{offset}" d="M89 -4L74 18L81 19L65 37L75 43L70 52L90 79" fill="none" stroke="#d94954" stroke-width="1.75"/>')
        markup.append(f'<use xlink:href="#g{i}" y="2.4" x="1" stroke="#{hi}" fill="none" opacity=".77" stroke-width="2.8"/><use xlink:href="#g{i}" y="-3" x="-1" stroke="#{base}" fill="none" opacity=".91" stroke-width="3.9"/></g>')
        if name=='Frost' and glyphs is ENGLISH:
            markup.append('<path d="M37 70L39 86L42 68ZM69 70L71 89L75 71ZM17 41L18 57L21 41Z" fill="#6c85ac"/>')
        elif name=='Frost':
            markup.append('<path d="M32 47L36 68L40 46M48 45L51 59L55 41" fill="#6d83ac"/>')
        markup.append('</g>')
        x+=w+8
    head=f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="{x+3}" height="120" viewBox="0 0 {x+3} 120">'
    destination.write_text('\n'.join([head,*markup,'</svg>']),encoding='utf8')

def pack(source, name):
    root=ET.parse(source).getroot()
    rgba=Image.open(io.BytesIO(resvg_py.svg_to_bytes(svg_string=source.read_text('utf8')))).convert('RGBA')
    raw=zstandard.ZstdCompressor(level=16).compress(rgba.tobytes())
    packed=base64.b64encode(raw).decode('ascii')
    assert len(packed)<190000
    rows=[f'\t\t{{"{g.get("id")}",{g.get("data-left")},{g.get("data-width")}}},' for g in root if g.get('data-left')]
    (OUT/(name+'WordmarkData.luau')).write_text('\n'.join(['-- assets/ui/'+source.name,'return {',f'\tSize = Vector2.new({rgba.width},{rgba.height}),','\tGlyphs = {',*rows,'\t},',f'\tPixels = "{packed}",','}','']),encoding='ascii')
    print(rgba.size,len(packed))

if __name__ == '__main__':
    world = MASTER.with_name("WorldriftWordmark.svg")
    if '--draw' in sys.argv:
        draw(GLYPHS, ACCENTS, MASTER, 6)
        draw(ENGLISH, CUTS, world, 5)
    pack(MASTER, 'Rift')
    pack(world, 'Worldrift')
