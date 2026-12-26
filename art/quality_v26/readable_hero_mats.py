"""Raise actual existing steel/cloth texture values moderately, preserving
original material texture patterns, roughness/metalness and every mesh/rig
accessor. Original player and origin selector versions stay consistent."""
import sys,io
from pathlib import Path
import numpy as np
from PIL import Image
P=Path(sys.argv[1]);O=Path(sys.argv[2]);sys.path.insert(0,str(P/'art'))
import hero_wanderer_polish_v22 as u
from hero_face_polish_v22 import compact_full_hero
roles={'steel':(1.26,7),'edge':(1.13,4),'trim':(1.12,4),'mail':(1.18,5),'leather':(1.12,3),'cloth':(1.22,3),'skin':(1.06,0),'beard':(1.08,2),'beard_light':(1.06,2)}
for tag in ['hero_rigged','dwarf']:
 for which,dest in [('','actors'),('previews','previews')]:
  src=P/'assets/actors/player_v22'/which/(tag+'.glb');j,b=u.glb_read(src);old,ob=u.glb_read(src)
  for m in j['materials']:
   q=m['pbrMetallicRoughness'];role=m['name'].split(' ',1)[-1].lower()
   if role not in roles or 'baseColorTexture' not in q:continue
   gain,lift=roles[role];t=q['baseColorTexture'];im=j['images'][j['textures'][t['index']]['source']];v=j['bufferViews'][im['bufferView']];raw=b[v.get('byteOffset',0):v.get('byteOffset',0)+v['byteLength']]
   img=Image.open(io.BytesIO(raw)).convert('RGBA');a=np.asarray(img).copy();base=a[:,:,:3].astype(float)
   # Protect bright scratches/highlights and preserve local contrast/colour.
   rgb=np.clip(base*gain+lift*(1.-base/255.),0,255)
   a[:,:,:3]=rgb.astype(np.uint8);stream=io.BytesIO();Image.fromarray(a).save(stream,'PNG')
   t['index']=u.tex(j,b,stream.getvalue(),m['name'].replace(' ','_')+'_readable25')
   print(which or 'runtime',tag,role,'RGB median',np.median(base.reshape(-1,3),axis=0).round(1),'=>',np.median(rgb.reshape(-1,3),axis=0).round(1))
  j,b=compact_full_hero(j,b)
  # Rig/animations and all vertex/index and skin accessor data are byte-exact.
  for sa,sj in zip(old['skins'],j['skins']):
   assert sa['joints']==sj['joints'] and np.array_equal(u.read_accessor(old,ob,sa['inverseBindMatrices']),u.read_accessor(j,b,sj['inverseBindMatrices']))
  for x,y in zip(old['animations'],j['animations']):
   assert x['name']==y['name'] and x['channels']==y['channels']
   for p,q in zip(x['samplers'],y['samplers']):
    for key in ['input','output']:assert np.array_equal(u.read_accessor(old,ob,p[key]),u.read_accessor(j,b,q[key]))
  for a,c in zip(old['nodes'],j['nodes']):
   if 'mesh' not in a:continue
   om=old['meshes'][a['mesh']];nm=j['meshes'][c['mesh']]
   assert len(om['primitives'])==len(nm['primitives'])
   for op,np_ in zip(om['primitives'],nm['primitives']):
    assert np.array_equal(u.read_accessor(old,ob,op['indices']),u.read_accessor(j,b,np_['indices']))
    for key in op['attributes']:assert np.array_equal(u.read_accessor(old,ob,op['attributes'][key]),u.read_accessor(j,b,np_['attributes'][key]))
  u.glb_write(O/dest/(tag+'.glb'),j,b)
  print("K_READABLE_PASS",which or 'runtime',tag,len(j['animations']),'actions, exact geometry')
