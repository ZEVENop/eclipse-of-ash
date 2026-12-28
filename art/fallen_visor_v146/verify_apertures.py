"""Verify six real front-shell rays are cut and the cavity back is 4.5mm
behind the original front, original binary/rig/other primitives unchanged."""
import numpy as np,struct,json,pathlib,sys
def read(p):
 b=pathlib.Path(p).read_bytes();n,_=struct.unpack_from('<II',b,12);j=json.loads(b[20:20+n]);return j,b[28+n:]
def arr(j,b,i):
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];dt={5126:'<f4',5123:'<u2',5125:'<u4',5121:'<u1'}[a['componentType']];sz={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]
 return np.frombuffer(b,dt,a['count']*sz,v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(a['count'],sz)
def triangles(j,b,i):
 m=j['meshes'][0]['primitives'][i];return arr(j,b,m['attributes']['POSITION'])[arr(j,b,m['indices']).reshape(-1,3)]*100
def sample(ts,x,z):
 yz=ts[:,0,[0,2]];a=ts[:,1,[0,2]]-yz;b=ts[:,2,[0,2]]-yz;d=np.array([x,z])-yz;den=a[:,0]*b[:,1]-a[:,1]*b[:,0];den=np.where(abs(den)>1e-12,den,np.nan);u=(d[:,0]*b[:,1]-d[:,1]*b[:,0])/den;v=(a[:,0]*d[:,1]-a[:,1]*d[:,0])/den;mask=(u>=-1e-6)&(v>=-1e-6)&(u+v<=1+1e-6)
 if not mask.any():return float('inf')
 y=ts[:,0,1]*(1-u-v)+ts[:,1,1]*u+ts[:,2,1]*v
 return float(y[mask].min())
o,ob=read(sys.argv[1]);j,b=read(sys.argv[2])
assert b[:len(ob)]==ob and j['animations']==o['animations'] and j['skins']==o['skins'] and j['nodes']==o['nodes']
assert j['meshes'][1:]==o['meshes'][1:]
assert j['meshes'][0]['primitives'][:4]==o['meshes'][0]['primitives'][:4]
assert j['meshes'][0]['primitives'][5:9]==o['meshes'][0]['primitives'][5:]
assert j['meshes'][0]['primitives'][4]['attributes']==o['meshes'][0]['primitives'][4]['attributes']
ot=triangles(o,ob,4);mt=np.concatenate([triangles(j,b,4),triangles(j,b,11)]);dark=triangles(j,b,10)
proof=[]
for side in [-1,1]:
 for x,z in [(.032,1.595),(.054,1.594),(.076,1.593)]:
  x*=side;s=sample(ot,x,z);after=sample(mt,x,z);inset=sample(dark,x,z);p={'xz':[x,z],'original_shell_y':s,'post_shell_y':after,'cavity_back_y':inset,'inset_depth_m':inset-s};assert after-s>.004 and .003<inset-s<.006;proof.append(p)
print(json.dumps({'verified_centers':proof,'binary_prefix_unchanged':True,'animations_skin_nodes_other_meshes_exact':True},indent=2))
