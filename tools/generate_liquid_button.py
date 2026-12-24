"""Generate one-piece translucent button skins for three UI aspect ratios."""
from pathlib import Path
import math

from PIL import Image, ImageDraw

FRAMES = 32
SCALE = 2
ROOT = Path(__file__).resolve().parents[1] / "assets" / "ui" / "liquid_button_frames"
SIZES = {
    # W, H, inset; these aspect ratios match menu buttons, hero cards and icons.
    "wide": (512, 128, 32),
    "card": (512, 272, 32),
    "square": (256, 256, 32),
}


def rounded_rect(progress, width, height, radius):
    sx, sy = max(1, width - 2 * radius), max(1, height - 2 * radius)
    arc = math.pi * radius / 2
    total = 2 * (sx + sy) + 4 * arc
    d = (progress % 1) * total
    if d < sx:
        return radius + d, 0
    d -= sx
    if d < arc:
        a = -math.pi / 2 + d / radius
        return width - radius + math.cos(a) * radius, radius + math.sin(a) * radius
    d -= arc
    if d < sy:
        return width, radius + d
    d -= sy
    if d < arc:
        a = d / radius
        return width - radius + math.cos(a) * radius, height - radius + math.sin(a) * radius
    d -= arc
    if d < sx:
        return width - radius - d, height
    d -= sx
    if d < arc:
        a = math.pi / 2 + d / radius
        return radius + math.cos(a) * radius, height - radius + math.sin(a) * radius
    d -= arc
    if d < sy:
        return 0, height - radius - d
    d -= sy
    a = math.pi + d / radius
    return radius + math.cos(a) * radius, radius + math.sin(a) * radius


def build_frames(name, width, height, inset):
    scale_to_wide = 1.0  # keep all silhouettes inside their transparent margins
    radius = max(12, min(width, height) * 0.14)
    output = []

    def contour(frame, samples=1200):
        w, h = width - 2 * inset, height - 2 * inset
        r = min(radius, w * 0.2, h * 0.32)
        points = []
        phase = 2 * math.pi * frame / FRAMES
        for i in range(samples):
            t = i / samples
            x, y = rounded_rect(t, w, h, r)
            # Two slow travelling swells define the edge. Higher harmonics are
            # smaller so the crest stays organic rather than becoming beads.
            displacement = scale_to_wide * (
                14.0 * math.sin(2 * math.pi * 2 * t - phase + 0.4)
                + 7.0 * math.sin(2 * math.pi * 3 * t + phase + 1.1)
                + 3.5 * math.sin(2 * math.pi * 5 * t - phase + 2.0)
                + 1.5 * math.sin(2 * math.pi * 9 * t + phase + 0.7)
            )
            x1, y1 = rounded_rect(t - 0.0001, w, h, r)
            x2, y2 = rounded_rect(t + 0.0001, w, h, r)
            tx, ty = x2 - x1, y2 - y1
            length = max(1, math.hypot(tx, ty))
            nx, ny = ty / length, -tx / length
            points.append(((x + inset + nx * displacement) * SCALE,
                           (y + inset + ny * displacement) * SCALE))
        return points

    for frame in range(FRAMES):
        mask = Image.new("L", (width * SCALE, height * SCALE), 0)
        ImageDraw.Draw(mask).polygon(contour(frame), fill=94)
        tile = Image.new("RGBA", mask.size, (255, 255, 255, 0))
        tile.putalpha(mask)
        tile = tile.resize((width, height), Image.Resampling.LANCZOS)
        path = ROOT / name / f"{name}_liquid_{frame:02d}.png"
        path.parent.mkdir(parents=True, exist_ok=True)
        tile.save(path, optimize=True)
        output.append(path)
    return output


if __name__ == "__main__":
    all_paths = []
    for variant, (width, height, inset) in SIZES.items():
        all_paths.extend(build_frames(variant, width, height, inset))
    for path in all_paths:
        print(path)
