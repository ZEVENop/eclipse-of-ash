"""Original clothing material / surface polish of six already-authored NPCs.
Preserve native bone matrices, meshes, quests, pose clips, and all attachments.
"""
from pathlib import Path
import sys, numpy as np
P=Path(sys.argv[1]);OUT=Path(sys.argv[2]);sys.path.insert(0,str(P/'art'))
import hero_wanderer_polish_v22 as u
from monster_material_rework_v22 import detail,normal_png
from monster_shape_rework_v22 import smooth_normals,unit
from hero_face_polish_v22 import compact_full_hero
for src in sorted((P/'assets/actors/story_npc_v22').glob('*.glb')):
 j,b=u.glb_read(src);tag=src.stem;skin=next(i for i,m in enumerate(j['materials']) if 'weathered natural skin' in m['name']);textures={};changed=0
 for mi,m in enumerate(j['materials']):
  name=m['name'].lower();suffix=name.removeprefix(tag+' ')
  if 'sclera' in suffix:m['pbrMetallicRoughness']['baseColorFactor']=[.76,.79,.82,1.];continue
  if any(x in suffix for x in ('iris','pupil','hair fiber','brass','metal','gold')):continue
  kind='skin' if 'skin' in suffix else 'leather' if any(x in suffix for x in ['hide','brown2','darkbrown','leather']) else 'cloth'
  if kind not in textures:
   hm,_=detail(tag+'/fine '+kind+' pores and fibres',kind,128);textures[kind]=u.tex(j,b,normal_png(hm,.14),tag+'_'+kind+'_detail_normal')
  m['normalTexture']={'index':textures[kind],'scale':.19 if kind=='skin' else .32}
  if 'apron' in suffix:m['pbrMetallicRoughness']['baseColorFactor']=[.84,.84,.80,1]
 for n in j['nodes']:
  if 'mesh' not in n:continue
  for p in j['meshes'][n['mesh']]['primitives']:
   a=p['attributes'];suffix=j['materials'][p['material']]['name'].removeprefix(tag+' ')
   if suffix=='skin':p['material']=skin
   if n['name']=='StoryNPC_AdultPortrait':
    if suffix in ('iris','pupil'):
     pos=u.read_accessor(j,b,a['POSITION']).astype(float);c=pos.mean(0);d=pos-c;d[:,:2]*=1.18;a['POSITION']=u.acc(j,b,c+d,'VEC3',target=34962)
    continue
   if 'NORMAL' not in a or 'POSITION' not in a or any(x in suffix for x in ['metal','gold','brass','trim']):continue
   pos=u.read_accessor(j,b,a['POSITION']).astype(float);nn=u.read_accessor(j,b,a['NORMAL']).astype(float)
   # Smooth only connected geometric seams in original organic cloth and
   # skin. Retain hard panels, trim, belt hardware and all rig weights.
   sn=smooth_normals(pos,unit(nn),None,None,.17)
   k=int(np.sum(np.linalg.norm(sn-nn,axis=1)>.025));changed+=k
   if k:a['NORMAL']=u.acc(j,b,sn,'VEC3',target=34962)
 # Eliminate genuinely zero-area source triangles (not visually meaningful).
 # Native LOD generation previously warned on nonfinite face normals.
 removed=0
 for m in j['meshes']:
  for pr in m['primitives']:
   a=pr['attributes'];pos=u.read_accessor(j,b,a['POSITION']);tri=u.read_accessor(j,b,pr['indices']).reshape(-1,3).astype(int)
   area=np.linalg.norm(np.cross(pos[tri[:,1]]-pos[tri[:,0]],pos[tri[:,2]]-pos[tri[:,0]]),axis=1)
   mask=area>1e-10;removed+=int((~mask).sum())
   if not np.all(mask):pr['indices']=u.acc(j,b,tri[mask].ravel(),'SCALAR',5123 if len(pos)<65536 else 5125,34963)
 j,b=compact_full_hero(j,b);u.glb_write(OUT/src.name,j,b)
 print(tag,'smoothed',changed,'vertices; new detail maps',len(textures),'zero-area faces removed',removed,'size', (OUT/src.name).stat().st_size)
