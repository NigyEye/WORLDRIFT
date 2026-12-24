"""Blender background import. Read-only Poly Haven material study for the Deep Vein.
blender -b --factory-startup --disable-autoexec --python tools/art/scan_quarry.py [-- <river_kit>]
Spatial axes in the output match Roblox. Sampling happens per loop, then across UV seams.
"""
import bpy
import sys
import numpy as np
from pathlib import Path
root = Path(__file__).resolve().parents[2]
src = Path(sys.argv[sys.argv.index('--')+1]) if '--' in sys.argv else root/'assets/environment/river_kit'
dest = root/'art/quarry'
dest.mkdir(exist_ok=True, parents=True)


def floats(source, field, width):
    out = np.empty(len(source)*width, dtype=np.float32)
    source.foreach_get(field, out)
    return out.reshape(-1, width)


def sample(jpg, uv):
    t = bpy.data.images.load(str(jpg))
    t.colorspace_settings.name = 'Non-Color'
    w, h = t.size
    buf = np.empty(4*w*h, dtype=np.float32)
    t.pixels.foreach_get(buf)
    arr = buf.reshape(h, w, 4)
    x, y = np.clip(uv * [w, h] - .5, 0, [w-1.0001, h-1.0001]).T
    i, j = x.astype(int), y.astype(int)
    a, b = (x-i)[:, None], (y-j)[:, None]
    col = ((1-a)*(1-b)*arr[j, i] + (1-a)*b*arr[j+1, i]
           + a*(1-b)*arr[j, i+1] + a*b*arr[j+1, i+1])
    return col[:, :3]


def unpack(directory, asset):
    with bpy.data.libraries.load(str(directory/(asset+'_1k.blend')), link=False) as (source, out):
        out.objects=[name for name in source.objects if name.endswith('_LOD0') or '_rock' in name]
    for obj in out.objects:
        me = obj.data
        verts = floats(me.vertices, 'co', 3)
        me.calc_loop_triangles()
        faces = np.empty(len(me.loop_triangles)*3, dtype=np.int32)
        me.loop_triangles.foreach_get('vertices', faces)
        idx = np.empty(len(me.loops),dtype=np.int32)
        me.loops.foreach_get('vertex_index',idx)
        uv = floats(me.uv_layers.active.data, 'uv', 2)
        jpg = next(directory.rglob(asset+'_diff_1k.jpg'))
        loops = sample(jpg, uv)
        col = np.zeros_like(verts)
        np.add.at(col, idx, loops)
        col *= (255/np.maximum(np.bincount(idx,minlength=len(col)),1))[:,None]
        name = 'cliff' if 'cliff' in asset else 'rock'+obj.name[-1]
        xyz = verts[:,(0,2,1)]
        xyz[:,2] *= -1
        face = faces.reshape(-1,3)
        n = np.cross(xyz[face[:,1]]-xyz[face[:,0]],xyz[face[:,2]]-xyz[face[:,0]])
        np.savez_compressed(dest/(name+'.npz'), p=xyz, f=face, c=np.rint(col).astype('u1'))
        print(name, len(xyz), len(face), 'color', col.mean(0).round(), 'net normal', n.sum(0).round(2))
for path, asset in [('cliffs/coastal_cliff_01','coastal_cliff_01'),('rocks','rock_moss_set_01')]:
    unpack(src/path,asset)
