"""Original Knight rest-geometry refinement, reference-inspired blackened
plate, gold trim, cobalt cape, true substantial longsword. Reuses exact
current adult skeleton/26 clips and original authored surface maps.
Only the Knight runtime and selector are modified.
"""
import sys,io,math
from pathlib import Path
import numpy as np
from PIL import Image
p=Path(sys.argv[1]);sys.path.insert(0,str(p/'art'))
import hero_wanderer_polish_v22 as u
from hero_face_polish_v22 import compact_full_hero
from monster_shape_rework_v22 import skin_matrices

def unit(v):return v/np.linalg.norm(v)
def smooth(a,b,v):
 t=np.clip((v-a)/(b-a),0.,1.);return t*t*(3.-2.*t)
def jpeg_or_png(j,b,im,name):
 o=io.BytesIO();im.save(o,format='PNG',optimize=True);return u.tex(j,b,o.getvalue(),name)
def image_for(j,b,tex):
 i=j['images'][j['textures'][tex]['source']];v=j['bufferViews'][i['bufferView']]
 return Image.open(io.BytesIO(b[v.get('byteOffset',0):v.get('byteOffset',0)+v['byteLength']])).convert('RGB')

def edit(path):
 j,b=u.glb_read(path);G,_=u.globals_(j['nodes']);joints=j['skins'][0]['joints']
 bones={j['nodes'][i]['name']:G[i][:3,3] for i in joints}
 grip=(bones['Wrist.R']+np.mean([bones[n+'2.R'] for n in ['Index','Middle','Ring','Pinky']],axis=0))*.5
 direc=unit(bones['Index2.R']-bones['Pinky2.R'])
 sheathed=np.array([-.30,1.52,.17]);sheath_dir=unit(np.array([.27,.72,.20])-sheathed)
 head=bones['Head'];chest=bones['Chest']
 head_index=joints.index(next(i for i in joints if j['nodes'][i]['name']=='Head'))
 stats={}
 # Palette uses original fine material maps as luminance/detail, never
 # flattens the file into one solid color or changes other classes.
 palette={'steel':([43,48,61],.70),'edge':([147,155,176],.82),'trim':([174,126,48],.76),'mail':([48,50,62],.95),'leather':([48,32,24],1.0),'cloth':([17,47,170],1.0),'shadow':([17,18,25],1.0)}
 for m in j['materials']:
  role=m.get('name','').replace('Knight ','')
  if role not in palette:continue
  color,rough=palette[role];pr=m['pbrMetallicRoughness']
  source=image_for(j,b,pr['baseColorTexture']['index'])
  a=np.asarray(source,dtype=np.float32)
  l=a@np.array([.2126,.7152,.0722]);med=max(float(np.median(l)),1.)
  contrast=np.clip(l/med,.35,1.95)
  if role=='cloth':detail=np.power(contrast,.74)
  elif role in ['steel','edge','trim']:detail=np.power(contrast,.92)
  else:detail=np.power(contrast,.8)
  rgb=np.clip(detail[:,:,None]*np.array(color)[None,None,:],0,255).astype(np.uint8)
  pr['baseColorTexture']={'index':jpeg_or_png(j,b,Image.fromarray(rgb,'RGB'),'CobaltKnight_'+role+'_Albedo')}
  pr['baseColorFactor']=[1.,1.,1.,1.];pr['roughnessFactor']=rough
 # Geometry remains weighted to the original bones. Deform in actual
 # skinned rest world coordinates, derive local inverse transform and
 # local Jacobian to keep normals/tangents correct.
 for n in j['nodes']:
  name=n.get('name','')
  if name not in ['Sword','SheathedSword','ThickTatteredCloak','CampfireFoldedCloak','ForgedHeroBody']:continue
  before=[];after=[]
  for pr in j['meshes'][n['mesh']]['primitives']:
   a=pr['attributes'];v=u.read_accessor(j,b,a['POSITION'])
   sm=skin_matrices(j,b,n['skin'],G,a);x=(sm@np.c_[v,np.ones(len(v))][:,:,None])[:,:3,0]
   select=np.ones(len(x),bool)
   if name=='ForgedHeroBody':
    joints_v=u.read_accessor(j,b,a['JOINTS_0']);weights=u.read_accessor(j,b,a['WEIGHTS_0'])
    select=(joints_v[np.arange(len(v)),weights.argmax(1)]==head_index)&(weights.max(1)>.95)&(x[:,1]>head[1]+.185)
   if not select.any():continue
   before.append(x[select])
   def deform(w):
    y=w.copy()
    if name in ['Sword','SheathedSword']:
     if name=='Sword':g,d=grip,direc;length=1.35;width=1.36
     else:g,d=sheathed,sheath_dir;length=1.35;width=1.28
     U=unit(np.cross(d,[0,0,1] if abs(d[2])<.91 else [0,1,0]));V=unit(np.cross(U,d))
     offset=w-g;t=offset@d;l=offset@U;z=offset@V
     blade=smooth(.12,.26,t);t2=t+np.maximum(0,t-.132)*(length-1.)
     # No movement of the grip, wrist or actual guard/hilt.
     return g+t2[:,None]*d+l[:,None]*(1+(width-1.)*blade[:,None])*U+z[:,None]*(1+.13*blade[:,None])*V
    if name in ['ThickTatteredCloak','CampfireFoldedCloak']:
     seated=name.startswith('Campfire');t=np.clip((chest[1]+.078-w[:,1])/(.60 if seated else .82),0.,1.)
     y[:,0]=chest[0]+(w[:,0]-chest[0])*(1+(.15 if seated else .27)*t)
     y[:,1]-=(.035 if seated else .11)*t**1.3
     y[:,2]+=.018*t
     return y
    # Slight flatter, wider closed great-helm crown inspired by the reference.
    t=np.clip((w[:,1]-(head[1]+.185))/.124,0.,1.)
    m=1+4.3*np.clip((t-.66)/.34,0.,1.)**2
    y[:,0]=head[0]+(w[:,0]-head[0])*m
    y[:,2]=head[2]-.018+(w[:,2]-head[2]+.018)*m
    y[:,1]=head[1]+.185+.093*t
    return y
   out=x.copy();out[select]=deform(x[select])
   smi=np.linalg.inv(sm[select]);new=(smi@np.c_[out[select],np.ones(select.sum())][:,:,None])[:,:3,0]
   v[select]=new
   a['POSITION']=u.acc(j,b,v,'VEC3',5126,34962)
   eps=1e-4;J=np.empty((select.sum(),3,3))
   for i in range(3):
    e=np.eye(3)[i]*eps;J[:,:,i]=(deform(x[select]+e)-deform(x[select]-e))/(2*eps)
   X=sm[select,:3,:3];local=smi[:,:3,:3]@J@X
   if 'NORMAL' in a:
    nn=u.read_accessor(j,b,a['NORMAL']);n2=(np.linalg.pinv(local).transpose(0,2,1)@nn[select,:,None])[:,:,0]
    n2/=np.maximum(np.linalg.norm(n2,axis=1,keepdims=True),1e-8);nn[select]=n2;a['NORMAL']=u.acc(j,b,nn,'VEC3',5126,34962)
   if 'TANGENT' in a:
    nt=u.read_accessor(j,b,a['TANGENT']);t2=(local@nt[select,:3,None])[:,:,0];t2/=np.maximum(np.linalg.norm(t2,axis=1,keepdims=True),1e-8);nt[select,:3]=t2;a['TANGENT']=u.acc(j,b,nt,'VEC4',5126,34962)
   after.append(out[select])
  if before:
   x=np.concatenate(before);y=np.concatenate(after)
   stats[name]=[x.min(0).tolist(),x.max(0).tolist(),y.min(0).tolist(),y.max(0).tolist()]
   if name=='Sword':print('COBALT_SWORD_AXIAL',float(((x-grip)@direc).min()),float(((x-grip)@direc).max()),float(((y-grip)@direc).min()),float(((y-grip)@direc).max()))
 j,b=compact_full_hero(j,b);u.glb_write(path,j,b)
 print('COBALT_GEOMETRY',path,'animations',len(j['animations']),'bones',len(joints),'bounds',stats)
for file in [p/'assets/actors/player_v22/hero_rigged.glb',p/'assets/actors/player_v22/previews/hero_rigged.glb']:edit(file)
