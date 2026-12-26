"""Original Blender 127-scute prototype into the exact existing Onyx body
surface, preserving the two draw surfaces, skin, animations and old source
geometry. Candidate only until native visual and LOD tests pass."""
from pathlib import Path
import sys,json,copy,hashlib
import numpy as np
from scipy.spatial import cKDTree
root=Path(sys.argv[1]); src=Path(sys.argv[2]);out=Path(sys.argv[3]);proto=Path(sys.argv[4])
sys.path.insert(0,str(root/'art'));import hero_wanderer_polish_v22 as u
from monster_shape_rework_v22 import matrix_for_skin
j,b=u.glb_read(src);d=json.loads(proto.read_text());node=next(n for n in j['nodes'] if n.get('name')=='DragonBody');pr=j['meshes'][node['mesh']]['primitives'][0];a0=pr['attributes'].copy()
attrs={k:u.read_accessor(j,b,i) for k,i in a0.items()}
B=np.array(d['body_matrix']);T=B@np.array([[1,0,0,0],[0,0,-1,0],[0,1,0,0],[0,0,0,1.]])
raw0=attrs['POSITION'];body=(T@np.c_[raw0,np.ones(len(raw0))].T).T[:,:3]
assert cKDTree(d['body_vertices']).query(body)[0].max()<4e-6
assert len(body)==24331
raw_faces=u.read_accessor(j,b,pr['indices']);part0=[];allfaces=[];weights=[];surfaces=[];off=0
for p in d['parts']:
 v=np.array(p['vertices']);f=np.array(p['faces'],int);part0.append(v);allfaces.append(f+off);off+=len(v);weights+=p['weights'];surfaces+=p['surface']
world_original=np.concatenate(part0);f=np.concatenate(allfaces)
# Sculpted armor plates sit flush in living skin: preserve their tangential
# edges, taper the normal offset toward each original surface by 32%.
anchors=np.array([x["point"] for x in surfaces]);world=anchors+(world_original-anchors)*.68
raw=(np.linalg.inv(T)@np.c_[world,np.ones(len(world))].T).T[:,:3]
assert len(raw)==3556 and len(f)==6604
# Transfer exact closest original triangle attributes (UV, color and skin)
# instead of sampling a possibly distant nearest vertex.
surf_gap=np.linalg.norm(world-anchors,axis=1);assert surf_gap.max()<.041,surf_gap.max()
ff=raw_faces.reshape(-1,3).astype(int);tri=body[ff];tree=cKDTree(tri.mean(1))
tri_ids=[];barys=[]
for item in surfaces:
 src_tri=np.array(item['triangle']);point=np.array(item['point'])
 dd,ix=tree.query(src_tri.mean(0),k=8)
 found=None
 for i in np.atleast_1d(ix):
  a=tri[i];pair=np.linalg.norm(a[:,None,:]-src_tri[None,:,:],axis=2)
  if pair.min(0).max()<1e-5 and pair.min(1).max()<1e-5:
   found=i;break
 assert found is not None
 a=tri[found];M=np.stack((a[1]-a[0],a[2]-a[0]),axis=1)
 v=np.linalg.lstsq(M,point-a[0],rcond=None)[0]
 w=np.maximum([1-v.sum(),v[0],v[1]],0);w/=w.sum()
 tri_ids.append(ff[found]);barys.append(w)
tri_ids=np.array(tri_ids);barys=np.array(barys)
nn=np.zeros_like(raw);face=np.cross(raw[f[:,1]]-raw[f[:,0]],raw[f[:,2]]-raw[f[:,0]])
for k in range(3):np.add.at(nn,f[:,k],face)
nn/=np.maximum(np.linalg.norm(nn,axis=1,keepdims=True),1e-12)
assert np.min(np.linalg.norm(nn,axis=1))>.99
joints=[];wts=[]
for ids,bary in zip(tri_ids,barys):
 accum={}
 for vert,x in zip(ids,bary):
  for joint,w in zip(attrs['JOINTS_0'][vert],attrs['WEIGHTS_0'][vert]):
   if w>0:accum[int(joint)]=accum.get(int(joint),0.)+float(x*w)
 pairs=sorted(accum.items(),key=lambda q:-q[1])[:4];ids=[k for k,w in pairs];w=np.array([w for k,w in pairs]);w=(w/w.sum()).tolist()
 joints.append(ids+[0]*(4-len(ids)));wts.append(w+[0.]*(4-len(w)))
joints=np.array(joints,np.uint8);wts=np.array(wts,np.float32)
add={'POSITION':raw,'NORMAL':nn,'JOINTS_0':joints,'WEIGHTS_0':wts}
for k in ('TEXCOORD_0','COLOR_0','COLOR_1','COLOR_2'):
 arr=attrs[k];v=np.sum(arr[tri_ids]*barys[:,:,None],axis=1)
 if np.issubdtype(arr.dtype,np.integer):v=np.rint(v)
 add[k]=v.astype(arr.dtype)
# Preserve all prior source attributes and indices byte-exact; preserve
# normalized color accessors and append only the original weighted scutes.
for key,x in add.items():
 info=j['accessors'][a0[key]]
 i=u.acc(j,b,np.concatenate((attrs[key],x)),info['type'],info['componentType'],34962)
 if info.get('normalized'):j['accessors'][i]['normalized']=True
 pr['attributes'][key]=i
pr['indices']=u.acc(j,b,np.r_[raw_faces.ravel(),f.ravel()+len(raw0)],'SCALAR',j['accessors'][pr['indices']]['componentType'],34963)
for k,x in attrs.items():assert np.array_equal(u.read_accessor(j,b,pr['attributes'][k])[:len(x)],x)
assert np.array_equal(u.read_accessor(j,b,pr['indices'])[:len(raw_faces)],raw_faces)
assert len(j['animations'])==14 and len(j['meshes'])==2 and sum(len(m['primitives'])for m in j['meshes'])==2
G,_=u.globals_(j['nodes']); mats=np.array(matrix_for_skin(j,b,G,node['skin']))
def pose(v,jt,wt):
 sm=np.sum(mats[jt]*wt[:,:,None,None],axis=1)
 return (sm@np.c_[v,np.ones(len(v))][:,:,None])[:,:3,0]
oldpose=pose(raw0,attrs['JOINTS_0'],attrs['WEIGHTS_0']);newpose=pose(raw,joints,wts)
gap=np.linalg.norm(newpose-np.sum(oldpose[tri_ids]*barys[:,:,None],axis=1),axis=1)
assert np.max(gap)<.09, np.max(gap)
u.glb_write(out,j,b)
print(json.dumps({'prototype_scutes':127,'added_vertices':len(raw),'added_triangles':len(f),'old_vertices_unchanged':len(raw0),'two_surfaces':True,'clip_count':len(j['animations']),'rest_surface_gap_max':float(surf_gap.max()),'rest_surface_gap_mean':float(surf_gap.mean()),'default_pose_gap_max':float(gap.max()),'default_pose_gap_mean':float(gap.mean()),'source_sha':hashlib.sha256(src.read_bytes()).hexdigest(),'candidate_sha':hashlib.sha256(out.read_bytes()).hexdigest()},indent=2))
