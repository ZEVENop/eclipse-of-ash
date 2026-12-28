"""Original forged visor relief, projected on the actual authored Fallen
helmet rather than using flat planes. Existing binary/skin/animation data
are preserved; eight compact relief pieces use exact existing Head skin."""
from pathlib import Path
import struct,json,hashlib,sys
import numpy as np
src=Path(sys.argv[1]);dst=Path(sys.argv[2]);raw=src.read_bytes()
assert hashlib.sha256(raw).hexdigest()=='029428645e52700dfaf70c0d0eb998756990372597503cd784e0e23a6c20de73'
length,jt=struct.unpack_from('<II',raw,12);j=json.loads(raw[20:20+length]);blen,bt=struct.unpack_from('<II',raw,20+length);original=raw[28+length:28+length+blen]
bin=bytearray(original)
def get(i):
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];dt={5126:'<f4',5123:'<u2',5125:'<u4',5121:'<u1'}[a['componentType']];sz={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]
 assert 'byteStride' not in v
 return np.frombuffer(original,dt,a['count']*sz,v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(a['count'],sz)
pr=j['meshes'][0]['primitives'][4];pos=get(pr['attributes']['POSITION'])*100
uv=get(pr['attributes']['TEXCOORD_0']);joints=get(pr['attributes']['JOINTS_0']);weights=get(pr['attributes']['WEIGHTS_0'])
tri=get(pr['indices']).reshape(-1,3);vs=pos[tri]
base=vs[:,0,[0,2]];vu=vs[:,1,[0,2]]-base;vv=vs[:,2,[0,2]]-base
den=vu[:,0]*vv[:,1]-vu[:,1]*vv[:,0]
samples=0
def project(x,z,offset):
 global samples
 t=np.array([x,z])-base
 a=(t[:,0]*vv[:,1]-t[:,1]*vv[:,0])/np.where(abs(den)>1e-12,den,np.nan)
 b=(vu[:,0]*t[:,1]-vu[:,1]*t[:,0])/np.where(abs(den)>1e-12,den,np.nan)
 mask=(a>=-1e-5)&(b>=-1e-5)&(a+b<=1.00001)
 y=(vs[:,0,1]*(1-a-b)+vs[:,1,1]*a+vs[:,2,1]*b)
 y[~mask]=np.inf
 k=int(np.argmin(y));assert np.isfinite(y[k]) and y[k]<-.085,(x,z,y[k])
 head=(weights[tri[k]]*(joints[tri[k]]==7)).sum(1);assert np.min(head)>.98,(x,z,head)
 bary=np.array([1-a[k]-b[k],a[k],b[k]])
 coords=(bary[:,None]*uv[tri[k]]).sum(0)
 samples+=1
 return (np.array([x,y[k]-offset,z]),coords)
# Two low-cost batches: hand-forged bevel and recessed charcoal.
pieces={0:[],1:[],2:[]}
holes=[]
def face(kind,*items):
 p=[a[0] for a in items]
 cross=np.cross(p[1]-p[0],p[2]-p[0]);mag=np.linalg.norm(cross)
 assert mag>1e-9
 if cross[1]>0:items=(items[0],items[2],items[1]);cross=-cross
 norm=cross/mag
 for v,uv in items:pieces[kind].append((v/100,norm,uv))
def quad(kind,a,b,c,d):
 face(kind,a,b,c);face(kind,a,c,d)
def ring(x,z,w,h,offset,slope=0.):
 out=[]
 # Octagonal forged slit: a restrained bevel along its long straight
 # sides and rounded/chamfered ends rather than printed round dots.
 for xx,zz in [(-.64,-1),(.64,-1),(1,-.69),(1,.69),(.64,1),(-.64,1),(-1,.69),(-1,-.69)]:
  dx=w*xx+slope*h*zz
  out.append(project(x+dx,z+h*zz,offset))
 return out
for side in [-1,1]:
 for k,(x,z,h,w) in enumerate([(.032,1.595,.023,.0048),(.054,1.594,.0205,.0048),(.076,1.593,.017,.0043)]):
  x*=side
  slope=-side*.22
  inner=ring(x,z,w,h,.0003,slope)
  inset=ring(x,z,w,h,-.0045,slope)
  ridge=ring(x,z,w+.0024,h+.0025,.0036,slope)
  outer=ring(x,z,w+.0043,h+.0040,.0006,slope)
  center=project(x,z,-.0045)
  holes.append(np.asarray([q[0][[0,2]] for q in inner]))
  for q in range(8):
   q2=(q+1)%8
   face(1,center,inset[q],inset[q2])
   quad(1,inner[q],inset[q],inset[q2],inner[q2])
   quad(0,inner[q],ridge[q],ridge[q2],inner[q2])
   quad(0,ridge[q],outer[q],outer[q2],ridge[q2])
# Broad shallow hand-forged brow reinforce with pointed center, above the
# original eye gap. Its actual curvature is ray-fitted across the cap.
brow=[(-.095,1.718),(-.075,1.725),(-.050,1.735),(-.025,1.741),(0.,1.746),(.025,1.741),(.050,1.735),(.075,1.725),(.095,1.718)]
r=[]
for x,z in brow:
 width=.0035+.0032*(1-abs(x)/.095)
 r.append([project(x,z-width,.00075),project(x,z,.0037),project(x,z+width,.0009)])
for i in range(len(r)-1):
 for k in range(2):quad(0,r[i][k],r[i+1][k],r[i+1][k+1],r[i][k+1])
# Fine center seam on the actual forehead dome, kept within the
# original silhouette and away from the viewing slit.
r=[]
for z,w,h in [(1.747,.004,.0014),(1.757,.006,.0038),(1.772,.0055,.004),(1.785,.004,.0027),(1.791,.002,.0008)]:
 r.append([project(-w,z,.0007),project(0.,z,h),project(w,z,.0007)])
for i in range(len(r)-1):
 for k in range(2):quad(0,r[i][k],r[i+1][k],r[i+1][k+1],r[i][k+1])

# Physical aperture cut: clip only intersecting front-shell triangles
# against the six convex slot polygons in authored x/z coordinates.
# Original index/vertex buffers remain preserved and all uncut triangles
# reuse their original vertex indices. New clipped fragments preserve
# barycentric UV, position and smooth normals and the same exact Head bind.
old_indices=[]
cut_count=0;cut_fragments=0;cut_area=0.
normals=get(pr['attributes']['NORMAL'])
def polygon_area(p,xz):
 if len(p)<3:return 0.
 v=np.array(p)@xz
 return abs(float(np.sum(v[:,0]*np.roll(v[:,1],-1)-v[:,1]*np.roll(v[:,0],-1))))*.5 if len(v)>=3 else 0.
def split(poly,xz,a,b,inside):
 edge=b-a
 def d(q):
  p=q@xz-a;return edge[0]*p[1]-edge[1]*p[0]
 out=[]
 if not poly:return out
 for i in range(len(poly)):
  u=poly[i-1];v=poly[i];du=d(u);dv=d(v)
  inu=(du>=0.) if inside else (du<=0.)
  inv=(dv>=0.) if inside else (dv<=0.)
  if inu!=inv:
   k=du/(du-dv);out.append(u+(v-u)*k)
  if inv:out.append(v)
 return out
def subtract(poly,xz,hole):
 inside=poly;outside=[]
 for i in range(len(hole)):
  a=hole[i];b=hole[(i+1)%len(hole)]
  q=split(inside,xz,a,b,False)
  if polygon_area(q,xz)>1e-10:outside.append(q)
  inside=split(inside,xz,a,b,True)
  if len(inside)<3:break
 return outside,polygon_area(inside,xz)
for ids,xyz in zip(tri,vs):
 xz=xyz[:,[0,2]]
 if np.max(xyz[:,1])>=-.06 or np.min(xz[:,1])>1.65 or np.max(xz[:,1])<1.54 or np.min(xz[:,0])>.10 or np.max(xz[:,0])<-.10:
  old_indices.extend(ids);continue
 poly=[np.array([1.,0.,0.]),np.array([0.,1.,0.]),np.array([0.,0.,1.])]
 parts=[poly];removed=0.
 for h in holes:
  if (np.max(xz,0)<np.min(h,0)).any() or (np.min(xz,0)>np.max(h,0)).any():continue
  current=[]
  for q in parts:
   new,area=subtract(q,xz,h)
   if area>1e-10:current.extend(new);removed+=area
   else:current.append(q)
  parts=current
 if removed<1e-10:old_indices.extend(ids);continue
 assert np.min((weights[ids]*(joints[ids]==7)).sum(1))>.98
 cut_count+=1;cut_area+=removed
 for poly in parts:
  for k in range(1,len(poly)-1):
   w=[poly[0],poly[k],poly[k+1]]
   if polygon_area(w,xz)<1e-10:continue
   cut_fragments+=1
   for q in w:
    normal=q@normals[ids];normal/=max(np.linalg.norm(normal),1e-8)
    pieces[2].append(((q@xyz)/100,normal,q@uv[ids]))
assert cut_count>25 and cut_area>.0002 and cut_fragments>20,(cut_count,cut_area,cut_fragments)
def accessor(data,typ,comp):
 while len(bin)%4:bin.append(0)
 start=len(bin);b=data.tobytes();bin.extend(b)
 view=len(j['bufferViews']);j['bufferViews'].append({'buffer':0,'byteOffset':start,'byteLength':len(b)})
 i=len(j['accessors'])
 a={'bufferView':view,'byteOffset':0,'componentType':comp,'count':len(data),'type':typ}
 if typ=='VEC3' and comp==5126:a['min']=data.min(0).astype(float).tolist();a['max']=data.max(0).astype(float).tolist()
 j['accessors'].append(a);return i
original_mat=j['materials'][pr['material']]
steel=json.loads(json.dumps(original_mat))
steel['name']='Fallen Knight · forged visor relief'
steel['pbrMetallicRoughness']['baseColorFactor']=[.49,.50,.52,1.]
steel['pbrMetallicRoughness']['metallicFactor']=.61
steel['pbrMetallicRoughness']['roughnessFactor']=.94
steel['pbrMetallicRoughness'].pop('metallicRoughnessTexture',None)
steel.pop('occlusionTexture',None)
dark={'name':'Fallen Knight · recessed breathing slots','pbrMetallicRoughness':{'baseColorFactor':[.009,.008,.007,1.],'roughnessFactor':.92,'metallicFactor':0.},'doubleSided':True}
pr['indices']=accessor(np.asarray(old_indices,'<u2'),'SCALAR',5123)
stats={'source_sha':hashlib.sha256(raw).hexdigest(),'samples':samples,'cut_original_triangles':cut_count,'cut_fragment_triangles':cut_fragments,'removed_area_m2':cut_area,'uncut_original_indices':len(old_indices),'new_surfaces':[]}
for kind,mat in [(0,steel),(1,dark),(2,original_mat)]:
 # merge exact duplicate position/normal/UV tuples to bounded vertex counts
 verts=[];index=[];seen={}
 for v,n,uv in pieces[kind]:
  key=tuple(np.round(np.concatenate((v,n,uv)),8))
  if key not in seen:seen[key]=len(verts);verts.append((v,n,uv))
  index.append(seen[key])
 v=np.asarray([q[0] for q in verts],'<f4');n=np.asarray([q[1] for q in verts],'<f4');uv=np.asarray([q[2] for q in verts],'<f4')
 jo=np.zeros((len(v),4),'<u2');jo[:,0]=7
 we=np.zeros((len(v),4),'<f4');we[:,0]=1.
 idx=np.asarray(index,'<u2').reshape(-1)
 mi=pr['material'] if kind==2 else len(j['materials'])
 if kind!=2:j['materials'].append(mat)
 attrs={'POSITION':accessor(v,'VEC3',5126),'NORMAL':accessor(n,'VEC3',5126),'TEXCOORD_0':accessor(uv,'VEC2',5126),'JOINTS_0':accessor(jo,'VEC4',5123),'WEIGHTS_0':accessor(we,'VEC4',5126)}
 j['meshes'][0]['primitives'].append({'attributes':attrs,'indices':accessor(idx,'SCALAR',5123),'mode':4,'material':mi})
 stats['new_surfaces'].append({'material':mat['name'],'vertices':len(verts),'triangles':len(index)//3,'joint':7})
j['buffers'][0]['byteLength']=len(bin)
while len(bin)%4:bin.append(0)
payload=json.dumps(j,separators=(',',':'),ensure_ascii=False).encode('utf-8')
while len(payload)%4:payload+=b' '
out=struct.pack('<III',0x46546c67,2,12+8+len(payload)+8+len(bin))+struct.pack('<II',len(payload),0x4e4f534a)+payload+struct.pack('<II',len(bin),0x004e4942)+bin
assert bytes(bin[:len(original)])==original
dst.write_bytes(out);stats['output_sha']=hashlib.sha256(out).hexdigest();stats['bytes']=len(out);stats['original_prefix_exact']=True
print(json.dumps(stats,indent=2))
