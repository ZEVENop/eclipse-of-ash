"""Candidate original adult demonic faces; CC0 Blender Studio human head subset.
Preserve original skin/rig matrices, actions, body, robes, weapons and silhouettes.
Only replace crude original head and luminous cartoon eyes, not body geometry.
"""
import sys, json,gzip,copy,math,pathlib
from pathlib import Path
import numpy as np
P=pathlib.Path(sys.argv[1]);OUT=pathlib.Path(sys.argv[2]);sys.path[:0]=[str(P/'art'),str(P/'art/story_npc_v22')]
import hero_wanderer_polish_v22 as u
import build_story_npcs as npc
from monster_shape_rework_v22 import skin_matrices
from hero_classes_rebuild_v22 import Builder,vertical,cord,rings,ease
from hero_face_polish_v22 import compact_full_hero
from monster_batch_materials_v22 import merge,metrics
from monster_material_rework_v22 import detail,normal_png
TAGS={
 'b07_39_hellfire_warlock':('male',(.19,.095,.064),(.92,.18,.035),.88,.98),
 'b07_41_crimson_banshee':('female',(.24,.205,.24),(.66,.065,.11),.90,.97),
}
for tag,(sex,col,glow,width,height) in TAGS.items():
 src=P/'assets/actors'/f'{tag}.glb';j,b=u.glb_read(src);G,_=u.globals_(j['nodes']);sk=j['skins'][0];head_idx=next(i for i,k in enumerate(sk['joints']) if j['nodes'][k]['name']=='head');h=G[sk['joints'][head_idx]][:3,3]
 mesh=j['meshes'][0];old=metrics(j);kept=[];head_bounds=[]
 for p in mesh['primitives']:
  a=p['attributes'];mat=j['materials'][p['material']]['name'];pos=u.read_accessor(j,b,a['POSITION']);ji=u.read_accessor(j,b,a['JOINTS_0']);wt=u.read_accessor(j,b,a['WEIGHTS_0']);hw=np.sum(np.where(ji==head_idx,wt,0),axis=1);sm=skin_matrices(j,b,0,G,a);q=(sm@np.c_[pos,np.ones(len(pos))][:,:,None])[:,:3,0]
  if mat.startswith('Living'):
   sel=(hw>.7)&(q[:,1]>h[1]-.13);head_bounds.append(q[sel])
  if mat.startswith(('Living','Deep sockets','Eye and hottest')) or ('warlock' in tag and mat.startswith('Worn dark hide')):
   tri=u.read_accessor(j,b,p['indices']).reshape(-1,3).astype(int);cut=np.all((hw>.65)[tri],axis=1)&(q[tri].mean(1)[:,1]>h[1]-.13)
   if np.any(cut):
    tri=tri[~cut];print(tag,mat,'remove',int(cut.sum()))
    if not len(tri):continue
    p['indices']=u.acc(j,b,tri.ravel(),'SCALAR',5123 if len(pos)<65536 else 5125,34963)
  kept.append(p)
 mesh['primitives']=kept
 bounds=np.concatenate(head_bounds);lo=bounds.min(0);hi=bounds.max(0);span=hi-lo
 fname=P/'art/hero_male_head_mobile_v22.json.gz' if sex=='male' else Path(__file__).with_name('female_head_mobile.json.gz')
 data=list(json.loads(gzip.decompress(fname.read_bytes())).values());raw=np.array(data[0]['v'],float);faces=np.array(data[0]['f'],int)[:,::-1];rlo=raw.min(0);rhi=raw.max(0);rspan=rhi-rlo
 base_h=hi[1]-span[1]*height+.052
 def trans(v):
  a=np.asarray(v,float);x=(a[:,0]-(rhi[0]+rlo[0])*.5)/rspan[0];y=(a[:,2]-rlo[2])/rspan[2];z=(a[:,1]-rlo[1])/rspan[1]
  # Lean gaunt cheek and elongated chin, actual anatomical nose, sockets and lips.
  q=np.c_[x*span[0]*width,base_h+y*span[1]*height,lo[2]-.012+z*(span[2]+.01)]
  front=np.clip((.55-z)*3.,0.,1.)
  cheek=np.exp(-((y-.43)/.13)**2)*front
  q[:,0]*=1-.17*cheek
  # Deeper upper sockets just beneath brow; slight chromatic cracks authored below.
  socket=np.exp(-((np.abs(x)-.17)/.15)**2-((y-.54)/.08)**2)*front
  q[:,2]+=span[2]*.048*socket
  q[:,0]+=span[0]*.006*np.sin(y*17.)*front
  return q
 v=trans(raw);f=faces
 skin=npc.tex_role(j,b,tag+' weathered demonic skin',col,'skin',0,.82)
 hm,_=detail(tag+'/fine wrinkled skin','skin',128);j['materials'][skin]['normalTexture']={'index':u.tex(j,b,normal_png(hm,.17),tag+'_skin_normal'),'scale':.23}
 eye=npc.tex_role(j,b,tag+' blackened sclera',(.018,.012,.012),'skin',0,.4)
 iris=npc.tex_role(j,b,tag+' ember iris',tuple(max(.02,g*.22) for g in glow),'skin',0,.4);j['materials'][iris]['emissiveFactor']=list(glow)
 pupil=npc.tex_role(j,b,tag+' dark pupil',(.006,.005,.004),'skin',0,.4)
 x=v[:,0]/span[0]; y=(v[:,1]-base_h)/(span[1]*height);z=(v[:,2]-lo[2])/span[2];front=np.clip((.6-z)*2.8,0,1)
 # Layered skin tone: blackened sockets, diseased lips, pale brows, irregular mottling.
 socket=np.exp(-((np.abs(x)-.18)/.13)**2-((y-.57)/.11)**2)*front
 lip=np.exp(-(x/.19)**4-((y-.32)/.045)**2)*front
 cheek=np.exp(-((np.abs(x)-.30)/.095)**2-((y-.40)/.13)**2)*front
 noise=.93+.07*np.sin(x*65+y*39)+.044*np.sin(y*94-z*31)
 colors=np.ones((len(v),4));colors[:,:3]*=noise[:,None];colors[:,:3]*=1-socket[:,None]*np.array([.65,.73,.73]);colors[:,:3]*=1-lip[:,None]*np.array([.45,.63,.60]);colors[:,:3]*=1-cheek[:,None]*np.array([.08,.16,.13]);colors=np.clip(colors,.12,1)
 parts=[(v,f,skin,colors)]
 for d in data[1:3]:
  ev=trans(np.array(d['v']));ef=np.array(d['f'])[:,::-1];e=ev.mean(0);parts.append((ev,ef,eye,None))
  # Precise visible amber/red iris and tiny black pupil, not giant emissive discs.
  r=span[0]*.019;ec=(e[0],e[1],ev[:,2].min()-.0015)
  parts.append(npc.disk(ec,r,.0018,iris,20));parts.append(npc.disk((ec[0],ec[1],ec[2]-.0008),r*.39,.0004,pupil,16))
 if 'banshee' in tag:
  # Connected scalp and glossy dark tendrils follow the original eight
  # animated hair bones; no bald detached tubular crown.
  hair=npc.tex_role(j,b,tag+' dark crimson hair fibre',(.045,.019,.025),'hair',0,.88)
  cap=(y>.80)|((z>.40)&(y>.48))
  hv,hf,ids=npc.crop_mesh(v,f,cap)
  hv=hv+npc.normal_array(v,f)[ids]*.006
  parts.append((hv,hf,hair,None))
 # Actual fitted neck ring bridges head to original collar.
 neck_v,neck_f=npc.loft_equipment(h[0],h[1],h[2]+.012,[(float(lo[1]-h[1]-.02),span[0]*.24,span[2]*.24),(float(base_h-h[1]+.026),span[0]*.23,span[2]*.23)],20)
 parts.append(npc.meshpart(neck_v,neck_f,skin))
 npc.append_skinned(j,b,'V23SculptedDemonPortrait','head',parts)
 # Original warlock hood was a rigid 21-vertex triangular shell. Sculpt a
 # folded pointed cloth hood, open in front around actual adult facial landmarks.
 if 'warlock' in tag:
  B=Builder(j,b);cloth=next(i for i,m in enumerate(j['materials']) if m['name'].startswith('Worn dark hide'))
  center=np.array([h[0],h[1],h[2]+.09]);ys=h[1]+np.array([-.18,-.09,.03,.10,.19,.30,.41,.48,.56,.63]);rx=[.37,.30,.25,.268,.235,.22,.21,.155,.085,.005];rz=[.25,.24,.23,.24,.245,.24,.21,.17,.09,.005]
  def hood_w(v):
   t=ease((v[1]-(h[1]-.19))/.20);return {'chest':1-t,'head':t}
  vertical(B,center,ys,rx,rz,cloth,hood_w,36,.055,(-math.pi*.22,math.pi*1.22))
  # Shoulder mantle hides the crude angular pauldron transitions without
  # interfering with head/hand bones or original staff position.
  vertical(B,center,[h[1]-.39,h[1]-.29,h[1]-.19,h[1]-.11],[.49,.50,.39,.27],[.27,.29,.27,.22],cloth,'chest',42,.092,(-math.pi*.30,math.pi*1.30))
  hm,_=detail(tag+'/hood and mantle rough woven fibre','cloth',128);j['materials'][cloth]['normalTexture']={'index':u.tex(j,b,normal_png(hm,.15),tag+'_hood_weave_normal'),'scale':.28}
  # Distinct hand-stitched reinforced hood edge, follows curved rim.
  for a in (-math.pi*.22,math.pi*1.22):
   pts=[[center[0]+r*math.cos(a),y,center[2]+z*math.sin(a)-.008] for y,r,z in zip(ys,rx,rz)]
   cord(B,pts,.008,cloth,hood_w,8)
  B.flush('V23FoldedWarlockHood')
 if 'banshee' in tag:
  B=Builder(j,b)
  for side in [-1,1]:
   for k in range(5):
    bone=f'hair.{side}.0';root=B.pos(bone);a=h+np.array([side*(.045+.018*k),.43-.020*k,.075+.011*k])
    mid=(a+root)*.5+np.array([side*.018,.024,-.022]);end=root+np.array([side*.042,.015+.008*k,.025])
    def w(v,bone=bone,root=root):
     t=ease((abs(v[0])-.08)/.10);return {'head':1-t,bone:t}
    rings(B,[a,mid,root,end],[(.025,.018),(.025,.018),(.022,.017),(.004,.004)],hair,w,14,fold=.10)
  B.flush('V23BansheeRootHair')
  body=next(m for m in j['materials'] if m['name'].startswith('Living'));body['pbrMetallicRoughness']['baseColorFactor']=[.69,.73,.88,1.]
 for m in j['materials']:
  if m.get('name','').startswith('Thin emissive fissures'):
   # Keep magical glowing cracks but avoid candy-bright solid neon strips.
   m.setdefault('extensions',{}).setdefault('KHR_materials_emissive_strength',{})['emissiveStrength']=1.28
 # consolidate new face primitives into original single skin mesh for one renderer instance.
 root=j['scenes'][j.get('scene',0)]['nodes'][0]
 while j['nodes'][-1]['name'].startswith('V23'):
  newnode=j['nodes'][-1];mesh['primitives']=merge(j,b,mesh['primitives']+j['meshes'][newnode['mesh']]['primitives']);j['nodes'][root]['children'].remove(len(j['nodes'])-1);j['nodes'].pop();j['meshes'].pop()
 j,b=compact_full_hero(j,b);dest=OUT/f'{tag}.glb';u.glb_write(dest,j,b);print(tag,old,'->',metrics(j),dest.stat().st_size)
