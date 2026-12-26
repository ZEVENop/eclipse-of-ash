"""Native articulated grip fitted to original real Mage and Elf hands.
The original weapon geometry is reoriented rigidly about the revised grasp
frame; all joint hierarchy, body vertices / skin weights and other animation
tracks stay unchanged. Authored finger closure follows the actual shaft
cross-section. Staff gets a physically connected, forged crystal socket.
"""
from pathlib import Path
import sys,copy,json,hashlib
import numpy as np
from scipy.spatial.transform import Rotation as R
root=Path(sys.argv[1]).resolve()
sys.path.insert(0,str(root/'art'))
import hero_wanderer_polish_v22 as u
import hero_forged_v22 as f
from hero_face_polish_v22 import compact_full_hero
def unit(a):return a/np.maximum(np.linalg.norm(a,axis=-1,keepdims=True),1e-12)
def rotation(M):return R.from_matrix(M[:3,:3]/np.linalg.norm(M[:3,:3],axis=0))
def transform(P,M):return (M@np.c_[P,np.ones(len(P))].T).T[:,:3]
def arrays(j,b,p):return {k:u.read_accessor(j,b,i) for k,i in p['attributes'].items()}
def snapshot(j,b,p):return {**{k:v.tobytes() for k,v in arrays(j,b,p).items()},'ix':u.read_accessor(j,b,p['indices']).tobytes(),'mat':j['materials'][p['material']]['name']}
def animsnapshot(j,b,excluded):
 result=[]
 for an in j['animations']:
  ss=[]
  for ch in an['channels']:
   name=j['nodes'][ch['target']['node']]['name']
   if name in excluded and ch['target']['path']=='rotation':continue
   s=an['samplers'][ch['sampler']]
   ss.append((name,ch['target']['path'],s.get('interpolation','LINEAR'),u.read_accessor(j,b,s['input']).tobytes(),u.read_accessor(j,b,s['output']).tobytes()))
  result.append((an['name'],ss))
 return result
def build(path,tag):
 j,b=u.glb_read(path);old_nodes=copy.deepcopy(j['nodes'])
 G,parents=u.globals_(j['nodes']);N={n['name']:i for i,n in enumerate(j['nodes'])};side='R' if tag=='mage' else 'L';bone='Wrist.'+side
 spec=json.loads((root/f'art/quality_cj/{tag}_grip.json').read_text())
 g=G[N['Middle1.'+side]][:3,3]+[0,-.023 if tag=='mage' else -.025,-.005 if tag=='mage' else 0.]
 kn=np.array([G[N[n+'2.'+side]][:3,3] for n in ['Index','Middle','Ring','Pinky']])
 d=unit(kn[0]-kn[-1]);u0=unit(np.array([1.,0.,0.])-d*d[0]);v0=unit(np.cross(u0,d));basis=np.column_stack([u0,d,v0])
 center=kn.mean(0)+(-.035 if tag=='mage' else .035)*u0+.004*v0
 assert np.max(abs(center-np.asarray(spec['center'])))<1e-6
 assert np.max(abs(basis-np.asarray(spec['basis'])))<1e-6
 new_transform=np.eye(4);new_transform[:3,:3]=basis;new_transform[:3,3]=center-basis@g
 target=['ArcaneStaff'] if tag=='mage' else ['KaelLongbow','KaelBowString']
 other={n['name']:[snapshot(j,b,p) for p in j['meshes'][n['mesh']]['primitives']] for n in j['nodes'] if 'mesh'in n and n['name'] not in target}
 exclude=set(spec['angles'])|{bone};orig=animsnapshot(j,b,exclude)
 skin=j['skins'][0];bind=skin['joints'].index(N[bone]);ib=u.read_accessor(j,b,skin['inverseBindMatrices'])[bind].reshape(4,4).T
 M=G[N[bone]]@ib;T=np.linalg.inv(M)@new_transform@M;normalT=np.linalg.inv(T[:3,:3]).T
 if tag=='mage':
  # Fill the old 3 cm visual gap between the shaft and its crystal cage.
  # The two existing forged rings and cage stay; a solid stepped metal cup
  # supports the four uprights and the base of the original crystal.
  F=f.Forge(j,b,'mage');metal=next(i for i,m in enumerate(j['materials']) if m['name']=='V22_mage_metal');F.mats['socket']=metal
  ys=[.660,.671,.688,.706,.720,.730,.736]
  F.add(bone,f.loft_axis([g+np.array([0,y,0]) for y in ys],[.023,.028,.024,.025,.035,.034,.028],16),'socket',True,'ArcaneStaff')
  data=F.batches['ArcaneStaff'][metal];mesh=next(m for m in j['meshes'] if m['name']=='ArcaneStaff');pr=next(p for p in mesh['primitives'] if p['material']==metal)
  old=arrays(j,b,pr);ix=u.read_accessor(j,b,pr['indices']).ravel()
  for k,s in [('POSITION','p'),('NORMAL','n'),('TEXCOORD_0','uv'),('JOINTS_0','j'),('WEIGHTS_0','w')]:
   acc=j['accessors'][pr['attributes'][k]];pr['attributes'][k]=u.acc(j,b,np.concatenate([old[k],np.array(data[s])]),acc['type'],acc['componentType'],34962)
  pr['indices']=u.acc(j,b,np.r_[ix,np.asarray(data['ix'])+len(old['POSITION'])],'SCALAR',5123,34963)
  # Preserve real purple crystal, reduce the previous white overpowering bloom.
  gem=next(m for m in j['materials'] if m['name']=='V22_mage_gem')
  gem['emissiveFactor']=[.105,.053,.21]
 for n in j['nodes']:
  if 'mesh' not in n or n['name'] not in target:continue
  for pr in j['meshes'][n['mesh']]['primitives']:
   a=arrays(j,b,pr)
   assert (a['JOINTS_0'][:,0]==bind).all() and np.allclose(a['WEIGHTS_0'][:,0],1)
   oldpos=transform(a['POSITION'],M)
   pos=transform(a['POSITION'],T)
   norm=unit(a['NORMAL']@normalT.T)
   pr['attributes']['POSITION']=u.acc(j,b,pos,'VEC3',5126,34962)
   pr['attributes']['NORMAL']=u.acc(j,b,norm,'VEC3',5126,34962)
   assert np.max(abs(transform(pos,M)-transform(oldpos,new_transform)))<1e-6
 # Authored finger rotations: actual palm-root and phalanx rotations from
 # surface-fit solve. Wrist counter-rotation preserves original gear axis
 # and turns the hand around the new true cross-knuckle shaft.
 wrist=rotation(G[N[bone]]);wdelta=wrist.inv()*R.from_matrix(basis.T)*wrist
 poses={}
 for name,rv in spec['angles'].items():
  i=N[name];rg=rotation(G[i])
  delta=rg.inv()*R.from_rotvec(rv)*rg
  poses[name]=(R.from_quat(j['nodes'][i].get('rotation',[0,0,0,1]))*delta).as_quat()
 for an in j['animations']:
  duration=max(float(u.read_accessor(j,b,s['input']).max()) for s in an['samplers'])
  chan={(j['nodes'][c['target']['node']]['name'],c['target']['path']):c for c in an['channels']}
  for name in [bone]+list(poses):
   ch=chan.get((name,'rotation'))
   if ch is None:
    time=u.acc(j,b,[0.,duration] if duration>0 else [0.],'SCALAR',5126)
    qt=(R.from_quat(j['nodes'][N[bone]].get('rotation',[0,0,0,1]))*wdelta).as_quat() if name==bone else poses[name]
    value=u.acc(j,b,np.tile(qt,(2 if duration>0 else 1,1)),'VEC4',5126)
    an['samplers'].append({'input':time,'output':value,'interpolation':'LINEAR'})
    an['channels'].append({'sampler':len(an['samplers'])-1,'target':{'node':N[name],'path':'rotation'}})
   else:
    s=an['samplers'][ch['sampler']];old=u.read_accessor(j,b,s['output']);assert s.get('interpolation','LINEAR') in ['LINEAR','STEP']
    q=(R.from_quat(old)*wdelta).as_quat() if name==bone else np.tile(poses[name],(len(old),1))
    # Replace only this channel's sampler, preserving any shared original.
    an['samplers'].append({'input':s['input'],'output':u.acc(j,b,q,'VEC4',5126),'interpolation':s.get('interpolation','LINEAR')})
    ch['sampler']=len(an['samplers'])-1
  used=sorted({c['sampler'] for c in an['channels']});remap={a:i for i,a in enumerate(used)};an['samplers']=[an['samplers'][i] for i in used]
  for ch in an['channels']:ch['sampler']=remap[ch['sampler']]
 j,b=compact_full_hero(j,b)
 assert j['nodes']==old_nodes
 assert animsnapshot(j,b,exclude)==orig
 assert {n['name']:[snapshot(j,b,p) for p in j['meshes'][n['mesh']]['primitives']] for n in j['nodes'] if 'mesh'in n and n['name'] not in target}==other
 u.glb_write(path,j,b)
 print(path,'actual weapon frame',np.round(center,6).tolist(),np.round(d,6).tolist(),'original body/other geometry exact',len(other),'non-grip animation tracks exact',sum(len(a[1]) for a in orig),'clips',len(orig),flush=True)
for tag in ['mage','elf']:
 for rel in [f'assets/actors/player_v22/{tag}.glb',f'assets/actors/player_v22/previews/{tag}.glb']:build(root/rel,tag)
