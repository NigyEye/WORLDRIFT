"""Build a reviewable audio upload queue without making any network requests."""
from pathlib import Path
import hashlib, json

ROOT=Path(__file__).resolve().parents[1]
PACK=ROOT/'assets/audio/CombatCore-audio-v01'

def priority(path):
    if path in {'ambience/sakura_wind_v01.wav','ambience/river_near_v01.wav','music/bgm01_sakura_night/full_mix_v01.wav'}:
        return 0
    if path.startswith('combat/common/') or path.startswith('music/stingers/'):
        return 1
    if path.startswith('heroes/'):
        return 2
    if '/stems/' in path or '/calm_mix_' in path:
        return 4
    return 3

def main():
    rows=json.loads((PACK/'catalog.json').read_text(encoding='utf-8'))
    queue=[]; deferred=[]
    for row in rows:
        if row['path'].startswith('ui/'):
            deferred.append(row['path']); continue
        file=PACK/row['path']; data=file.read_bytes()
        assert hashlib.sha256(data).hexdigest()==row['sha256'], 'audio changed: '+row['path']
        assert len(data)<=20_000_000, 'file exceeds MCP single-file limit'
        queue.append({'path':row['path'],'absolute_path':str(file),'sha256':row['sha256'],
                      'bytes':len(data),'priority':priority(row['path']),
                      'asset_type':'Audio','content_type':'audio/wav',
                      'display_name':'CombatCore '+row['path'].removesuffix('_v01.wav').replace('/',' '),
                      'asset_id':row.get('asset_id',''),'operation_id':None,
                      'status':'already_mapped' if row.get('asset_id') else 'not_uploaded'})
    queue.sort(key=lambda r:(r['priority'],r['path']))
    plan={'schema_version':1,'network_requests_made':0,'universe_id':None,'creator':None,
          'upload_directory_approval':'not_verified','scopes':'not_reprobed; prior grant needed',
          'automatic_upload_enabled':False,'ui_deferred':deferred,'queue':queue,
          'gates':['Identify intended published experience and owning creator',
                   'Verify scopes and approved upload directory without bypassing prior denial',
                   'Check current creator audio quota before submitting batches',
                   'Review pilot sounds before bulk upload',
                   'Poll each operation and persist its result before retrying',
                   'Verify audio use permission in intended experience and native playback']}
    out=ROOT/'qa/audio/v01/UploadPlan.json'
    out.write_text(json.dumps(plan,ensure_ascii=False,indent=2),encoding='utf-8')
    print(json.dumps({'queued':len(queue),'deferred_ui':len(deferred),
                      'pilot':[r['path'] for r in queue if r['priority']==0],
                      'max_bytes':max(r['bytes'] for r in queue),'network_requests_made':0},indent=2))

if __name__=='__main__': main()
