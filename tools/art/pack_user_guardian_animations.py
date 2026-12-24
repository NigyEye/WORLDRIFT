"""Name-based, rest-relative retargeting of the author's skinned Guardian clips.
Never modifies sources. Requires NumPy and Pillow; output preserves mesh weights.
"""
from pathlib import Path
import copy, hashlib, io, json, struct
import numpy as np
from PIL import Image
from pack_meshy_roblox import read_glb, pad
ROOT=Path(__file__).resolve().parents[2]
SOURCE=Path(r"C:/Users/iliam/OneDrive/Документы/Meshy/Projects/project_284dcbc5-7a76-4535-830d-5d1113de7dec/models")
OUT=ROOT/'assets/meshy/guardian_animated'
CLIPS=[('воин-атаки.glb','Attack','AttackPhysical'),('воин-атаки.glb','Counterstrike','CounterPhysical'),('воин-луч-обычный-v3.glb','Animation','AttackMagical'),('воин-луч-крит-v3.glb','Animation','CounterMagical'),('воин-луч-крит.glb','Charged_Spell_Cast','CastCharge')]
WIDTH={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}

def quat(q):
 x,y,z,w=np.array(q,dtype=float)/np.linalg.norm(q)
 return np.array([[1-2*y*y-2*z*z,2*x*y-2*z*w,2*x*z+2*y*w],[2*x*y+2*z*w,1-2*x*x-2*z*z,2*y*z-2*x*w],[2*x*z-2*y*w,2*y*z+2*x*w,1-2*x*x-2*y*y]])
def mul(a,b):
 av,bv=np.array(a[:3]),np.array(b[:3]);return np.r_[a[3]*bv+b[3]*av+np.cross(av,bv),a[3]*b[3]-av.dot(bv)]
def rest(n):
 if 'matrix' in n:raise ValueError('matrix rest unsupported')
 return np.array(n.get('translation',[0,0,0]),float),np.array(n.get('rotation',[0,0,0,1]),float),np.array(n.get('scale',[1,1,1]),float)
def values(d,b,i):
 a=d['accessors'][i]
 if 'sparse'in a or a['componentType']!=5126:raise ValueError('animation accessor must be dense float32')
 v=d['bufferViews'][a['bufferView']];width=WIDTH[a['type']];stride=v.get('byteStride',width*4);start=v.get('byteOffset',0)+a.get('byteOffset',0)
 return np.array([struct.unpack_from('<'+'f'*width,b,start+k*stride) for k in range(a['count'])])
def append(d,b,rows,kind):
 rows=np.asarray(rows,dtype='<f4');payload=rows.tobytes();b.extend(b'\0'*(-len(b)%4));view=len(d['bufferViews']);d['bufferViews'].append({'buffer':0,'byteOffset':len(b),'byteLength':len(payload)});b.extend(payload)
 a={'bufferView':view,'componentType':5126,'count':len(rows),'type':kind}
 if kind=='SCALAR':a.update(min=[float(rows.min())],max=[float(rows.max())])
 i=len(d['accessors']);d['accessors'].append(a);return i

def compact(d,b):
 ids=set()
 for mesh in d['meshes']:
  for p in mesh['primitives']:
   ids.update(p.get('attributes',{}).values())
   if 'indices'in p:ids.add(p['indices'])
   for t in p.get('targets',[]):ids.update(t.values())
 for s in d.get('skins',[]):
  if 'inverseBindMatrices'in s:ids.add(s['inverseBindMatrices'])
 for a in d['animations']:
  for s in a['samplers']:ids.update([s['input'],s['output']])
 mapping={old:new for new,old in enumerate(sorted(ids))}
 access=[copy.deepcopy(d['accessors'][old]) for old in sorted(ids)]
 for mesh in d['meshes']:
  for p in mesh['primitives']:
   p['attributes']={k:mapping[v] for k,v in p['attributes'].items()}
   if 'indices'in p:p['indices']=mapping[p['indices']]
   for t in p.get('targets',[]):
    for k in t:t[k]=mapping[t[k]]
 for s in d.get('skins',[]):
  if 'inverseBindMatrices'in s:s['inverseBindMatrices']=mapping[s['inverseBindMatrices']]
 for a in d['animations']:
  for s in a['samplers']:
   for k in ('input','output'):s[k]=mapping[s[k]]
 views=set(a['bufferView'] for a in access)|set(i['bufferView'] for i in d.get('images',[]))
 vm={old:new for new,old in enumerate(sorted(views))};newbin=bytearray();newviews=[]
 for old in sorted(views):
  v=copy.deepcopy(d['bufferViews'][old]);start=v.get('byteOffset',0);newbin.extend(b'\0'*(-len(newbin)%4));v['byteOffset']=len(newbin);newbin.extend(b[start:start+v['byteLength']]);newviews.append(v)
 for a in access:a['bufferView']=vm[a['bufferView']]
 for i in d.get('images',[]):i['bufferView']=vm[i['bufferView']]
 d['accessors']=access;d['bufferViews']=newviews;d['buffers']=[{'byteLength':len(newbin)}]
 return d,newbin

def write(path,d,b):
 d,b=compact(copy.deepcopy(d),b);j=pad(json.dumps(d,separators=(',',':')).encode(),b' ');raw=pad(bytes(b),b'\0')
 path.write_bytes(struct.pack('<4sII',b'glTF',2,28+len(j)+len(raw))+struct.pack('<I4s',len(j),b'JSON')+j+struct.pack('<I4s',len(raw),b'BIN\0')+raw)
 return d,b

def main():
 OUT.mkdir(parents=True,exist_ok=True);base,raw=read_glb(SOURCE/'воин-атаки.glb');binary=bytearray(raw);base['animations']=[];report={'clips':[],'textures':[],'sources':{}}
 joints=base['skins'][0]['joints'];names={base['nodes'][i]['name']:i for i in joints}
 def parent_names(doc):
  parents={c:i for i,n in enumerate(doc['nodes']) for c in n.get('children',[])}
  return {doc['nodes'][j]['name']:doc['nodes'][parents[j]].get('name') if j in parents else None for j in doc['skins'][0]['joints']}
 canonical_parents=parent_names(base)
 for filename,oldname,newname in CLIPS:
  path=SOURCE/filename;doc,data=read_glb(path);report['sources'][filename]=hashlib.sha256(path.read_bytes()).hexdigest()
  if parent_names(doc)!=canonical_parents:raise ValueError('bone hierarchy mismatch '+filename)
  anim=next(a for a in doc['animations'] if a['name']==oldname);result={'name':newname,'samplers':[],'channels':[]};entry={'name':newname,'source':filename,'sourceClip':oldname}
  for channel in anim['channels']:
   sample=anim['samplers'][channel['sampler']];mode=sample.get('interpolation','LINEAR')
   if mode not in ('LINEAR','STEP'):raise ValueError('unsupported interpolation '+mode)
   node=doc['nodes'][channel['target']['node']];name=node['name'];target=base['nodes'][names[name]];field=channel['target']['path'];rows=values(doc,data,sample['output']);times=values(doc,data,sample['input'])
   st,sq,ss=rest(node);ct,cq,cs=rest(target)
   if not np.allclose(ss,ss[0]) or not np.allclose(cs,cs[0]):raise ValueError('nonuniform rest scale would introduce shear')
   correction=mul(cq,np.r_[-sq[:3],sq[3]])
   if field=='translation':
    original=rows.copy();rows=ct+(rows-st)@(quat(correction)*(cs[0]/ss[0])).T
    if name=='Hips':
     entry['originalRootRange']=[original.min(0).tolist(),original.max(0).tolist()];rows[:,0]=ct[0];rows[:,2]=ct[2];entry['finalRootRange']=[rows.min(0).tolist(),rows.max(0).tolist()]
   elif field=='rotation':
    rows=np.array([mul(correction,q) for q in rows]);rows/=np.linalg.norm(rows,axis=1)[:,None]
   elif field=='scale':rows=rows*(cs/ss)
   else:raise ValueError('unsupported channel '+field)
   if not np.isfinite(rows).all():raise ValueError('nonfinite animation')
   inp=append(base,binary,times,'SCALAR');out=append(base,binary,rows,'VEC4' if field=='rotation' else 'VEC3');result['channels'].append({'sampler':len(result['samplers']),'target':{'node':names[name],'path':field}});result['samplers'].append({'input':inp,'output':out,'interpolation':mode})
  base['animations'].append(result);entry['channels']=len(result['channels']);entry['seconds']=float(times.max());report['clips'].append(entry)
 master,_=write(OUT/'GuardianAnimated.glb',base,binary)
 for index,image in enumerate(base.get('images',[])):
  view=base['bufferViews'][image['bufferView']];start=view.get('byteOffset',0);im=Image.open(io.BytesIO(binary[start:start+view['byteLength']]));oldsize=im.size;im.thumbnail((2048,2048),Image.Resampling.LANCZOS);buf=io.BytesIO();im.save(buf,format='PNG',optimize=True);payload=buf.getvalue();binary.extend(b'\0'*(-len(binary)%4));image['bufferView']=len(base['bufferViews']);base['bufferViews'].append({'buffer':0,'byteOffset':len(binary),'byteLength':len(payload)});binary.extend(payload);image['mimeType']='image/png';report['textures'].append({'index':index,'original':oldsize,'upload':im.size})
 upload,_=write(OUT/'GuardianAnimatedUpload.glb',base,binary)
 if (OUT/'GuardianAnimatedUpload.glb').stat().st_size>20_000_000:raise ValueError('upload exceeds20MB')
 report['masterBytes']=(OUT/'GuardianAnimated.glb').stat().st_size;report['uploadBytes']=(OUT/'GuardianAnimatedUpload.glb').stat().st_size;report['jointCount']=len(joints);report['validation']='dense finite channels; names+parents match; root XZ constant; original geometry/materials/skin accessors retained'
 (OUT/'manifest.json').write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding='utf-8')
 # Audit the files that were actually written, including the resized upload.
 # A report tied to their SHA is stronger than checks on in-memory source data.
 from verify_guardian_animations import verify
 verify(SOURCE/'воин-атаки.glb',OUT)
 print(json.dumps({'clips':len(report['clips']),'joints':len(joints),'uploadBytes':report['uploadBytes'],'structuralAudit':True}))
if __name__=='__main__':main()
