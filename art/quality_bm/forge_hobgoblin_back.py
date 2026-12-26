"""Original fitted articulated dorsal armor over the project's existing CC0 Orc.
Retains exact skeleton, all seven animation clips, face, sword and shield.
No new material or draw surfaces. The new armor uses barycentric skin weights
from the existing body and leather surfaces, with finite bevels and rivets.
"""
import sys, hashlib, json, struct
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation
src,out=map(Path,sys.argv[1:3])
b=src.read_bytes(); l=struct.unpack_from('<I',b,12)[0]; j=json.loads(b[20:20+l]);bb=bytearray(b[28+l:])
def read(i):
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];dim={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']]
 d={5126:'<f4',5123:'<u2',5125:'<u4',5121:'u1'}[a['componentType']]
 return np.ndarray((a['count'],dim),dtype=d,buffer=bytes(bb),offset=v.get('byteOffset',0)+a.get('byteOffset',0),strides=(v.get('byteStride',dim*np.dtype(d).itemsize),np.dtype(d).itemsize)).copy()
parent={c:i for i,x in enumerate(j['nodes']) for c in x.get('children',[])}
def local(i):
 a=j['nodes'][i];m=np.eye(4)
 if 'matrix' in a:return np.array(a['matrix']).reshape(4,4).T
 m[:3,:3]=Rotation.from_quat(a.get('rotation',[0,0,0,1])).as_matrix()@np.diag(a.get('scale',[1,1,1]));m[:3,3]=a.get('translation',[0,0,0]);return m
def world(i):return world(parent[i])@local(i) if i in parent else local(i)
s=j['skins'][0];ibm=read(s['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
M=np.array([world(i) for i in s['joints']])@ibm
p=j['meshes'][2]['primitives']
assert [j['materials'][x['material']]['name'] for x in p[:4]]==['hobgoblin forged steel','hobgoblin old brass','Weathered olive skin','Scuffed dark brown leather']
xyz=[]; weights=[]; tris=[]
for prim in p[2:4]:
 a=prim['attributes'];pos=read(a['POSITION']);w=read(a['WEIGHTS_0']);js=read(a['JOINTS_0']);skin=(M[js]*w[:,:,None,None]).sum(1)
 x=np.einsum('nij,nj->ni',skin,np.c_[pos,np.ones(len(pos))])[:,:3]
 mat=np.zeros((len(pos),len(M)))
 for k in range(4):mat[np.arange(len(pos)),js[:,k]]+=w[:,k]
 tris.extend(read(prim['indices']).reshape(-1,3)+sum(len(a) for a in xyz));xyz.append(x);weights.append(mat)
xyz=np.concatenate(xyz);weights=np.concatenate(weights);tris=np.array(tris);t=xyz[tris]
a=t[:,0,:2];u=t[:,1,:2]-a;v=t[:,2,:2]-a;den=u[:,0]*v[:,1]-u[:,1]*v[:,0]
cx=1.1223
def project(x,y):
 d=np.array([x,y])-a
 b=np.divide(d[:,0]*v[:,1]-d[:,1]*v[:,0],den,out=np.full(len(den),-999.),where=abs(den)>1e-9)
 c=np.divide(u[:,0]*d[:,1]-u[:,1]*d[:,0],den,out=np.full(len(den),-999.),where=abs(den)>1e-9)
 mask=(b>=-1e-5)&(c>=-1e-5)&(b+c<=1+1e-5)
 z=t[:,0,2]*(1-b-c)+t[:,1,2]*b+t[:,2,2]*c
 assert mask.any(),(x,y)
 i=np.argmax(np.where(mask,z,-999))
 w=np.array([1-b[i]-c[i],b[i],c[i]])@weights[tris[i]]
 # Do not borrow arm/finger influences from a projection outside torso.
 assert w[[2,3,4,5,6,7,8,22,36,37,38,39]].sum()>.80,(x,y,w)
 js=np.argsort(w)[-4:][::-1];wv=w[js];wv=wv/wv.sum()
 return z[i],js,wv
geom={i:{'v':[],'f':[],'joint':[],'weight':[],'uv':[]} for i in (0,1)}
clear=[]
def point(i,x,y,offset,uv):
 g=geom[i];z,js,w=project(x,y)
 g['v'].append((x,y,z+offset));g['uv'].append(uv);g['joint'].append(js);g['weight'].append(w);clear.append(offset)
 return len(g['v'])-1
def tri(i,a,b,c):geom[i]['f'].append((a,b,c))
def patch(i,y0,y1,w0,w1,depth,rows=5,cols=9,crest=.010,scallop=.0):
 # Face grid, broad upper plate tapering to waist, curved down-pointed flutes.
 start=len(geom[i]['v'])
 for r in range(rows):
  f=r/(rows-1);w=w0+(w1-w0)*f
  for c in range(cols):
   q=c/(cols-1)*2-1
   x=cx+q*w;y=y0+(y1-y0)*f+scallop*(1-abs(q))*(1-f)
   offset=depth+crest*(1-q*q)*np.sin(np.pi*f)**.45
   point(i,x,y,offset,(c/(cols-1),f))
 for r in range(rows-1):
  for c in range(cols-1):
   a=start+r*cols+c;b=a+1;d=a+cols;e=d+1
   tri(i,a,b,e);tri(i,a,e,d)
 # Closed side flange to a close-fitting inner perimeter, no single-plane card.
 ring=[start+c for c in range(cols)]+[start+r*cols+cols-1 for r in range(1,rows)]+[start+(rows-1)*cols+c for c in range(cols-2,-1,-1)]+[start+r*cols for r in range(rows-2,0,-1)]
 inner=[]
 for k in ring:
  x,y,z=geom[i]['v'][k];inner.append(point(i,x,y,max(.007,depth-.014),geom[i]['uv'][k]))
 for n,k in enumerate(ring):
  m=(n+1)%len(ring);tri(i,k,inner[n],inner[m]);tri(i,k,inner[m],ring[m])
# Lames from hip to shoulder, each upper plate overlaps lower one with real thickness.
patch(0,-.406,-.305,.245,.247,.020,4,9,.007,-.020)
patch(0,-.328,-.222,.247,.270,.034,4,9,.012,-.013)
patch(0,-.245,.128,.270,.145,.050,7,11,.025,-.016)
# Broad narrow brass ridge at spine, not a new surface.
patch(1,-.218,.105,.020,.017,.083,7,3,.004,0)
# Neat aged brass rounded rivets, pinned to the fitted surface.
def rivet(x,y,depth,r=.015):
 center=point(1,x,y,depth+.011,(.5,.5));rr=[]
 for k in range(8):
  theta=2*np.pi*k/8;rr.append(point(1,x+r*np.cos(theta),y+r*np.sin(theta),depth,(.5+.5*np.cos(theta),.5+.5*np.sin(theta))))
 for k in range(8):tri(1,center,rr[k],rr[(k+1)%8])
for y,x,d in [(-.369,.185,.040),(-.279,.187,.053),(-.195,.205,.066),(-.025,.155,.068),(.075,.100,.070)]:
 for side in [-1,1]:rivet(cx+side*x,y,d)
# Append arrays using existing primitive/material slots. No changes to any old
# geometry, animations, inverse binds, weights, visibility controls or texture.
def add(data,typ,component,target):
 arr=np.ascontiguousarray(data);raw=arr.tobytes()
 while len(bb)%4:bb.append(0)
 off=len(bb);bb.extend(raw);v=len(j['bufferViews']);j['bufferViews'].append({'buffer':0,'byteOffset':off,'byteLength':len(raw),'target':target})
 a={'bufferView':v,'componentType':component,'count':len(arr),'type':typ}
 if typ=='VEC3' and component==5126:a.update(min=arr.min(0).tolist(),max=arr.max(0).tolist())
 i=len(j['accessors']);j['accessors'].append(a);return i
stats={}
for i,g in geom.items():
 wp=np.array(g['v']);f=np.array(g['f']);js=np.array(g['joint']);w=np.array(g['weight']);sm=(M[js]*w[:,:,None,None]).sum(1)
 pos=np.einsum('nij,nj->ni',np.linalg.inv(sm),np.c_[wp,np.ones(len(wp))])[:,:3]
 assert np.max(np.abs(np.einsum('nij,nj->ni',sm,np.c_[pos,np.ones(len(pos))])[:,:3]-wp))<1e-6
 # actual triangle-oriented area normals in bind coordinates
 norm=np.zeros_like(pos); fn=np.cross(pos[f[:,1]]-pos[f[:,0]],pos[f[:,2]]-pos[f[:,0]])
 for k in range(3):np.add.at(norm,f[:,k],fn)
 norm/=np.maximum(np.linalg.norm(norm,axis=1,keepdims=True),1e-8)
 old=p[i]['attributes'];oldn=len(read(old['POSITION']));oldidx=read(p[i]['indices']).reshape(-1)
 for name,data,typ,component,dt in [('POSITION',pos,'VEC3',5126,'<f4'),('NORMAL',norm,'VEC3',5126,'<f4'),('TEXCOORD_0',np.array(g['uv']),'VEC2',5126,'<f4'),('JOINTS_0',js,'VEC4',5123,'<u2'),('WEIGHTS_0',w,'VEC4',5126,'<f4')]:
  old[name]=add(np.concatenate([read(old[name]),data]).astype(dt),typ,component,34962)
 p[i]['indices']=add(np.concatenate([oldidx,f.reshape(-1)+oldn]).astype('<u2'),'SCALAR',5123,34963)
 stats[i]={'added_vertices':len(pos),'added_tris':len(f),'old_vertices':oldn}
# Tailored garment lines: clip original weighted mesh triangles at exact
# garment boundaries rather than jagged whole-face classification. Both
# materials share the same interpolated seam vertices, normals and weights.
skin_p=p[2];sa=skin_p['attributes'];sp=read(sa['POSITION']);si=read(skin_p['indices']).reshape(-1,3)
sn=read(sa['NORMAL']);sj=read(sa['JOINTS_0']);sw=read(sa['WEIGHTS_0']);suv=read(sa['TEXCOORD_0'])
jointw=np.zeros((len(sp),len(M)))
for a0 in range(4):jointw[np.arange(len(sp)),sj[:,a0]]+=sw[:,a0]
# Each vertex vector: original pos, normal, UV and all 43 influence weights.
sv=np.c_[sp,sn,suv,jointw]; panels={0:[],2:[],3:[]}
def split(poly,axis,value):
 if not poly:return [],[]
 below=[];above=[]
 for a0,b0 in zip(poly,poly[1:]+poly[:1]):
  da=a0[axis]-value;db=b0[axis]-value
  if da<=0:below.append(a0)
  if da>=0:above.append(a0)
  if da*db<0:
   q=a0+(b0-a0)*(-da/(db-da));below.append(q);above.append(q)
 return below,above
def store_poly(i,poly):
 if len(poly)<3:return
 for k in range(1,len(poly)-1):
  t=np.array([poly[0],poly[k],poly[k+1]])
  if np.linalg.norm(np.cross(t[1,:3]-t[0,:3],t[2,:3]-t[0,:3]))>1e-9:panels[i].append(t)
for ids in si:
 tri0=[sv[k] for k in ids]
 pants,top=split(tri0,1,-.373)
 # Greave panel: bounded to front shin, only inside lower garment.
 below,upper=split(pants,1,-.923);store_poly(3,below)
 middle,above=split(upper,1,-.708);store_poly(3,above)
 front,back=split(middle,2,.031);store_poly(0,front);store_poly(3,back)
 # Each solid vambrace follows the natural original arm, forearm only.
 # On the T-pose mesh the upper/lower arm lies entirely outside torso.
 leftmost,rest=split(top,0,cx-1.015);store_poly(2,leftmost)
 leftarm,rest=split(rest,0,cx-.73);store_poly(0,leftarm)
 body,right=split(rest,0,cx+.73);store_poly(2,body)
 rightarm,rightmost=split(right,0,cx+1.015);store_poly(0,rightarm);store_poly(2,rightmost)
for i,ts in panels.items():
 # Generated seam vertex positions are identical on both sides. Deduplicate
 # complete attribute tuples, not merely position, to preserve sourced UV seams.
 tr=np.array(ts);v,idx=np.unique(np.round(tr.reshape(-1,tr.shape[-1]),8),axis=0,return_inverse=True)
 w=v[:,8:]; joints=np.argsort(w,axis=1)[:,-4:][:,::-1]; w=np.take_along_axis(w,joints,axis=1);w/=w.sum(1,keepdims=True)
 n=v[:,3:6];n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-8)
 dest=p[i];attrs=dest['attributes']
 if i==2:oldn=0;oldidx=np.array([],dtype=int)
 else:oldn=len(read(attrs['POSITION']));oldidx=read(dest['indices']).reshape(-1)
 for name,data,typ,comp,dt in [('POSITION',v[:,:3],'VEC3',5126,'<f4'),('NORMAL',n,'VEC3',5126,'<f4'),('TEXCOORD_0',v[:,6:8],'VEC2',5126,'<f4'),('JOINTS_0',joints,'VEC4',5123,'<u2'),('WEIGHTS_0',w,'VEC4',5126,'<f4')]:
  data=np.concatenate([read(attrs[name]),data]) if i!=2 else data
  attrs[name]=add(data.astype(dt),typ,comp,34962)
 dest['indices']=add(np.concatenate([oldidx,idx+oldn]).astype('<u2'),'SCALAR',5123,34963)
 stats[str(i)+'_tailored_faces']=int(len(ts))
j['buffers'][0]['byteLength']=len(bb)
d=json.dumps(j,separators=(',',':')).encode();d+=b' '*((-len(d))%4);bb.extend(b'\0'*((-len(bb))%4))
out.parent.mkdir(parents=True,exist_ok=True)
out.write_bytes(struct.pack('<4sII',b'glTF',2,12+8+len(d)+8+len(bb))+struct.pack('<I4s',len(d),b'JSON')+d+struct.pack('<I4s',len(bb),b'BIN\0')+bb)
print(json.dumps({'armor':stats,'clearance_min':min(clear),'clearance_max':max(clear),'sha256':hashlib.sha256(out.read_bytes()).hexdigest()},indent=2))
