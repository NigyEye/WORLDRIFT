# Coastal Cliff 01 — source record

This directory holds an unmodified staged source for landscape review. It is not a
Roblox Studio import and does not replace any canonical lobby asset.

- Asset page: <https://polyhaven.com/a/coastal_cliff_01>
- Source license: [Poly Haven CC0](https://polyhaven.com/license)
- Author credits from the asset page: Rico Cilliers (cleanup), Rob Tuytel
  (photography and processing).
- Official source download:
  <https://dl.polyhaven.org/file/ph-assets/Models/blend/1k/coastal_cliff_01/coastal_cliff_01_1k.blend>
- The official page lists the full scan at 92 m wide and 866k triangles. It must be
  reduced before any candidate can be evaluated for Roblox.

## Downloaded originals

| File | Bytes | SHA-256 |
|---|---:|---|
| `coastal_cliff_01_1k.blend` | 31,489,884 | `81e79b132cd5d762afe964ecfba06d95ff40a686d5fef97cf15b4141938359bd` |
| `coastal_cliff_01_diff_1k.jpg` | 699,457 | `6c9626fdb5550ba260b195638c8c89053faedc22005f4ca94d3be5df72ae525a` |
| `coastal_cliff_01_nor_gl_1k.jpg` | 853,524 | `afbe8c2f9ff62dd616f776c074b996d2d275eef982a40aee1f28f4f3b3a3cf0e` |
| `coastal_cliff_01_rough_1k.jpg` | 373,477 | `c4474dde33511020a36d956c6a040c8be2a74dc2d2104bf1587a79bddccbe155` |
| `coastal_cliff_01_arm_1k.jpg` | 640,985 | `7f287d0b44a3162b5e360fe45ccc8b6009c189d21bd33c1094060eef613c6fa6` |
| `coastal_cliff_01_ao_1k.jpg` | 591,437 | `13687b9311e5eefe0143a3ef5d4889b1ac3eaf1c4683a70451ee2de9f6967f99` |

The JPG maps were downloaded from the corresponding official `dl.polyhaven.org`
1K paths. They deliberately remain beside the source so a staged LOD candidate can
relink material texture paths without modifying the original `.blend`.

## Blender inventory (source, unmodified)

The source includes four nested meshes using material `coastal_cliff_01`:

| Mesh | Vertices | Triangles | Bounds (X × Y × Z) |
|---|---:|---:|---|
| `coastal_cliff_01_LOD0` | 232,192 | 461,824 | 91.980 × 10.967 × 10.326 m |
| `coastal_cliff_01_LOD1` | 116,351 | 230,912 | 91.980 × 10.967 × 10.330 m |
| `coastal_cliff_01_LOD2` | 58,358 | 115,455 | 91.980 × 10.960 × 10.324 m |
| `coastal_cliff_01_LOD3` | 29,313 | 57,726 | 91.976 × 10.957 × 10.305 m |

Its local orientation is **X = cliff-face width**, **Y = depth**, **Z = up**. The
source references a missing sibling `textures/` folder rather than packing images;
the staged candidate must relink only to the locally recorded official 1K maps.
