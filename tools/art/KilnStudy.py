"""Run python -B KilnStudy.py, then Blender -b --python KilnStudy.py -- KilnStudy --proof."""
import sys
from pathlib import Path
here = Path(__file__).resolve().parent


def generate():
    import atmosphere_kit as ak
    import crucible
    import numpy as np
    from collections import Counter
    ak.ART=here
    ak.CLIENT=here/'KilnStudy'
    art=ak.Atelier('KilnStudy')
    mats=crucible.build(art)
    errors=[]
    for o in art.objects:
        p,f=o['p'],o['f']
        a,b,c=p[f].transpose(1,0,2)
        vol=np.einsum('ij,ij->',a,np.cross(b,c))/6.
        edges=Counter((i,j) for face in f for i,j in zip(face,np.roll(face,-1)))
        if vol<=0 or any(n!=1 or edges[(j,i)]!=1 for (i,j),n in edges.items()):
            errors.append((o['name'],vol))
    print('Nonpositive/open:',len(errors),errors[:5])
    assert not errors
    views=[
        ('Crucible',(2.7,5.07,6.62),(0,1.14,.42),32),
        ('Furnace',(-1.9,2.284,5.62),(0,1.14,.68),27),
        ('Pool',(.42,6.11,1.55),(0,1.4,.32),46)]
    lights=[((-3,5,4),(179,205,255),3,9),((3.7,4.24,-3.9),(188,215,255),4,9),
        ((.28,1.1,2.4),(255,145,86),.85,3.8),((0,2.25,0),(255,174,89),1.27,3.2)]
    art.export(mats,views,lights)


def blender():
    script=(here/'atmosphere_blender.py').read_text(encoding='utf-8')
    script=script.replace("art=root/'art/atmosphere'/args[0]","art=Path(__file__).resolve().parent/args[0]")
    script=script.replace("    return m\nproblems=", """    if name in ('KilnEmber','Molten'):
        links.new(attr.outputs['Color'],bs.inputs['Emission Color'])
        bs.inputs['Emission Strength'].default_value=1.73
        bs.inputs['Roughness'].default_value=.31
    if name in ('KilnBronze','KilnIron'):
        bs.inputs['Metallic'].default_value=.66
        bs.inputs['Roughness'].default_value=.32
    return m
problems=""")
    exec(compile(script, str(here/'atmosphere_blender.py'), 'exec'), globals())


if __name__=='__main__':
    if '--' in sys.argv:
        blender()
    else:
        generate()
