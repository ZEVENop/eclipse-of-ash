"""Original curved steel axe head for existing Dwarf. Preserve exact original
skin/animations, body, shaft/grip and same four draws. True symmetric forged
cheeks taper to the original cutting silhouette instead of stacked plates."""
from pathlib import Path
import sys,copy,json,hashlib
import numpy as np
root=Path(sys.argv[1]).resolve()
sys.path.insert(0,str(root/'art'))
import hero_forged_v22 as f
from hero_face_polish_v22 import compact_full_hero
def verts(j,b,p):
 return {k:f.read_accessor(j,b,i) for k,i in p['attributes'].items()}
def snapshot(j,b,p):
 return {**{k:v.tobytes() for k,v in verts(j,b,p).items()},'ix':f.read_accessor(j,b,p['indices']).tobytes(),'mat':j['materials'][p['material']]['name']}
def clips(j,b):
 return [(a['name'],[(f.read_accessor(j,b,s['input']).tobytes(),f.read_accessor(j,b,s['output']).tobytes()) for s in a['samplers']]) for a in j['animations']]
def build(path):
 j,b=f.glb_read(path);old=copy.deepcopy(j);orig=clips(j,b)
 F=f.Forge(j,b,'dwarf');bone='Wrist.R';node='StoneforgeWarhammer'
 mesh=next(m for m in j['meshes'] if m['name']==node)
 original_body=[snapshot(j,b,p) for p in j['meshes'][0]['primitives']]
 old_weapon=[snapshot(j,b,p) for p in mesh['primitives'][:2]]
 original_steel=mesh['primitives'][3];original_edge=mesh['primitives'][2]
 g=f.mix(F.P(bone),np.mean([F.P(i+'2.R') for i in ['Index','Middle','Ring','Pinky']],axis=0),.5)
 d=f.unit([.88867852,.32792605,-.32049179]);u=f.unit(np.array([0,1,0])-d*d[1]);v=f.unit(np.cross(u,d));c=g+d*.39
 M=np.linalg.inv(F.transform([(bone,1.)])[0])
 def local(p):return ((M@np.c_[p,np.ones(len(p))].T).T[:,:3]-c)@np.column_stack([u,d,v])
 before=np.concatenate([local(verts(j,b,p)['POSITION']) for p in mesh['primitives']])
 # New muted neutral forged steel and polished worn edge, separate from
 # existing bronze armour. Two texture sets replace two materials on the axe,
 # not two additional draw calls.
 for k,col,rough,metal in [('steel',(.30,.325,.35),.72,.63),('edge',(.49,.51,.53),.53,.68)]:
  F.mats[k]=f.material(j,b,'Stoneforge '+k+' - tempered iron',col,'metal',metal,rough)
  j['materials'][F.mats[k]]['normalTexture']['scale']=.22 if k=='steel' else .16
 # Outward single edge: same exact 17 silhouette anchors as original axe.
 outline=np.array([(-.044,-.059),(.03,-.072),(.079,-.105),(.119,-.135),(.151,-.151),(.177,-.131),(.198,-.096),(.211,-.052),(.216,-.007),(.214,.041),(.203,.088),(.180,.125),(.150,.146),(.119,.130),(.079,.103),(.03,.069),(-.044,.057)])
 mid=np.array([.044,-.002]);n=len(outline)
 def world(p,z):return tuple(c+u*p[0]+d*p[1]+v*z)
 # Both faces form a curved cross section: a sharp edge on the existing arc,
 # broad ground bevel, shallow forged cheek and thick root at the eye.
 for sign in [-1,1]:
  rings=[]
  for k,t in enumerate([1.,.83,.57,.25]):
   q=mid+(outline-mid)*t
   rings.append([world(a,sign*([.0022,.0135,.026,.034][k] if i in range(3,14) else [.020,.027,.033,.036][k])) for i,a in enumerate(q)])
  # Weld cheek faces across concentric rings for a continuous forged
  # curvature. The cutting bevel remains a separate smooth strip with a
  # crisp material boundary, not a stack of disconnected polygon plates.
  allpts=sum(rings,[])+[world(mid,sign*.037)]
  for mat in ['steel','edge']:
   faces=[]
   for k in range(3):
    for i in range(n):
     m=(i+1)%n
     target='edge' if k==0 and i in range(3,13) else 'steel'
     if target!=mat:continue
     face=(k*n+i,k*n+m,(k+1)*n+m,(k+1)*n+i)
     faces.append(face if sign==1 else tuple(reversed(face)))
   if mat=='steel':
    for i in range(n):
     face=(3*n+i,3*n+(i+1)%n,4*n)
     faces.append(face if sign==1 else tuple(reversed(face)))
   F.add(bone,(allpts,faces),mat,True,node)
  if sign==1:outer=rings[0]
  else:inner=rings[0]
 # Close edge around outer silhouette; orient from original CCW outline.
 for mat in ['steel','edge']:
  faces=[]
  for i in range(n):
   m=(i+1)%n;target='edge' if i in range(3,13) else 'steel'
   if target==mat:faces.append((i,m,n+m,n+i))
  F.add(bone,(inner+outer,faces),mat,False,node)
 # Solid oval axe eye and forged short rear counterweight. Original envelope.
 F.add(bone,f.loft_axis([c-d*.065,c-d*.052,c+d*.057,c+d*.09],[.038,.040,.040,.035],16),'steel',True,node)
 poll=[(-.037,-.045),(-.091,-.032),(-.094,.039),(-.04,.052)]
 F.shape(bone,poll,c,u,d,v,'steel',.047,.007,.005,node)
 # Shaft pommel remains byte-identical original geometry, copied without the
 # old stacked blade overlay; two modest forged collar bands above grip.
 a=verts(j,b,original_edge);ix=f.read_accessor(j,b,original_edge['indices']).reshape(-1,3).astype(int)
 xyz=local(a['POSITION']);keep=ix[(xyz[ix,1]<-.2).all(1)];inds=np.unique(keep)
 remap=np.full(len(xyz),-1);remap[inds]=np.arange(len(inds));keep=remap[keep]
 for t in [.132,.173]:
  F.add(bone,f.loft_axis([g+d*(t-.008),g+d*(t-.005),g+d*(t+.006),g+d*(t+.009)],[.024,.026,.026,.023],12),'steel',True,node)
 # Export only axe geometry, never Forge.commit (which replaces body).
 for i,k in [(2,'edge'),(3,'steel')]:
  data=F.batches[node][F.mats[k]]
  attrs={a:np.asarray(data[s]) for a,s in [('POSITION','p'),('NORMAL','n'),('TEXCOORD_0','uv'),('JOINTS_0','j'),('WEIGHTS_0','w')]}
  index=np.asarray(data['ix'],int)
  if k=='edge':
   index=np.r_[index,keep.ravel()+len(attrs['POSITION'])]
   for a0 in attrs:attrs[a0]=np.concatenate([attrs[a0],a[a0][inds]])
  pr={'attributes':{a0:f.acc(j,b,q,'VEC2' if a0=='TEXCOORD_0' else ('VEC4' if a0.endswith('_0') else 'VEC3'),5123 if a0=='JOINTS_0' else 5126,34962) for a0,q in attrs.items()},'indices':f.acc(j,b,index,'SCALAR',5123,34963),'material':F.mats[k],'mode':4}
  # POSITION/NORMAL are VEC3, not suffixed _0; TEXCOORD handled above.
  mesh['primitives'][i]=pr
 # Preserve exact body and shaft data and all existing animation/rest transforms.
 j,b=compact_full_hero(j,b)
 mesh=next(m for m in j['meshes'] if m['name']==node)
 assert clips(j,b)==orig
 assert j['nodes']==old['nodes'] and j['skins'][0]['joints']==old['skins'][0]['joints']
 assert [snapshot(j,b,p) for p in j['meshes'][0]['primitives']]==original_body
 assert [snapshot(j,b,p) for p in mesh['primitives'][:2]]==old_weapon
 after=np.concatenate([local(verts(j,b,p)['POSITION']) for p in mesh['primitives']])
 assert np.max(abs(before.min(0)[:2]-after.min(0)[:2]))<1e-5
 assert np.max(abs(before.max(0)[:2]-after.max(0)[:2]))<1e-5
 assert np.max(abs(after[:,2]))<=np.max(abs(before[:,2]))+.002
 for p in mesh['primitives']:
  a2=verts(j,b,p)
  assert np.isfinite(a2['POSITION']).all() and np.isfinite(a2['NORMAL']).all()
  assert (a2['JOINTS_0'][:,0]==34).all() and np.allclose(a2['WEIGHTS_0'][:,0],1)
 f.glb_write(path,j,b)
 print(path, 'bounds old/new',before.min(0),before.max(0),after.min(0),after.max(0),'tris',sum(j['accessors'][p['indices']]['count']//3 for p in mesh['primitives']),'animations',len(orig),'surfaces',len(mesh['primitives']),flush=True)
for path in [root/'assets/actors/player_v22/dwarf.glb',root/'assets/actors/player_v22/previews/dwarf.glb']:build(path)
