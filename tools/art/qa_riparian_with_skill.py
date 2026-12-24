"""Run installed Blender skill QA on each reimported v3 support object."""
from pathlib import Path
import json,sys,argparse
import bpy

ROOT=Path(__file__).resolve().parents[2]
BASE=ROOT/'assets/environment/cliff_study/qa/riparian_bank/subclusters_v3/export/support/baked_v3_2k_8s'
SCRIPTS=Path('C:/Users/iliam/.codex/plugins/cache/blender-agent-skills/blender-agent-skills/1.4.3/skills/blender-asset-qa/scripts')
sys.path.insert(0,str(SCRIPTS))
import qa_check

def main():
    global BASE
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--variant',choices=['baked_v3_2k_8s','baked_v3_wateruv'],default='baked_v3_2k_8s')
    args=parser.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    BASE=BASE.parent/args.variant
    bpy.ops.wm.read_factory_settings(use_empty=True)
    result=bpy.ops.import_scene.gltf(filepath=str(BASE/'RiparianSupport.glb'));assert result=={'FINISHED'}
    bpy.context.view_layer.update()
    objects=sorted([o for o in bpy.context.scene.objects if o.type=='MESH'],key=lambda o:o.name)
    reports={}
    for obj in objects:
        reports[obj.name]=qa_check.run(objects=[obj.name],profile='roblox')
        print('SKILL_QA_OBJECT '+obj.name,flush=True)
    report={'skill_version':'1.4.3','profile':'roblox','objects_checked':len(objects),'reports':reports,
            'scope':'Per-object installed-skill structural QA. Open-surface/water findings need review, not automatic capping or a whole-scene PASS.'}
    (BASE/'SkillAssetQA.json').write_text(json.dumps(report,indent=2,default=str),encoding='utf-8')
    print('@@JSON@@'+json.dumps({'objects_checked':len(objects),'report':str(BASE/'SkillAssetQA.json')}),flush=True)

if __name__=='__main__':main()
