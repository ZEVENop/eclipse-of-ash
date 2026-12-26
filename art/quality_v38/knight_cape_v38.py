"""Original woven cobalt mantle with three native skinned morph targets.
Keep actual shoulder/stitch anchors, topology, skeletal bind matrices,
26 animation clips and material count. Original source is the V36 Knight.
"""
from pathlib import Path
import sys,json
from collections import deque
import numpy as np
p=Path(sys.argv[1]);sys.path.insert(0,str(p/'art'))
import hero_wanderer_polish_v22 as u
from monster_shape_rework_v22 import skin_matrices
from hero_face_polish_v22 import compact_full_hero

def unit(x):
 return x/np.maximum(np.linalg.norm(x,axis=-1,keepdims=True),1e-10)
def smooth(a,b,v):
 x=np.clip((v-a)/(b-a),0,1);return x*x*(3-2*x)
def mesh_normal(pos,f):
 tri=pos[f];face=np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0]);n=np.zeros_like(pos)
 for k in range(3):np.add.at(n,f[:,k],face)
 return unit(n)
def edit(path):
 j,b=u.glb_read(path);G,_=u.globals_(j["nodes"]);stats={}
 for node in j['nodes']:
  if node.get('name') not in ['ThickTatteredCloak','CampfireFoldedCloak']:continue
  seated=node['name'].startswith('Campfire');mesh=j['meshes'][node['mesh']]
  # Only the free fabric bends. The shoulder embroidery remains fixed.
  mesh['extras']={'targetNames':['WindTrail','WindLeft','WindRight']};mesh['weights']=[0.,0.,0.]
  for pr in mesh['primitives']:
   a=pr['attributes'];v=u.read_accessor(j,b,a['POSITION']);nn=u.read_accessor(j,b,a['NORMAL']);f=u.read_accessor(j,b,pr['indices']).reshape(-1,3).astype(int)
   sm=skin_matrices(j,b,node['skin'],G,a)
   x=(sm@np.c_[v,np.ones(len(v))][:,:,None])[:,:3,0]
   if j['materials'][pr['material']]['name']!='Knight cloth':
    zeros=u.acc(j,b,np.zeros_like(v),'VEC3',5126,34962)
    pr['targets']=[{'POSITION':zeros,'NORMAL':zeros} for _ in range(3)];continue
   # Topology, not lossy positions, determines the original 14x24 grid.
   adj=[set() for _ in v]
   for i,k,l in f:
    adj[i].update((k,l));adj[k].update((i,l));adj[l].update((i,k))
   top=np.where(x[:,1]>1.4215)[0];assert len(top)==24,(len(top),node['name'])
   rows=np.full(len(v),-1,int);rows[top]=0;todo=deque(top)
   while todo:
    a0=todo.popleft()
    for a1 in adj[a0]:
     if rows[a1]<0:rows[a1]=rows[a0]+1;todo.append(a1)
   assert np.all(np.bincount(rows)==24) and rows.max()==13,(np.bincount(rows),node['name'])
   q=np.zeros(len(v));t=rows/13
   for row in range(14):
    ii=np.where(rows==row)[0];ii=ii[np.argsort(x[ii,0])];q[ii]=np.linspace(-1,1,24)
   gate=smooth(.14,.96,t);y=x.copy()
   # Full soft drape, flowing lower folds with a rounded (not torn) hem.
   y[:,0]+=(.027 if seated else .05)*gate*q+.014*gate
   y[:,2]+=(.065 if seated else .105)*gate+.018*gate*np.cos(q*3*np.pi+t*2.1)
   hem=(rows==13)
   y[hem,1]=(0.77 if seated else .47)+.020*np.sin(q[hem]*np.pi*1.5)+.016*q[hem]**2
   # Shoulder remains precisely pinned.
   assert np.max(abs(y[rows<=1]-x[rows<=1]))<1e-10
   inv=np.linalg.inv(sm)
   def local(w):return (inv@np.c_[w,np.ones(len(w))][:,:,None])[:,:3,0]
   # Recompute actual skinned surface normals in rest coordinates, then
   # convert to local normal vectors for the original rig's skinning.
   refn=unit((np.linalg.inv(sm[:,:3,:3]).transpose(0,2,1)@nn[:,:,None])[:,:,0])
   sign=np.where((mesh_normal(x,f)*refn).sum(1)>0,1.,-1.)[:,None]
   def norm(w):return unit((sm[:,:3,:3].transpose(0,2,1)@(mesh_normal(w,f)*sign)[:,:,None])[:,:,0])
   bpos=local(y);bnorm=norm(y);a['POSITION']=u.acc(j,b,bpos,'VEC3',5126,34962);a['NORMAL']=u.acc(j,b,bnorm,'VEC3',5126,34962)
   pr['targets']=[]
   for name in ('trail','left','right'):
    w=y.copy()
    if name=='trail':
     w[:,2]+=(.13 if seated else .25)*gate
     w[:,1]+=(.034 if seated else .071)*gate
     w[:,0]+=.012*gate*np.sin(q*np.pi)
    else:
     direction=1 if name=='right' else -1
     w[:,0]+=(.046 if seated else .085)*gate*direction
     w[:,2]+=.035*gate*np.sin(q*2.2+direction*t*2.4)*direction
     w[:,1]+=.022*gate*(1+direction*q)
    delta=local(w)-bpos;dn=norm(w)-bnorm
    assert np.max(abs(delta[rows<=1]))<1e-10
    pr['targets'].append({'POSITION':u.acc(j,b,delta,'VEC3',5126,34962),'NORMAL':u.acc(j,b,dn,'VEC3',5126,34962)})
   stats[node['name']]={'vertices':len(v),'triangles':len(f),'rest_bounds':[y.min(0).tolist(),y.max(0).tolist()],'pinned':48,'morphs':3,'max_base_shift':float(np.max(np.linalg.norm(y-x,axis=1)))}
 # Extend compact helper to retain exact target accessor references.
 j,b=compact_full_hero(j,b);u.glb_write(path,j,b)
 print('CAPE38',path,json.dumps(stats),len(j['animations']))
 return stats
if __name__=='__main__':
 paths=[p/'assets/actors/player_v22/hero_rigged.glb',p/'assets/actors/player_v22/previews/hero_rigged.glb']
 # Selector preview does not need dynamic wind, but shares the same geometry.
 allstats={}
 for path in paths:allstats[str(path.relative_to(p))]=edit(path)
 (p/'QA/v38/W/cape_metrics.json').write_text(json.dumps(allstats,indent=2)+'\n')
