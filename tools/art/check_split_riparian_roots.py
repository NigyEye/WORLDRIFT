"""Recheck planting on the exact split files intended for Studio."""
import json
import sys
import bpy

sys.path.insert(0, str(Path(__file__).parent))
import export_riparian_support as support
from review_river_bay import check_root_anchors


def main():
    directory = support.OUT / 'baked_v3_wateruv'
    export = json.loads((directory / 'ExportQA.json').read_text())
    split = json.loads((directory / 'parts/SplitQA.json').read_text())
    assert support.sha(support.SOURCE) == export['source_sha256']
    assert split['source_glb_sha256'] == export['glb_sha256']
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for part in split['parts']:
        path = directory / 'parts' / part['file']
        assert support.sha(path) == part['sha256']
        assert bpy.ops.import_scene.gltf(filepath=str(path)) == {'FINISHED'}
    bpy.context.view_layer.update()
    qa = json.loads((support.BASE / 'RiparianQA.json').read_text())
    result = check_root_anchors(qa['new_vegetation'], bpy.context.scene)
    assert result['checked_placement_anchors'] == 97
    result['parts'] = split['parts']
    result['source_blend_sha256'] = export['source_sha256']
    (directory / 'parts/RootSupportQA.json').write_text(json.dumps(result, indent=2), encoding='utf-8')
    print('ROOT_SUPPORT_PASS', flush=True)


if __name__ == '__main__':
    main()
