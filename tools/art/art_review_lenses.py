import bpy,sys
from pathlib import Path
params=sys.argv[sys.argv.index('--')+1:]
s=bpy.context.scene
dest=Path(bpy.data.filepath).parent
s.cycles.samples=6
s.cycles.use_denoising=True
s.render.resolution_percentage=100
s.render.threads_mode='FIXED'
s.render.threads=6
for v in params:
    s.camera=bpy.data.objects[v]
    if dest.name=='Underforge':
        for o in s.objects:
            if o.type!='MESH': continue
            k=o['Export material']
            pick=k in ('Haft','Wear','Pick')
            ore=k.startswith(('Ore','Body','Cut','Bed'))
            kiln=k.startswith(('Kiln','Slag','Molten','Hearth'))
            hide=k.startswith(('Spall','Wear','Cut','KilnCast','KilnCascade'))
            if v=='Tool':hide=hide or not pick
            elif v=='Smelting':hide=hide or not kiln
            else:hide=hide or kiln or (pick and v=='Vein')
            o.hide_render=hide
        if v=='Tool':
            p=bpy.data.objects['Swing | haft pivot']
            p.animation_data_clear()
            p.rotation_euler=(0,0,0);p.location=(0,0,0)
    s.render.filepath=str(dest/(v+'.png'))
    bpy.ops.render.render(write_still=True)
