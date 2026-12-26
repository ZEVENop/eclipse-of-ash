"""Preserve V50 rig/materials; round and tension the existing membrane mesh and hone existing halberd edges."""
import sys,copy,json,hashlib,math
from pathlib import Path
import numpy as np
from scipy.spatial import cKDTree, ConvexHull
from collections import defaultdict
ROOT=Path(__file__).parent.resolve();P=Path(sys.argv[1]).resolve()
sys.path.insert(0,str(P/'art'))
import hero_wanderer_polish_v22 as u
SRC=ROOT/'b05_28_hollow_winged_knight.glb';DST=ROOT/'v51'/'b05_28_hollow_winged_knight.glb';DST.parent.mkdir(exist_ok=True)
j,b=u.glb_read(SRC);j0=copy.deepcopy(j);b0=bytes(b)
def read(p):return {k:u.read_accessor(j,b,i).copy() for k,i in p['attributes'].items()}
def faces(p):return u.read_accessor(j,b,p['indices']).reshape(-1,3).astype(int)
def save(p,a,f):
 for k,v in a.items():
  q=j['accessors'][p['attributes'][k]]
  p['attributes'][k]=u.acc(j,b,v,q['type'],q['componentType'],34962)
 q=j['accessors'][p['indices']];p['indices']=u.acc(j,b,np.asarray(f).ravel(),'SCALAR',q['componentType'],34963)
def unit(v):return v/max(np.linalg.norm(v),1e-9)
def unique(p):return np.unique(np.round(p,5),axis=0,return_inverse=True,return_index=True)
wing=j['meshes'][1]['primitives'][5];cart=j['meshes'][1]['primitives'][6]
a=read(wing);f=faces(wing);P0=a['POSITION'].copy();pos,idx,iv=unique(P0);p=P0[idx].copy()
adj=defaultdict(set);edges=defaultdict(list)
for tri in f:
 t=iv[tri]
 for x,y,z in [(t[0],t[1],t[2]),(t[1],t[2],t[0]),(t[2],t[0],t[1])]:edges[tuple(sorted((x,y)))].append(z);adj[x].add(y);adj[y].add(x)
bound=defaultdict(set)
for (x,y),z in edges.items():
 if len(z)==1:bound[x].add(y);bound[y].add(x)
near=cKDTree(read(cart)['POSITION']).query(p)[0]
# Free edges between actual finger spars preserve actual tip and spar attachment.
anchor=(near<.054)|(np.abs(p[:,0])<.40)|(p[:,1]>2.44)
free=[]
for i,ns in bound.items():
 if len(ns)==2 and not anchor[i]:
  q=list(ns);p[i]=.64*p[i]+.18*(p[q[0]]+p[q[1]]);free.append(i)
out={k:list(v) for k,v in a.items()};out['POSITION']=list(p[iv]);mid={}
def mix_weights(x,y):
 w=defaultdict(float)
 for n in [idx[x],idx[y]]:
  for bone,val in zip(a['JOINTS_0'][n],a['WEIGHTS_0'][n]):w[int(bone)]+=.5*float(val)
 top=sorted(w.items(),key=lambda k:-k[1])[:4];s=sum(v for _,v in top)
 return [z for z,_ in top]+[0]*(4-len(top)),[v/s for _,v in top]+[0]*(4-len(top))
for (x,y),zs in edges.items():
 q=.5*(p[x]+p[y]);L=np.linalg.norm(p[x]-p[y])
 if len(zs)==1 and (not anchor[x] or not anchor[y]):
  target=p[zs[0]]-q;edge=unit(p[y]-p[x]);target-=edge*np.dot(target,edge)
  q+=unit(target)*min(.022,L*.095)*min(1.,max(near[x],near[y])/.10)
 elif len(zs)==2:
  # Rounded membrane sections away from reinforced cartilage. Smooth small camber in local back axis.
  q[2]+=.021*min(1.,min(near[x],near[y])/.11)*min(1.,L/.075)
 joint,weight=mix_weights(x,y)
 mid[x,y]=len(out['POSITION'])
 for k,v in [('POSITION',q),('NORMAL',[0,0,0]),('TEXCOORD_0',[0,0]),('JOINTS_0',joint),('WEIGHTS_0',weight)]:out[k].append(v)
nf=[]
for i,k,l in f:
 x,y,z=iv[[i,k,l]];m=mid[tuple(sorted((x,y)))];n=mid[tuple(sorted((y,z)))];o=mid[tuple(sorted((z,x)))]
 nf.extend([(i,m,o),(m,k,n),(o,n,l),(m,n,o)])
out={k:np.asarray(v) for k,v in out.items()};nf=np.asarray(nf)
# Seam averaged smooth normals by coincident original position; interpolate original normalized weights unchanged.
q=out['POSITION'];nn=np.zeros_like(q)
for tri in nf:
 n=np.cross(q[tri[1]]-q[tri[0]],q[tri[2]]-q[tri[0]])
 for k in tri:nn[k]+=n
for g in range(len(p)):
 inds=np.flatnonzero(iv==g);nn[inds]=nn[inds].sum(axis=0)
out['NORMAL']=nn/np.maximum(np.linalg.norm(nn,axis=1,keepdims=True),1e-9)
out['TEXCOORD_0']=np.stack([(q[:,0]+1.75)/3.5,(2.70-q[:,1])/1.55],axis=1)
assert np.array_equal(out['JOINTS_0'][:len(P0)],a['JOINTS_0']);assert np.array_equal(out['WEIGHTS_0'][:len(P0)],a['WEIGHTS_0'])
save(wing,out,nf)
# Each blade is an existing prism of two planar faces. Group geometric connectivity, identify parallel planes, replace
# only steel blade prism surface with a narrow true tapered edge. Shaft, grip, ornament untouched.
blade=j['meshes'][0]['primitives'][2];a=read(blade);f=faces(blade);P0=a['POSITION'];pos,idx,iv=unique(P0);p=P0[idx]
adj=defaultdict(set)
for tri in iv[f]:
 for x,y in zip(tri,np.roll(tri,1)):adj[x].add(y);adj[y].add(x)
rem=set(range(len(p)));components=[]
while rem:
 stack=[rem.pop()];comp=[]
 while stack:
  x=stack.pop();comp.append(x)
  for y in adj[x]&rem:rem.remove(y);stack.append(y)
 components.append(p[comp])
V=[];N=[];UV=[];J=[];W=[];F=[]
for comp in components:
 c=comp.mean(axis=0)
 delta=defaultdict(list)
 for i in range(len(comp)):
  for k in range(i+1,len(comp)):
   d=comp[k]-comp[i]
   if d[np.argmax(np.abs(d))]<0:d=-d
   delta[tuple(np.round(d,4))].append(d)
 ds=max(delta.values(),key=len);assert len(ds)==len(comp)//2
 normal=unit(np.mean(ds,axis=0));axis1=unit(np.cross(normal,np.array([0,1,0])));axis2=np.cross(normal,axis1)
 coords=(comp-c)@np.stack([axis1,axis2,normal],axis=1)
 half=(coords[:,2].max()-coords[:,2].min())/2;assert half>.015
 ring=coords[coords[:,2]>0,:2]
 center=ring.mean(axis=0)
 ring=ring[np.argsort(np.arctan2(ring[:,1]-center[1],ring[:,0]-center[0]))]
 assert len(ring)==len(comp)//2
 center=ring.mean(axis=0);inset=center+(ring-center)*.84
 def world(x,y):return c+x[0]*axis1+x[1]*axis2+y*normal
 front=[world(x,half) for x in inset];rear=[world(x,-half) for x in inset];edge=[world(x,0) for x in ring]
 def polygon(points,expected):
  n=unit(np.cross(points[1]-points[0],points[2]-points[0]))
  if np.dot(n,expected)<0:points=points[::-1];n=-n
  start=len(V)
  for p in points:V.append(p);N.append(n);UV.append([(p@axis1)*2,(p@axis2)*2]);J.append(a['JOINTS_0'][0]);W.append(a['WEIGHTS_0'][0])
  for k in range(1,len(points)-1):F.append((start,start+k,start+k+1))
 polygon(front,normal);polygon(rear,-normal)
 for i in range(len(ring)):
  k=(i+1)%len(ring);expected=unit(edge[i]+edge[k]-2*c)
  polygon([front[i],edge[i],edge[k],front[k]],expected+normal*.25)
  polygon([edge[i],rear[i],rear[k],edge[k]],expected-normal*.25)
save(blade,{k:np.asarray(v)for k,v in [('POSITION',V),('NORMAL',N),('TEXCOORD_0',UV),('JOINTS_0',J),('WEIGHTS_0',W)]},np.asarray(F))
assert j['nodes']==j0['nodes'] and j['skins']==j0['skins'] and j['animations']==j0['animations']
assert b[:len(b0)]==b0
for i,m in enumerate(j0['meshes']):
 for k,old in enumerate(m['primitives']):
  new=j['meshes'][i]['primitives'][k]
  if (i,k) not in [(0,2),(1,5)]:assert old==new
  aa=read(new);ff=faces(new);xyz=aa['POSITION'][ff]
  assert np.isfinite(xyz).all() and np.isfinite(aa['NORMAL']).all()
  assert np.min(np.linalg.norm(np.cross(xyz[:,1]-xyz[:,0],xyz[:,2]-xyz[:,0]),axis=1))>1e-9,(i,k)
  assert np.max(abs(aa['WEIGHTS_0'].sum(axis=1)-1))<1e-4
u.glb_write(DST,j,b)
total=lambda d:sum(d['accessors'][p['indices']]['count']//3 for m in d['meshes']for p in m['primitives'])
r=dict(source_sha256=hashlib.sha256(SRC.read_bytes()).hexdigest(),draft_sha256=hashlib.sha256(DST.read_bytes()).hexdigest(),triangles_before_after=[total(j0),total(j)],wing_triangles_before_after=[276,len(nf)],wing_free_smoothed_vertices=len(free),wing_skin_weights_existing_exact=True,halberd_triangles_before_after=[36,len(F)],surfaces_before_after=[14,14],all_native_nodes_skins_animation_exact=True,source_binary_prefix_exact=True,all_unmodified_primitive_json_exact=True)
(DST.parent/'refine_result.json').write_text(json.dumps(r,indent=2));print(json.dumps(r,indent=2))
