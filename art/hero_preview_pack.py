"""Package actual same hero GLB mesh/skin/idle animation into fast selector variants.

No visual assets are substituted. Pure GLTF pruning: remove all gameplay-only
animations and unused mesh data, remap live buffer views, compact binary.
"""
import json,struct
from pathlib import Path
ROOT=Path(__file__).resolve().parent.parent
def read(p):
 raw=p.read_bytes();n=struct.unpack_from('<I',raw,12)[0]
 return json.loads(raw[20:20+n]),raw[28+n:]
def write(p,j,b):
 s=json.dumps(j,separators=(',',':')).encode();s+=b' '*((-len(s))%4);b+=b'\0'*((-len(b))%4)
 p.write_bytes(struct.pack('<4sII',b'glTF',2,12+8+len(s)+8+len(b))+struct.pack('<II',len(s),0x4e4f534a)+s+struct.pack('<II',len(b),0x004e4942)+b)
def prune(source,dest):
 j,b=read(source)
 j['animations']=[a for a in j['animations'] if a['name'].lower().endswith('|idle_neutral')]
 assert len(j['animations'])==1
 used_m=sorted({n['mesh'] for n in j['nodes'] if 'mesh'in n})
 remap_m={old:i for i,old in enumerate(used_m)}
 j['meshes']=[j['meshes'][i] for i in used_m]
 for n in j['nodes']:
  if 'mesh' in n:n['mesh']=remap_m[n['mesh']]
 refs=[]
 for m in j['meshes']:
  for p in m['primitives']:
   refs.extend((p['attributes'],k) for k in p['attributes'])
   if 'indices'in p:refs.append((p,'indices'))
   for t in p.get('targets',[]):refs.extend((t,k) for k in t)
 for skin in j['skins']:
  if 'inverseBindMatrices' in skin:refs.append((skin,'inverseBindMatrices'))
 for anim in j['animations']:
  for samp in anim['samplers']:refs += [(samp,'input'),(samp,'output')]
 used=sorted({obj[k] for obj,k in refs})
 remap={old:i for i,old in enumerate(used)}
 j['accessors']=[j['accessors'][i] for i in used]
 for obj,k in refs:obj[k]=remap[obj[k]]
 views=[(a,'bufferView') for a in j['accessors'] if 'bufferView'in a]+[(a,'bufferView') for a in j['images'] if 'bufferView'in a]
 used_views=sorted({obj[k] for obj,k in views});vmap={v:i for i,v in enumerate(used_views)}
 out=bytearray()
 vv=[]
 for i in used_views:
  v=j['bufferViews'][i].copy();start=v.get('byteOffset',0);length=v['byteLength']
  out.extend(b'\0'*((-len(out))%4));v['byteOffset']=len(out);out.extend(b[start:start+length]);vv.append(v)
 for obj,k in views:obj[k]=vmap[obj[k]]
 j['bufferViews']=vv;j['buffers']=[{'byteLength':len(out)}]
 write(dest,j,out)
 print(source.name,source.stat().st_size,'=>',dest.stat().st_size)
if __name__=='__main__':
 src=ROOT/'assets/actors'; dest=src/'previews';dest.mkdir(exist_ok=True)
 for n in ['hero_rigged','mage','elf','dwarf','monster']:
  prune(src/(n+'.glb'),dest/(n+'.glb'))
