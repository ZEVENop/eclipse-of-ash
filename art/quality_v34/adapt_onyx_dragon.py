"""Adapt genuine CC0 author Dragon to the existing Black Onyx gameplay contract.
Preserve full skeleton, anatomical motions, original envelope and native IDs.
Do not touch either Frost or Ember dragon.
"""
import sys,io,json,hashlib
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.spatial.transform import Rotation,Slerp
P=Path(sys.argv[1]);S=Path(sys.argv[2]);O=Path(sys.argv[3]);sys.path.insert(0,str(P/'art'))
import hero_wanderer_polish_v22 as u
from hero_face_polish_v22 import compact_full_hero
from monster_shape_rework_v22 import skin_matrices

def bounds(j,b):
 G,_=u.globals_(j['nodes']);ps=[]
 for node in j['nodes']:
  if 'mesh' not in node or 'skin' not in node:continue
  for p in j['meshes'][node['mesh']]['primitives']:
   a=p['attributes'];v=u.read_accessor(j,b,a['POSITION']);sm=skin_matrices(j,b,node['skin'],G,a)
   ps.append((sm@np.c_[v,np.ones(len(v))][:,:,None])[:,:3,0])
 q=np.concatenate(ps);return q.min(0),q.max(0)

old,ob=u.glb_read(O);lo,hi=bounds(old,ob)
j,b=u.glb_read(S/'OnyxDragon.glb');a,z=bounds(j,b)
scale=(hi-lo)/(z-a)
translate=[float((hi[0]+lo[0])/2+(z[0]+a[0])*scale[0]/2),float(lo[1]-a[1]*scale[1]),float(lo[2]+z[2]*scale[2])]
orig=j['scenes'][0]['nodes'][0];node=j['nodes'][orig]
node['rotation']=[0.,1.,0.,0.];node['scale']=scale.tolist();node['translation']=translate
j['nodes'].append({'name':'EclipseOnyxAlignment','children':[orig]});j['scenes'][0]['nodes']=[len(j['nodes'])-1]
alias={'Root':'root','Chest':'base','Head':'head','Jaw':'jaw_lower','Socket_Mouth':'jaw_upper'}
for k in range(1,15):alias['Tail'+str(k)]='tail'+str(k)
for k in range(1,8):alias['Neck'+str(k)]='neck'+str(k)
for side in ['L','R']:
 for oldname,newname in [('WingArm','wing_upper'),('WingForearm','wing_lower'),('WingHand','wing_hand'),('UpperArm','leg_front_upper'),('Forearm','leg_front_lower'),('FrontPaw','leg_front_foot'),('Thigh','leg_back_upper'),('Shin','leg_back_lower'),('HindFoot','leg_back_foot')]:
  alias[oldname+side]=newname+'.'+side
 for k in range(1,5):alias[f'WingF{k}_1{side}']=f'wing_finger{k}.{side}'
for node in j['nodes']:
 if node.get('name') in alias:node['name']=alias[node['name']]
# Actual Fire event .90 seconds, FireEnd 2.0, matches native phase-I
# scheduler (later phases accelerate via normal native playback rate).
names={'Idle':'idle','Walk':'walk','Run':'run','Bite':'bite','Claw':'claw','TailSweep':'tail_sweep','Fire':'attack','Roar':'roar','Hit':'hit','Death':'death','Takeoff':'takeoff','Fly':'fly','Glide':'glide','Land':'land'}
time_cache={};out_cache={};removed_keys=0
for anim in j['animations']:
 name=anim['name'];anim['name']=names[name]
 # Actual author wrist IK has a discontinuous roll-frame flip in some
 # aerial clips. Smooth only the discontinuous wrist track, then apply
 # the inverse local change to every immediate child so every authored
 # finger/membrane descendant global pose is preserved at source samples.
 overrides={}
 chans={(c['target']['node'],c['target']['path']):anim['samplers'][c['sampler']] for c in anim['channels']}
 for hand_name in ['wing_hand.L','wing_hand.R']:
  hi_idx=next(i for i,n in enumerate(j['nodes']) if n.get('name')==hand_name)
  item=chans.get((hi_idx,'rotation'))
  if item is None:continue
  q=u.read_accessor(j,b,item['output']);original=Rotation.from_quat(q)
  jumps=np.where((original[:-1].inv()*original[1:]).magnitude()>1.0)[0]
  if not len(jumps):continue
  new=q.copy()
  for k in jumps:
   low=max(0,int(k)-13);high=min(len(q)-1,int(k)+8)
   new[low:high+1]=Slerp([low,high],original[[low,high]])(np.arange(low,high+1)).as_quat()
  fixed=Rotation.from_quat(new);delta=fixed.inv()*original
  overrides[(hi_idx,'rotation')]=new
  for child in j['nodes'][hi_idx].get('children',[]):
   rot=chans.get((child,'rotation'));loc=chans.get((child,'translation'))
   if rot:
    oldrot=Rotation.from_quat(u.read_accessor(j,b,rot['output']))
    if len(oldrot)==len(delta):
     rr=delta*oldrot
     overrides[(child,'rotation')]=rr.as_quat()
     assert np.max(((fixed*rr).inv()*(original*oldrot)).magnitude())<1e-6
   if loc:
    oldloc=u.read_accessor(j,b,loc['output'])
    if len(oldloc)==len(delta):
     ll=delta.apply(oldloc);overrides[(child,'translation')]=ll
     assert np.max(np.abs(fixed.apply(ll)-original.apply(oldloc)))<1e-6
  print('ONYX_WRIST_ROLL_CONTINUITY',name,hand_name,'corrected flips',len(jumps),'source child global poses preserved')

 for ch in anim['channels']:
  sm=anim['samplers'][ch['sampler']];target=j['nodes'][ch['target']['node']]['name'];path=ch['target']['path']
  t=u.read_accessor(j,b,sm['input']).reshape(-1);vals=overrides.get((ch['target']['node'],path),u.read_accessor(j,b,sm['output']))
  if target=='Motion' and path=='translation':vals=np.zeros_like(vals)
  # Preserve exact authored pose samples, stretch heavy flight to 2.8 s
  # power cycle and replay twice so the native phase cache is continuous.
  if name=='Fly':
   t=t*(2.8/float(t[-1]));t=np.r_[t,t[1:]+2.8];vals=np.concatenate([vals,vals[1:]],axis=0)
  n0=len(t)
  if np.max(np.abs(vals-vals[0]))<1e-6:
   t=t[[0,-1]];vals=vals[[0,-1]]
  removed_keys+=n0-len(t)
  t=np.asarray(t,np.float32);vals=np.asarray(vals,np.float32)
  tk=t.tobytes();vk=(path,vals.shape,vals.tobytes())
  if tk not in time_cache:time_cache[tk]=u.acc(j,b,t,'SCALAR')
  if vk not in out_cache:out_cache[vk]=u.acc(j,b,vals,'VEC4' if path=='rotation' else 'VEC3')
  sm['input']=time_cache[tk];sm['output']=out_cache[vk]
# Texture conversion keeps genuine author base, roughness and normal detail,
# removes the huge redundant original PNGs, and localizes it to ruby eyes.
def add_tex(j,b,img,name,fmt='PNG'):
 buf=io.BytesIO()
 if fmt=='JPEG':img.save(buf,format=fmt,quality=91,subsampling=0,optimize=False)
 else:img.save(buf,format=fmt,optimize=True)
 idx=u.tex(j,b,buf.getvalue(),name)
 if fmt=='JPEG':j['images'][j['textures'][idx]['source']]['mimeType']='image/jpeg'
 return {'index':idx}
for i,(stem,size) in enumerate([('T_Dragon',1536),('T_DragonWing',1024)]):
 source=Image.open(S/(stem+'.png')).convert('RGBA')
 raw=np.asarray(source.resize((size,size),Image.Resampling.LANCZOS),dtype=np.float32)/255.
 rgb=raw[:,:,:3].copy();smooth=raw[:,:,3]
 if i==0:
  hsv=np.asarray(Image.fromarray(np.clip(rgb*255,0,255).astype(np.uint8),'RGB').convert('HSV'))
  mask=((hsv[:,:,0]>=7)&(hsv[:,:,0]<=40)&(hsv[:,:,1]>120)&(hsv[:,:,2]>123)).astype(np.float32)
  # Only actual warmer eye-scale texels, keep dark scales and violet wings.
  hot=rgb.max(2)*mask
  ruby=np.stack([np.clip(hot*1.13,0,1),hot*.13,hot*.39],axis=-1)
  rgb=rgb*(1-mask[:,:,None]) + ruby*mask[:,:,None]
  emiss=np.stack([hot*.70,hot*.045,hot*.24],axis=-1)
  j['materials'][i]['emissiveTexture']=add_tex(j,b,Image.fromarray(np.clip(emiss*255,0,255).astype(np.uint8),'RGB').resize((512,512),Image.Resampling.LANCZOS),'OnyxRubyEyes')
  j['materials'][i]['emissiveFactor']=[1.,1.,1.]
  print('ONYX_EYE_PIXELS',int(mask.sum()))
 m=j['materials'][i];m['name']='Onyx anatomical scales and forged-black horns' if i==0 else 'Onyx veined wings'
 m['doubleSided']=(i==1)
 pbr=m['pbrMetallicRoughness'];pbr['baseColorTexture']=add_tex(j,b,Image.fromarray(np.clip(rgb*255,0,255).astype(np.uint8),'RGB'),'OnyxScaleAlbedo' if i==0 else 'OnyxWingAlbedo','JPEG')
 pbr['metallicFactor']=0.;pbr['roughnessFactor']=1.
 rough=np.clip(1.-smooth,.15,.97);rr=np.stack([np.ones_like(rough),rough,np.zeros_like(rough)],-1)
 pbr['metallicRoughnessTexture']=add_tex(j,b,Image.fromarray(np.clip(rr*255,0,255).astype(np.uint8),'RGB').resize((768 if i==0 else 512,)*2,Image.Resampling.LANCZOS),'OnyxScaleRoughness' if i==0 else 'OnyxWingRoughness')
 normal=Image.open(S/(stem+'_Normal.png')).convert('RGB').resize((size,size),Image.Resampling.LANCZOS)
 n=np.asarray(normal,dtype=np.float32)/127.5-1.;n/=np.maximum(np.linalg.norm(n,axis=2,keepdims=True),1e-8)
 m['normalTexture']=add_tex(j,b,Image.fromarray(np.clip((n*.5+.5)*255,0,255).astype(np.uint8),'RGB'),'OnyxScaleNormal' if i==0 else 'OnyxWingNormal','JPEG')
 m['normalTexture']['scale']=.95
# Retire only truly zero-area author seam triangles; Godot far LOD and
# normal generation then have finite faces. Keep all real skin vertices.
G,_=u.globals_(j['nodes']);degenerate=0
for node in j['nodes']:
 if 'mesh' not in node or 'skin' not in node:continue
 for pr in j['meshes'][node['mesh']]['primitives']:
  a=pr['attributes'];x=u.read_accessor(j,b,a['POSITION']);sm=skin_matrices(j,b,node['skin'],G,a)
  x=(sm@np.c_[x,np.ones(len(x))][:,:,None])[:,:3,0]
  ix=u.read_accessor(j,b,pr['indices']).astype(int).reshape(-1,3)
  keep=np.linalg.norm(np.cross(x[ix[:,1]]-x[ix[:,0]],x[ix[:,2]]-x[ix[:,0]]),axis=1)>=1e-9
  if not keep.all():
   degenerate+=int((~keep).sum());pr['indices']=u.acc(j,b,ix[keep].reshape(-1),'SCALAR',5125,34963)
print('ONYX_ZERO_AREA_REMOVED',degenerate)
j,b=compact_full_hero(j,b);u.glb_write(O,j,b)
print('ONYX_ADAPT',O,'actions',len(j['animations']),'bones',len(j['skins'][0]['joints']),'old bounds',lo,hi,'new bounds',bounds(j,b),'scale',scale,'pos',translate,'compressed constant keys',removed_keys,'size',O.stat().st_size,'walk/run',scale[2]*1.25,scale[2]*5.5)
