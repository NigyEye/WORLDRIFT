"""Import the author's audio pack and audit WAV headers against its manifest."""
from pathlib import Path, PurePosixPath
import argparse, csv, hashlib, io, json, wave, zipfile

ROOT = Path(__file__).resolve().parents[1]

def sha(data):
    return hashlib.sha256(data).hexdigest()

def ingest(archive):
    dest = ROOT / 'assets/audio/CombatCore-audio-v01'
    report_dir = ROOT / 'qa/audio/v01'
    report_dir.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(archive) as z:
        entries = [e for e in z.infolist() if not e.is_dir()]
        names = [e.filename for e in entries]
        if len(set(names)) != len(names):
            raise ValueError('Duplicate archive entry')
        prefix = 'CombatCore-audio-v01/'
        for entry in entries:
            name = PurePosixPath(entry.filename)
            if not entry.filename.startswith(prefix) or name.is_absolute() or '..' in name.parts or '\\' in entry.filename or ':' in entry.filename:
                raise ValueError('Unsafe archive path')
        rows = list(csv.DictReader(io.StringIO(z.read(prefix+'manifest.csv').decode('utf-8-sig'))))
        paths = [r['path'] for r in rows]
        if len(paths) != len(set(paths)):
            raise ValueError('Duplicate manifest path')
        wav_names = {n[len(prefix):] for n in names if n.lower().endswith('.wav')}
        if set(paths) != wav_names:
            raise ValueError('Manifest and WAV inventory differ')
        # Check existing files before writing; never replace the author's revisions.
        for entry in entries:
            target = dest / entry.filename[len(prefix):]
            data = z.read(entry)
            if target.exists() and sha(target.read_bytes()) != sha(data):
                raise ValueError('Existing audio differs: '+str(target))
        for entry in entries:
            target = dest / entry.filename[len(prefix):]
            target.parent.mkdir(parents=True, exist_ok=True)
            if not target.exists():
                target.write_bytes(z.read(entry))
    catalog, errors = [], []
    for row in rows:
        data = (dest / row['path']).read_bytes()
        with wave.open(io.BytesIO(data), 'rb') as w:
            channels, width, rate, frames = w.getnchannels(), w.getsampwidth(), w.getframerate(), w.getnframes()
            duration = frames / rate
            if width != 2 or rate != 44100 or w.getcomptype() != 'NONE':
                errors.append(row['path']+': unexpected PCM format')
            if abs(duration-float(row['seconds'])) > 0.001:
                errors.append(row['path']+': duration differs from manifest')
            start = row.get('loop_start_frame', '')
            end = row.get('loop_end_frame', '')
            if bool(start) != bool(end) or (start and not 0 <= int(start) < int(end) <= frames):
                errors.append(row['path']+': invalid loop range')
        catalog.append({**row, 'sha256':sha(data), 'channels':channels, 'sample_rate':rate,
                        'sample_width':width, 'frames':frames, 'duration_verified':duration,
                        'status':'pending_ui_revision' if row['path'].startswith('ui/') else 'pending_listening_and_upload'})
    report = {'archive':str(archive), 'archive_sha256':sha(archive.read_bytes()),
              'files':len(entries), 'wav_files':len(catalog), 'bytes':sum(e.file_size for e in entries),
              'missing_asset_ids':sum(not r['asset_id'] for r in rows),
              'ui_files_deferred':sum(r['path'].startswith('ui/') for r in rows),
              'technical_errors':errors, 'technical_pass':not errors,
              'listening_review':False, 'uploaded_to_roblox':False, 'runtime_connected':False}
    (dest/'catalog.json').write_text(json.dumps(catalog,ensure_ascii=False,indent=2),encoding='utf-8')
    (report_dir/'ImportResults.json').write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding='utf-8')
    return report

if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('archive',type=Path)
    args = parser.parse_args()
    print(json.dumps(ingest(args.archive),ensure_ascii=False,indent=2))
