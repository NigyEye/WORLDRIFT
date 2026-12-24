"""Reproduce active vs render UV selection of the first bake; no source writes."""
from pathlib import Path
import json,sys
import bpy
sys.path.insert(0,str(Path(__file__).parent))
import export_riparian_support as support

if __name__=='__main__':
    bpy.ops.wm.open_mainfile(filepath=str(support.SOURCE))
    obj=bpy.data.objects['ShoreLoft_-1'];mesh=obj.data
    before=[{'name':u.name,'render':u.active_render} for u in mesh.uv_layers]
    atlas=mesh.uv_layers.new(name='ExportAtlas');mesh.uv_layers.active=atlas
    report={'source_sha256':support.sha(support.SOURCE),'before':before,
            'after_first_bake_setup':[{'name':u.name,'render':u.active_render} for u in mesh.uv_layers],
            'active_edit_uv':mesh.uv_layers.active.name,'source_modified':False}
    (support.OUT/'baked_v1/UVSelectionDiagnostic.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
    print('UV_SELECTION_DIAGNOSTIC '+json.dumps(report),flush=True)
