"""Rotate only the chest-weighted stowed sword geometry so grip/pommel above shoulder, tip down.
Retain the original rig, draw weapon, skin weights, animations and all other meshes.
"""
import json,struct,pathlib,sys,numpy as np
from scipy.spatial.transform import Rotation
def read(p):
 b=p.read_bytes();n,_=struct.unpack_from('<II',b,12);j=json.loads(b[20:20+n]);size,_=struct.unpack_from('<II',b,20+n);return j,bytearray(b[28+n:28+n+size])
def write(p,j,b):
 j['buffers'][0]['byteLength']=len(b);s=json.dumps(j,separators=(',',':'),ensure_ascii=False).encode();s+=b' '*((-len(s))%4)
 p.write_bytes(struct.pack('<4sII',b'glTF',2,12+8+len(s)+8+len(b))+struct.pack('<II',len(s),0x4e4f534a)+s+struct.pack('<II',len(b),0x004e4942)+b)
def arr(j,b,i):
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];sz={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']];dt=np.dtype({5126:'<f4',5123:'<u2',5125:'<u4',5121:'u1'}[a['componentType']])
 return np.ndarray((a['count'],sz),dtype=dt,buffer=b,offset=v.get('byteOffset',0)+a.get('byteOffset',0),strides=(v.get('byteStride',dt.itemsize*sz),dt.itemsize))
def globals_(nodes):
 parents={k:i for i,n in enumerate(nodes) for k in n.get('children',[])};cache={}
 def G(i):
  if i not in cache:
   n=nodes[i];M=np.asarray(n['matrix']).reshape(4,4).T if 'matrix' in n else np.eye(4)
   if 'matrix' not in n:M[:3,:3]=Rotation.from_quat(n.get('rotation',[0,0,0,1])).as_matrix()@np.diag(n.get('scale',[1,1,1]));M[:3,3]=n.get('translation',[0,0,0])
   cache[i]=G(parents[i])@M if i in parents else M
  return cache[i]
 return [G(i) for i in range(len(nodes))]
def apply(p,inspect=False):
 j,b=read(p);n=next(n for n in j['nodes'] if n.get('name')=='SheathedSword');prims=j['meshes'][n['mesh']]['primitives'];skin=j['skins'][n['skin']]
 joint=int(arr(j,b,prims[0]['attributes']['JOINTS_0'])[0,0])
 T=globals_(j['nodes'])[skin['joints'][joint]]@arr(j,b,skin['inverseBindMatrices'])[joint].reshape(4,4).T
 positions=[arr(j,b,pr['attributes']['POSITION']).copy() for pr in prims]
 world=[(T@np.c_[a,np.ones(len(a))].T).T[:,:3] for a in positions]
 blade=world[0];hilt=world[-1]
 print(p.name,'before blade tip (max Y)',blade[np.argmax(blade[:,1])].round(3),'pommel',hilt.mean(0).round(3),'bbox',np.concatenate(world).min(0).round(3),np.concatenate(world).max(0).round(3))
 # Original forged blade points UP. Rotation preserves occupied length and back depth,
 # swapping ends around its midpoint; use Y-aware direction only when reversed.
 if blade.mean(0)[1]<hilt.mean(0)[1] or inspect:return
 allv=np.concatenate(world)
 # Place the handle above the actual left shoulder and the tip down beside
 # the opposite thigh. Match each actor's skeleton proportions; preserve rear clearance.
 G=globals_(j['nodes']);named={n['name']:G[i][:3,3] for i,n in enumerate(j['nodes']) if n.get('name') in ['Head','Hips','UpperArm.L','UpperArm.R']}
 scale_actor=named['Head'][1]/1.554
 old_hilt=hilt.mean(0)
 old_tip=blade[np.argmax(blade[:,1])]
 old_axis=old_tip-old_hilt;old_axis[2]=0
 target_hilt=np.array([named['UpperArm.L'][0]-.16*scale_actor,named['Head'][1]+.09*scale_actor,.29*scale_actor])
 target_tip=np.array([named['UpperArm.R'][0]+.23*scale_actor,named['Hips'][1]*.42,.29*scale_actor])
 new_axis=target_tip-target_hilt
 theta=np.arctan2(new_axis[1],new_axis[0])-np.arctan2(old_axis[1],old_axis[0])
 scale=np.linalg.norm(new_axis)/np.linalg.norm(old_axis)
 rot=Rotation.from_euler('z',theta).as_matrix()*scale
 W=np.eye(4);W[:3,:3]=rot;W[:3,3]=target_hilt-rot@old_hilt
 local=np.linalg.inv(T)@W@T
 N=np.linalg.inv(local[:3,:3]).T
 for pr in prims:
  at=pr['attributes'];P=arr(j,b,at['POSITION']);Q=(local@np.c_[P.copy(),np.ones(len(P))].T).T[:,:3];P[:]=Q
  j['accessors'][at['POSITION']]['min']=P.min(0).tolist();j['accessors'][at['POSITION']]['max']=P.max(0).tolist()
  if 'NORMAL' in at:
   normal=arr(j,b,at['NORMAL']);v=normal.copy()@N.T;v/=np.maximum(1e-10,np.linalg.norm(v,axis=1))[:,None];normal[:]=v
  if 'TANGENT' in at:
   tan=arr(j,b,at['TANGENT']);v=tan[:,:3].copy()@local[:3,:3].T;v/=np.maximum(1e-10,np.linalg.norm(v,axis=1))[:,None];tan[:,:3]=v
 after=[(T@np.c_[arr(j,b,pr['attributes']['POSITION']),np.ones(len(arr(j,b,pr['attributes']['POSITION'])))].T).T[:,:3] for pr in prims]
 print(p.name,'after blade tip (min Y)',after[0][np.argmin(after[0][:,1])].round(3),'pommel',after[-1].mean(0).round(3),'bbox',np.concatenate(after).min(0).round(3),np.concatenate(after).max(0).round(3))
 assert after[-1].mean(0)[1]>after[0].mean(0)[1]
 write(p,j,b)
if __name__=='__main__':
 for name in ['hero_rigged','monster','fallen_falcon','guardian','demon_knight']:apply(pathlib.Path('assets/actors')/(name+'.glb'),'--inspect' in sys.argv)
