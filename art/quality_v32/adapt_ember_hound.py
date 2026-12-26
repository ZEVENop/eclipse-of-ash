"""Native Hellhound adaptation of Daniel Gruginski's authored CC0 Beasts
ZombieWolf source, with original charred ember palette. Exact old height
and length hull fit, actual source 41-bone rig and 12 in-place clips.
"""
import sys,io,json
from pathlib import Path
import numpy as np
from PIL import Image,ImageFilter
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
oldj,oldb=u.glb_read(O);lo,hi=bounds(oldj,oldb)
j,b=u.glb_read(S/'EmberHound.glb');a,z=bounds(j,b)
# The author fronts +Z; native actor fronts -Z. Fit old length and height,
# deliberately keep the starved ribs narrower than the prior bulky toy hound.
s=np.array([2.8,(hi[1]-lo[1])/(z[1]-a[1]),(hi[2]-lo[2])/(z[2]-a[2])])
pos=[0.,float(lo[1]-a[1]*s[1]),float(lo[2]+z[2]*s[2])]
orig=j['scenes'][0]['nodes'][0];node=j['nodes'][orig]
node['rotation']=[0.,1.,0.,0.];node['scale']=s.tolist();node['translation']=pos
j['nodes'].append({'name':'EclipseHellhoundAlignment','children':[orig]})
j['scenes'][0]['nodes']=[len(j['nodes'])-1]
names={'Idle':'idle','IdlePant':'idle_pant','Walk':'walk','Trot':'move','Run':'run','Bite':'attack','Lunge':'lunge','Threat':'threat','Howl':'howl','Hit':'hit','Death':'death','GetUp':'get_up'}
for anim in j['animations']:
 old=anim['name'];anim['name']=names[old]
 for ch in anim['channels']:
  sm=anim['samplers'][ch['sampler']];target=j['nodes'][ch['target']['node']]['name']
  if target=='Motion' and ch['target']['path']=='translation':
   vals=u.read_accessor(j,b,sm['output']);sm['output']=u.acc(j,b,np.zeros_like(vals),'VEC3')
 if old=='Bite':
  mapped={}
  for sm in anim['samplers']:
   oldi=sm['input']
   if oldi not in mapped:
    t=u.read_accessor(j,b,oldi);at=.37/.8*1.1
    tt=np.where(t<=.47,t*at/.47,at+(t-.47)*(1.1-at)/(1.1-.47))
    mapped[oldi]=u.acc(j,b,tt,'SCALAR')
   sm['input']=mapped[oldi]
img=Image.open(S/'T_EmberHound.png').convert('RGB');out=io.BytesIO();img.save(out,format='PNG',optimize=True)
m=j['materials'][0];m['name']='Hellhound charred hide + ember flame eyes and flank'
m['pbrMetallicRoughness']['baseColorTexture']={'index':u.tex(j,b,out.getvalue(),'HellhoundCharredHide')}
m['pbrMetallicRoughness']['metallicFactor']=0.;m['doubleSided']=False
m['pbrMetallicRoughness']['roughnessFactor']=.86
emit=Image.open(S/'T_EmberHound_Emissive.png').convert('RGB');buf=io.BytesIO();emit.save(buf,format='PNG',optimize=True)
m['emissiveTexture']={'index':u.tex(j,b,buf.getvalue(),'HellhoundAnatomicalEmbers')}
m['emissiveFactor']=[1.,1.,1.]
# Subtle baked micro-relief from authored texture details.
gray=img.resize((512,512),Image.Resampling.LANCZOS).convert('L')
src=np.asarray(gray,float)/255.;blur=np.asarray(gray.filter(ImageFilter.GaussianBlur(2.0)),float)/255.;height=(src-blur)
gy,gx=np.gradient(height);n=np.stack([-gx*3.1,-gy*3.1,np.ones_like(height)],-1);n/=np.linalg.norm(n,axis=-1,keepdims=True)
nr=Image.fromarray(np.clip((n*.5+.5)*255,0,255).astype(np.uint8),'RGB');buf=io.BytesIO();nr.save(buf,format='PNG',optimize=True)
m['normalTexture']={'index':u.tex(j,b,buf.getvalue(),'HellhoundCharredMicroNormal'),'scale':.38}
j,b=compact_full_hero(j,b);u.glb_write(O,j,b)
print("HELLHOUND_ADAPT",O,"actions",len(j['animations']),"tri",j['accessors'][j['meshes'][0]['primitives'][0]['indices']]['count']//3,"old_bounds",lo,hi,"new_scale",s,"new_translation",pos,"walk/run",float(s[2]),float(5.5*s[2]))
