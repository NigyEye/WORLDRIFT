"""Original brass inlays for the six etched symbols. Coordinates in 64ths."""
from pathlib import Path
from random import Random
import re

ROOT = Path(__file__).resolve().parents[2] / "assets/ui/menu-icons"
PALETTES = {
    # peak, light, body, shade, reflection, cavity, gem
    "heroes":    "ffe2ae e7bd83 bc7544 583737 e0aa68 211923 86c8ac",
    "resonance":"e2efd2 b1d9b5 63a99c 25494e 9cbda3 0c2129 e6c986",
    "portal":    "ece0ff c0afd9 8d7cb4 483e68 b58c84 171527 eac580",
    "quests":    "ffe0ab e2ba83 b68154 68423c d18965 261625 d3594c",
    "release":   "ffdec7 e3a592 c67178 68405a e6b78a 261327 f0cc7f",
    "weekend":   "d9eae9 adc8ce 80a6ae 344c66 9a7182 162033 f4d198",
    "etch":      "fff0cf cab89c 817466 403844 987953 161323 ffd28d",
    "veil":      "e4edef c5d1d0 7997a5 394755 8da1a7 191c26 c2e0eb",
    "eclipse":   "f7dec3 e0b095 b06850 5e2930 a94a45 220d19 e4494e",
}


def sigil(name, weather):
    hi, light, metal, shadow, edge, dark, eye = ("#"+s for s in PALETTES[weather or name].split())
    red, fog = weather == "eclipse", weather == "veil"
    cast = "url(#bronze)"
    plate = "url(#age)"
    out = [f'<svg xmlns="http://www.w3.org/2000/svg" width="72" height="72" viewBox="0 0 64 64">',
           '<defs>',
           f'<linearGradient id="bronze" x1="0%" y1="0%" x2="46%" y2="100%"><stop stop-color="{hi}"/><stop offset=".37" stop-color="{light}"/><stop offset=".53" stop-color="{metal}"/><stop offset=".72" stop-color="{shadow}"/><stop offset="1" stop-color="{edge}"/></linearGradient>',
           f'<linearGradient id="age" x1="20%" y1="0%" x2="75%" y2="100%"><stop stop-color="{metal}"/><stop offset=".68" stop-color="{shadow}"/><stop offset="1" stop-color="{dark}"/></linearGradient>',
           '</defs>']

    def path(d, fill="none", stroke="none", w=1.5, op=1):
        out.append(f'<path d="{d}" fill="{fill}" stroke="{stroke}" stroke-width="{w}" stroke-linejoin="round" opacity="{op}"/>')

    def seam(d, c=hi, w=1.9, op=1):
        path(d, "none", c, w, op)

    def cut(d, width=2.3):
        seam(d, dark, width)
        out.append('<g transform="translate(.1 1.15)">')
        seam(d, hi, .75, .76)
        out.append('</g>')

    def gem(x,y,k):
        out.append(f'<g transform="translate({x} {y}) scale({k})">')
        path("M0 -7L5 0 0 7 -5 0Z", eye, dark, 2)
        path("M0 -6L-1 0 -4 0Z", hi)
        path("M-4 0L4 0 0 6Z", shadow,op=.66)
        out.append('</g>')

    if name == "heroes":
        # Stag crown. Deliberately missing the right tine and a cheek plate.
        path("M9 33Q8 16 24 12L27 8 31 12 38 11 47 16 51 24 54 28 54 39 58 47 47 44 47 49 43 48 43 54 36 58 35 37 29 37 28 58 16 52 17 45 7 47 10 39Z", plate, light, 2.4)
        path("M32 14L21 18 15 31 16 38 29 40 31 53 34 52 35 40 47 37 49 27 42 21Z", dark)
        path("M7 11L23 24 24 19 32 28 43 18 42 24 51 17 50 21 58 16 49 31 35 38 32 48 27 36 14 29Z", cast, light, 2.1)
        path("M17 31L28 35 27 40 18 35 M47 31L37 35 37 40 44 36Z", eye)
        path("M27 21L31 5 38 16 33 28Z", cast, light, 1.7)
        gem(32,18,1.04)
        seam("M10 15L17 23 25 27M31 7L30 15M20 43L19 49 26 52M40 43L40 50")
        cut("M13 26L18 24 17 21 21 21M45 37L41 40 42 42 38 45M22 56L23 49")
        if red:
            path("M37 18L47 10 51 5 50 14 43 20M25 14L18 12 13 6 16 16 25 21", edge, light, 1.25)
            path("M24 39L22 49 20 38 25 35Z", eye)
    elif name == "resonance":
        # Three seed lights above a broken arbour.
        path("M31 56Q30 49 21 47Q11 46 7 35L13 36 11 33Q22 34 28 41L25 32Q12 32 11 15L17 20 17 16 25 22 28 30 33 38 38 25 49 15 50 22 55 18Q53 31 40 34L36 42Q45 33 57 33L52 38 55 40Q49 48 39 47L34 56Z", cast, light, 2)
        seam("M32 52L32 21M28 34L17 22M37 35L47 24M34 47L48 39M27 46L15 40",dark,2.4)
        path("M22 19Q18 7 31 4Q27 8 28 13M37 7L42 11 40 18",plate,edge,1)
        gem(32,16,1.43)
        gem(8,29,.63)
        gem(56,28,.68)
        path("M25 52L32 57 41 51 37 57 32 60Z",light)
        cut("M17 46L20 43 19 39M49 32L44 29M22 18L21 24")
        seam("M30 46L29 37M38 43L51 36")
        if red:
            path("M29 47L21 55 13 57 24 51 20 50M35 44L42 52 53 55 45 55 47 59 37 53Z",edge,light,1.1)
            seam("M35 25L42 21M27 26L23 24",eye,2.8)
    elif name == "portal":
        # Two inclined broken bronze great circles.
        path("M27 8L34 4 38 9 44 10 48 16 52 17 54 25 49 26Q42 10 32 13Q17 14 16 32L9 35Q8 15 27 8Z",cast,light,1.9)
        path("M10 37L17 36Q21 55 36 50L46 44 46 39 55 33 52 44 49 44 50 48Q26 69 11 42Z",plate,light,2)
        seam("M15 31C17 16 28 8 39 13M22 48Q29 55 37 51",hi,1.7)
        out.append('<g transform="rotate(-27 32 32)">')
        seam("M6 38Q-3 21 33 22Q65 22 60 34L58 34Q53 45 27 43L20 41 18 43 10 41",dark,6)
        seam("M7 38Q-2 21 33 22Q65 22 60 34L58 34Q53 45 27 43L20 41 18 43 10 41",edge,3.8)
        seam("M9 38L17 40 21 39 34 41 46 39",hi,2)
        out.append('</g>')
        path("M36 15L41 25 35 36 26 46 28 37 24 30Z",dark,light,1.6)
        gem(32,31,1.3)
        cut("M25 8L26 13 22 14M42 54L41 49 37 48",2.5)
        if red:
            path("M26 30L36 12 33 28 39 26 27 49 31 32Z", eye)
            seam("M35 17L31 28",hi,1.3)
    elif name == "quests":
        path("M13 8L32 8 35 12 36 8 50 8Q56 8 55 18L50 20 48 34 45 32 44 39 49 47Q50 55 44 55L11 55Q4 54 6 44L11 42 15 24 11 26 14 21Q8 11 13 8Z",cast,light,2.4)
        path("M16 12L48 12Q44 21 45 24L39 26 42 29 38 44 30 42 27 45 12 42 18 19Z",plate)
        seam("M11 42L30 44M10 49L28 51M22 19L39 19M21 25L35 25M19 31L29 31",hi,2.6)
        seam("M50 10Q46 17 52 18M11 45Q8 52 15 54",dark,2)
        path("M39 39L31 58 40 54 43 59 48 43 51 53 56 50 49 39Z",edge,dark,1.9)
        path("M32 40L33 33 40 30 44 28 50 32 53 38 50 44 44 48 39 46 35 46Z",eye,light,2)
        gem(43,38,.85)
        cut("M19 10L22 15 19 19M28 55L29 51 32 49M43 13L41 20")
        if red:
            seam("M20 32L23 38 34 28M34 33L29 37",eye,3)
    elif name == "release":
        path("M6 17L14 17 16 19 22 18 32 25 47 17 55 18 57 27 54 30 57 34 56 51 42 51 32 56 22 52 6 52 8 36 5 32Z",plate,light,2.2)
        path("M10 13Q23 14 31 24L32 48Q23 41 11 44L13 29 10 24ZM33 24L53 14 52 28 49 30 53 33 53 44Q41 43 33 49Z",cast,light,1.5)
        seam("M15 27L27 32M14 34L27 38M49 26L37 31M47 34L38 38M32 22L32 52",dark,2.5)
        gem(32,14,1.25)
        cut("M11 38L15 42M48 13L46 20 42 23")
        if red:
            seam("M17 24L23 38M47 22L40 37",eye,3)
    else:
        path("M14 7L27 8 30 11 34 8 51 7 47 17 42 18 45 20 38 31 47 42 51 55 15 56 19 47 24 45 22 42 28 32 19 18 15 17Z",plate,light,2.6)
        path("M21 17L43 17Q39 25 32 29Q24 24 21 17M21 48L32 38 44 48Z",cast,hi,1.6)
        seam("M8 16L12 39M56 18L53 34M52 39L51 46",edge,2.6)
        gem(32,32,1.25)
        cut("M23 7L27 12 26 16M38 54L42 50")
        if red:
            path("M25 21L39 20 32 28 34 39 31 43 30 28Z",eye)
    # Restrict scoring, pits and the oxidised tide line to solid relief.
    mask = ''.join('<path d="'+d+'"/>' for d in re.findall(
        r'<path d="([^"]+)" fill="(?!none)', ''.join(out)) if len(d)>60 and "-" not in d)
    out[1] += '<clipPath id="worn">'+mask+'</clipPath>'
    out.append('<g clip-path="url(#worn)">')
    rand=Random(170+list(PALETTES).index(name))
    for _ in range(13):
        x,y=rand.randrange(8,56),rand.randrange(8,56)
        radius=rand.randrange(2,7)
        path(f"M{x} {y}l{radius} -4 -1 4 2 2 -4 3 -5 -1z", dark if red else "#28444b", op=.16)
    for i in range(28):
        x,y=rand.randrange(6,56),rand.randrange(6,56)
        seam(f"M{x} {y}l{rand.randrange(1,7)} {-rand.randrange(1,4)}",
             dark if i%3 else hi,rand.choice([.77,1.08,1.55]),.6 if i%3 else .79)
    if weather=="etch":
        # Old gold exposed only along the next fracture in each casting.
        trace = {
            "heroes":"M11 22L20 26 20 34 31 42 39 36 45 37 53 24",
            "resonance":"M7 40L23 34 28 40 33 32 38 29 48 30 55 18",
            "portal":"M10 40L19 37 21 29 30 31 36 22 49 17 51 9",
            "quests":"M7 15L17 19 24 31 21 39 31 46 39 44 43 50 55 51",
            "release":"M7 34L14 36 23 30 27 35 33 32 39 39 47 31 57 29",
            "weekend":"M17 7L24 15 26 26 32 31 39 41 36 46 43 53",
        }[name]
        seam(trace,dark,5.5,.9)
        seam(trace,"#ab6e41",3.5,.88)
        seam(trace,"#ffe7bc",1.3,1)
    out.append('</g>')
    if fog:
        seam("M8 46L20 43M35 20L47 17 53 18",hi,1.55,.68)
    out.append("</svg>")
    return "\n".join(out)+"\n"


if __name__ == "__main__":
    for key in list(PALETTES)[:6]:
        for mood in ("","veil","eclipse","etch"):
            path = ROOT / (key+("-"+mood if mood else "")+".svg")
            path.write_text(sigil(key,mood), encoding="utf-8", newline="\n")
