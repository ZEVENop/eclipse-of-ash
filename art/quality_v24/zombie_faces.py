"""Original gaunt undead visual candidate for both authored crypt and actual
Survival GLBs. Authentic anatomical CC0 source, original rig/animation retained.
Keep requested mobile geometry budget and exact original body/garments.
"""
import sys,gzip,json,pathlib
from pathlib import Path
import numpy as np
P=Path(sys.argv[1]);O=Path(sys.argv[2]);sys.path[:0]=[str(P/'art'),str(P/'art/story_npc_v22')]
import hero_wanderer_polish_v22 as u
import build_story_npcs as npc
from monster_shape_rework_v22 import skin_matrices,smooth_normals,unit
from hero_face_polish_v22 import compact_full_hero
from monster_batch_materials_v22 import merge,metrics
from monster_material_rework_v22 import detail,normal_png
source=list(json.loads(gzip.decompress(Path(__file__).with_name('zombie_head_mobile.json.gz').read_bytes())).values());raw=np.array(source[0]['v']);rlo=raw.min(0);rhi=raw.max(0);rspan=rhi-rlo
for tag in ['survival_crypt_zombie','b03_16_crypt_zombie']:
 j,b=u.glb_read(P/'assets/actors'/f'{tag}.glb');G,_=u.globals_(j['nodes']);sk=j['skins'][0];idx=next(i for i,k in enumerate(sk['joints']) if j['nodes'][k]['name']=='Head');h=G[sk['joints'][idx]][:3,3];m=next(j['meshes'][n['mesh']] for n in j['nodes'] if 'mesh'in n);keep=[];bound=[];old=metrics(j)
 for pr in m['primitives']:
  a=pr['attributes'];name=j['materials'][pr['material']]['name'];v=u.read_accessor(j,b,a['POSITION']);ix=u.read_accessor(j,b,a['JOINTS_0']);w=u.read_accessor(j,b,a['WEIGHTS_0']);hw=np.sum(np.where(ix==idx,w,0),axis=1);mm=skin_matrices(j,b,0,G,a);q=(mm@np.c_[v,np.ones(len(v))][:,:,None])[:,:3,0];ishead=(hw>.68)&(q[:,1]>h[1]-.13)
  if 'corpse skin' in name:bound.append(q[ishead]);
  if any(x in name for x in ['corpse skin','cold discoloration','ghostly cold eyes','socket shadow']):
   tri=u.read_accessor(j,b,pr['indices']).reshape(-1,3).astype(int);cut=np.all(ishead[tri],axis=1)
   if np.any(cut):
    tri=tri[~cut]
    if len(tri)==0:continue
    pr['indices']=u.acc(j,b,tri.ravel(),'SCALAR',5123 if len(v)<65536 else 5125,34963)
  keep.append(pr)
 m['primitives']=keep
 bd=np.concatenate(bound);lo=bd.min(0);hi=bd.max(0);span=hi-lo;base_y=lo[1]+.025
 def trans(a):
  a=np.asarray(a,float);x=(a[:,0]-(rhi[0]+rlo[0])*.5)/rspan[0];y=(a[:,2]-rlo[2])/rspan[2];z=(a[:,1]-rlo[1])/rspan[1];front=np.clip((.55-z)*3,0,1)
  q=np.c_[x*span[0]*.93+h[0],base_y+y*span[1]*.98,lo[2]-.005+z*span[2]]
  q[:,0]*=1-.12*np.exp(-((y-.43)/.14)**2)*front
  q[:,2]+=.018*np.exp(-((np.abs(x)-.16)/.12)**2-((y-.57)/.10)**2)*front
  q[:,0]+=np.sin(y*11)*.003*front
  return q
 v=trans(raw);f=np.array(source[0]['f'])[:,::-1];skin=npc.tex_role(j,b,tag+' weathered ash undead flesh',(.22,.235,.20),'skin',0,.94)
 hm,_=detail(tag+'/fine undead skin','skin',128);j['materials'][skin]['normalTexture']={'index':u.tex(j,b,normal_png(hm,.16),tag+'_face_normal'),'scale':.27}
 eye=npc.tex_role(j,b,tag+' desaturated dead eye',(.18,.21,.21),'skin',0,.54);iris=npc.tex_role(j,b,tag+' clouded iris',(.095,.13,.14),'skin',0,.6);j['materials'][iris]['emissiveFactor']=[.08,.15,.16]
 x=(v[:,0]-h[0])/span[0];y=(v[:,1]-base_y)/span[1];z=(v[:,2]-lo[2])/span[2];front=np.clip((.61-z)*3,0,1)
 sockets=np.exp(-((np.abs(x)-.17)/.15)**2-((y-.57)/.115)**2)*front;lip=np.exp(-(x/.20)**4-((y-.31)/.048)**2)*front;cheek=np.exp(-((np.abs(x)-.31)/.11)**2-((y-.38)/.12)**2)*front
 colors=np.ones((len(v),4));colors[:,:3]*=(.89+.10*np.sin(x*57+y*43)+.048*np.cos(y*91+z*61))[:,None];colors[:,:3]*=1-sockets[:,None]*np.array([.69,.73,.62]);colors[:,:3]*=1-lip[:,None]*np.array([.40,.48,.36]);colors[:,:3]*=1-cheek[:,None]*np.array([.20,.23,.16]);colors=np.clip(colors,.13,1)
 parts=[(v,f,skin,colors)]
 for d in source[1:3]:
  ev=trans(np.array(d['v']));ef=np.array(d['f'])[:,::-1];e=ev.mean(0);parts.append((ev,ef,eye,None));parts.append(npc.disk((e[0],e[1],ev[:,2].min()-.001),span[0]*.024,.001,iris,18))
 nv,nf=npc.loft_equipment(h[0],h[1],h[2]+.014,[(lo[1]-h[1]-.02,span[0]*.25,span[2]*.23),(base_y-h[1]+.045,span[0]*.23,span[2]*.23)],16);parts.append(npc.meshpart(nv,nf,skin));npc.append_skinned(j,b,'V24OriginalUndeadPortrait','Head',parts)
 # Existing torso/arms and new portrait share one consistent corpse tint.
 for mat in j['materials']:
  if 'corpse skin' in mat['name']:mat['pbrMetallicRoughness']['baseColorFactor']=[.82,.88,.79,1.]
 # Keep the original single skin mesh and original attachment nodes. Merge
 # safe same-format/material faces; preserve individual eye material group.
 node=j['nodes'][-1];m['primitives']=merge(j,b,m['primitives']+j['meshes'][node['mesh']]['primitives']);root=j['scenes'][j.get('scene',0)]['nodes'][0];j['nodes'][root]['children'].remove(len(j['nodes'])-1);j['nodes'].pop();j['meshes'].pop();j,b=compact_full_hero(j,b);u.glb_write(O/(tag+'.glb'),j,b);print('UNDEAD24',tag,old,'=>',metrics(j),(O/(tag+'.glb')).stat().st_size)
