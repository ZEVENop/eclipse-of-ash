from pathlib import Path
import sys,json,numpy as np
P=Path(sys.argv[1]);Q=Path(sys.argv[2]);sys.path.insert(0,str(P/'art'))
import hero_wanderer_polish_v22 as u
for cand in sorted((Q/'actors').glob('*.glb'))+sorted((Q/'npcs').glob('*.glb')):
 src=(P/'assets/actors'/cand.name if cand.parent.name=='actors' else P/'assets/actors/story_npc_v22'/cand.name);a,ab=u.glb_read(src);j,b=u.glb_read(cand)
 assert len(a['skins'])==len(j['skins'])
 for sa,sj in zip(a['skins'],j['skins']):
  assert sa['joints']==sj['joints'] and np.array_equal(u.read_accessor(a,ab,sa['inverseBindMatrices']),u.read_accessor(j,b,sj['inverseBindMatrices']))
  for k in sa['joints']:
   assert all(a['nodes'][k].get(key)==j['nodes'][k].get(key) for key in ['name','translation','rotation','scale','matrix'])
 assert len(a['animations'])==len(j['animations'])
 for x,y in zip(a['animations'],j['animations']):
  assert x['name']==y['name'] and x['channels']==y['channels'] and len(x['samplers'])==len(y['samplers'])
  for p,q in zip(x['samplers'],y['samplers']):
   for k in ['input','output']:assert np.array_equal(u.read_accessor(a,ab,p[k]),u.read_accessor(j,b,q[k]))
   assert p.get('interpolation')==q.get('interpolation')
 total=0;deg=0;draws=0
 for m in j['meshes']:
  for p in m['primitives']:
   x=p['attributes'];v=u.read_accessor(j,b,x['POSITION']);n=u.read_accessor(j,b,x['NORMAL']);f=u.read_accessor(j,b,p['indices']).reshape(-1,3).astype(int)
   assert np.all(np.isfinite(v)) and np.all(np.isfinite(n)) and np.min(np.linalg.norm(n,axis=1))>.01
   assert np.all(f>=0) and np.max(f)<len(v)
   w=u.read_accessor(j,b,x['WEIGHTS_0']);assert np.all(np.isfinite(w)) and np.max(np.abs(w.sum(1)-1))<1e-3
   total+=len(f);draws+=1;deg+=int(np.sum(np.linalg.norm(np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]]),axis=1)<=1e-10))
 assert deg==0,(cand,deg)
 if cand.parent.name=='actors':assert total<=16500
 print('ART23_PASS',cand.name,'exact',len(j['animations']),'actions',total,'triangles',draws,'surfaces, 0 degenerate faces')
