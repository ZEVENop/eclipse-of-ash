"""Exact original rig/skin/animation/vertex parity and draw-call regression."""
from pathlib import Path
import sys,numpy as np
from dragon_polish_v22 import glb_read,read_accessor,NAMES,get_parts,globals_,region_for
orig=Path(sys.argv[1]);now=Path(sys.argv[2])
for slug in NAMES:
 before,bb=glb_read(orig/(slug+'.glb'));after,ab=glb_read(now/(slug+'.glb'))
 for a,c in zip(before['animations'],after['animations']):
  assert a['channels']==c['channels'] and a['name']==c['name']
  for x,y in zip(a['samplers'],c['samplers']):
   for k in ['input','output']:assert np.array_equal(read_accessor(before,bb,x[k]),read_accessor(after,ab,y[k]))
 for a,c in zip(before['skins'],after['skins']):
  assert a['joints']==c['joints'] and np.array_equal(read_accessor(before,bb,a['inverseBindMatrices']),read_accessor(after,ab,c['inverseBindMatrices']))
  for i in a['joints']:assert before['nodes'][i]==after['nodes'][i]
 old=list(get_parts(before,bb));new=list(get_parts(after,ab));split=any(n.get('name','').startswith('DragonSkinnedWing') for _,n,_ in new)
 for ni,n,p in new:
  region=n['name'].removeprefix('DragonSkinned');group=[q for i,m,q in old if q['material']==p['material'] and region_for(before,bb,m,q,split)==region]
  assert group
  pa={k:read_accessor(after,ab,v) for k,v in p['attributes'].items()};ind=read_accessor(after,ab,p['indices']).ravel()
  offset=0;ii=0
  for q in group:
   aa={k:read_accessor(before,bb,v) for k,v in q['attributes'].items()};num=len(aa['POSITION'])
   for k in aa:assert np.array_equal(aa[k],pa[k][offset:offset+num]),(slug,k)
   ix=read_accessor(before,bb,q['indices']).ravel()+offset
   assert np.array_equal(ind[ii:ii+len(ix)],ix)
   offset+=num;ii+=len(ix)
  assert len(pa['POSITION'])>=offset and len(ind)>=ii
 # Added vertices remain in bounded near-source positions; old bounds stay.
 oldpos=np.concatenate([read_accessor(before,bb,p['attributes']['POSITION']) for _,_,p in old])
 newpos=np.concatenate([read_accessor(after,ab,p['attributes']['POSITION']) for _,_,p in new])
 assert np.all(newpos.min(0)>=oldpos.min(0)-.15) and np.all(newpos.max(0)<=oldpos.max(0)+.15)
 assert len(new)<=21
 count=lambda j,ps:sum(j['accessors'][p['indices']]['count']//3 for _,_,p in ps)
 print('DRAGON_PARITY_PASS',slug,len(old),'->',len(new),'primitives',count(before,old),'->',count(after,new),'tris; original vertices, indices, normals, UVs, joints, weights, all animated tracks and bones bit-identical')
