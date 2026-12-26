"""Original player-only warhorse shell for the cobalt Knight.
Existing game horse rest joints, skin bind matrices, tack positions remain
exact. No animation retargeting or external models. Smooth curved organic
skin and retain original rest vertices; merged tack surfaces for fewer draws.
Variant has no animations: the live original horse drives every pose.
"""
from pathlib import Path
import collections,io,json,sys
import numpy as np
from PIL import Image,ImageFilter
p=Path(sys.argv[1]);sys.path.insert(0,str(p/'art'))
import hero_wanderer_polish_v22 as u
from hero_face_polish_v22 import compact_full_hero
from monster_shape_rework_v22 import matrix_for_skin,skin_matrices
from monster_batch_materials_v22 import merge

def unit(a):return a/np.maximum(np.linalg.norm(a,axis=-1,keepdims=True),1e-10)
def raw_image(j,b,idx):
 im=j['images'][j['textures'][idx]['source']]
 view=j['bufferViews'][im['bufferView']];off=view.get('byteOffset',0)
 return Image.open(io.BytesIO(b[off:off+view['byteLength']])).convert('RGB')
def tex(j,b,im,name):
 buf=io.BytesIO();im.save(buf,format='PNG',optimize=True);return u.tex(j,b,buf.getvalue(),name)

src=p/'assets/actors/horse_rigged.glb';out=p/'assets/actors/player_v37/knight_warhorse.glb'
j,b=u.glb_read(src);G,_=u.globals_(j['nodes'])
# Source skin and all native mesh names preserved. Only player Knight uses.
body=next(n for n in j['nodes'] if n.get('name')=='Horse' and 'mesh'in n)
m=j['meshes'][body['mesh']];skin=body['skin'];matrices=np.array(matrix_for_skin(j,b,G,skin))
base=collections.defaultdict(list); data=[]
organic={'horse_rigged_main','horse_rigged_main_dark','horse_rigged_main_light','horse_rigged_muzzle'}
for pr in m['primitives']:
 a=pr['attributes'];vv=u.read_accessor(j,b,a['POSITION']);nn=u.read_accessor(j,b,a['NORMAL'])
 sm=skin_matrices(j,b,skin,G,a);w=(sm@np.c_[vv,np.ones(len(vv))][:,:,None])[:,:3,0]
 wn=unit((np.linalg.inv(sm[:,:3,:3]).transpose(0,2,1)@nn[:,:,None])[:,:,0])
 name=j['materials'][pr['material']]['name'];can=name in organic
 keys=[tuple(np.round(q,5)) for q in w]
 d={'pr':pr,'attrs':a,'v':vv,'n':nn,'w':w,'wn':wn,'keys':keys,'can':can,'name':name,
 'joints':u.read_accessor(j,b,a['JOINTS_0']),'weights':u.read_accessor(j,b,a['WEIGHTS_0']),
 'tri':u.read_accessor(j,b,pr['indices']).reshape(-1,3).astype(int)}
 data.append(d)
 if can:
  for k,norm in zip(keys,wn):base[k].append(norm)
# Average incident normals over same real rest point but preserve sharp
# creases. Shared boundary curve calculation uses a common normal across
# the body coat regions so material seams do not crack.
norms={}
for k,ns in base.items():
 ns=np.unique(np.round(np.asarray(ns),5),axis=0)
 norms[k]=unit(ns.sum(axis=0))
def packed_weights(a,b):
 values=collections.defaultdict(float)
 for i,w in zip(*a):values[int(i)]+=float(w)*.5
 for i,w in zip(*b):values[int(i)]+=float(w)*.5
 vals=sorted(values.items(),key=lambda x:(-x[1],x[0]))[:4];s=sum(w for _,w in vals)
 return np.array([i for i,_ in vals]+[0]*(4-len(vals)),np.uint16),np.array([w/s for _,w in vals]+[0.]*(4-len(vals)))
def texture_uv(world):
 # A seamless procedural fur weave is repeatable regardless of seams:
 # smooth chart along length of neck/body and leg height.
 return np.c_[world[:,2]*1.80+world[:,0]*.48,world[:,1]*2.15+world[:,0]*.63]
metrics={'source_surfaces':sum(len(j['meshes'][n['mesh']]['primitives']) for n in j['nodes'] if 'mesh'in n),'original_body_triangles':sum(len(x['tri']) for x in data),'max_midpoint_bulge':0.}
for d in data:
 pr,a,world,wn,keys=d['pr'],d['attrs'],d['w'],d['wn'],d['keys'];jt,wt=d['joints'],d['weights']
 # Keep eyes, mane, hooves and small distinct facial surfaces in exact
 # locations. Refine only coat, preserve every original corner anchor.
 if d['can']:
  smn=np.array([norms[k] if np.linalg.norm(norms[k])>.1 and np.dot(norms[k],n)>.05 else n for k,n in zip(keys,wn)])
  new_world=list(world);new_normal=list(smn);new_j=list(jt);new_w=list(wt);edge={};faces=[]
  def mid(i,k):
   ek=tuple(sorted((i,k)))
   if ek in edge:return edge[ek]
   point=(world[i]+world[k])*.5
   n0,n1=norms[keys[i]],norms[keys[k]]
   diff=world[k]-world[i];dot=np.dot(n0,n1)
   t0=diff-np.dot(diff,n0)*n0;t1=diff-np.dot(diff,n1)*n1
   bend=(t0-t1)*.125 if dot>.18 else np.zeros(3)
   # Don't shift foot contacts or delicate eye/muzzle attachments. Keep
   # upper saddle area close to original mount contact frame.
   if point[1]<.21 or point[2]<-1.12 and point[1]>1.47:bend*=.08
   if point[1]>1.25 and -.55<point[2]<.55:bend*=.40
   length=np.linalg.norm(bend)
   if length>.022:bend*=.022/length
   metrics['max_midpoint_bulge']=max(metrics['max_midpoint_bulge'],float(np.linalg.norm(bend)))
   jj,ww=packed_weights((jt[i],wt[i]),(jt[k],wt[k]))
   index=len(new_world);edge[ek]=index
   new_world.append(point+bend);new_normal.append(unit(smn[i]+smn[k]));new_j.append(jj);new_w.append(ww)
   return index
  for i,k,z in d['tri']:
   x,y,w=mid(i,k),mid(k,z),mid(z,i)
   faces.extend(((i,x,w),(x,k,y),(w,y,z),(x,y,w)))
  world=np.asarray(new_world);wn=unit(np.asarray(new_normal));jt=np.asarray(new_j,dtype=np.uint16);wt=np.asarray(new_w,dtype=np.float32)
  sm=np.sum(matrices[jt]*wt[:,:,None,None],axis=1)
  vv=(np.linalg.inv(sm)@np.c_[world,np.ones(len(world))][:,:,None])[:,:3,0]
  nn=unit((sm[:,:3,:3].transpose(0,2,1)@wn[:,:,None])[:,:,0])
  # Original vertex positions remain exact to float tolerance.
  assert np.max(np.abs(vv[:len(d['v'])]-d['v']))<2e-7
  f=np.asarray(faces,dtype=np.uint32)
  a['POSITION']=u.acc(j,b,vv,'VEC3',5126,34962);a['NORMAL']=u.acc(j,b,nn,'VEC3',5126,34962)
  a['JOINTS_0']=u.acc(j,b,jt,'VEC4',5123,34962);a['WEIGHTS_0']=u.acc(j,b,wt,'VEC4',5126,34962)
  pr['indices']=u.acc(j,b,f.ravel(),'SCALAR',5123 if len(vv)<65536 else 5125,34963)
 a['TEXCOORD_0']=u.acc(j,b,texture_uv(world),'VEC2',5126,34962)
# Original authored grain pattern retained, new obsidian colors. Main coat
# uses subtle directional fine hairs from deterministic local procedural
# noise. No third-party asset pixels are reproduced.
roles={
 'horse_rigged_main':([35,40,50],.65,.0),'horse_rigged_main_dark':([29,32,41],.71,.0),
 'horse_rigged_main_light':([44,48,57],.68,.0),'horse_rigged_hair':([20,24,32],.78,.0),
 'horse_rigged_muzzle':([29,30,36],.83,.0),'horse_rigged_hooves':([30,33,38],.63,.0),
 'Crimson saddle cloth':([19,49,164],.90,0.0),'Blackened horse barding':([41,46,58],.40,.76),
 'Forged horse trim':([186,130,48],.38,.69),'Old tack brass':([159,109,43],.50,.62),
 'Black saddle leather':([34,28,25],.86,.0)
}
rng=np.random.default_rng(3702)
for material in j['materials']:
 name=material['name']
 if name not in roles:continue
 color,rough,metal=roles[name];pr=material['pbrMetallicRoughness']
 source=raw_image(j,b,pr['baseColorTexture']['index']).resize((256,256),Image.Resampling.LANCZOS)
 l=np.asarray(source,dtype=float)@[.2126,.7152,.0722];d=np.clip(l/max(1.,np.median(l)),.55,1.6)
 if name.startswith('horse_rigged_') and name!='horse_rigged_hooves':
  noise=Image.fromarray(np.uint8(rng.integers(40,215,(256,96))))
  fiber=np.asarray(noise.resize((256,256),Image.Resampling.BILINEAR).filter(ImageFilter.GaussianBlur(.35)),dtype=float)/255-.5
  d*=1+fiber*.2
 rgb=np.clip(np.asarray(color)[None,None,:]*d[:,:,None],0,255).astype(np.uint8)
 pr['baseColorTexture']={'index':tex(j,b,Image.fromarray(rgb,'RGB'),'KnightWarhorse_'+name.replace(' ','_')+'_Albedo')}
 pr['baseColorFactor']=[1.,1.,1.,1.];pr['metallicFactor']=metal;pr['roughnessFactor']=rough
# Merge repeated same-schema saddle/rein and barding spans: exact positions,
# procedural player's variant only, fewer draw calls.
for n in j['nodes']:
 if 'mesh'in n:
  mesh=j['meshes'][n['mesh']]
  mesh['primitives']=merge(j,b,mesh['primitives'])
metrics['variant_surfaces']=sum(len(j['meshes'][n['mesh']]['primitives']) for n in j['nodes'] if 'mesh'in n)
metrics['variant_body_triangles']=sum(j['accessors'][pr['indices']]['count']//3 for pr in m['primitives'])
metrics['original_animations']=len(j['animations'])
j['animations']=[]
j,b=compact_full_hero(j,b);out.parent.mkdir(parents=True,exist_ok=True);u.glb_write(out,j,b)
metrics['bytes']=out.stat().st_size;print(json.dumps(metrics,indent=2))
(p/'QA/v37/V/horse_mesh_metrics.json').write_text(json.dumps(metrics,indent=2)+'\n')
