"""Pack the existing CC0 lobby cubemap into client-side fallback textures."""
import base64
from pathlib import Path
import subprocess

from PIL import Image


ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "assets/textures/sky/qwantani_night_puresky_faces"
OUTPUT = ROOT / "src/client/LocalLobbySkyData"
SIZE = 512
FACES = ("Bk", "Dn", "Ft", "Lf", "Rt", "Up")


def main():
    OUTPUT.mkdir(exist_ok=True)
    for face in FACES:
        texture = SOURCE / f"Skybox{face}.jpg"
        with Image.open(texture) as image:
            face_image = image.convert("RGB").resize((SIZE, SIZE), Image.Resampling.LANCZOS)
            # The original export mirrored the two side faces: their outer
            # panorama edges faced the front instead of the adjacent edges.
            if face in ("Lf", "Rt"):
                face_image = face_image.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
            rgb = face_image.tobytes()
        compressed = subprocess.run(
            ["node", "-e", "const fs=require('node:fs');const z=require('node:zlib');"
             "process.stdout.write(z.zstdCompressSync(fs.readFileSync(0)));"],
            input=rgb, capture_output=True, check=True,
        ).stdout
        encoded = base64.b64encode(compressed).decode("ascii")
        parts = []
        for i in range(0, len(encoded), 150000):
            key = f"{face}_{i//150000}"
            (OUTPUT / f"{key}.luau").write_text(f'return "{encoded[i:i+150000]}"', encoding="ascii")
            parts.append(f'require(script.Parent:WaitForChild("{key}"))')
        (OUTPUT / f"{face}.luau").write_text("return table.concat({" + ",".join(parts) + "})", encoding="ascii")
        print(f"{face}: {len(compressed)} bytes")
    (OUTPUT / "Size.luau").write_text(f"return {SIZE}\n", encoding="ascii")


if __name__ == "__main__":
    main()

