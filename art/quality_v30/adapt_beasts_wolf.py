"""Eclipse Blade original dire wolf adaptation of Daniel Gruginski's
CC0 Beasts wolf (pinned 7158db36ad97b968c861f830185d78c3a39f70d6).
Preserve the author's new complete skeleton and in-place limb clips, fit
our native monster footprint, remove separate Motion track root travel,
align real bite's event to the native combat damage window.
"""
import sys,io,json,math
from pathlib import Path
import numpy as np
from PIL import Image,ImageFilter
P=Path(sys.argv[1]);S=Path(sys.argv[2]);O=Path(sys.argv[3]);sys.path.insert(0,str(P/'art'))
import hero_wanderer_polish_v22 as u
from hero_face_polish_v22 import compact_full_hero
j,b=u.glb_read(S/'Wolf.glb')
# Source's front +Z -> game front -Z. Fit native body and nose bounds after
# rotation; root remains neutral, so Actor.configure's own scalar doesn't
# override authored giant sizing.
orig=j['scenes'][0]['nodes'][0];node=j['nodes'][orig]
node['rotation']=[0.,1.,0.,0.];node['scale']=[2.35,1.55,1.82];node['translation']=[0.,0.,.27]
j['nodes'].append({'name':'EclipseDireWolfAlignment','children':[orig]})
j['scenes'][0]['nodes']=[len(j['nodes'])-1]
names={'Idle':'idle','IdlePant':'idle_pant','Walk':'walk','Trot':'move','Run':'run','Bite':'attack','Lunge':'lunge','Threat':'threat','Howl':'howl','Hit':'hit','Death':'death','GetUp':'get_up'}
for a in j['animations']:
 old=a['name'];a['name']=names[old]
 # Source Motion is a separate unweighted socket: native Actor position
 # owns all movement. Reset only its translation to prevent root motion
 # from ever being applied on top of native physics.
 for ch in a['channels']:
  sm=a['samplers'][ch['sampler']];target=j['nodes'][ch['target']['node']]['name']
  if target=='Motion' and ch['target']['path']=='translation':
   vals=u.read_accessor(j,b,sm['output']);sm['output']=u.acc(j,b,np.zeros_like(vals),'VEC3')
 # Author bite event .47s -> exact game contact .37s at .8s native
 # attack duration (1.1s source).
 if old=='Bite':
  mapped={}
  for sm in a['samplers']:
   oldi=sm['input']
   if oldi not in mapped:
    t=u.read_accessor(j,b,oldi);at=.37/ .8*1.1
    tt=np.where(t<=.47,t*at/.47,at+(t-.47)*(1.1-at)/(1.1-.47))
    mapped[oldi]=u.acc(j,b,tt,'SCALAR')
   sm['input']=mapped[oldi]
# Source authored painted black and gray fur atlas, keep natural eyes,
# mix the two to make dark-fantasy charcoal readable in our night light.
a=np.asarray(Image.open(S/'T_Wolf_Black.png').convert('RGB'),float);g=np.asarray(Image.open(S/'T_Wolf.png').convert('RGB'),float)
mix=np.clip(a*.63+g*.37,0,255).astype(np.uint8);img=Image.fromarray(mix,'RGB');out=io.BytesIO();img.save(out,format='PNG',optimize=True)
m=j['materials'][0];m['name']='Dire charcoal fur · hand-painted anatomical wolf';m['pbrMetallicRoughness']['baseColorTexture']={'index':u.tex(j,b,out.getvalue(),'DireWolfCharcoalFur')}
m['pbrMetallicRoughness']['metallicFactor']=0.;m['doubleSided']=False
# Restrained texture-driven fur relief, no alpha transparency or extra surface.
gray=img.resize((512,512),Image.Resampling.LANCZOS).convert('L')
src=np.asarray(gray,float)/255.;blur=np.asarray(gray.filter(ImageFilter.GaussianBlur(2.0)),float)/255.;height=(src-blur)
gy,gx=np.gradient(height);n=np.stack([-gx*3.2,-gy*3.2,np.ones_like(height)],-1);n/=np.linalg.norm(n,axis=-1,keepdims=True)
nr=Image.fromarray(np.clip((n*.5+.5)*255,0,255).astype(np.uint8),'RGB');buf=io.BytesIO();nr.save(buf,format='PNG',optimize=True)
m['normalTexture']={'index':u.tex(j,b,buf.getvalue(),'DireWolfFurMicroNormal'),'scale':.36}
j,b=compact_full_hero(j,b);u.glb_write(O,j,b)
print("ECLIPSE_CC0_WOLF",O,"actions",len(j['animations']),"tri",j['accessors'][j['meshes'][0]['primitives'][0]['indices']]['count']//3)
