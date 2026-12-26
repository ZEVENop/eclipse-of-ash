"""Original forged royal guard equipment only. Use the exact existing
licensed guards' skin, body, animation clips, face and role identities.
New manufactured armor/weapon silhouettes reuse their original material
surfaces and actual hand/forearm bones; not player hero clones."""
from pathlib import Path
import sys,copy,hashlib
import numpy as np
p=Path(sys.argv[1]).resolve()
helpers=Path(sys.argv[2]).resolve() if len(sys.argv)>2 else p
sys.path.insert(0,str(helpers/'art'))
import hero_forged_v22 as f
def compact_buffers(j,b):
 # Preserve even original disabled mesh/material indices and all node
 # references. Compact only now-unreferenced old geometry accessors.
 refs=[]
 for mesh in j['meshes']:
  for pr in mesh['primitives']:
   refs.extend((pr['attributes'],k) for k in pr['attributes'])
   for morph in pr.get('targets',[]):refs.extend((morph,k) for k in morph)
   if 'indices' in pr:refs.append((pr,'indices'))
 for sk in j['skins']:
  if 'inverseBindMatrices' in sk:refs.append((sk,'inverseBindMatrices'))
 for a in j['animations']:
  for sm in a['samplers']:refs.extend([(sm,'input'),(sm,'output')])
 used=sorted({o[k] for o,k in refs});mp={k:i for i,k in enumerate(used)}
 j['accessors']=[j['accessors'][k] for k in used]
 for o,k in refs:o[k]=mp[o[k]]
 views=[a for a in j['accessors']+j['images'] if 'bufferView' in a]
 used=sorted({a['bufferView'] for a in views});mp={k:i for i,k in enumerate(used)}
 dst=bytearray();vv=[]
 for i in used:
  v=j['bufferViews'][i].copy();start=v.get('byteOffset',0);ln=v['byteLength']
  f.align(dst);v['byteOffset']=len(dst);dst.extend(b[start:start+ln]);vv.append(v)
 for v in views:v['bufferView']=mp[v['bufferView']]
 j['bufferViews']=vv
 return j,dst

def snap(j,b,pr):
 return {**{k:f.read_accessor(j,b,i).tobytes() for k,i in pr['attributes'].items()},'indices':f.read_accessor(j,b,pr['indices']).tobytes(),'material':pr['material']}
def clips(j,b):
 return [(a['name'],[(f.read_accessor(j,b,s['input']).tobytes(),f.read_accessor(j,b,s['output']).tobytes()) for s in a['samplers']]) for a in j['animations']]
def frame(F,side):
 w=F.P('Wrist.'+side);kn=np.mean([F.P(n+'2.'+side) for n in ['Index','Middle','Ring','Pinky']],axis=0)
 d=f.unit(F.P('Index2.'+side)-F.P('Pinky2.'+side))
 g=f.mix(w,kn,.50);ref=np.array([0.,1.,0.]) if abs(d[2])>=.91 else np.array([0.,0.,1.])
 u=f.unit(np.cross(d,ref));v=f.unit(np.cross(u,d))
 return g,u,d,v
def blade(g,u,d,v,rows):
 # Actual faceted forged cross section, no thick rectilinear blade block.
 vs=[];faces=[]
 for t,w,r in rows:
  for x,y in [(-w,0),(-.72*w,-r),(.72*w,-r),(w,0),(.72*w,r),(-.72*w,r)]:
   vs.append(tuple(g+d*t+u*x+v*y))
 for i in range(len(rows)-1):
  for j in range(6):
   k=(j+1)%6;faces.append((i*6+j,(i+1)*6+j,(i+1)*6+k,i*6+k))
 faces.extend([tuple(range(5,-1,-1)),tuple((len(rows)-1)*6+i for i in range(6))])
 return vs,faces
def export_mesh(F,mesh_name):
 j,b=F.j,F.b;node=next(n for n in j['nodes'] if n.get('name')==mesh_name and 'mesh'in n);mesh=j['meshes'][node['mesh']]
 new=[]
 for mat,a in F.batches[mesh_name].items():
  attrs={name:f.acc(j,b,a[key],t,comp,34962) for name,key,t,comp in [('POSITION','p','VEC3',5126),('NORMAL','n','VEC3',5126),('TEXCOORD_0','uv','VEC2',5126),('JOINTS_0','j','VEC4',5123),('WEIGHTS_0','w','VEC4',5126)]}
  ix=f.acc(j,b,a['ix'],'SCALAR',5123,34963)
  new.append({'attributes':attrs,'indices':ix,'material':mat,'mode':4})
 mesh['primitives']=new
def plate(F,mesh,pikeman=False,captain=False):
 c=F.P('Chest');s=1.05 if pikeman else 1.
 outline=[(-.112,-.22),(.112,-.22),(.146,-.155),(.155,-.062),(.149,.052),(.113,.12),(.071,.145),(-.071,.145),(-.113,.12),(-.149,.052),(-.155,-.062),(-.146,-.155)]
 outline=[(a*s,b*s) for a,b in outline]
 # Separate chest plate and back plate on actual Chest, narrower than
 # shoulders. Gentle central dome, edge bevel, visible garment below.
 F.shape('Chest',outline,c+np.array([0,0,-.142*s]),(-1,0,0),(0,1,0),(0,0,-1),'steel',.056*s,.009,.035*s,mesh,True)
 F.shape('Chest',outline,c+np.array([0,0,.103*s]),(1,0,0),(0,1,0),(0,0,1),'steel',.034*s,.006,.016*s,mesh,True)
 # Subtle engraved chest insignia and narrow lower edge; enough difference
 # from the player's distinct forged knight and stock king.
 crest=[(0,.043),(.031,.014),(.018,-.041),(0,-.05),(-.018,-.041),(-.031,.014)]
 F.shape('Chest',crest,c+np.array([0,-.04,-.197*s]),(-1,0,0),(0,1,0),(0,0,-1),'gold',.009,.002,.002,mesh)
 if captain:
  for sign in [-1,1]:
   F.shape('Chest',[(0,.016),(.012,0),(0,-.016),(-.012,0)],c+np.array([sign*.068,-.015,-.172]),(-1,0,0),(0,1,0),(0,0,-1),'gold',.008,.002,.002,mesh)
def shoulder(F,bone,mesh,captain=False):
 a=F.P(bone);side=1 if bone.endswith('.R') else -1;end=F.P('LowerArm.'+bone[-1])
 axis=f.unit(end-a);x=a-axis*.045;y=a+axis*.14
 rows=[(0,.065,.079),(.26,.092,.110),(.63,.100,.115),(1,.077,.082)]
 F.add(bone,f.articulated_shell(x,y,rows,arc=105,keel=.004,n=8,thickness=.009,front=(side,0,0)),'steel',True,mesh)
def helm(F,actor,mesh):
 c=F.P('Head');x,y,z=c
 if actor=='royal_captain':
  rows=[(y+.045,.145,.148),(y+.115,.157,.163),(y+.21,.149,.158),(y+.27,.124,.142),(y+.315,.077,.095),(y+.352,.020,.023)]
 else:
  r=.142 if actor=='royal_pikeman' else .152
  rows=[(y+.045,r*.93,.145),(y+.12,r,.159),(y+.205,r*.96,.153),(y+.267,.115,.138),(y+.315,.071,.09),(y+.35,.020,.022)]
 F.add('Head',f.armor_y(x,z,rows,16,keel=.006),'steel',True,mesh)
 rim=.164 if actor=='royal_pikeman' else .184
 F.add('Head',f.armor_y(x,z,[(y+.073,rim*.88,rim*.76),(y+.089,rim,rim*.85),(y+.109,rim*.88,rim*.76)],16,caps=False),'dark' if actor=='royal_pikeman' else 'gold',False,mesh)
 if actor=='royal_captain':
  F.shape('Head',[(-.065,.235),(.065,.235),(.096,.29),(.069,.407),(.021,.455),(-.044,.43),(-.084,.36)],c,(0,0,1),(0,1,0),(1,0,0),'gold',.036,.006,.003,mesh)
def sword(F):
 mesh='RoyalStraightSword';g,u,d,v=frame(F,'R')
 F.add('Wrist.R',blade(g,u,d,v,[(.10,.048,.013),(.135,.050,.015),(.62,.044,.013),(.84,.035,.010),(1.01,.001,.001)]),'steel',False,mesh)
 F.shape('Wrist.R',[(-.13,.035),(-.07,.045),(.07,.045),(.13,.035),(.12,.075),(.055,.085),(-.055,.085),(-.12,.075)],g,u,d,v,'gold',.032,.005,.002,mesh)
 F.add('Wrist.R',f.loft_axis([g-d*.13,g-d*.115,g+d*.042],[.023,.025,.023],10,ref=v),'dark',True,mesh)
 F.oval('Wrist.R',g-d*.152,(.032,.032,.032),'gold',mesh,n=10,m=5)
def shield(F):
 mesh='RoyalShield';c=F.P('LowerArm.L');outline=[(-.19,.22),(.19,.22),(.22,.17),(.22,-.052),(.13,-.22),(0,-.32),(-.13,-.22),(-.22,-.052),(-.22,.17)]
 F.shape('LowerArm.L',outline,c+np.array([0,0,.108]),(1,0,0),(0,1,0),(0,0,1),'gold',.035,.005,.006,mesh)
 F.shape('LowerArm.L',[(x*.88,y*.88) for x,y in outline],c+np.array([0,0,.134]),(1,0,0),(0,1,0),(0,0,1),'steel',.025,.006,.027,mesh,True)
 F.shape('LowerArm.L',[(0,.055),(.038,.013),(0,-.055),(-.038,.013)],c+np.array([0,0,.176]),(1,0,0),(0,1,0),(0,0,1),'gold',.012,.003,.003,mesh)
 for x,y in [(-.15,.16),(.15,.16),(-.145,-.12),(.145,-.12)]:
  F.oval('LowerArm.L',c+np.array([x,y,.158]),(.012,.012,.008),'gold',mesh,n=8,m=4)
def spear(F):
 mesh='RoyalSpear';g,u,d,v=frame(F,'R')
 F.add('Wrist.R',f.loft_axis([g-d*.62,g-d*.07,g+d*.07,g+d*.86],[.025,.026,.026,.022],10,ref=v),'dark',True,mesh)
 F.add('Wrist.R',blade(g,u,d,v,[(.82,.025,.018),(.91,.042,.019),(1.04,.065,.020),(1.16,.043,.013),(1.30,.001,.001)]),'steel',False,mesh)
 F.add('Wrist.R',f.loft_axis([g+d*.79,g+d*.82,g+d*.88],[.028,.030,.026],10,ref=v),'steel',True,mesh)
def bow(F):
 mesh='SerenLongbow';side='L';kn=np.mean([F.P(i+'2.L') for i in ['Index','Middle','Ring','Pinky']],axis=0);d=f.unit(F.P('Index2.L')-F.P('Pinky2.L'));u=f.unit(np.array([1.,0,0])-d*d[0]);v=f.unit(np.cross(u,d));g=kn+u*.035+v*.004
 pts=[];radii=[]
 for t in np.linspace(-1,1,19):
  pts.append(g+d*t*.52-u*(.22*abs(t)**1.75))
  r=.023-.013*abs(t)**1.6;radii.append((r,r*.75))
 F.add('Wrist.L',f.loft_axis(pts,radii,10,ref=v),'dark',True,mesh)
 F.add('Wrist.L',f.loft_axis([g-d*.057,g+d*.057],[.026,.026],10,ref=v),'dark',True,mesh)
 F.add('Wrist.L',f.loft_axis([pts[0],pts[-1]],[.0023,.0023],6),'steel',True,mesh)
 # Keep original arrow/quiver rig and body byte-identical; bow grip is
 # deliberately located at the actual authored left hand reference.
def run(actor):
 path=p/'assets/actors'/f'{actor}.glb'
 j,b=f.glb_read(path);old=copy.deepcopy(j);orig_clips=clips(j,b);F=f.Forge(j,b,actor)
 mats={m['name']:i for i,m in enumerate(j['materials'])}
 if actor=='royal_archer':
  F.mats={'steel':mats['Companion brushed silver steel'],'dark':mats['Companion russet leather']}
  targets=['SerenLongbow'];bow(F)
 else:
  F.mats={'steel':mats['Crown forged blue steel'],'gold':mats['Crown muted gold edging'],'dark':mats['Crown oxblood leather']}
  steel=j['materials'][F.mats['steel']]['pbrMetallicRoughness'];steel['baseColorFactor']=[.72,.75,.79,1.];steel['metallicFactor']=.55;steel['roughnessFactor']=.76
  gold=j['materials'][F.mats['gold']]['pbrMetallicRoughness'];gold['baseColorFactor']=[.82,.75,.64,1.];gold['metallicFactor']=.5;gold['roughnessFactor']=.70
  helmet={'royal_sentinel':'RoyalSentinelHelmet','royal_captain':'RoyalCaptainHelmet','royal_pikeman':'RoyalPikemanHelmet'}[actor]
  helm(F,actor,helmet)
  if actor=='royal_pikeman':
   targets=[helmet,'PikemanCuirass','PikemanPauldronL','PikemanPauldronR','RoyalSpear']
   plate(F,'PikemanCuirass',True)
   for side in ['L','R']:shoulder(F,'UpperArm.'+side,'PikemanPauldron'+side)
   spear(F)
  else:
   # Exact existing helmet skin/material batches can also carry chest
   # and arm-weighted plates, no new surface or draw batch required.
   plate(F,helmet,False,actor=='royal_captain')
   for side in ['L','R']:shoulder(F,'UpperArm.'+side,helmet,actor=='royal_captain')
   targets=[helmet,'RoyalStraightSword','RoyalShield'];sword(F);shield(F)
 # Old stock king head contains the complete 1056-triangle royal crown
 # as a separate material primitive. Keep the original face, eyes and
 # hair mesh bytes; guards no longer wear the actual King's crown below
 # the new helmet. Hair tint alone distinguishes sentinel and captain.
 preserved_head=None
 if actor in ['royal_sentinel','royal_captain']:
  node=next(n for n in j['nodes'] if n.get('name')=='King_Head')
  mesh=j['meshes'][node['mesh']];remaining=[];removed=[]
  for pr in mesh['primitives']:
   label=j['materials'][pr['material']]['name']
   if label==actor+'_gold':removed.append(pr)
   else:remaining.append(pr)
  assert len(removed)==1 and j['accessors'][removed[0]['indices']]['count']//3==1056
  preserved_head=[snap(j,b,pr) for pr in remaining]
  mesh['primitives']=remaining
  hair=j['materials'][mats[actor+'_hair_white']]['pbrMetallicRoughness']
  hair['baseColorFactor']=[.34,.25,.18,1.] if actor=='royal_sentinel' else [.70,.65,.57,1.]
  targets.append('King_Head')
 originals={}
 for n in j['nodes']:
  if 'mesh'in n and n['name'] not in targets:
   originals[n['name']]=[snap(j,b,pr) for pr in j['meshes'][n['mesh']]['primitives']]
 old_tri=sum(old['accessors'][pr['indices']]['count']//3 for mesh in old['meshes'] for pr in mesh['primitives'])
 for name in targets:
  if name!='King_Head':export_mesh(F,name)
 j,b=compact_buffers(j,b)
 if preserved_head is not None:
  node=next(n for n in j['nodes'] if n.get('name')=='King_Head')
  assert [snap(j,b,pr) for pr in j['meshes'][node['mesh']]['primitives']]==preserved_head

 assert clips(j,b)==orig_clips and j['nodes']==old['nodes'] and j['skins'][0]['joints']==old['skins'][0]['joints']
 assert {n['name']:[snap(j,b,pr) for pr in j['meshes'][n['mesh']]['primitives']] for n in j['nodes'] if 'mesh'in n and n['name'] not in targets}==originals
 tri=sum(j['accessors'][pr['indices']]['count']//3 for mesh in j['meshes'] for pr in mesh['primitives'])
 f.glb_write(path,j,b)
 print(actor,'old/new tris',old_tri,tri,'clips',len(orig_clips),'untouched',len(originals),'targets',targets,flush=True)
for actor in ['royal_sentinel','royal_captain','royal_pikeman','royal_archer']:run(actor)
