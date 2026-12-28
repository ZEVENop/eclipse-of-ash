"""Only the six unique target accessor regions of the original Fallen cloth.
No base vertices, material, indices, armature, skin, clips or other bytes change.
"""
from pathlib import Path
import copy, json, hashlib, struct, sys
import numpy as np
root=Path(sys.argv[1]).resolve()
sys.path.insert(0,str(root/'art'))
import hero_wanderer_polish_v22 as u
from monster_shape_rework_v22 import skin_matrices
p=root/'assets/actors/player_v22/fallen_knight.glb'
old=p.read_bytes()
j,b=u.glb_read(p);origj=copy.deepcopy(j);origb=bytes(b)
G,_=u.globals_(j['nodes'])
node=next(n for n in j['nodes'] if n.get('name')=='ThickTatteredCloak')
mesh=j['meshes'][node['mesh']]
pr=next(pr for pr in mesh['primitives'] if j['materials'][pr['material']]['name']=='Knight cloth')
a=pr['attributes'];v=u.read_accessor(j,b,a['POSITION']);nn=u.read_accessor(j,b,a['NORMAL'])
f=u.read_accessor(j,b,pr['indices']).reshape(-1,3).astype(int)
sm=skin_matrices(j,b,node['skin'],G,a)
def unit(x):return x/np.maximum(np.linalg.norm(x,axis=-1,keepdims=True),1e-12)
def world(w):return (sm@np.c_[w,np.ones(len(w))][:,:,None])[:,:3,0]
def mesh_normal(w):
 tri=w[f];face=np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0]);out=np.zeros_like(w)
 for k in range(3):np.add.at(out,f[:,k],face)
 return unit(out)
x=world(v)
refn=unit((np.linalg.inv(sm[:,:3,:3]).transpose(0,2,1)@nn[:,:,None])[:,:,0])
sign=np.where((mesh_normal(x)*refn).sum(1)>0,1.,-1.)[:,None]
def norm(w):return unit((sm[:,:3,:3].transpose(0,2,1)@(mesh_normal(w)*sign)[:,:,None])[:,:,0])
ranges=[];metrics=[]
b=bytearray(b)
def put(i,values):
 ac=j['accessors'][i];bv=j['bufferViews'][ac['bufferView']]
 assert ac['componentType']==5126 and ac['type']=='VEC3' and not bv.get('byteStride')
 t=values.astype('<f4');start=bv.get('byteOffset',0)+ac.get('byteOffset',0);end=start+t.nbytes
 assert ac['count']==len(t) and bv['byteLength']==t.nbytes
 b[start:end]=t.tobytes()
 ac['min']=t.min(0).tolist();ac['max']=t.max(0).tolist()
 ranges.append((start,end,i))
for target,factor in zip(pr['targets'],(1.40,2.25,2.25)):
 dp=u.read_accessor(j,origb,target['POSITION']).astype(float)
 dn=u.read_accessor(j,origb,target['NORMAL']).astype(float)
 old_pos=world(v+dp);new_delta=dp*factor;new_pos=world(v+new_delta)
 pinned=np.linalg.norm(dp,axis=1)<1e-10
 assert pinned.sum()>=48 and np.max(np.abs(new_delta[pinned]))==0
 old_computed=norm(old_pos)-nn
 # New normals follow deformed cloth, preserve stored original baseline normals.
 new_norm=unit(unit(nn+dn)+(norm(new_pos)-norm(old_pos)))-nn
 assert np.isfinite(new_norm).all() and np.max(np.abs(new_norm))<2.
 tri=new_pos[f];area=np.linalg.norm(np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0]),axis=1)
 assert area.min()>1e-7
 metrics.append({'factor':factor,'pinned_vertices':int(pinned.sum()),'old_world_max_m':float(np.linalg.norm(old_pos-x,axis=1).max()),'new_world_max_m':float(np.linalg.norm(new_pos-x,axis=1).max()),'min_triangle_area2':float(area.min()),'old_normal_recompute_error':float(np.max(np.abs(old_computed-dn)))})
 put(target['POSITION'],new_delta);put(target['NORMAL'],new_norm)
# Verify unchanged JSON sections/accessor identities and exact original binary prefix except six ranges.
changed={i for _,_,i in ranges}
for i,(a0,a1) in enumerate(zip(origj['accessors'],j['accessors'])):
 if i not in changed:assert a0==a1
 else:assert {k:v for k,v in a0.items() if k not in ('min','max')}=={k:v for k,v in a1.items() if k not in ('min','max')}
for k in j:
 if k!='accessors':assert origj[k]==j[k],k
pos=0
for first,last,i in sorted(ranges):
 assert origb[pos:first]==b[pos:first];pos=last
assert origb[pos:]==b[pos:] and len(origb)==len(b)
u.glb_write(p,j,b)
print(json.dumps({'original_sha256':hashlib.sha256(old).hexdigest(),'final_sha256':hashlib.sha256(p.read_bytes()).hexdigest(),'bytes':p.stat().st_size,'metrics':metrics,'changed_accessor_count':len(changed),'base_binary_bytes_unchanged_except_target_ranges':True},indent=2))
