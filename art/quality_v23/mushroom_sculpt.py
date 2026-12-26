"""Original procedural fungal geometry, retaining the 3 source locations,
footprints, max heights, and two shared material instances (mobile batching).
No new external model. Native textured tops, curved stalks, radial underside gills.
"""
import sys,math
from pathlib import Path
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
P=Path(sys.argv[1]);OUT=Path(sys.argv[2]);sys.path.insert(0,str(P/'art'))
import hero_wanderer_polish_v22 as u
from hero_face_polish_v22 import compact_full_hero
j,b=u.glb_read(P/'assets/world/mushroom.glb')
def groups(p):
 v=u.read_accessor(j,b,p['attributes']['POSITION']);f=u.read_accessor(j,b,p['indices']).reshape(-1,3);vv,ix=np.unique(v.round(5),return_inverse=True,axis=0);ff=ix[f]
 rr=np.r_[ff[:,0],ff[:,1],ff[:,2]];cc=np.r_[ff[:,1],ff[:,2],ff[:,0]];_,lab=connected_components(coo_matrix((np.ones(len(rr)),(rr,cc)),shape=(len(vv),len(vv))),directed=False)
 return [vv[lab==i] for i in np.unique(lab)]
cap_groups=sorted(groups(j['meshes'][1]['primitives'][0]),key=lambda v:v[:,0].mean());stem_groups=sorted([v for v in groups(j['meshes'][0]['primitives'][0]) if v[:,1].min()<.001 and np.ptp(v[:,1])>.3],key=lambda v:v[:,0].mean());assert len(cap_groups)==len(stem_groups)==3
class Mesh:
 def __init__(self):self.v=[];self.uv=[];self.f=[]
 def add(self,v,uv,f):
  n=len(self.v);self.v.extend(v);self.uv.extend(uv);self.f.extend([[n+i for i in x] for x in f])
 def ring(self,c,rx,rz,prof,phase,n=34,inc=0):
  v=[];uv=[];f=[]
  for k,(r,y) in enumerate(prof):
   for i in range(n+1):
    a=math.tau*i/n;wave=(1+.028*math.sin(a*7+phase)+.022*math.cos(a*11-phase))
    v.append([c[0]+r*rx*math.cos(a)*wave+inc*k/len(prof),y+r*.011*math.cos(a*5+phase),c[2]+r*rz*math.sin(a)*wave]);uv.append([.5+.5*r*math.cos(a),.5+.5*r*math.sin(a)] if inc==0 else [i/n,k/(len(prof)-1)])
  for k in range(len(prof)-1):
   for i in range(n):
    a=k*(n+1)+i;q=a+n+1;f.extend([(a,q,q+1),(a,q+1,a+1)])
  self.add(v,uv,f)
 def pack(self,material):
  v=np.array(self.v,np.float32);f=np.array(self.f,int);n=np.zeros_like(v)
  a=np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]]);mask=np.linalg.norm(a,axis=1)>1e-10;f=f[mask];a=a[mask]
  for z in range(3):np.add.at(n,f[:,z],a)
  # Smooth UV seam only for same position, preserve opposing sheets on gills.
  n/=np.maximum(np.linalg.norm(n,axis=1)[:,None],1e-8);n[np.linalg.norm(n,axis=1)<.01]=[0,1,0]
  idx=sorted(set(f.ravel()));mp=np.full(len(v),-1,dtype=int);mp[idx]=np.arange(len(idx));f=mp[f]
  return {'attributes':{'POSITION':u.acc(j,b,v[idx],'VEC3',target=34962),'NORMAL':u.acc(j,b,n[idx],'VEC3',target=34962),'TEXCOORD_0':u.acc(j,b,np.asarray(self.uv)[idx],'VEC2',target=34962)},'indices':u.acc(j,b,f.ravel(),'SCALAR',5123,34963),'material':material,'mode':4}
cap=Mesh();stem=Mesh()
for k,(vc,vs) in enumerate(zip(cap_groups,stem_groups)):
 lo,hi=vc.min(0),vc.max(0);c=(lo+hi)*.5;rx=(hi[0]-lo[0])*.482;rz=(hi[2]-lo[2])*.482;bottom,top=lo[1],hi[1];h=top-bottom;phase=k*2.31
 # Stone-like ridges of the cap: asymmetric overhang, rolled rim and smooth dome.
 cap.ring(c,rx,rz,[(.98,bottom+.018*h),(1.,bottom+.065*h),(.98,bottom+.18*h),(.88,bottom+.40*h),(.72,bottom+.62*h),(.48,bottom+.83*h),(.22,bottom+.96*h),(.01,top)],phase,36)
 sl,sh=vs.min(0),vs.max(0);sc=(sl+sh)*.5;srx=(sh[0]-sl[0])*.53;srz=(sh[2]-sl[2])*.53
 stem.ring(sc,srx,srz,[(.88,0),(.97,.035),(1.,.10),(.84,.24*bottom),(.71,.46*bottom),(.64,.68*bottom),(.69,.92*bottom),(.73,bottom+.10*h)],phase,22,.018*(k-1))
 # Pleated gill membrane with radiating tapered hanging fins. Real surface
 # creases, not a flat pale disk; two shared materials for every cluster.
 v=[];uv=[];faces=[];n=48
 for i in range(n):
  a=math.tau*i/n;an=math.tau*(i+1)/n
  def pt(r,ang,drop):return [c[0]+rx*r*math.cos(ang),bottom+.055*h+(.025*h*(1-r))-drop*h,c[2]+rz*r*math.sin(ang)]
  q=len(v)
  for idx,(r,ang,dep) in enumerate([(.18,a,0),(.98,a,0),(.98,an,0),(.18,an,0),(.2,a,.045),(.64,a,.13),(.94,a,.045)]):v.append(pt(r,ang,dep));uv.append((i/n,r))
  faces.extend([(q,q+2,q+1),(q,q+3,q+2),(q,q+4,q+5),(q,q+5,q+1),(q+1,q+5,q+6)])
 stem.add(v,uv,faces)
 # Small cupped stem ring / skirt at 60% stem height, worn biological form.
 stem.ring(sc,srx,srz,[(.65,bottom*.62),(.91,bottom*.58),(1.05,bottom*.56),(.82,bottom*.60),(.64,bottom*.63)],phase,22)
j['meshes'][0]['primitives']=[stem.pack(0)];j['meshes'][1]['primitives']=[cap.pack(1)];j['materials'][0]['doubleSided']=True;j['materials'][1]['doubleSided']=True
# Static GLB compaction; helper accepts empty skins and animations via temporary keys.
j.setdefault('skins',[]);j.setdefault('animations',[]);j,b=compact_full_hero(j,b);j.pop('skins',None);j.pop('animations',None)
u.glb_write(OUT,j,b);print('FUNGAL23 original positions preserved:',len(cap_groups),'caps; two material groups',sum(j['accessors'][p['indices']]['count']//3 for m in j['meshes'] for p in m['primitives']),'triangles',OUT.stat().st_size,'bytes')
