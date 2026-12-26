import json,struct,numpy as np,glob
for p in glob.glob('assets/actors/b0[678]_*.glb'):
 d=open(p,'rb').read();l=struct.unpack_from('<I',d,12)[0];j=json.loads(d[20:20+l]);buf=memoryview(d)[28+l:]
 def acc(i):
  a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];n={'VEC3':3,'SCALAR':1}[a['type']];typ={5126:'<f4',5123:'<u2',5125:'<u4',5121:'u1'}[a['componentType']];off=v.get('byteOffset',0)+a.get('byteOffset',0);t=np.dtype(typ)
  return np.ndarray((a['count'],n),dtype=t,buffer=buf,offset=off,strides=(v.get('byteStride',n*t.itemsize),t.itemsize))
 bad=norm=0
 for m in j['meshes']:
  for pr in m['primitives']:
   v=acc(pr['attributes']['POSITION']);ix=acc(pr['indices']).reshape(-1,3);a,b,c=v[ix].transpose(1,0,2);cross=np.linalg.norm(np.cross(b-a,c-a),axis=1);bad+=int((cross<1e-10).sum())
   if 'NORMAL' in pr['attributes']:
    nn=acc(pr['attributes']['NORMAL']);norm+=int((~np.isfinite(nn).all(axis=1) | (np.linalg.norm(nn,axis=1)<1e-6)).sum())
 print(p,'zero_area=',bad,'bad_normals=',norm)
