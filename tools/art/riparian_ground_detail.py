"""Layer local CC0 soil detail on the existing baked bank albedo."""

from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter


ROOT = Path(__file__).resolve().parents[2] / "assets/textures/scene/ground"


def source_grain(name):
    with Image.open(ROOT / name / f"{name}_1K-JPG_Color.jpg") as image:
        luminance = image.convert("L").resize((384, 384), Image.Resampling.LANCZOS)
        broad = luminance.filter(ImageFilter.GaussianBlur(radius=30))
    return np.clip(np.asarray(luminance, dtype=np.float32) / np.maximum(np.asarray(broad), 20), 0.48, 1.55)


def world_uv(positions, uv, triangles, size):
    """Interpolate world X/Z in the valid pixels of the existing atlas."""
    pixels = uv * size - 0.5
    result = np.full((size, size, 2), np.nan, dtype=np.float32)
    for triangle in triangles:
        a, b, c = pixels[triangle]
        ab, ac = b - a, c - a
        det = ab[0] * ac[1] - ab[1] * ac[0]
        if abs(det) < 1e-8:
            continue
        x0, y0 = np.clip(np.floor(np.min([a, b, c], axis=0)).astype(int), 0, size - 1)
        x1, y1 = np.clip(np.ceil(np.max([a, b, c], axis=0)).astype(int), 0, size - 1)
        x, y = np.meshgrid(np.arange(x0, x1 + 1) - a[0], np.arange(y0, y1 + 1) - a[1])
        u = (x * ac[1] - y * ac[0]) / det
        v = (ab[0] * y - ab[1] * x) / det
        inside = (u >= -1e-6) & (v >= -1e-6) & (u + v <= 1 + 1e-6)
        p, q, r = positions[triangle][:, [0, 2]]
        result[y0:y1 + 1, x0:x1 + 1][inside] = p + u[inside, None] * (q - p) + v[inside, None] * (r - p)
    return result


def detail_color(pixels, positions, uv, triangles, grain_maps):
    size = int((len(pixels) / 4) ** 0.5)
    image = np.frombuffer(pixels, dtype=np.uint8).reshape(size, size, 4).copy()
    coordinates = world_uv(positions, uv, triangles, size)
    valid = np.isfinite(coordinates[..., 0])
    coords = coordinates[valid]
    color = image[valid, :3].astype(np.float32)
    grassness = np.clip((color[:, 1] - color[:, 0] + 4) / 23, 0, 1)
    grains = []
    for grain, tile_size in zip(grain_maps, (8.5, 6), strict=True):
        x, z = (np.mod(coords / tile_size, 1) * grain.shape[0]).astype(int).T
        grains.append(grain[z, x])
    variation = grains[0] * grassness + grains[1] * (1 - grassness)
    scale = np.full((size, size), np.nan, dtype=np.float32)
    scale[valid] = 1 + (variation - 1) * 0.72
    # Continue the modulation a few texels through the bake's island padding.
    for _ in range(3):
        padded = np.pad(scale, 1, constant_values=np.nan)
        original_missing = ~np.isfinite(scale)
        for neighbour in (padded[:-2, 1:-1], padded[2:, 1:-1], padded[1:-1, :-2], padded[1:-1, 2:]):
            mask = original_missing & ~np.isfinite(scale) & np.isfinite(neighbour)
            scale[mask] = neighbour[mask]
    image[..., :3] = np.clip(image[..., :3] * np.nan_to_num(scale, nan=1)[..., None], 0, 255).astype(np.uint8)
    return image.tobytes(), {"covered_texels": int(valid.sum()), "detail_stddev": float(np.std(scale[valid]))}
