"""Integrate original Blender chest relief (Dec 25 edit) in the existing Knight
without re-exporting or altering his animations or original geometry. All new
vertices inherit barycentrically interpolated source chest plate skin weights
and original gold trim material. Existing surface count stays unchanged."""
import sys,json,math,hashlib,copy
from pathlib import Path
import numpy as np
ROOT=Path(sys.argv[1]).resolve()
sys.path.insert(0,str(ROOT/'art'))
import hero_wanderer_polish_v22 as u
from hero_face_polish_v22 import compact_full_hero
from monster_shape_rework_v22 import skin_matrices

def unit(a):return a/np.maximum(np.linalg.norm(a,axis=-1,keepdims=True),1e-12)
def read(j,b,a):return {k:u.read_accessor(j,b,i) for k,i in a.items()}
def clips(j,b):
 return [(a['name'],[(s.get('interpolation','LINEAR'),u.read_accessor(j,b,s['input']).tobytes(),u.read_accessor(j,b,s['output']).tobytes()) for s in a['samplers']]) for a in j['animations']]
def edit(path,proto,T):
 j,b=u.glb_read(path); backup=clips(j,b)
 n=next(n for n in j['nodes'] if n['name']=='ForgedHeroBody'); mesh=j['meshes'][n['mesh']]
 source_count=len(mesh['primitives'])
 old_meshes=[]
 for mm in j['meshes']:
  old_meshes.append([(read(j,b,p['attributes']),u.read_accessor(j,b,p['indices'])) for p in mm['primitives']])
 a_parts=[];world_parts=[];faces=[];shift=0;trim=None
 for pr in mesh['primitives']:
  attrs=read(j,b,pr['attributes']);raw=attrs['POSITION'];world=(T@np.c_[raw,np.ones(len(raw))].T).T[:,:3]
  f=u.read_accessor(j,b,pr['indices']).reshape(-1,3).astype(int)+shift;faces.append(f);shift+=len(raw);a_parts.append(attrs);world_parts.append(world)
  if j['materials'][pr['material']]['name']=='Knight trim':trim=pr
 assert trim is not None
 world=np.concatenate(world_parts);f=np.concatenate(faces);alljoints=np.concatenate([a['JOINTS_0'] for a in a_parts]);allweights=np.concatenate([a['WEIGHTS_0'] for a in a_parts])
 # Project along +Y to the exact outer chest plate; no skinning on loose
 # cloth, since every projected point hits the first actual original face.
 tri=world[f];v0=tri[:,0,[0,2]];e1=tri[:,1,[0,2]]-v0;e2=tri[:,2,[0,2]]-v0
 den=e1[:,0]*e2[:,1]-e1[:,1]*e2[:,0];good=np.abs(den)>1e-10
 q=np.asarray(proto['vertices'],float);new_world=[];jj=[];ww=[];offsets=[];src_faces=[];src_barys=[]
 for i,p in enumerate(q):
  d=p[[0,2]]-v0
  s=np.divide(d[:,0]*e2[:,1]-d[:,1]*e2[:,0],den,out=np.zeros_like(den),where=good)
  t=np.divide(e1[:,0]*d[:,1]-e1[:,1]*d[:,0],den,out=np.zeros_like(den),where=good)
  hits=np.where(good&(s>=-1e-5)&(t>=-1e-5)&(s+t<=1.00001))[0]
  assert len(hits)>0,(i,p)
  by=tri[hits,0,1]+s[hits]*(tri[hits,1,1]-tri[hits,0,1])+t[hits]*(tri[hits,2,1]-tri[hits,0,1])
  ix=hits[np.argmax(by)];y=float(np.max(by));d0=float(p[1]-y);offsets.append(d0)
  assert .002<=d0<=.011,(i,d0,p)
  # Recess edges into near contact; bevel crown retains visible relief.
  depth=.0007 if i%4 in (0,3) else .0055
  v=p.copy();v[1]=y+depth;new_world.append(v)
  weights=np.array([1-s[ix]-t[ix],s[ix],t[ix]]);weights=np.maximum(weights,0);weights/=weights.sum()
  accum={}
  for vert,w in zip(f[ix],weights):
   for k,x in zip(alljoints[vert],allweights[vert]):
    if x>0:accum[int(k)]=accum.get(int(k),0.)+float(w*x)
  k=sorted(accum,key=accum.get,reverse=True)[:4];a=np.array([accum[y] for y in k]);a/=a.sum()
  jj.append(k+[0]*(4-len(k)));ww.append(list(a)+[0.]*(4-len(k)))
  src_faces.append(f[ix]);src_barys.append(weights)
 out=np.array(new_world);raw=(np.linalg.inv(T)@np.c_[out,np.ones(len(out))].T).T[:,:3]
 # Convert quads to triangles, correct face winding in the real authored
 # chest-rest coordinate frame and build bevel normals.
 ft=[]
 for a,b0,c,d in proto['faces']:
  for v in ([a,b0,c],[a,c,d]):
   x=out[v];fn=np.cross(x[1]-x[0],x[2]-x[0])
   if fn[1]<0:v=[v[0],v[2],v[1]]
   assert np.linalg.norm(fn)>1e-9
   ft.append(v)
 ft=np.array(ft);tn=np.cross(raw[ft[:,1]]-raw[ft[:,0]],raw[ft[:,2]]-raw[ft[:,0]])
 nm=np.zeros_like(raw)
 for k in range(3):np.add.at(nm,ft[:,k],tn)
 nm=unit(nm)
 assert np.min(np.linalg.norm(nm,axis=1))>.99
 # Existing authored gold texture tiles on the relief; no new draw or atlas.
 uv=np.c_[out[:,0]*3.4+.5,out[:,2]*3.4]
 ja=np.array(jj,np.uint16);wa=np.array(ww,np.float32)
 old=read(j,b,trim['attributes']);old_n=len(old['POSITION']);old_index=u.read_accessor(j,b,trim['indices'])
 adds={'POSITION':raw,'NORMAL':nm,'TEXCOORD_0':uv,'JOINTS_0':ja,'WEIGHTS_0':wa}
 for name,arr in adds.items():
  info=j['accessors'][trim['attributes'][name]]
  trim['attributes'][name]=u.acc(j,b,np.concatenate((old[name],arr)),info['type'],info['componentType'],34962)
 trim['indices']=u.acc(j,b,np.concatenate((old_index.ravel(),ft.ravel()+old_n)),'SCALAR',5123,34963)
 # Ensure actual default-pose ornament stays attached to its skinned source.
 G,_=u.globals_(j['nodes'])
 from monster_shape_rework_v22 import matrix_for_skin
 matrices=np.array(matrix_for_skin(j,b,G,n['skin']))
 def pose(raw,jj,ww):
  sm=np.sum(matrices[jj]*ww[:,:,None,None],axis=1)
  return (sm@np.c_[raw,np.ones(len(raw))][:,:,None])[:,:3,0]
 oldraw=(np.linalg.inv(T)@np.c_[world,np.ones(len(world))].T).T[:,:3]
 source_pose=pose(oldraw,alljoints,allweights)
 src_ref=np.sum(source_pose[np.array(src_faces)]*np.array(src_barys)[:,:,None],axis=1)
 newpose=pose(raw,ja,wa)
 err=np.linalg.norm(newpose-src_ref,axis=1)
 assert np.max(err)<.012, np.max(err)
 assert clips(j,b)==backup
 assert len(mesh['primitives'])==source_count
 # Geometry, material/rig data and animation accessors are retained byte
 # exactly; compact orphaned old trim streams only.
 j,b=compact_full_hero(j,b)
 assert clips(j,b)==backup
 for i,mm in enumerate(j['meshes']):
  for k,pr in enumerate(mm['primitives']):
   attrs=read(j,b,pr['attributes']);prior,inds=old_meshes[i][k]
   for key,oldarr in prior.items():assert np.array_equal(attrs[key][:len(oldarr)],oldarr),(i,k,key)
   assert np.array_equal(u.read_accessor(j,b,pr['indices'])[:len(inds)],inds)
 u.glb_write(path,j,b)
 return {'vertices_added':len(raw),'triangles_added':len(ft),'draw_surfaces_before_after':[source_count,len(mesh['primitives'])],
  'prototype_match_min_max_m':[float(min(offsets)),float(max(offsets))],
  'actual_default_pose_distance_m':{'max':float(err.max()),'mean':float(err.mean())},'clips_unchanged':len(backup),'original_source_geometry_byte_exact':True}
if __name__=='__main__':
 base=ROOT/'art/quality_v49'; prototype=json.loads((base/'chest_relief_blender.json').read_text())
 B=np.array(json.loads((base/'blender_rest_matrix.json').read_text()))
 T=B@np.array([[1,0,0,0],[0,0,-1,0],[0,1,0,0],[0,0,0,1.]])
 result={}
 for name in ['assets/actors/player_v22/hero_rigged.glb','assets/actors/player_v22/previews/hero_rigged.glb']:
  result[name]=edit(ROOT/name,prototype,T)
 print(json.dumps(result,indent=2))
