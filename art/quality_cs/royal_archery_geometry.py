"""Training-only royal archer actual bow string and fitted visual arrow.
Original licensed archer, unchanged body, bow stave, quiver, full rig and
clips. No real-world weapon design instructions or external assets."""
from pathlib import Path
import sys,copy,numpy as np
p=Path(sys.argv[1]).resolve();helpers=Path(sys.argv[2]).resolve() if len(sys.argv)>2 else p;sys.path.insert(0,str(helpers/'art'))
import hero_forged_v22 as f
def snap(j,b,pr):return {**{k:f.read_accessor(j,b,i).tobytes() for k,i in pr['attributes'].items()},'ix':f.read_accessor(j,b,pr['indices']).tobytes(),'material':pr['material']}
def clips(j,b):return [(a['name'],[(f.read_accessor(j,b,s['input']).tobytes(),f.read_accessor(j,b,s['output']).tobytes()) for s in a['samplers']]) for a in j['animations']]
def compact(j,b):
 refs=[]
 for m in j['meshes']:
  for pr in m['primitives']:
   refs.extend((pr['attributes'],k) for k in pr['attributes'])
   for morph in pr.get('targets',[]):refs.extend((morph,k) for k in morph)
   if 'indices'in pr:refs.append((pr,'indices'))
 for sk in j['skins']:
  if 'inverseBindMatrices' in sk:refs.append((sk,'inverseBindMatrices'))
 for a in j['animations']:
  for sm in a['samplers']:refs.extend([(sm,'input'),(sm,'output')])
 used=sorted({o[k] for o,k in refs});mp={k:i for i,k in enumerate(used)};j['accessors']=[j['accessors'][k] for k in used]
 for o,k in refs:o[k]=mp[o[k]]
 views=[a for a in j['accessors']+j['images'] if 'bufferView'in a];used=sorted({a['bufferView'] for a in views});mp={k:i for i,k in enumerate(used)};dst=bytearray();vv=[]
 for i in used:
  v=j['bufferViews'][i].copy();start=v.get('byteOffset',0);ln=v['byteLength'];f.align(dst);v['byteOffset']=len(dst);dst.extend(b[start:start+ln]);vv.append(v)
 for v in views:v['bufferView']=mp[v['bufferView']]
 j['bufferViews']=vv;return j,dst
path=p/'assets/actors/royal_archer.glb';j,b=f.glb_read(path);old=copy.deepcopy(j);old_clips=clips(j,b);F=f.Forge(j,b,'royal_archer')
mats={m['name']:i for i,m in enumerate(j['materials'])};F.mats={'wood':mats['Companion russet leather'],'edge':mats['Companion brushed silver steel']}
bow=next(n for n in j['nodes'] if n.get('name')=='SerenLongbow');bm=j['meshes'][bow['mesh']]
stave=[pr for pr in bm['primitives'] if pr['material']==F.mats['wood']];string=[pr for pr in bm['primitives'] if pr['material']==F.mats['edge']]
assert len(stave)==len(string)==1
stave_snap=snap(j,b,stave[0]);string_snap=snap(j,b,string[0])
bm['primitives']=stave;j['meshes'].append({'name':'RoyalBowString','primitives':string})
j['nodes'].append({'name':'RoyalBowString','mesh':len(j['meshes'])-1,'skin':bow['skin']})
j['nodes'][j['scenes'][j.get('scene',0)]['nodes'][0]]['children'].append(len(j['nodes'])-1)
# Same actual native right-hand frame used by existing ranged animation
g=F.P('Middle1.R')+np.array([0,-.02,-.01]);up=np.array([0.,1.,0.])
F.add('Wrist.R',f.loft_axis([g-up*.10,g-up*.02,g+up*.04,g+up*.54],[.006,.006,.006,.005],8),'wood',True,'ArcherArrow')
F.add('Wrist.R',f.loft_axis([g+up*.53,g+up*.56,g+up*.63],[.013,.021,.001],6),'edge',False,'ArcherArrow')
for a in np.linspace(0,2*np.pi,3,endpoint=False):
 n=np.array([np.cos(a),0,np.sin(a)]);v=np.cross(up,n)
 pts=[tuple(g-up*.10+n*.005+v*.001),tuple(g-up*.035+n*.005+v*.001),tuple(g-up*.075+n*.025+v*.001),tuple(g-up*.10+n*.005-v*.001),tuple(g-up*.035+n*.005-v*.001),tuple(g-up*.075+n*.025-v*.001)]
 F.add('Wrist.R',(pts,[(0,1,2),(5,4,3),(0,3,4,1),(1,4,5,2),(2,5,3,0)]),'wood',False,'ArcherArrow')
node=next(n for n in j['nodes'] if n.get('name')=='ArcherArrow');mesh=j['meshes'][node['mesh']];new=[]
for mat,a in F.batches['ArcherArrow'].items():
 attrs={name:f.acc(j,b,a[key],t,comp,34962) for name,key,t,comp in [('POSITION','p','VEC3',5126),('NORMAL','n','VEC3',5126),('TEXCOORD_0','uv','VEC2',5126),('JOINTS_0','j','VEC4',5123),('WEIGHTS_0','w','VEC4',5126)]}
 new.append({'attributes':attrs,'indices':f.acc(j,b,a['ix'],'SCALAR',5123,34963),'material':mat,'mode':4})
mesh['primitives']=new
untouched={n['name']:[snap(j,b,pr) for pr in j['meshes'][n['mesh']]['primitives']] for n in j['nodes'] if 'mesh'in n and n['name'] not in ['SerenLongbow','RoyalBowString','ArcherArrow']}
j,b=compact(j,b)
assert clips(j,b)==old_clips and j['skins'][0]['joints']==old['skins'][0]['joints']
rootidx=j['scenes'][j.get('scene',0)]['nodes'][0]
assert all(n==old['nodes'][i] for i,n in enumerate(j['nodes'][:-1]) if i!=rootidx)
assert j['nodes'][rootidx]['children'][:-1]==old['nodes'][rootidx]['children']
assert {n['name']:[snap(j,b,pr) for pr in j['meshes'][n['mesh']]['primitives']] for n in j['nodes'] if 'mesh'in n and n['name'] not in ['SerenLongbow','RoyalBowString','ArcherArrow']}==untouched
for name,expected in [('SerenLongbow',stave_snap),('RoyalBowString',string_snap)]:
 n=next(n for n in j['nodes'] if n.get('name')==name);assert snap(j,b,j['meshes'][n['mesh']]['primitives'][0])==expected
f.glb_write(path,j,b)
print('Royal string separate exact bow surfaces; fitted nock arrow; all',len(old_clips),'original animation tracks exact and',len(untouched),'other meshes exact')
