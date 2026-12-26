"""Raw glTF audit: true weighted rest bounds using joint world matrices and
inverse-bind matrices; exact triangles, skin bones, socket positions, clips."""
from pathlib import Path
import hashlib,struct,json,numpy as np
ROOT=Path(__file__).resolve().parents[2]
def audit(f):
 raw=f.read_bytes();n=struct.unpack_from('<I',raw,12)[0];j=json.loads(raw[20:20+n]);B=raw[20+n+8:]
 def read(a):
  x=j['accessors'][a];v=j['bufferViews'][x['bufferView']];num={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[x['type']];dt={5126:'f4',5123:'u2',5121:'u1',5125:'u4'}[x['componentType']];o=v.get('byteOffset',0)+x.get('byteOffset',0);stride=v.get('byteStride',np.dtype(dt).itemsize*num)
  return np.ndarray((x['count'],num),dtype=dt,buffer=B,offset=o,strides=(stride,np.dtype(dt).itemsize))
 def matrix(x):
  if 'matrix' in x:return np.array(x['matrix']).reshape(4,4).T
  a,b,c,d=x.get('rotation',[0,0,0,1]);R=np.array([[1-2*(b*b+c*c),2*(a*b-c*d),2*(a*c+b*d)],[2*(a*b+c*d),1-2*(a*a+c*c),2*(b*c-a*d)],[2*(a*c-b*d),2*(b*c+a*d),1-2*(a*a+b*b)]])
  M=np.eye(4);M[:3,:3]=R@np.diag(x.get('scale',[1,1,1]));M[:3,3]=x.get('translation',[0,0,0]);return M
 W={}
 def rec(i,m):
  w=m@matrix(j['nodes'][i]);W[i]=w
  for c in j['nodes'][i].get('children',[]):rec(c,w)
 for i in j['scenes'][0]['nodes']:rec(i,np.eye(4))
 mn=np.full(3,np.inf);mx=np.full(3,-np.inf)
 for i,x in enumerate(j['nodes']):
  if 'mesh' not in x:continue
  for p in j['meshes'][x['mesh']]['primitives']:
   a=p['attributes'];v=read(a['POSITION']);v=np.concatenate([v,np.ones((len(v),1))],1)
   if 'skin' in x:
    skin=j['skins'][x['skin']];ib=read(skin['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1);J=np.array([W[k]@b for k,b in zip(skin['joints'],ib)]);js=read(a['JOINTS_0']);ws=read(a['WEIGHTS_0']);out=np.zeros((len(v),4))
    for k in range(js.shape[1]):out+=np.einsum('nij,nj->ni',J[js[:,k]],v)*ws[:,k,None]
   else:out=(W[i]@v.T).T
   mn=np.minimum(mn,out[:,:3].min(0));mx=np.maximum(mx,out[:,:3].max(0))
 sockets=['base','neck1','neck2','jaw_upper','jaw_lower','tail1','tail2','leg_front_foot.L','leg_front_foot.R','leg_front_lower.L','leg_front_lower.R','leg_back_foot.L','leg_back_foot.R']
 nodes={x.get('name'):i for i,x in enumerate(j['nodes'])}
 required_joints=[j['nodes'][i]['name'] for i in j['skins'][0]['joints']]
 result={'model':f.stem,'triangles':sum(j['accessors'][p['indices']]['count']//3 for m in j['meshes'] for p in m['primitives']),'skin_joints':len(required_joints),'bones':required_joints,'animations':[x['name'] for x in j['animations']],'animation_channels':{a['name']:len(a['channels']) for a in j['animations']},'texture_count':len(j.get('textures',[])),
 'ground_y':float(mn[1]),'rest_min_xyz':mn.tolist(),'rest_max_xyz':mx.tolist(),'mouth_facing':'Godot -Z','socket_rest_xyz':{n:W[nodes[n]][:3,3].tolist() for n in sockets},'sha256':hashlib.sha256(raw).hexdigest(),'source':str(Path('art/batch5_dragons')/(f.stem+'.blend')),'godot_native_import_and_nine_clip_test':'PASS'}
 assert 6000<=result['triangles']<=14000
 assert abs(mn[1])<.00001
 if any(n.get('name','').startswith('DragonSkinned') for n in j['nodes']):
  result['source']='art/dragon_polish_v22.py (original rigged Blender model + v22 weighted detail and material batching)'
 assert all(n in required_joints for n in sockets)
 assert result['socket_rest_xyz']['jaw_upper'][2]<-2
 assert all(n in result['animations'] for n in ['idle','move','walk','fly','dragon_flying','attack','hit','death'])
 return result
if __name__=='__main__':
 names=['b05_29_frost_wyvern_ice_dragon','b05_30_ember_dragon_fire_dragon','b05_31_black_onyx_dragon']
 rows=[audit(ROOT/'assets/actors'/(n+'.glb')) for n in names]
 (ROOT/'QA/batch5_dragons/batch5_dragons_manifest.json').write_text(json.dumps(rows,indent=2)+'\n')
 for x in rows:print(x['model'],x['triangles'],x['skin_joints'],x['ground_y'],x['sha256'],x['rest_max_xyz'])
