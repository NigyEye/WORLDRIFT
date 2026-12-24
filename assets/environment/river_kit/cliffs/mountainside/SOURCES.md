# Mountainside — distant-cliff source record

Staged source only: this is not a Roblox/Studio import and does not replace a
production environment asset.

- Asset: <https://polyhaven.com/a/mountainside>
- License: [Poly Haven CC0](https://polyhaven.com/license)
- Official 1K Blend: <https://dl.polyhaven.org/file/ph-assets/Models/blend/1k/mountainside/mountainside_1k.blend>
- Official asset metadata: 10.5 m tall, 288k triangles for the original asset, 1K
  texture density 0.8 px/cm. Credits: Dario Barresi (photography), Rico Cilliers
  (processing).

## Downloaded originals

| File | Bytes | SHA-256 |
|---|---:|---|
| `mountainside_1k.blend` | 11,210,941 | `b9a590b9e7d8cd258f19817836c78e236960550d25ec40c4a91edb730e57116d` |
| `mountainside_diff_1k.jpg` | 942,046 | `e4613465418060de6b5f536820d04e0e945a88d87168f3fa4ce9da662ebc1696` |
| `mountainside_nor_gl_1k.jpg` | 1,240,239 | `1eec8a8f32a2e61fb3ca431ddb1f364ea49cfead59369da3e7466cf7ddcb49e9` |
| `mountainside_rough_1k.jpg` | 479,644 | `297c220af857bb7c429dc2218cc664c8c11078a53ebf5065461843bd56c32d58` |
| `mountainside_arm_1k.jpg` | 791,031 | `8e81fdefb8c3a64e763d266c3c4025cc4c04287b81f250dc777025a64caf5f75` |
| `mountainside_ao_1k.jpg` | 776,268 | `8e29e92d22e1db1956337fe256a51980ac97c1849192252c946fda84715827a6` |

## Blender inventory (unmodified source)

The asset is a compact volumetric cliff/hill, rather than a 92m-wide flat wall. Its
orientation is **X = width**, **Y = depth**, **Z = up**. All variants use material
`mountainside` and currently reference a missing sibling `textures/` folder; the local
official JPG maps above are retained for a separate staged candidate to relink.

| Mesh | Vertices | Triangles | Bounds (X × Y × Z) |
|---|---:|---:|---|
| `mountainside_LOD0` | 77,252 | 153,472 | 10.209 × 5.247 × 10.522 m |
| `mountainside_LOD1` | 38,777 | 76,735 | 10.210 × 5.247 × 10.522 m |
| `mountainside_LOD2` | 19,495 | 38,366 | 10.210 × 5.246 × 10.523 m |
| `mountainside_LOD3` | 9,828 | 19,182 | 10.214 × 5.255 × 10.523 m |

For the requested distant silhouette it can be used at a **uniform** 3–5× scale,
then deliberately culled or decimated only if a scene-specific triangle budget demands
it. Do not stretch it vertically: its natural height/depth relationship is the reason
it is a better horizon candidate than a flat cliff strip.
