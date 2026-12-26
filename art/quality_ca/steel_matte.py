"""Retain the original 79-joint Knight, cobalt livery, original PBR images,
animation/geometry and sword grip exactly; correct the double-multiplied
roughness factors causing chrome-like streaks on old forged armour.
"""
from pathlib import Path
import sys,hashlib,copy
root=Path(sys.argv[1]).resolve()
sys.path.insert(0,str(root/'art'))
import hero_wanderer_polish_v22 as u
targets={
 'Knight steel':(1.0,.36), 'Knight edge':(.95,.36),
 'Knight trim':(.90,.40), 'Knight Forged Longsword Bevel':(.75,.36),
 'Knight Recessed Steel Fuller':(.93,.36)}
for rel in ['assets/actors/player_v22/hero_rigged.glb','assets/actors/player_v22/previews/hero_rigged.glb']:
 p=root/rel
 j,b=u.glb_read(p)
 before=copy.deepcopy(j);hb=hashlib.sha256(b).hexdigest()
 applied=[]
 for m in j['materials']:
  name=m['name']
  if name not in targets:continue
  rough,normal=targets[name];old=m['pbrMetallicRoughness']['roughnessFactor'];old_n=m['normalTexture']['scale']
  m['pbrMetallicRoughness']['roughnessFactor']=rough
  m['normalTexture']['scale']=normal
  applied.append((name,old,rough,old_n,normal))
 assert len(applied)==len(targets),applied
 for key in j:
  if key!='materials':assert j[key]==before[key],key
 u.glb_write(p,j,b)
 jt,bt=u.glb_read(p);assert hashlib.sha256(bt).hexdigest()==hb
 for key in j:
  if key!='materials':assert jt[key]==before[key],key
 print(rel,'binary exact',hb,'adjustments',applied)
