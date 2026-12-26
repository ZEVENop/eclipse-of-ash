"""Original mature cloth/leather art, fitting existing under-sleeve/waist
cloth beneath real outer vambraces and belts. No copied art, new geometry,
materials, draw surfaces, rig, clips, class weapon or gameplay changes."""
from pathlib import Path
import sys,hashlib,io,json,copy
import numpy as np
from PIL import Image
root=Path(sys.argv[1]).resolve();sys.path.insert(0,str(root/'art'))
import hero_wanderer_polish_v22 as u
from hero_face_polish_v22 import compact_full_hero
def unit(a):return a/np.maximum(np.linalg.norm(a,axis=-1,keepdims=True),1e-12)
def smooth(x):x=np.clip(x,0,1);return x*x*(3-2*x)
def normal_map(style):
 n=192;y,x=np.mgrid[0:n,0:n];rng=np.random.default_rng(8174 if style=='wool' else 9123)
 if style=='wool':
  # Subtle basket/twill weave, low frequency natural variation.
  phase=.32*np.sin(y*.11)+.22*np.cos(x*.14)
  warp=np.sin(2*np.pi*x/6+phase);weft=np.sin(2*np.pi*y/6-.35*warp)
  height=.006*warp+.005*weft+.004*warp*weft+.002*rng.normal(0,1,(n,n))
 else:
  # Fine leather pores and directionally brushed weathering without
  # an exaggerated repeating bump pattern.
  grain=rng.normal(0,1,(n,n))
  height=.004*np.sin(x*.86+y*.55)*np.cos(x*.41-y*.77)+.003*grain
 dy,dx=np.gradient(height);normal=np.stack([-dx*28,dy*28,np.ones_like(dx)],axis=-1);normal=unit(normal)*.5+.5
 out=io.BytesIO();Image.fromarray(np.clip(normal*255,0,255).astype(np.uint8),'RGB').save(out,format='PNG',optimize=True);return out.getvalue()
def arr(j,b,pr):return {k:u.read_accessor(j,b,i) for k,i in pr['attributes'].items()}
def clip(j,b):
 return [(a['name'],[(u.read_accessor(j,b,s['input']).tobytes(),u.read_accessor(j,b,s['output']).tobytes()) for s in a['samplers']]) for a in j['animations']]
def snapshot(j,b,pr):return {**{k:v.tobytes() for k,v in arr(j,b,pr).items()},'ix':u.read_accessor(j,b,pr['indices']).tobytes(),'mat':j['materials'][pr['material']]['name']}
palette={
 'mage':{'main':(.69,.63,.76),'sleeve':(.65,.61,.75),'skirt':(.68,.60,.76),'mantle':(.63,.58,.73),'thread':(.65,.56,.41),'leather':(.66,.57,.49),'metal':(.75,.67,.51),'wood':(.65,.57,.49),'shadow':(.87,.84,.89),'weave':(.79,.74,.82)},
 'elf':{'main':(.65,.75,.61),'sleeve':(.64,.72,.62),'skirt':(.66,.76,.63),'mantle':(.64,.73,.58),'thread':(.68,.62,.46),'leather':(.64,.54,.46),'metal':(.72,.72,.62),'wood':(.65,.58,.48),'shadow':(.90,.88,.80)}
}
def build(path,tag):
 j,b=u.glb_read(path);nodes=copy.deepcopy(j['nodes']);clips=clip(j,b)
 target='V22PilgrimShoulderMantle' if tag=='mage' else 'V22RangerCarryHarness'
 other={n['name']:[snapshot(j,b,p) for p in j['meshes'][n['mesh']]['primitives']] for n in j['nodes'] if 'mesh'in n and n['name']!=target}
 G,_=u.globals_(j['nodes']);N={n['name']:i for i,n in enumerate(j['nodes'])};skin=j['skins'][0]
 names=[j['nodes'][i]['name'] for i in skin['joints']]
 ib=u.read_accessor(j,b,skin['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1);M=np.array([G[i]@ib[k] for k,i in enumerate(skin['joints'])])
 mesh=next(m for m in j['meshes'] if m['name']==target);stats={}
 for pr in mesh['primitives']:
  mat=j['materials'][pr['material']]['name'];role=mat.rsplit('_',1)[-1]
  if role not in ['sleeve','main']:continue
  a=arr(j,b,pr);pos=a['POSITION'].copy();nor=a['NORMAL'].copy();joints=a['JOINTS_0'];weights=a['WEIGHTS_0']
  mixed=(M[joints]*weights[:,:,None,None]).sum(1)
  q=np.einsum('nij,nj->ni',mixed,np.c_[pos,np.ones(len(pos))])[:,:3]
  dominant=joints[np.arange(len(joints)),weights.argmax(1)]
  factors=np.ones(len(q));center=np.zeros_like(q);ax=np.zeros_like(q)
  if role=='sleeve':
   for side in ['L','R']:
    e=G[N['LowerArm.'+side]][:3,3];w=G[N['Wrist.'+side]][:3,3];d=unit(w-e)
    t=(q-e)@d/np.linalg.norm(w-e)
    mask=np.isin(dominant,[names.index('UpperArm.'+side),names.index('LowerArm.'+side)])
    t0=.64 if tag=='mage' else .20
    influence=smooth((t-(t0-.04))/.07)*smooth((.99-t)/.07)
    factors[mask]=1-.19*influence[mask]
    center[mask]=e+((q[mask]-e)@d)[:,None]*d;ax[mask]=d
  else:
   h=G[N['Hips']][:3,3];c=G[N['Chest']][:3,3];sx=1.06 if tag=='elf' else 1.
   cc=(h+c)*.5;cc[2]=-.065*sx;by=h[1]+.045
   dist=np.abs(q[:,1]-by);influence=1-smooth((dist-.023)/.025)
   factors=1-.11*influence
   center=np.c_[np.full(len(q),cc[0]),q[:,1],np.full(len(q),cc[2])];ax[:]=[0,1,0]
  mask=factors<.999999
  assert mask.any()
  # Actual source garment is a skinned rest-space shape; refit the overlaid
  # sleeve/padded waist only where it lives below the outer fitted leather.
  q2=center[mask]+(q[mask]-center[mask])*factors[mask,None]
  inv=np.linalg.inv(mixed[mask]);pos[mask]=np.einsum('nij,nj->ni',inv,np.c_[q2,np.ones(len(q2))])[:,:3]
  # Local normal under the world rest radial resize.
  E=np.eye(3)[None,:,:];d=ax[mask];project=d[:,:,None]*d[:,None,:]
  A=project+factors[mask,None,None]*(E-project)
  rawT=inv[:,:3,:3]@A@mixed[mask,:3,:3]
  nor[mask]=unit(np.einsum('ni,nij->nj',nor[mask],np.linalg.inv(rawT)))
  for k,v in [('POSITION',pos),('NORMAL',nor)]:
   pr['attributes'][k]=u.acc(j,b,v,'VEC3',5126,34962)
  stats[role]={'changed':int(mask.sum()),'max_rest_displacement_m':float(np.linalg.norm(q2-q[mask],axis=1).max())}
 # New two original shared micro-normal maps per hero. No additional
 # materials or surfaces; no screen shader or high-poly decoration.
 wool=u.tex(j,b,normal_map('wool'),f'CK_{tag}_wool_normal')
 leather=u.tex(j,b,normal_map('leather'),f'CK_{tag}_leather_normal')
 for mat in j['materials']:
  name=mat['name']
  if name.startswith('V22_'+tag+'_'):
   role=name.rsplit('_',1)[-1]
   if role in palette[tag]:mat['pbrMetallicRoughness']['baseColorFactor']=[*palette[tag][role],1.]
   if role in ['main','sleeve','skirt','mantle','weave']:
    mat['normalTexture']={'index':wool,'scale':.22}
   elif role in ['leather','wood']:
    mat['normalTexture']={'index':leather,'scale':.18}
   elif role=='metal':mat['pbrMetallicRoughness']['roughnessFactor']=.68
  elif 'weathered natural skin' in name:
   # Keep all facial geometry and authentic pores; bring harsh white
   # highlights down to warm, weathered natural adult skin.
   mat['pbrMetallicRoughness']['baseColorFactor']=[.77,.69,.63,1.] if tag=='mage' else [.80,.75,.68,1.]
   mat['pbrMetallicRoughness']['roughnessFactor']=.88;mat['normalTexture']['scale']=.21
  elif 'warm sclera' in name:
   mat['pbrMetallicRoughness']['baseColorFactor']=[.64,.67,.68,1.]
 j,b=compact_full_hero(j,b)
 assert j['nodes']==nodes and clip(j,b)==clips
 assert {n['name']:[snapshot(j,b,p) for p in j['meshes'][n['mesh']]['primitives']] for n in j['nodes'] if 'mesh'in n and n['name']!=target}==other
 u.glb_write(path,j,b);print(path,'authored fit',stats,'clips',len(clips),'other meshes exact',len(other),flush=True)
for tag in ['mage','elf']:
 for name in [f'assets/actors/player_v22/{tag}.glb',f'assets/actors/player_v22/previews/{tag}.glb']:build(root/name,tag)
