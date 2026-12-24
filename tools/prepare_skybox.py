"""Convert a CC0 equirectangular panorama into Roblox's six skybox faces."""
from __future__ import annotations

import argparse
from pathlib import Path

import numpy as np
from PIL import Image


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("panorama", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--size", type=int, default=1024)
    args = parser.parse_args()

    source = Image.open(args.panorama).convert("RGB")
    width = args.size * 4
    height = args.size * 2
    source.thumbnail((width, height), Image.Resampling.LANCZOS)
    source = source.resize((width, height), Image.Resampling.LANCZOS)
    pixels = np.asarray(source)

    axis = (np.arange(args.size, dtype=np.float32) + 0.5) * (2 / args.size) - 1
    u, v = np.meshgrid(axis, -axis)
    faces = {
        # Directions are oriented for Roblox Skybox* properties.
        "SkyboxRt": (np.ones_like(u), v, -u),
        "SkyboxLf": (-np.ones_like(u), v, u),
        "SkyboxUp": (u, np.ones_like(u), v),
        "SkyboxDn": (u, -np.ones_like(u), -v),
        "SkyboxFt": (u, v, -np.ones_like(u)),
        "SkyboxBk": (-u, v, np.ones_like(u)),
    }
    args.output.mkdir(parents=True, exist_ok=True)
    for name, (x, y, z) in faces.items():
        norm = np.sqrt(x * x + y * y + z * z)
        x, y, z = x / norm, y / norm, z / norm
        longitude = np.arctan2(z, x)
        latitude = np.arcsin(np.clip(y, -1, 1))
        px = (longitude / (2 * np.pi) + 0.5) * width
        py = (0.5 - latitude / np.pi) * height
        # Wrap horizontally at the panorama seam; clamp only at the poles.
        px %= width
        py = np.clip(py, 0, height - 1)
        x0 = np.floor(px).astype(np.int32)
        y0 = np.floor(py).astype(np.int32)
        x1 = (x0 + 1) % width
        y1 = np.minimum(y0 + 1, height - 1)
        fx = (px - x0)[..., None]
        fy = (py - y0)[..., None]
        top = pixels[y0, x0] * (1 - fx) + pixels[y0, x1] * fx
        bottom = pixels[y1, x0] * (1 - fx) + pixels[y1, x1] * fx
        face = np.clip(top * (1 - fy) + bottom * fy, 0, 255).astype(np.uint8)
        # The source is a photographic HDRI tonemap. Darken its light-polluted
        # midtones and shift it toward indigo so the lobby reads as illuminated
        # night rather than grey dusk while retaining bright stars and Milky Way.
        linear = face.astype(np.float32) / 255.0
        linear = np.where(linear <= 0.04045, linear / 12.92, ((linear + 0.055) / 1.055) ** 2.4)
        linear = np.clip(linear ** 1.32 * np.array([0.72, 0.70, 1.10], dtype=np.float32), 0, 1)
        srgb = np.where(linear <= 0.0031308, linear * 12.92, 1.055 * np.power(linear, 1 / 2.4) - 0.055)
        face = np.clip(srgb * 255, 0, 255).astype(np.uint8)
        Image.fromarray(face, "RGB").save(args.output / f"{name}.jpg", quality=95, subsampling=0)


if __name__ == "__main__":
    main()
