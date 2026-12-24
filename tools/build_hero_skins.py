"""Generate editable hero silhouettes. Use --draw only to rebuild the vector masters."""
import base64, random, sys, io
from pathlib import Path
import zstandard, resvg_py
from PIL import Image
root=Path(__file__).resolve().parents[1]
folder=root/"assets/ui/heroes"
folder.mkdir(parents=True,exist_ok=True)
themes={
"undead_king":"ice 112d47 060f23 245887 65c4ee dffaff",
"mahoraga":"wheel 322839 150f20 886039 e2ac5c fff1c7",
"iron_warden":"steel 253145 0b1220 485a77 9eafc5 ffd17d",
"lotus_healer":"lotus 123c3c 081722 276152 69cea6 ffb3cd",
"ash_hunter":"ash 39242a 140f19 643331 d66b39 ffc17a",
"storm_duelist":"bolt 202d51 0c0e27 4856a1 77b7ff ebfcff",
"void_binder":"void 302052 110e24 563588 ad86fa e3ceff",
"soul_reaper":"hook 1e293c 0b101e 30506c 48dccd c5fff2",
"pale_wanderer":"fang 411e34 170c1a 76223b e35170 ffc9c1"}
def draw(hero,theme):
    kind,top,bottom,d,m,h=theme.split()
    rng=random.Random(hero)
    s=['<svg xmlns="http://www.w3.org/2000/svg" width="384" height="384" viewBox="0 0 384 384">',
       f'<defs><linearGradient id="stone" x2=".28" y2="1"><stop stop-color="#{top}"/><stop offset="1" stop-color="#{bottom}"/></linearGradient></defs>',
       '<path fill="url(#stone)" d="M37 20H347L364 37V347L347 364H37L20 347V37Z"/>']
    def path(shape,c,opacity=1):
        s.append(f'<path d="{shape}" fill="#{c}" opacity="{opacity}"/>')
    def start(x,y,angle,scale=1):
        s.append(f'<g transform="translate({x} {y}) rotate({angle}) scale({scale})">')
    def gem(x,y,r):
        start(x,y,0,r)
        path("M-1 0L0 -1 1 0 0 1Z",h)
        path("M-1 0L0 .26 1 0 0 1Z",m)
        s.append('</g>')
    def shard(x,y,a,k):
        start(x,y,a,k)
        path("M-6 2L-5 -12 1 -26 6 -10 4 3Z",d)
        path("M-6 2L-5 -12 1 -26 0 -9Z",m)
        path("M-5 -12L1 -26 0 -9Z",h)
        path("M1 -26L6 -10 0 -9Z",m,.75)
        path("M-6 2L0 -9 6 -10 1 -8Z",h,.9)
        s.append('</g>')
    for side in range(4):
        start(*[(0,0),(384,0),(384,384),(0,384)][side],side*90)
        s.append('<g id="edge'+str(side)+'">')
        n={"ice":35,"steel":9,"wheel":15,"void":17,"ash":23,"lotus":16,"bolt":11,"hook":14,"fang":16}[kind]
        for j in range(n):
            x=29+326*j/n
            start(round(x,2),21,0)
            s.append(f'<g transform="scale({326/n/20:.3f} 1)">')
            a=rng.randint(2,8)
            if kind=="ice":
                path(f"M-1 2L0 -2 6 -{a} 13 -3 21 -4 21 2 9 4Z",d)
                path(f"M0 -2L6 -{a} 13 -3 9 2Z",m,.76)
                path(f"M0 -2L6 -{a} 9 -4Z",h)
                path("M12 -3L21 -4 16 1Z",m,.65)
                if j%11 in (2,3,4,8) or rng.random()<.18:
                    shard(11,0,rng.randint(-46,46),round(rng.uniform(.25,.72 if side==2 else .59),2))
                    shard(5,1,rng.randint(-40,40),round(rng.uniform(.19,.42),2))
            elif kind=="wheel":
                path("M-1 2L2 -3 7 -3 8 -7 14 -7 15 -2 21 -2 20 2 9 5Z",d)
                path("M0 0L5 -3 19 -1 10 3Z",h)
                path("M8 -7H14L12 -2 9 -1Z",m)
            elif kind=="steel":
                path("M0 3V-2H3V-5H17V-2H20V3H15L14 5H6L5 3Z",d)
                path("M3 -5H17L15 -2H5Z M0 3L5 0H15L20 3Z",m)
                gem(10,0,1.9)
            elif kind=="lotus":
                path("M-2 2Q5 -10 22 -3Q13 7 -2 2Z",d)
                path("M-2 2Q5 -10 22 -3Q12 -4 -2 2Z",m)
                if j%3==1: gem(6,-3,2.4)
            elif kind=="bolt":
                path("M-2 3L9 -7 8 -2 24 -5 10 4 11 0Z",d)
                path("M-1 2L12 -5 9 -1 21 -4 7 2 9 -2Z",m)
                path("M-1 2L12 -5 8 -1Z",h)
            elif kind=="void":
                path(f"M0 0L7 -{a} 17 -3 20 1 8 4Z",d)
                path(f"M0 0L7 -{a} 11 -1Z",m)
                gem(16,-a-2,1.6)
            elif kind=="hook":
                path("M-1 2Q10 -15 20 0L22 4Q10 -3 6 6L10 -2Z",d)
                path("M1 0Q12 -10 18 -2Q10 -6 6 6L9 -2Z",m)
                path("M6 6Q10 -5 16 -3Q10 -2 6 6Z",h)
            elif kind=="fang":
                path("M0 -3Q10 1 20 -3L16 2 10 7 4 2Z",d)
                path("M0 -3L9 -1 10 7 7 1Z",m)
                if j%2: gem(10,-4,2)
            else:
                path(f"M-1 2L2 -{a} 12 -3 18 -{a} 21 2 11 4Z",d)
                path(f"M1 2L9 -2 10 -{a} 17 -3 11 0 10 1Z",m)
                gem(13,-a,1.5)
            s.append('</g></g>')
        s.append('</g>')
        start(27,27,-45)
        if kind=="ice":
            for angle,k in [(-78,1.27),(78,1.19),(-51,.95),(53,.91),(-24,1.03),(26,.87),(0,1.27)]:
                shard(0,0,angle,k)
            gem(0,0,7)
        elif kind=="wheel":
            for a in range(0,360,45):
                start(0,0,a)
                path("M-2 -9L-3 -18 0 -23 3 -18 2 -9Z",m)
                gem(0,-18,2.5)
                s.append('</g>')
            s.append(f'<circle r="13" fill="#{bottom}" stroke="#{m}" stroke-width="3"/><circle r="9" fill="#{d}" stroke="#{h}"/>')
            gem(0,0,6)
        elif kind=="lotus":
            for a in [-72,72,-39,39,0]:
                start(0,4,a)
                path("M0 0Q-13 -8 0 -25Q13 -8 0 0",h if abs(a)<50 else m)
                path("M0 0Q-13 -8 0 -25Z",d,.58)
                s.append('</g>')
            gem(0,4,5)
        elif kind=="steel":
            path("M-26 8L-11 -10H11L26 8H16L8 4 0 12 -8 4 -16 8Z",d)
            path("M-26 8L-11 -10H11L26 8 9 -6H-9Z",m)
            for x in [-12,0,12]: gem(x,1,4 if x==0 else 2)
        elif kind=="fang":
            path("M-27 9L-22 -13 -14 0 -7 -8 0 -25 7 -8 14 0 22 -13 27 9 13 4 0 12 -13 4Z",d)
            path("M-22 -13L-12 5 -19 0Z M22 -13L12 5 19 0Z M0 -25L-7 1 0 9Z",m)
            gem(0,0,5)
        elif kind=="hook":
            for scale in [-1,1]:
                s.append(f'<g transform="scale({scale} 1)">')
                path("M0 6Q-20 1 -16 -22Q-27 -6 -20 11L-15 4Q-9 10 0 6",m)
                path("M-16 -22Q-27 -6 -20 11Q-24 -6 -16 -22",h)
                s.append('</g>')
            shard(0,6,0,.83)
        elif kind=="bolt":
            path("M-25 8L3 -21 -1 -6 22 -18 -3 12 1 -2Z",m)
            path("M-25 8L3 -21 -7 -4 22 -18 -3 12 8 -7Z",h)
        elif kind=="void":
            for x,y,r in [(0,0,10),(-16,1,5),(16,1,5),(0,-18,4)]: gem(x,y,r)
            path("M-6 0L0 -7 6 0 0 7Z",bottom)
        else:
            for a in [-65,-36,0,38,70]: shard(0,3,a,rng.uniform(.52,1.02))
            path("M-13 3L-2 -10 2 -6 13 -3 2 8Z",bottom)
            gem(0,0,4)
        s.append('</g></g>')
    return '\n'.join(s+['</svg>'])
def resize(im,w,h,k):
    blocks=Image.new("RGBA",(w,h))
    for j in range(3):
        for i in range(3):
            x=[0,k,w-k,w]
            y=[0,k,h-k,h]
            src=[0,56,328,384]
            tile=im.crop((src[i],src[j],src[i+1],src[j+1]))
            blocks.paste(tile.resize((x[i+1]-x[i],y[j+1]-y[j]),Image.Resampling.LANCZOS),(x[i],y[j]))
    return blocks
sheet=Image.new("RGB",(960,810),"#090714")
for index,(hero,theme) in enumerate(themes.items()):
    master=folder/(hero+".svg")
    if "--draw" in sys.argv: master.write_text(draw(hero,theme))
    im=Image.open(io.BytesIO(resvg_py.svg_to_bytes(svg_string=master.read_text()))).convert("RGBA")
    assert im.size==(384,384)
    full=resize(im,310,204,44)
    small=resize(im,202,45,17)
    for pic,dx,dy in [(full,5,0),(small,59,211)]:
        sheet.paste(pic,(index%3*320+dx,index//3*270+dy),pic)
    pixels=base64.b64encode(zstandard.ZstdCompressor(level=10).compress(im.tobytes())).decode()
    _,top,bottom,d,m,h=theme.split()
    assert len(pixels)<190000
    (root/"src/client"/("Skin_"+hero+".luau")).write_text(f'return {{Base=Color3.fromHex("{top}"),Light=Color3.fromHex("{h}"),Accent=Color3.fromHex("{m}"),Pixels="{pixels}"}}')
sheet.save(root/"qa/runtime/HeroSkinStudy.png")
