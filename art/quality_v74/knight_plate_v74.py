"""Knight-only authored shape and material refinement.
Original adult rig, source moves, grip, collision reach and true gear remain.
"""
from pathlib import Path
import sys,io,json
import numpy as np
from PIL import Image
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
p=Path(sys.argv[1])
sys.path.insert(0,str(p/'art'))
import hero_wanderer_polish_v22 as u
from hero_face_polish_v22 import compact_full_hero
from monster_shape_rework_v22 import skin_matrices,unit
def smooth(a,b,x):t=np.clip((x-a)/(b-a),0,1);return t*t*(3-2*t)
def read(j,b,a):return {k:u.read_accessor(j,b,i) for k,i in a.items()}
def image_for(j,b,tex):
 i=j['images'][j['textures'][tex]['source']];v=j['bufferViews'][i['bufferView']];start=v.get('byteOffset',0)
 return Image.open(io.BytesIO(b[start:start+v['byteLength']])).convert('RGB')
def image_put(j,b,im,name):
 o=io.BytesIO();im.save(o,format='PNG',optimize=True);return u.tex(j,b,o.getvalue(),name)
def edit(path):
 j,b=u.glb_read(path);G,_=u.globals_(j['nodes']);joints=j['skins'][0]['joints']
 bones={j['nodes'][i]['name']:G[i][:3,3] for i in joints}
 head=bones['Head'];hd=joints.index(next(i for i in joints if j['nodes'][i]['name']=='Head'))
 g=(bones['Wrist.R']+np.mean([bones[n+'2.R'] for n in ['Index','Middle','Ring','Pinky']],axis=0))*.5
 d=unit(bones['Index2.R']-bones['Pinky2.R']);U=unit(np.cross(d,[0,0,1] if abs(d[2])<.91 else [0,1,0]));V=unit(np.cross(U,d))
 stats={}
 # Existing original steel normal/roughness textures remain. Oxidized steel
 # responds to light rather than flattening into black in GL compatibility.
 style={'Knight steel':([77,85,100],.53,.66),'Knight edge':([146,158,174],.45,.66),
 'Knight mail':([66,69,76],.76,.44),'Knight trim':([178,136,68],.52,.63),
 'Knight Forged Longsword Bevel':([188,195,205],.34,.69),'Knight Recessed Steel Fuller':([100,114,130],.47,.64)}
 for m in j['materials']:
  name=m.get('name','')
  if name not in style:continue
  c,r,metal=style[name];pr=m['pbrMetallicRoughness'];old=image_for(j,b,pr['baseColorTexture']['index'])
  raw=np.asarray(old,float);lum=raw@np.array([.2126,.7152,.0722]);contrast=np.clip(lum/max(1,np.median(lum)),.38,1.85)**.90
  rgb=np.clip(contrast[:,:,None]*np.array(c)[None,None,:],0,255).astype(np.uint8)
  pr['baseColorTexture']={'index':image_put(j,b,Image.fromarray(rgb),'CobaltKnight_BH_'+name.replace(' ','_')+'_Albedo')}
  pr['baseColorFactor']=[1,1,1,1];pr['roughnessFactor']=r;pr['metallicFactor']=metal
 # Blade is 20% broader at the shoulders with unchanged axial tip, grip,
 # guard and existing recessed 3D fuller. No change to physical contact length.
 sword=next(n for n in j['nodes'] if n.get('name')=='Sword')
 for pr in j['meshes'][sword['mesh']]['primitives']:
  name=j['materials'][pr['material']]['name']
  if name not in ['Knight Forged Longsword Bevel','Knight Recessed Steel Fuller']:continue
  a=pr['attributes'];av=read(j,b,a);sm=skin_matrices(j,b,sword['skin'],G,a)
  w=(sm@np.c_[av['POSITION'],np.ones(len(av['POSITION']))][:,:,None])[:,:3,0]
  def deform(x):
   z=x-g;t=z@d;k=1+.20*smooth(.13,.34,t)*(1-smooth(1.09,1.2229,t))
   return g+t[:,None]*d+(z@U*k)[:,None]*U+(z@V*(1+.08*(k-1)/.20))[:,None]*V
  nw=deform(w);inv=np.linalg.inv(sm)
  np0=(inv@np.c_[nw,np.ones(len(w))][:,:,None])[:,:3,0]
  eps=1e-4;J=np.empty((len(w),3,3))
  for i in range(3):
   e=np.eye(3)[i]*eps;J[:,:,i]=(deform(w+e)-deform(w-e))/(2*eps)
  T=inv[:,:3,:3]@J@sm[:,:3,:3]
  norm=unit((np.linalg.inv(T).transpose(0,2,1)@av['NORMAL'][:,:,None])[:,:,0])
  a['POSITION']=u.acc(j,b,np0,'VEC3',5126,34962);a['NORMAL']=u.acc(j,b,norm,'VEC3',5126,34962)
  if 'TANGENT' in av:
   t=av['TANGENT'];t[:,:3]=unit((T@t[:,:3,None])[:,:,0]);a['TANGENT']=u.acc(j,b,t,'VEC4',5126,34962)
  assert abs(((nw-g)@d).max()-((w-g)@d).max())<1e-7
  stats[name]={'width_old':float(np.ptp((w-g)@U)),'width_new':float(np.ptp((nw-g)@U)),'tip':float(((w-g)@d).max())}
 # Helm brow plate and forged central visor bar are full authored components.
 # Switch their material to already existing readable burnished trim, not
 # arbitrary triangle strips or new draw calls. Preserve all geometry.
 body=next(n for n in j['nodes'] if n.get('name')=='ForgedHeroBody');mesh=j['meshes'][body['mesh']]
 pr=next(q for q in mesh['primitives'] if j['materials'][q['material']]['name']=='Knight steel')
 edge=next(q for q in mesh['primitives'] if j['materials'][q['material']]['name']=='Knight edge')
 a=pr['attributes'];av=read(j,b,a);sm=skin_matrices(j,b,body['skin'],G,a)
 w=(sm@np.c_[av['POSITION'],np.ones(len(av['POSITION']))][:,:,None])[:,:3,0]
 f=u.read_accessor(j,b,pr['indices']).reshape(-1,3).astype(int)
 _,ix=np.unique(np.round(w,5),axis=0,return_inverse=True);ff=ix[f]
 e=np.concatenate([ff[:,[0,1]],ff[:,[1,2]],ff[:,[2,0]]]);N=max(ix)+1
 _,cc=connected_components(coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),shape=(N,N)),directed=False)
 labels=cc[ix];parts=[]
 for k in np.unique(labels):
  mask=labels==k
  if not np.all(np.sum(np.where(av['JOINTS_0'][mask]==hd,av['WEIGHTS_0'][mask],0),axis=1)>.95):continue
  lo=w[mask].min(0);hi=w[mask].max(0)
  brow=lo[1]>head[1]+.13 and hi[1]<head[1]+.19 and hi[0]-lo[0]>.17 and hi[2]<head[2]-.085
  ridge=hi[0]-lo[0]<.073 and lo[1]>head[1]-.005 and hi[1]<head[1]+.15 and hi[2]<head[2]-.11
  if brow or ridge:parts.append(k)
 fm=np.isin(labels[f],parts).all(1)
 assert fm.sum()==356,int(fm.sum())
 # Preserve exact underlying indices and vertex attribute schema; existing
 # materials keep surface count unchanged, exact rest geometry.
 oldref=np.unique(f[~fm]);movref=np.unique(f[fm]);rem=np.full(len(w),-1);rem[oldref]=np.arange(len(oldref))
 rem2=np.full(len(w),-1);rem2[movref]=np.arange(len(movref))
 ev=read(j,b,edge['attributes']);assert set(ev)==set(av)
 def put(attrs,values):return {k:u.acc(j,b,data,j['accessors'][attrs[k]]['type'],j['accessors'][attrs[k]]['componentType'],34962) for k,data in values.items()}
 pr['attributes']=put(a,{k:v[oldref] for k,v in av.items()});pr['indices']=u.acc(j,b,rem[f[~fm]].ravel(),'SCALAR',5123,34963)
 ea=edge['attributes'];ei=u.read_accessor(j,b,edge['indices']);off=len(ev['POSITION'])
 edge['attributes']=put(ea,{k:np.concatenate((v,av[k][movref])) for k,v in ev.items()})
 edge['indices']=u.acc(j,b,np.r_[ei.ravel(),(rem2[f[fm]]+off).ravel()],'SCALAR',5123,34963)
 stats['helmet_burnished_triangles']=int(fm.sum());stats['clips']=len(j['animations'])
 j,b=compact_full_hero(j,b);u.glb_write(path,j,b);return stats
for file in [p/'assets/actors/player_v22/hero_rigged.glb',p/'assets/actors/player_v22/previews/hero_rigged.glb']:
 print(file,edit(file))
