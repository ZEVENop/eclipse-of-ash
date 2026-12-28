"""Original Fallen Knight shield panel only, original rig/skin/mesh/data intact.
Usage: python build_shield_glb.py original.glb output.glb
Uses original actual panel's PCA coordinates and face normals to unwrap; no
new vertices, triangles, skin, material replacement on other surfaces, or
animation edits. The old shared cloth material remains on cape and body.
"""
import json,struct,sys,hashlib
from pathlib import Path
import numpy as np
root=Path(__file__).resolve().parent
src=Path(sys.argv[1]);dst=Path(sys.argv[2])
d=src.read_bytes();n=struct.unpack('<I',d[12:16])[0];assert d[16:20]==b'JSON'
j=json.loads(d[20:20+n]);blen=struct.unpack('<I',d[20+n:24+n])[0];assert d[24+n:28+n]==b'BIN\x00';oldb=d[28+n:28+n+blen];b=bytearray(oldb)
before=json.loads(json.dumps(j))
def rd(i):
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];s=v.get('byteOffset',0)+a.get('byteOffset',0);w={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']];t={5126:'<f4',5125:'<u4',5123:'<u2'}[a['componentType']];return np.frombuffer(b,dtype=t,count=a['count']*w,offset=s).reshape(-1,w).copy()
def append_view(raw,target=None):
 while len(b)%4:b.extend(b'\0')
 v={'buffer':0,'byteOffset':len(b),'byteLength':len(raw)}
 if target is not None:v['target']=target
 b.extend(raw);j['bufferViews'].append(v);return len(j['bufferViews'])-1
def append_tex(name):
 raw=(root/(name+'.png')).read_bytes()
 view=append_view(raw)
 j['images'].append({'name':name,'mimeType':'image/png','bufferView':view})
 j['textures'].append({'source':len(j['images'])-1})
 return len(j['textures'])-1
node=next(n for n in j['nodes'] if n.get('name')=='KnightHeaterShield')
mesh=j['meshes'][node['mesh']]
panel=next(p for p in mesh['primitives'] if j['materials'][p['material']]['name']=='Knight cloth')
pidx=mesh['primitives'].index(panel)
v=rd(panel['attributes']['POSITION']);nr=rd(panel['attributes']['NORMAL']);indices=rd(panel['indices']).reshape(-1,3)
assert v.shape==(132,3) and len(indices)==64
center=v.mean(0);_,_,axes=np.linalg.svd(v-center);q=(v-center)@axes.T
# Stabilize axes (long top-to-tip direction, normal pointing toward front).
if np.mean(np.abs(q[q[:,0]<np.quantile(q[:,0],.25),1]))<np.mean(np.abs(q[q[:,0]>np.quantile(q[:,0],.75),1])):
 axes[0]*=-1;q=(v-center)@axes.T
if (nr@axes[2]>.45).sum()<(nr@axes[2]<-.45).sum():
 axes[2]*=-1;q=(v-center)@axes.T
front=nr@axes[2]>.45
assert sum(np.all(front[indices],axis=1))==33
assert not np.any(np.any(front[indices],axis=1)&~np.all(front[indices],axis=1))
# Physical shape matches the design atlas; reserve edge padding for mipmaps.
uv=np.c_[q[:,1],q[:,0]];uv=(uv-uv.min(0))/(uv.max(0)-uv.min(0));uv[:,0]=np.where(front,.015+.47*uv[:,0],.515+.47*uv[:,0]);uv[:,1]=.015+.97*uv[:,1]
uv=uv.astype('<f4');vi=append_view(uv.tobytes(),34962)
j['accessors'].append({'bufferView':vi,'componentType':5126,'count':len(v),'type':'VEC2','min':uv.min(0).tolist(),'max':uv.max(0).tolist()})
panel['attributes']['TEXCOORD_0']=len(j['accessors'])-1
# If original tangent stream existed, it described old UV only. Importer
# derives tangents for the new UV; original normals and every other attribute stay.
assert 'TANGENT' not in panel['attributes']
albedo=append_tex('fallen_crest_atlas');orm=append_tex('fallen_crest_roughness');normal=append_tex('fallen_crest_normal')
j['materials'].append({'name':'Fallen Knight · scorched royal heraldry','pbrMetallicRoughness':{'baseColorFactor':[1,1,1,1],'baseColorTexture':{'index':albedo},'metallicFactor':0,'roughnessFactor':1.,'metallicRoughnessTexture':{'index':orm}},'normalTexture':{'index':normal,'scale':.52},'doubleSided':False})
panel['material']=len(j['materials'])-1
j['buffers'][0]['byteLength']=len(b)
# exact invariants across every legacy primitive, accessor, animation, rig
for key in ('animations','nodes','skins','scenes'):assert j[key]==before[key],key
for i,m in enumerate(before['meshes']):
 for k,p in enumerate(m['primitives']):
  new=j['meshes'][i]['primitives'][k]
  if i==node['mesh'] and k==pidx:
   plain=json.loads(json.dumps(new));plain['attributes']['TEXCOORD_0']=p['attributes']['TEXCOORD_0'];plain['material']=p['material'];assert plain==p
  else:assert p==new,(i,k)
assert j['accessors'][:len(before['accessors'])]==before['accessors']
assert j['bufferViews'][:len(before['bufferViews'])]==before['bufferViews']
assert bytes(b[:len(oldb)])==oldb
jraw=json.dumps(j,separators=(',',':'),ensure_ascii=False).encode();jraw+=b' '*((-len(jraw))%4)
b+=bytes((-len(b))%4);out=struct.pack('<4sII',b'glTF',2,12+8+len(jraw)+8+len(b))+struct.pack('<I4s',len(jraw),b'JSON')+jraw+struct.pack('<I4s',len(b),b'BIN\0')+b
dst.write_bytes(out)
print('exact original binary prefix, all geometry rig skins animations unmodified; shield panel UV/material only',len(v),len(indices),len(out),hashlib.sha256(out).hexdigest())
