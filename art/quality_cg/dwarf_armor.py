"""Stoneforge Dwarf: compact overlapping forged thigh plates fitted to the
actual original Dwarf's cloth/strap surfaces, restrained aged iron, bronze
trim and dark natural beard. Original body geometry and clips stay intact."""
from pathlib import Path
import sys,copy,json
import numpy as np
root=Path(sys.argv[1]).resolve()
sys.path.insert(0,str(root/'art'))
import hero_forged_v22 as f
from hero_face_polish_v22 import compact_full_hero
def arrays(j,b,p):return {k:f.read_accessor(j,b,i) for k,i in p['attributes'].items()}
def snapshot(j,b,p):return {**{k:v.tobytes() for k,v in arrays(j,b,p).items()},'ix':f.read_accessor(j,b,p['indices']).tobytes(),'mat':j['materials'][p['material']]['name']}
def clips(j,b):return [(a['name'],[(f.read_accessor(j,b,s['input']).tobytes(),f.read_accessor(j,b,s['output']).tobytes()) for s in a['samplers']]) for a in j['animations']]
def unit(v):return v/max(np.linalg.norm(v),1e-10)
def build(path):
 j,b=f.glb_read(path);old=copy.deepcopy(j);orig=clips(j,b)
 F=f.Forge(j,b,'dwarf');node='ForgedHeroBody'
 mesh=next(m for m in j['meshes'] if m['name']==node)
 orig_body=[snapshot(j,b,p) for p in mesh['primitives']]
 orig_weapon=[snapshot(j,b,p) for p in j['meshes'][1]['primitives']]
 for idx,m in enumerate(j['materials']):
  name=m['name']
  if name.startswith('Dwarf '):F.mats[name[6:]]=idx
  # moderately cooler grey aged iron; gold trim remains distinctive, fabric
  # now rich charcoal olive, less toy-bright green. Preserve real maps.
  if name=='Dwarf steel':
   m['pbrMetallicRoughness']['baseColorFactor']=[.76,.87,1.,1.]
   m['normalTexture']['scale']=.37
  elif name=='Dwarf edge':
   m['pbrMetallicRoughness']['baseColorFactor']=[.79,.87,1.,1.]
   m['normalTexture']['scale']=.33
  elif name=='Dwarf trim':
   m['pbrMetallicRoughness']['baseColorFactor']=[.80,.85,.88,1.]
  elif name=='Dwarf cloth':
   m['pbrMetallicRoughness']['baseColorFactor']=[.68,.76,.66,1.]
  elif name=='Dwarf beard':
   m['pbrMetallicRoughness']['baseColorFactor']=[.63,.74,.88,1.]
   m['normalTexture']['scale']=.52
  elif name=='Dwarf beard_light':
   m['pbrMetallicRoughness']['baseColorFactor']=[.47,.52,.67,1.]
   m['normalTexture']['scale']=.52
 # Existing torso mail crossed through the cuirass in actual idle pose.
 # Keep every index and bone weight. Refit only the original underlying
 # Torso mail volume, not visible plate, limbs, eyes, or clothing.
 mail_pr=next(p for p in mesh['primitives'] if j['materials'][p['material']]['name']=='Dwarf mail')
 mail_arr=arrays(j,b,mail_pr)
 mail_original=copy.deepcopy(mail_arr)
 im,_,ids,_=F.transform([('Torso',1.)]);M=np.linalg.inv(im)
 mask=(mail_arr['JOINTS_0'][:,0]==ids[0])&(mail_arr['WEIGHTS_0'][:,0]>.999)
 assert mask.sum()>60
 pos=mail_arr['POSITION'].copy();normal=mail_arr['NORMAL'].copy()
 q=(M@np.c_[pos[mask],np.ones(mask.sum())].T).T[:,:3]
 center=F.P('Chest')+np.array([0.,0.,.008*.755])
 scales=np.array([.85,1.,.82])
 q=(q-center)*scales+center
 pos[mask]=(im@np.c_[q,np.ones(len(q))].T).T[:,:3]
 # Normal transform under the original bind and the rest-space resize.
 A=im[:3,:3]@np.diag(scales)@M[:3,:3]
 nn=normal[mask]@np.linalg.inv(A)
 nn/=np.maximum(np.linalg.norm(nn,axis=1,keepdims=True),1e-12)
 normal[mask]=nn
 for k,v in [('POSITION',pos),('NORMAL',normal)]:
  acc=mail_pr['attributes'][k]
  mail_pr['attributes'][k]=f.acc(j,b,v,j['accessors'][acc]['type'],5126,34962)
 stats={'refitted_torso_mail_vertices':int(mask.sum())}
 for side,sgn in [('L',-1),('R',1)]:
  bone='UpperLeg.'+side
  # All original thigh cloth and strap components on this exact skin joint.
  im,_,ids,_=F.transform([(bone,1.)]);M=np.linalg.inv(im);tri=[]
  for pr in mesh['primitives']:
   if j['materials'][pr['material']]['name'] not in ['Dwarf cloth','Dwarf leather']:continue
   a=arrays(j,b,pr);ix=f.read_accessor(j,b,pr['indices']).reshape(-1,3).astype(int)
   good=(a['JOINTS_0'][ix,0]==ids[0]).all(1)&(a['WEIGHTS_0'][ix,0]>.999).all(1)
   pos=(M@np.c_[a['POSITION'],np.ones(len(a['POSITION']))].T).T[:,:3]
   tri.extend(pos[ix[good]])
  tri=np.asarray(tri);assert len(tri)>30
  A=F.P(bone);B=F.P('LowerLeg.'+side);axis=unit(B-A)
  front=unit(np.array([sgn*.10,0,-1])-axis*np.dot(axis,[sgn*.10,0,-1]));right=unit(np.cross(axis,front))
  offsets=[]
  def hit(t,ang):
   origin=A+(B-A)*t;dir=front*np.cos(ang)+right*np.sin(ang)
   e1=tri[:,1]-tri[:,0];e2=tri[:,2]-tri[:,0]
   h=np.cross(dir,e2);det=(e1*h).sum(1)
   good=np.abs(det)>1e-10
   s=origin-tri[:,0];q=np.cross(s,e1)
   u=np.divide((s*h).sum(1),det,out=np.zeros_like(det),where=good)
   v=np.divide(q@dir,det,out=np.zeros_like(det),where=good)
   distance=np.divide((e2*q).sum(1),det,out=np.zeros_like(det),where=good)
   mask=good&(u>=-1e-6)&(v>=-1e-6)&(u+v<=1.000001)&(distance>0)
   if not mask.any():raise ValueError((side,t,ang))
   return origin+dir*np.max(distance[mask]),dir
  # Two overlapping angular lames. Each curves across the upper thigh
  # and tapers in a scalloped trapezoid, with a real hem and bronze pin.
  for band,(t0,t1) in enumerate([(.11,.31),(.31,.50)]):
   vv=[];rear=[];numr=5;numc=11
   for r in range(numr):
    q=r/(numr-1)
    for k in range(numc):
     e=-1+2*k/(numc-1);ang=e*(.82-.13*q)
     t=t0+(t1-t0)*q-.024*q*abs(e)
     p,dr=hit(t,ang)
     dep=.008+.006*(1-abs(e))+.006*q
     vv.append(tuple(p+dr*dep));rear.append(tuple(p+dr*.002))
     offsets.append(dep)
   ff=[]
   for r in range(numr-1):
    for k in range(numc-1):
     i=r*numc+k;face=(i,i+1,i+1+numc,i+numc)
     p=np.asarray([vv[z] for z in face]);dr=p.mean(0)-(A+axis*np.dot(p.mean(0)-A,axis))
     if np.dot(np.cross(p[1]-p[0],p[2]-p[0]),dr)<0:face=tuple(reversed(face))
     ff.append(face)
   F.add(bone,(vv,ff),'steel',True,node)
   # True folded rim along lower edge and side returns.
   border=list(range(numc))+[r*numc+numc-1 for r in range(1,numr)]+list(range((numr-1)*numc,numr*numc-1))[::-1]+[r*numc for r in range(numr-2,0,-1)]
   n=len(border);rim=[vv[i] for i in border]+[rear[i] for i in border]
   faces=[]
   for i in range(n):
    k=(i+1)%n;faces.append((i,k,n+k,n+i))
   # Rim orientation determined by whether front shell order was reversed.
   if ff[0][0]!=0:faces=[tuple(reversed(a)) for a in faces]
   F.add(bone,(rim,faces),'edge',False,node)
   for k in [-.57,.57]:
    p,dr=hit(t0+.024,k*.82)
    F.oval(bone,p+dr*.016,(.0048,.0048,.0048),'trim',node,n=8,m=5)
  stats[side]={'source_triangles':len(tri),'max_offset':max(offsets)}
 # Append to the original three body surfaces, preserving every old vertex
 # and original index sequence; never mutate original garment or skeletal data.
 for pr in mesh['primitives']:
  mat=pr['material'];add=F.batches[node].get(mat)
  if add is None:continue
  a=arrays(j,b,pr);new={k:np.asarray(add[s]) for k,s in [('POSITION','p'),('NORMAL','n'),('TEXCOORD_0','uv'),('JOINTS_0','j'),('WEIGHTS_0','w')]}
  for k,q in a.items():
   if k not in new:raise ValueError(k)
   typ=j['accessors'][pr['attributes'][k]]['type'];comp=j['accessors'][pr['attributes'][k]]['componentType']
   pr['attributes'][k]=f.acc(j,b,np.concatenate([q,new[k]]),typ,comp,34962)
  oldix=f.read_accessor(j,b,pr['indices']).ravel()
  ix=np.r_[oldix,np.asarray(add['ix'])+len(a['POSITION'])];pr['indices']=f.acc(j,b,ix,'SCALAR',5123 if ix.max()<65536 else 5125,34963)
 j,b=compact_full_hero(j,b)
 assert clips(j,b)==orig and j['nodes']==old['nodes']
 assert [snapshot(j,b,p) for p in j['meshes'][1]['primitives']]==orig_weapon
 for pr,src in zip(j['meshes'][0]['primitives'],orig_body):
  dst=snapshot(j,b,pr)
  # Some indices may have been promoted; here all body surfaces remain <65k.
  assert dst['mat']==src['mat']
  for k,v in src.items():
   if k!='mat':
    if src['mat']=='Dwarf mail' and k in ['POSITION','NORMAL']:continue
    assert dst[k].startswith(v),k
 f.glb_write(path,j,b)
 print(path,'fitted lames',stats,'added triangles',sum(len(x['ix'])//3 for x in F.batches[node].values()),'clips',len(orig),'body surfaces',len(j['meshes'][0]['primitives']),flush=True)
for path in [root/'assets/actors/player_v22/dwarf.glb',root/'assets/actors/player_v22/previews/dwarf.glb']:build(path)
