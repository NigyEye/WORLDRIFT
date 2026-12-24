"""Install the seven runtime-checked client/shared sources without rebuilding art.

Default is a dry run. Existing XML bytes outside Source bodies and the two new
ModuleScripts are preserved, including geometry, SharedStrings and referents.
WorldSetup is deliberately excluded: its new readiness guard is not runtime-tested.
"""
from pathlib import Path
import argparse
import copy
import hashlib
import json
import os
import uuid
import xml.etree.ElementTree as ET
from xml.parsers import expat
from xml.sax.saxutils import escape

ROOT = Path(__file__).resolve().parents[1]
TARGETS = [
 ("LobbySource", "StarterPlayer/StarterPlayerScripts/LobbyScene", "ModuleScript"),
 ("BattleSource", "StarterPlayer/StarterPlayerScripts/BattleCamera", "ModuleScript"),
 ("UltimateSource", "StarterPlayer/StarterPlayerScripts/UltimateCamera", "ModuleScript"),
 ("LobbyClientSource", "StarterPlayer/StarterPlayerScripts/Lobby", "LocalScript"),
 ("BindingsSource", "ReplicatedStorage/Shared/HeroAnimationBindings", "ModuleScript"),
 ("ImportedSource", "ReplicatedStorage/Shared/ImportedHeroRig", "ModuleScript"),
 ("VisualSource", "ReplicatedStorage/Shared/HeroVisual", "ModuleScript"),
]
NEW = {"BattleSource", "BindingsSource"}

def sha(data): return hashlib.sha256(data).hexdigest()
def node_name(item): return item.findtext("Properties/string[@name='Name']") or item.get("class")
def nodes(root):
 result = {}
 def visit(parent, path):
  for item in parent.findall("Item"):
   key = path + (node_name(item),)
   if key in result: raise ValueError(f"duplicate path: {key}")
   result[key] = item
   visit(item, key)
 visit(root, ())
 return result

def xml_spans(raw):
 parser = expat.ParserCreate()
 items, stack, tags, active, text = [], [], [], None, []
 def start(tag, attrs):
  nonlocal active, text
  tags.append(tag)
  if tag == 'Item':
   record = {'parent': stack[-1] if stack else None, 'name': None, 'source': None, 'start': parser.CurrentByteIndex}
   stack.append(record); items.append(record)
  if stack and tag in ('string', 'ProtectedString') and attrs.get('name') in ('Name', 'Source'):
   active = (stack[-1], attrs['name'], parser.CurrentByteIndex)
   text = []
 def chars(value):
  if active: text.append(value)
 def end(tag):
  nonlocal active
  if active and tag in ('string', 'ProtectedString'):
   record, kind, begin = active
   if kind == 'Name': record['name'] = ''.join(text)
   else:
    record['source'] = (raw.index(b'>', begin) + 1, parser.CurrentByteIndex)
   active = None
  if tag == 'Item': stack.pop()['close'] = parser.CurrentByteIndex
  tags.pop()
 parser.StartElementHandler = start; parser.EndElementHandler = end
 parser.CharacterDataHandler = chars
 parser.Parse(raw, True)
 result = {}
 for item in items:
  parts, current = [], item
  while current:
   parts.append(current['name']); current = current['parent']
  # Every service in the canonical file has a Name property.
  if any(part is None for part in parts): raise ValueError('unnamed Item is unsupported')
  key = tuple(reversed(parts))
  if key in result: raise ValueError(f'duplicate span path: {key}')
  result[key] = item
 return result

def fingerprint(root, added):
 root = copy.deepcopy(root)
 index = nodes(root)
 for path in added:
  parent = index[path[:-1]]
  parent.remove(index[path])
 for item in root.iter('Item'):
  source = item.find("Properties/ProtectedString[@name='Source']")
  if source is not None: source.text = '__SOURCE_BODY__'
 return ET.tostring(root, encoding='utf-8')

def install(root_dir=ROOT, apply=False):
 if not __debug__: raise RuntimeError('Optimized Python disables safety assertions; run without -O')
 place = root_dir / 'CombatCore.rbxlx'
 if apply and Path(str(place) + '.lock').exists():
  raise RuntimeError('Close the canonical place before applying; lock file exists')
 raw = place.read_bytes(); before = sha(raw)
 root = ET.fromstring(raw); index = nodes(root); spans = xml_spans(raw)
 evidence = json.loads((root_dir / 'qa/runtime/lifecycle_final_8.json').read_text(encoding='utf-8-sig'))
 assert evidence['execution']['tests']['passed'] == 8 and evidence['execution']['tests']['failed'] == 0
 edits, added, changed, source_proofs = [], [], [], {}
 for evidence_key, path, cls in TARGETS:
  entry = evidence['inputs'][evidence_key]
  source = (root_dir / entry['path']).read_text(encoding='utf-8-sig')
  digest = sha(source.encode('utf-8'))
  assert digest == entry['sha256'], f'untested source: {entry["path"]}'
  source_proofs[path] = digest
  key = tuple(path.split('/'))
  if key in index:
   item = index[key]
   assert item.get('class') == cls, path
   linked = item.find("Properties/Content[@name='LinkedSource']")
   assert linked is None or all(not (x.text or '').strip() or x.tag == 'null' for x in linked), 'linked source unsupported'
   old = item.findtext("Properties/ProtectedString[@name='Source']")
   if old == source: continue
   begin, end = spans[key]['source']
   assert begin < end, f'unsupported empty/self-closing Source: {path}'
   edits.append((begin, end, escape(source).encode('utf-8')))
   changed.append(path)
  else:
   assert evidence_key in NEW, f'missing existing target: {path}'
   parent_key = key[:-1]
   assert parent_key in index, f'missing parent: {path}'
   node = ET.Element('Item', {'class': cls, 'referent': 'RBX' + uuid.uuid4().hex.upper()})
   props = ET.SubElement(node, 'Properties')
   ET.SubElement(props, 'string', {'name': 'Name'}).text = key[-1]
   ET.SubElement(props, 'ProtectedString', {'name': 'Source'}).text = source
   offset = spans[parent_key]['close']
   edits.append((offset, offset, ET.tostring(node, encoding='utf-8')))
   added.append(key); changed.append(path)
 patched = raw
 for begin, end, replacement in sorted(edits, key=lambda x:x[0], reverse=True):
  patched = patched[:begin] + replacement + patched[end:]
 result = ET.fromstring(patched); final_index = nodes(result)
 referents = [i.get('referent') for i in result.iter('Item') if i.get('referent')]
 assert len(referents) == len(set(referents)), 'duplicate referents'
 assert len(final_index) == len(index) + len(added)
 assert fingerprint(root, []) == fingerprint(result, added), 'non-source state changed'
 targets = {tuple(p.split('/')) for _, p, _ in TARGETS}
 for path, old in index.items():
  if path not in targets:
   assert old.findtext("Properties/ProtectedString[@name='Source']") == final_index[path].findtext("Properties/ProtectedString[@name='Source']"), path
 for key, path, _ in TARGETS:
  embedded = final_index[tuple(path.split('/'))].findtext("Properties/ProtectedString[@name='Source']")
  assert sha(embedded.encode('utf-8')) == source_proofs[path]
 report = {'status': 'APPLIED' if apply else 'DRY_RUN', 'before_sha256': before,
  'after_sha256': sha(patched), 'changed_sources': changed, 'source_sha256': source_proofs,
  'non_source_xml_state_preserved': True, 'other_script_sources_preserved': True,
  'world_setup_changed': False, 'network_used': False,
  'verification_scope': 'Stored isolated runtime suites; Lobby entrypoint compile-only. Full game integration not yet run.'}
 if apply and edits:
  backup = root_dir / 'qa/backups' / f'CombatCore.{before[:12]}.rbxlx.bak'
  backup.parent.mkdir(parents=True, exist_ok=True)
  if backup.exists(): assert backup.read_bytes() == raw
  else: backup.write_bytes(raw)
  pending = place.with_suffix('.rbxlx.pending')
  assert not pending.exists(), 'another pending place already exists'
  pending.write_bytes(patched)
  try:
   assert place.read_bytes() == raw, 'place changed during patch'
   os.replace(pending, place)
  finally:
   if pending.exists(): pending.unlink()
  report['backup'] = str(backup)
 if apply and edits:
  out = root_dir / 'qa/runtime/local_place_lifecycle_patch.json'
  out.write_text(json.dumps(report, ensure_ascii=False, indent=2)+'\n', encoding='utf-8')
 return report

if __name__ == '__main__':
 parser = argparse.ArgumentParser(description=__doc__)
 parser.add_argument('--apply', action='store_true')
 args = parser.parse_args()
 print(json.dumps(install(apply=args.apply), ensure_ascii=False, indent=2))
