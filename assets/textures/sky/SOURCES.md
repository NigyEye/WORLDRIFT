# Sky texture source

## `qwantani_night_puresky.jpg` and `qwantani_night_puresky_faces/`

- Source: [Qwantani Night (Pure Sky) — Poly Haven](https://polyhaven.com/a/qwantani_night_puresky)
- License: CC0 / public domain. [Poly Haven license](https://polyhaven.com/license)
- Direct source: [Tonemapped panorama JPG](https://dl.polyhaven.org/file/ph-assets/HDRIs/extra/Tonemapped%20JPG/qwantani_night_puresky.jpg)
- `tools/prepare_skybox.py` converts the panorama to six 1024 px cubemap faces and applies a restrained indigo night grade.
- Uploaded Roblox assets assigned in `src/client/LobbyScene.luau`:
  - Back: `rbxassetid://134076997963945`
  - Down: `rbxassetid://139016716083294`
  - Front: `rbxassetid://135655282106930`
  - Left: `rbxassetid://83693416031348`
  - Right: `rbxassetid://133739366510553`
  - Up: `rbxassetid://127351436598664`

## `kloppenheim_02_tonemapped.jpg` (unused reference)

- Source: [Kloppenheim 02 — Poly Haven](https://polyhaven.com/a/kloppenheim_02)
- License: CC0 / public domain. [Poly Haven license](https://polyhaven.com/license)
- Direct download: [Tonemapped JPG panorama](https://dl.polyhaven.org/file/ph-assets/HDRIs/extra/Tonemapped%20JPG/kloppenheim_02.jpg)
- Kept as an alternate lighting reference. The panorama is not used by the game.

Regenerate the six faces with `py tools/prepare_skybox.py assets/textures/sky/qwantani_night_puresky.jpg assets/textures/sky/qwantani_night_puresky_faces --size 1024` if you edit the panorama or grading.

`python tools/prepare_local_lobby_sky.py` packs 256 px faces from those same files for the local fallback. It mirrors the two side faces to align their boundaries in Studio. The existing remote IDs still reference the original uploads.
