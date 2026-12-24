"""Install the two checked network scripts, preserving all other place bytes."""
from pathlib import Path
import json, hashlib, os
import xml.etree.ElementTree as ET
from xml.sax.saxutils import escape
from install_verified_lifecycle_sources import nodes, xml_spans, fingerprint
ROOT=Path(__file__).resolve().parents[1]
def sha(b): return hashlib.sha256(b).hexdigest()
def main():
    assert __debug__, 'run without -O'
    place=ROOT/'CombatCore.rbxlx'
    assert not Path(str(place)+'.lock').exists(), 'canonical place open'
    raw=place.read_bytes(); root=ET.fromstring(raw); index=nodes(root); spans=xml_spans(raw)
    proof=json.loads((ROOT/'qa/runtime/security_limiter/Inputs.json').read_text())
    runtime=json.loads((ROOT/'qa/runtime/security_limiter/TransportResults.json').read_text())
    assert runtime['actual_client_InvokeServer']['passed']==5
    isolated=json.loads((ROOT/'qa/runtime/security_limiter/Results.json').read_text())
    results=json.loads(isolated['after']['content'][0]['text'])
    assert all(r['passed']==7 for r in results.values()) and len(results)==2
    edits=[]; targets=set()
    for file,digest in proof.items():
        source=(ROOT/'src/server'/file).read_text(encoding='utf-8-sig')
        assert sha(source.encode())==digest, 'untested source '+file
        key=('ServerScriptService','Combat',file.replace('.server.luau',''))
        targets.add(key); assert index[key].get('class')=='Script'
        begin,end=spans[key]['source']; assert begin<end
        edits.append((begin,end,escape(source).encode()))
    result=raw
    for begin,end,data in sorted(edits,reverse=True): result=result[:begin]+data+result[end:]
    tree=ET.fromstring(result); final=nodes(tree)
    assert fingerprint(root,[])==fingerprint(tree,[])
    for key,item in index.items():
        if key not in targets:
            assert item.findtext("Properties/ProtectedString[@name='Source']")==final[key].findtext("Properties/ProtectedString[@name='Source']")
    for key in targets:
        file=key[-1]+'.server.luau'
        assert sha(final[key].findtext("Properties/ProtectedString[@name='Source']").encode())==proof[file]
    before=sha(raw); backup=ROOT/'qa/backups'/('CombatCore.'+before[:12]+'.rbxlx.bak')
    backup.parent.mkdir(exist_ok=True,parents=True)
    if backup.exists(): assert backup.read_bytes()==raw
    else: backup.write_bytes(raw)
    pending=place.with_suffix('.rbxlx.pending'); assert not pending.exists()
    pending.write_bytes(result)
    assert place.read_bytes()==raw
    os.replace(pending,place)
    report={'before_sha256':before,'after_sha256':sha(result),'backup':str(backup),'changed_sources':['/'.join(p) for p in sorted(targets)],'source_sha256':proof,'geometry_and_other_properties_preserved':True,'other_sources_preserved':True,'scope':runtime['scope']}
    (ROOT/'qa/runtime/security_limiter/PlacePatch.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
    print(json.dumps(report,indent=2))
if __name__=='__main__': main()
