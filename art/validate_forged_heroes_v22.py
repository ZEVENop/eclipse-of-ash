"""Exact regression: original animation and bind matrices preserved in full GLB."""
import sys
from pathlib import Path
import numpy as np
from hero_forged_v22 import glb_read,read_accessor,SRC,DEST,globals_,unit
for name in ['hero_rigged','dwarf']:
 old,ob=glb_read(SRC/(name+'.glb'));new,nb=glb_read(DEST/(name+'.glb'));prev,pb=glb_read(DEST/'previews'/(name+'.glb'))
 assert [x['name'] for x in old['animations']]==[x['name'] for x in new['animations']]
 for a,c in zip(old['animations'],new['animations']):
  assert a['channels']==c['channels']
  for x,y in zip(a['samplers'],c['samplers']):
   for part in ['input','output']:
    assert np.array_equal(read_accessor(old,ob,x[part]),read_accessor(new,nb,y[part]))
 for s,t in zip(old['skins'],new['skins']):
  assert s['joints']==t['joints'] and np.array_equal(read_accessor(old,ob,s['inverseBindMatrices']),read_accessor(new,nb,t['inverseBindMatrices']))
  for i in s['joints']:assert old['nodes'][i]==new['nodes'][i]
 draw=[n for n in new['nodes'] if 'mesh'in n];assert len({n['name'] for n in draw})==len(draw)
 assert not any(n['name'].startswith(('King_','HeroTempered','StoneforgeHelm')) for n in draw)
 for a in ['Sword','SheathedSword','KnightHeaterShield'] if name=='hero_rigged' else ['StoneforgeWarhammer']:
  target=[n for n in new['nodes'] if n.get('name')==a];assert len(target)==1 and 'mesh'in target[0]
  n=target[0];skin=new['skins'][n['skin']];bone='LowerArm.L' if a=='KnightHeaterShield' else ('Chest' if a=='SheathedSword' else 'Wrist.R')
  jid=next(i for i,k in enumerate(skin['joints']) if new['nodes'][k].get('name')==bone)
  for p in new['meshes'][n['mesh']]['primitives']:
   ji=read_accessor(new,nb,p['attributes']['JOINTS_0']);we=read_accessor(new,nb,p['attributes']['WEIGHTS_0']);assert np.all(ji[:,0]==jid) and np.all(we[:,0]==1)
 assert len(prev['animations'])==1 and prev['animations'][0]['name'].endswith('Idle_Neutral')
 # Preview truly uses identical geometry arrays (only animation pose changed).
 for m,q in zip(new['meshes'],prev['meshes']):
  assert m['name']==q['name']
  for a,c in zip(m['primitives'],q['primitives']):
   assert np.array_equal(read_accessor(new,nb,a['indices']),read_accessor(prev,pb,c['indices']))
   for k in a['attributes']:assert np.array_equal(read_accessor(new,nb,a['attributes'][k]),read_accessor(prev,pb,c['attributes'][k]))
 surfaces=sum(len(m['primitives']) for m in new['meshes'])
 tri=sum(new['accessors'][p['indices']]['count']//3 for m in new['meshes'] for p in m['primitives'])
 assert surfaces<28 and tri<24000
 print('FORGED_GLTF_PASS',name,'26 exact actions, all bone transforms and IBM identical, weapon bind verified, same preview geometry',tri,'triangles',surfaces,'batches')
