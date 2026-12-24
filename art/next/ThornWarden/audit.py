import bpy,json,sys
from pathlib import Path
sys.path.insert(0,str(Path.home()/".codex/plugins/cache/blender-agent-skills/blender-agent-skills/2.0.0/skills/blender-asset-qa/scripts"))
import qa_check
objects=[o.name for o in bpy.context.scene.objects if o.type=="MESH" and o.get("rig")!="Studio"]
res=qa_check.run(objects=objects,profile="render",uv=False,eps=.00001,tol=.005)
Path(__file__).with_name("audit.json").write_text(json.dumps(res,ensure_ascii=False,indent=2),"utf8")
for k,v in res.items():print(k,str(v)[:550])
