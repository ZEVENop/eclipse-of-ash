"""Create an original three-neck variant of the existing CC0 Cethiel dragon.
The side heads use genuine source anatomy, textures, skin, and cloned
articulated neck and jaw animation channels (not separate dragons).
Source attribution remains in actors_attribution.md.
"""
import copy, json, struct
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation as R

BASE=Path(__file__).resolve().parent.parent
source=BASE/'assets/actors/dragon.glb'
out=BASE/'assets/actors/dragon_hydra.glb'
raw=source.read_bytes()
n,_=struct.unpack_from('<II',raw,12); j=json.loads(raw[20:20+n]); binary=bytearray(raw[28+n:])
sizes={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
ct={5126:'<f4',5121:'u1',5123:'<u2',5125:'<u4'}
def rd(i):
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']]
 dt=np.dtype(ct[a['componentType']]);w=sizes[a['type']]
 return np.ndarray((a['count'],w),dt,buffer=binary,offset=v.get('byteOffset',0)+a.get('byteOffset',0),strides=(v.get('byteStride',dt.itemsize*w),dt.itemsize)).copy()
def add(a,kind,component=5126,target=None):
 a=np.asarray(a,dtype=ct[component]).reshape(-1,sizes[kind]);binary.extend(b'\0'*(-len(binary)%4))
 v={'buffer':0,'byteOffset':len(binary),'byteLength':a.nbytes}
 if target:v['target']=target
 binary.extend(a.tobytes());vi=len(j['bufferViews']);j['bufferViews'].append(v)
 b={'bufferView':vi,'componentType':component,'count':len(a),'type':kind}
 if kind in ('SCALAR','VEC3'):b.update(min=a.min(0).tolist(),max=a.max(0).tolist())
 j['accessors'].append(b);return len(j['accessors'])-1
def mat(node):
 t=np.eye(4);t[:3,:3]=R.from_quat(node.get('rotation',[0,0,0,1])).as_matrix()@np.diag(node.get('scale',[1,1,1]));t[:3,3]=node.get('translation',[0,0,0]);return t
def set_tr(node,m):
 node['translation']=m[:3,3].tolist()
 scale=np.linalg.norm(m[:3,:3],axis=0);node['scale']=scale.tolist()
 node['rotation']=R.from_matrix(m[:3,:3]/scale).as_quat().tolist()
skin=j['skins'][0]; oldj=list(skin['joints']); ib=rd(skin['inverseBindMatrices'])
p=j['meshes'][0]['primitives'][0];attrs={k:rd(i) for k,i in p['attributes'].items()}
tri=rd(p['indices']).reshape(-1,3); pos=attrs['POSITION']; joint=attrs['JOINTS_0']; weights=attrs['WEIGHTS_0']
# Only the branch from neck1 to the jaws, including all enclosing head tris.
neck_idx=list(range(22,28)); neck_nodes=[oldj[i] for i in neck_idx]
dominance=(weights*np.isin(joint,neck_idx)).sum(axis=1)
mask=(dominance>.32)&(pos[:,1]>-.075)
selection=tri[np.all(mask[tri],axis=1)]
ids=np.unique(selection); rev=np.full(len(pos),-1);rev[ids]=np.arange(len(ids))
small_tri=rev[selection]
orig_animations=[copy.deepcopy(a) for a in j['animations']]
original_nodes=copy.deepcopy(j['nodes'])
base_i=oldj[0]; parent_bind=np.linalg.inv(ib[0].reshape(4,4).T)
pivot=np.linalg.inv(ib[22].reshape(4,4).T)[:3,3]
new_attrs={k:[v] for k,v in attrs.items()}; new_ib=[ib]; new_tri=[tri]
for sign,suffix in [(-1,'l'),(1,'r')]:
 # Spread the necks outward while their roots still emerge from the shoulders.
 C=np.eye(4);C[:3,:3]=R.from_euler('y',sign*48,degrees=True).as_matrix()
 C[:3,3]=pivot-C[:3,:3]@pivot+np.array([sign*.055,-.015,-.015])
 A=np.linalg.inv(parent_bind)@C@parent_bind
 node_map={};idx_map={}
 for old_idx,old_node in zip(neck_idx,neck_nodes):
  node_map[old_node]=len(j['nodes']);idx_map[old_idx]=len(skin['joints'])
  node=copy.deepcopy(original_nodes[old_node]);node['name']+='_'+suffix
  j['nodes'].append(node);skin['joints'].append(node_map[old_node])
 for old_node,new_node in node_map.items():
  nd=j['nodes'][new_node]
  if 'children' in nd:nd['children']=[node_map[x] for x in nd['children']]
  if old_node==oldj[22]:
   set_tr(nd,A@mat(nd));j['nodes'][base_i]['children'].append(new_node)
 for old_idx in neck_idx:
  nii=ib[old_idx].reshape(4,4).T@np.linalg.inv(C)
  new_ib.append(nii.T.reshape(1,16))
 for a,orig in zip(j['animations'],orig_animations):
  for ch in orig['channels']:
   old=ch['target']['node']
   if old not in node_map:continue
   ch=copy.deepcopy(ch);ch['target']['node']=node_map[old]
   if old==oldj[22] and ch['target']['path'] in ('rotation','translation'):
    sam=copy.deepcopy(orig['samplers'][ch['sampler']]);vals=rd(sam['output'])
    if ch['target']['path']=='rotation':
     outvals=(R.from_matrix(A[:3,:3]) * R.from_quat(vals)).as_quat();kind='VEC4'
    else:
     outvals=vals@A[:3,:3].T+A[:3,3];kind='VEC3'
    sam['output']=add(outvals,kind);ch['sampler']=len(a['samplers']);a['samplers'].append(sam)
   a['channels'].append(ch)
 offset=sum(len(v) for v in new_attrs['POSITION']);new_tri.append(small_tri+offset)
 for k,v in attrs.items():
  vv=v[ids].copy()
  if k=='POSITION': vv=vv@C[:3,:3].T+C[:3,3]
  elif k=='NORMAL':vv=vv@C[:3,:3].T
  elif k=='JOINTS_0':
   for old_idx,new_idx in idx_map.items():vv[vv==old_idx]=new_idx
  new_attrs[k].append(vv)
skin['inverseBindMatrices']=add(np.concatenate(new_ib),'MAT4')
for k,vs in new_attrs.items():
 a=j['accessors'][p['attributes'][k]];p['attributes'][k]=add(np.concatenate(vs),a['type'],a['componentType'],34962)
p['indices']=add(np.concatenate(new_tri).reshape(-1,1),'SCALAR',5123,34963)
j['asset']['generator']='Eclipse Hydra: CC0 Cethiel dragon articulated derivative'
j['meshes'][0]['name']='ThreeHeadedEmberHydra'
binary.extend(b'\0'*(-len(binary)%4));j['buffers']=[{'byteLength':len(binary)}]
meta=json.dumps(j, separators=(',',':')).encode();meta+=b' '*(-len(meta)%4)
out.write_bytes(struct.pack('<4sII',b'glTF',2,12+8+len(meta)+8+len(binary))+struct.pack('<II',len(meta),0x4E4F534A)+meta+struct.pack('<II',len(binary),0x004E4942)+binary)
print('Hydra',len(skin['joints']),'bones',sum(len(v) for v in new_attrs['POSITION']),'vertices',len(selection),'triangles per extra neck')
# Single headed snow-white and obsidian-black Cethiel variants, preserving
# the same authored 32-joint body, wing and bite animations.
for src,name,col in [(source,"dragon_onyx", [.20,.16,.25,1]),(BASE/'assets/actors/dragon_frost.glb',"dragon_ivory",[.94,.97,1.,1])]:
 b=src.read_bytes(); n,_=struct.unpack_from('<II',b,12); v=json.loads(b[20:20+n]); bn,k=struct.unpack_from('<II',b,20+n)
 for m in v['materials']:
  p=m['pbrMetallicRoughness'];p['baseColorFactor']=col;p['roughnessFactor']=.34 if name=='dragon_onyx' else .64;p['metallicFactor']=.48 if name=='dragon_onyx' else .11
 mm=json.dumps(v,separators=(',',':')).encode();mm+=b' '*(-len(mm)%4);data=b[28+n:28+n+bn]
 (BASE/'assets/actors'/f'{name}.glb').write_bytes(struct.pack('<4sII',b'glTF',2,12+8+len(mm)+8+len(data))+struct.pack('<II',len(mm),0x4E4F534A)+mm+struct.pack('<II',len(data),0x004E4942)+data)
# Repaint the existing licensed atlas (never replace the anatomy) so the three
# species read at night, as opposed to all using the source almost-black skin.
from io import BytesIO
from PIL import Image, ImageFilter
def repaint(path,kind):
 raw=path.read_bytes();n,_=struct.unpack_from('<II',raw,12);g=json.loads(raw[20:20+n]);bn,_=struct.unpack_from('<II',raw,20+n);bin=bytearray(raw[28+n:28+n+bn])
 image=g['images'][0];view=g['bufferViews'][image['bufferView']]
 old=Image.open(BytesIO(bin[view.get('byteOffset',0):view.get('byteOffset',0)+view['byteLength']])).convert("RGBA")
 a=np.asarray(old).astype(float)/255.; rgb=a[:,:,:3];gray=rgb@np.array([.2126,.7152,.0722])
 # Existing atlas is near black. Curves keep bright plates, sculptural cracks and belly separation.
 y=np.clip(gray*2.9,0,1)**.64
 # Avoid discoloring padding white texels and retain the original alpha if present.
 inside=gray<.96
 if kind=='red':
  cols=np.stack([.065+.78*y,.012+.17*y**1.6,.035+.10*y],axis=-1)
 elif kind=='white':
  cols=np.stack([.38+.70*y,.45+.66*y,.55+.58*y],axis=-1)
 else:
  cols=np.stack([.026+.24*y,.022+.18*y,.055+.34*y],axis=-1)
 # Add a quiet specular-like scale sheen without obscuring original contours.
 edge=np.clip(gray-np.asarray(old.convert("L").filter(ImageFilter.GaussianBlur(1.2)),float)/255.,0,.12)*.8
 cols+=edge[:,:,None]
 cols[~inside]=rgb[~inside]
 outa=np.concatenate([np.clip(cols,0,1),a[:,:,3:]],axis=-1)
 buf=BytesIO();Image.fromarray((outa*255).astype("uint8"),'RGBA').save(buf,format="PNG",optimize=True)
 bin.extend(b'\0'*(-len(bin)%4));offset=len(bin);data=buf.getvalue();bin.extend(data);bin.extend(b'\0'*(-len(bin)%4))
 viewi=len(g['bufferViews']);g['bufferViews'].append({'buffer':0,'byteOffset':offset,'byteLength':len(data)})
 image['bufferView']=viewi;image['name']='Astral_'+kind+'_scales';image['mimeType']='image/png'
 for m in g['materials']:
  q=m['pbrMetallicRoughness'];q['baseColorFactor']=[1,1,1,1];q['metallicFactor']=.20 if kind!='black' else .42;q['roughnessFactor']=.65 if kind!='black' else .40
  m['emissiveTexture']=copy.deepcopy(q['baseColorTexture'])
  m['emissiveFactor']=[.13,.035,.025] if kind=='red' else ([.14,.17,.21] if kind=='white' else [.12,.08,.20])
 g['buffers']=[{'byteLength':len(bin)}];m=json.dumps(g,separators=(',',':')).encode();m+=b' '*(-len(m)%4)
 path.write_bytes(struct.pack('<4sII',b'glTF',2,12+8+len(m)+8+len(bin))+struct.pack('<II',len(m),0x4E4F534A)+m+struct.pack('<II',len(bin),0x004E4942)+bin)
for name,col in [('dragon_hydra','red'),('dragon_ivory','white'),('dragon_onyx','black')]:repaint(BASE/'assets/actors'/f'{name}.glb',col)
