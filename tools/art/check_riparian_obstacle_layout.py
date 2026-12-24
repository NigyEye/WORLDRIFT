"""Rebuild the exported rock layout and verify its contact with the grass."""
import json
from pathlib import Path
import sys

import bpy
from mathutils import Matrix

sys.path.insert(0, str(Path(__file__).parent))
import export_riparian_support as support
import landscape_grass_patches as grass


def main():
    directory = support.OUT / 'obstacles'
    report = json.loads((directory / 'ExportQA.json').read_text())
    assert support.sha(support.SOURCE) == report['source_sha256']
    bpy.ops.wm.open_mainfile(filepath=str(support.SOURCE))
    scene = bpy.context.scene
    before = set(scene.objects)
    for template in report['templates']:
        path = directory / template['file']
        assert support.sha(path) == template['sha256']
        assert bpy.ops.import_scene.gltf(filepath=str(path)) == {'FINISHED'}
    bpy.context.view_layer.update()
    templates = {o.name: o for o in scene.objects if o not in before and o.type == 'MESH'}
    assert len(templates) == 7
    placements = []
    for entry in report['placements']:
        original = scene.objects[entry['name']]
        clone = templates[entry['template']].copy()
        clone.name = 'QA_' + entry['name']
        scene.collection.objects.link(clone)
        clone.matrix_world = Matrix(entry['world_matrix'])
        placements.append((original, clone))
    assert len(placements) == 72
    bpy.context.view_layer.update()
    patches = [grass.surface(o) for o in before if o.type == 'MESH' and o.name.startswith('RiparianPatch_')]
    pairs = 0
    maximum_error = 0
    for original, clone in placements:
        comparison = support.compare(support.triangles(original), support.triangles(clone))
        maximum_error = max(maximum_error, comparison['max_position_error'])
        rock = grass.surface(clone)
        for patch in patches:
            if all(patch['low'][i] <= rock['high'][i] and rock['low'][i] <= patch['high'][i] for i in range(3)):
                pairs += len(patch['tree'].overlap(rock['tree']))
    assert pairs == 0
    result = {
        'source_sha256': report['source_sha256'],
        'templates': report['templates'],
        'placements_verified': len(placements),
        'maximum_position_error': maximum_error,
        'grass_rock_surface_pairs': pairs,
        'grass_objects_checked': len(patches),
        'scope': 'Blender world geometry/UV and grass surface intersections',
    }
    (directory / 'LayoutQA.json').write_text(json.dumps(result, indent=2), encoding='utf-8')
    print('OBSTACLE_LAYOUT_PASS', flush=True)


if __name__ == '__main__':
    main()
