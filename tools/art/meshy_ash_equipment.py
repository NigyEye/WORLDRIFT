"""Resume-safe Meshy accessory production for the square Ash Hunter rig.

Each submission has its own local operation ID and its task ID is persisted
immediately. A timeout leaves the remote task intact for the next invocation.
"""
import json
import os
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
CLI = Path(os.environ['LOCALAPPDATA']) / 'npm-cache/_npx/d92e2294f5e1a698/node_modules/meshy-cli/dist/index.js'
BRIEFS = {
    'bow': 'Single complete vertical fantasy recurve shortbow, no arrows, no hand or mannequin. Sweeping dark charred yew limbs, copper reinforcing strips, small ember orange fissures, dark leather wrapped central grip, two clearly visible limb tips joined by one thin taut dark string. Elegant threatening angular tips, practical coherent weapon, original ashland archer design. Tall thin silhouette, realistic materials, isolated game equipment, no base, no scenery, no text. Front view showing whole bow.',
    'bracer': 'One isolated squared archer forearm bracer. Hollow open-ended rectangular cuff with flat inner face, thick dark smoke-brown leather, three overlapping blackened metal plates, fine copper rivets, embossed narrow ember motif, two buckled leather straps. Designed for a block shaped Roblox forearm, square cross section, no hand, no fingers, no body, no mannequin, no scenery, no base. Original rugged ashland hunter equipment, realistic detailed leather grain and metal wear.',
    'boot': 'One isolated square fantasy hunter armored lower-leg boot with a short box-shaped foot projecting forward. Block figure proportions. Dark smoked brown leather, blackened steel shin guard, two copper buckles and layered ankle straps, subtle ember etched narrow channels, worn practical sole. Flat rectangular rear, no upper leg, no body, no mannequin, no base, no scenery. Original ashland archer equipment, realistic leather grain and metal wear, coherent single piece.',
}


def run(*args):
    result = subprocess.run(['node', str(CLI), '--no-update-check', '--json', *map(str, args)],
                            capture_output=True, text=True, encoding='utf-8', errors='replace')
    payload = json.loads(result.stdout)
    if not payload['ok']:
        raise RuntimeError(str(payload.get('error')))
    return payload['result']


def main(part, stage):
    if not part.replace('_', '').isalnum():
        raise ValueError('invalid accessory directory')
    directory = ROOT / 'assets/meshy/ash_equipment' / part
    directory.mkdir(parents=True, exist_ok=True)
    record_path = directory / 'tasks.json'
    record = json.loads(record_path.read_text('utf-8')) if record_path.exists() else {}
    if stage == 'submit':
        if 'preview' not in record:
            prompt = BRIEFS.get(part)
            if prompt is None:
                brief = json.loads((directory / 'brief.json').read_text('utf-8'))
                if brief.get('review', {}).get('decision') != 'APPROVED':
                    raise ValueError('prompt review is not approved')
                prompt = brief['prompt']
                record['brief'] = brief
            if not 1 <= len(prompt) <= 800:
                raise ValueError('Meshy preview prompt must contain 1–800 characters')
            record['prompt'] = prompt
            record_path.write_text(json.dumps(record, indent=2), encoding='utf-8')
            record['preview'] = run('text-to-3d', 'create', '--mode', 'preview', '--prompt', prompt,
                                    '--async', '--operation-id', 'combatcore-ash-equipment-v1-' + part)['task_id']
            record_path.write_text(json.dumps(record, indent=2), encoding='utf-8')
        print(json.dumps(record), flush=True)
    elif stage == 'status':
        response = run('text-to-3d', 'get', record.get('refined') or record['preview'])
        print(json.dumps({k: response['task'].get(k) for k in ('task_id','status','progress','consumed_credits','task_error')}), flush=True)
    elif stage == 'preview-download':
        run('text-to-3d', 'wait', record['preview'], '--timeout', '50', '-o', directory / 'preview')
        print('preview downloaded', flush=True)
    elif stage == 'refine':
        if 'refined' not in record:
            if part not in BRIEFS:
                review_path = directory / 'qa' / 'texturing_review.json'
                review = json.loads(review_path.read_text('utf-8')) if review_path.exists() else {}
                if (review.get('decision') != 'ACCEPT_FOR_TEXTURING'
                        or review.get('preview_task_id') != record['preview']):
                    raise ValueError('This exact preview needs an accepted geometry/fit review before paid texturing')
                record['texturing_review'] = review
            record['refined'] = run('text-to-3d', 'create', '--mode', 'refine', '--preview-task-id', record['preview'],
                                    '--enable-pbr', 'true', '--async', '--operation-id', 'combatcore-ash-equipment-v1-refine-' + part)['task_id']
            record_path.write_text(json.dumps(record, indent=2), encoding='utf-8')
        print(json.dumps(record), flush=True)
    elif stage == 'download':
        result = run('text-to-3d', 'wait', record['refined'], '--timeout', '50', '--all-assets', '-o', directory)
        print(json.dumps(result), flush=True)
    else:
        raise ValueError(stage)


if __name__ == '__main__':
    main(*sys.argv[1:])
