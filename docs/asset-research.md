# Asset research — environment and UI

Research is advisory. No scene scripts or place file were changed. In-game suitability reflects Roblox runtime constraints; 3D assets from Blender may need retopology, texture uploads, and format conversion.

## Recommended / ready or low-friction

| Need | Candidate, license, quality | Roblox fit / next action |
|---|---|---|
| Starry night sky | [Qwantani Night (Pure Sky), Poly Haven](https://polyhaven.com/a/qwantani_night_puresky), CC0. Clear, low-contrast Milky Way night HDRI; source offers 1K–24K and 8K tonemapped JPG (30.31 MB). | Best match. Project already contains panorama and six 1024px cubemap JPGs; uploaded face IDs are in `assets/textures/sky/SOURCES.md`. Keep for `Lighting.Sky`; test brighter exposure in Studio. |
| Alternate night sky | [Kloppenheim 02, Poly Haven](https://polyhaven.com/a/kloppenheim_02), CC0. Higher-contrast stars and moon halo, up to 24K. 7 MB tonemapped JPG already in `assets/textures/sky`. | Reference only, not a six-face Roblox skybox. Independent scene reviewer prefers Qwantani for the current lobby. |
| Glass crystal currency | [OpenGameArt glass alpha](https://opengameart.org/content/glass), CC0; custom `assets/textures/crystals/irregular_glass_shard.png` drawn from the user's sketch. | Uploaded UI asset `rbxassetid://73451355211479` is already used as the crystal icon. It is a flat graphic, not PBR glass. Keep the irregular contour; add transparent highlights only if needed. |
| Firefly / sparkle sprite | [Particle textures, OpenGameArt](https://opengameart.org/content/particle-textures), CC0. 64×64 PNGs, about 1.4–4.1 KB, deliberately low resolution. | Could be a tiny `ParticleEmitter` sprite; inspect and recolor first. It is a sparkle atlas, not realistic fireflies; built-in sparkles can remain placeholder. |

## Downloaded 1K PBR maps (CC0)

| Need | Candidate, license, quality | Roblox fit / recommendation |
|---|---|---|
| Sakura trunk | [Bark 002, ambientCG](https://ambientcg.com/view?id=Bark002), CC0. Downloaded 1K JPG maps (1024²); source archive ~9 MB. Color preview has grey-brown vertical ridges. | `Color + NormalGL + Roughness` can go on UV-mapped trunk/branch `MeshPart`s through `SurfaceAppearance`. Tint Color in Studio. Reviewer confirms good for close trunk; unwrap branches separately and inspect seams. Not applied to scene yet. |
| Sakura blooms / foliage | [Sakura / Cherry Blossom Tree, Creator Store](https://create.roblox.com/store/asset/8037312140/Sakura-Cherry-Blossom-Tree), Roblox-hosted model; Roblox Creator Store terms apply, not CC0. | Possible fast visual reference, but not cleared for direct use here. Inspect descendants/scripts, mesh cost, and textures in Studio first. Final scene should use an original curved trunk and clustered blossom canopy. Avoid the low-poly GLB candidate whose license was unclear. |
| Small terrain meshes / path | [Grass 001](https://ambientcg.com/view?id=Grass001), CC0, downloaded 1K JPG maps (1024²; archive ~10 MB), dense short green grass. [Ground 014](https://ambientcg.com/view?id=Ground014), CC0, downloaded 1K JPG maps (1024²; archive ~9 MB), photogrammetry gravel/pebbles. Previews checked. | Use Color + NormalGL + Roughness only on small UV-mapped hill/shore/path `MeshPart`s via `SurfaceAppearance`. Reviewer: Grass001 repeats quickly at 1K, reserve for small tinted patches; Ground014 is gravel for bank/path, not hill base. |
| Distant rocky mountains | [Mountainside, Poly Haven](https://polyhaven.com/a/mountainside), CC0. Photogrammetry cliff, 10.5 m tall, 288K triangles, 1K–8K maps, glTF/FBX/Blend/USD; 1K Blend about 11.2 MB. | High detail, too heavy for distant Roblox silhouettes without reduction. Use as reference or build low-poly/terrain silhouettes; import only after decimating and checking texture memory. |
| River / pond | [Pond HDRI, Poly Haven](https://polyhaven.com/a/pond), CC0, 16K HDRI and 8K JPG 7.77 MB; daytime reflections. [Xiequ Yuan](https://polyhaven.com/a/xiequ_yuan), CC0, daytime Chinese garden pond. | Lighting/composition references, not water textures. For Roblox, use Terrain water or a light translucent surface with ripples; tint blue-violet at night. No third-party water map recommended. |
| Original fighter / armor | Use an original Roblox R15 silhouette and bespoke armor, optionally created with Studio's original character tools. | Avoid anime character models or recognizable branded armor. Keep appearance and skill presentation original rather than copying signature costumes/marks. No external character model cleared. |

## Verification and next steps

- Independent reviews: Qwantani cubemap is the best current sky; Kloppenheim/Pond are reference-only; shard matches the sketch but is a flat PNG. Bark002 fits UV trunk/branch meshes, Grass001 only small varied patches, and Ground014 a gravel bank/path. Maps are downloaded, not integrated into the running scene.
- [ambientCG CC0 license](https://docs.ambientcg.com/license/) permits commercial use and redistribution. [Poly Haven license](https://polyhaven.com/license) is CC0. OpenGameArt pages above mark the listed assets CC0.
- [Roblox Creator Store](https://en.help.roblox.com/hc/en-us/articles/206580683-The-Creator-Store) is Roblox's asset library; still inspect model scripts and quality before insertion.
- Terrain limitation: Roblox Terrain does not accept these images as direct PBR maps. Keep broad terrain on Roblox materials/material variants; use maps on small UV-mapped MeshParts or as color references. `SurfaceAppearance` supports ColorMap, NormalMap (NormalGL), RoughnessMap; AO/Displacement are not exposed slots. Only JPG maps are retained, not source archives or Blender/USD bundles.
- Suggested integration: UV-mapped MeshPart overlays for close trunk/branches and a small gravel shore; apply Color + NormalGL + Roughness, tint for moonlight, then inspect tiling/seams and texture memory in Studio. Keep large hills as Terrain. No scene scripts were changed.
