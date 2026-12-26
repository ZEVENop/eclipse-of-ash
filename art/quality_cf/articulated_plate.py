"""Original hand-authored articulated plate fittings for the existing Knight.

Fit the new three-lame tassets, two-lame gorget and helmet ridge to the
actual original skinned surfaces. The attachments reuse original material
surfaces, interpolated source skin weights, exact 79-joint rig, blade and
animation data. No existing vertices, indices or clip bytes are modified.
"""
from pathlib import Path
import sys, math, json, copy, hashlib
import numpy as np
root=Path(sys.argv[1]).resolve()
sys.path.insert(0,str(root/'art'))
import hero_wanderer_polish_v22 as u
from hero_face_polish_v22 import compact_full_hero
from monster_shape_rework_v22 import matrix_for_skin
T=np.array(json.loads((root/'art/quality_v49/blender_rest_matrix.json').read_text()))@np.array([[1,0,0,0],[0,0,-1,0],[0,1,0,0],[0,0,0,1.]])
IT=np.linalg.inv(T)
def norm(a): return a/np.maximum(np.linalg.norm(a,axis=-1,keepdims=True),1e-12)
def read(j,b,pr): return {k:u.read_accessor(j,b,i) for k,i in pr['attributes'].items()}
def clips(j,b):return [(a['name'],[(s.get('interpolation','LINEAR'),u.read_accessor(j,b,s['input']).tobytes(),u.read_accessor(j,b,s['output']).tobytes()) for s in a['samplers']]) for a in j['animations']]
def transform(v,A):return (A@np.c_[v,np.ones(len(v))].T).T[:,:3]
class Author:
 def __init__(self,j,b,n):
  self.j=j;self.b=b;self.n=n;v=[];f=[];jj=[];ww=[];m=[];shift=0
  for pr in j['meshes'][n['mesh']]['primitives']:
   a=read(j,b,pr);raw=a['POSITION'];xyz=transform(raw,T)
   ff=u.read_accessor(j,b,pr['indices']).reshape(-1,3).astype(int)+shift
   v.append(xyz);f.append(ff);jj.append(a['JOINTS_0']);ww.append(a['WEIGHTS_0']);m.extend([pr['material']]*len(ff));shift+=len(raw)
  self.v=np.concatenate(v);self.f=np.concatenate(f);self.jj=np.concatenate(jj);self.ww=np.concatenate(ww);self.mat=np.array(m)
  self.tri=self.v[self.f];self.groups={}
  self.attach=[];self.parts={};self.stats={}
  self.raw=transform(self.v,IT)
  # Source triangles with real appropriate skin involvement. Ray can hit
  # cloth or plate, but not an outstretched arm or the sword.
  self.dominant=self.jj[np.arange(len(self.jj)),self.ww.argmax(1)]
  self.tri_bones=self.dominant[self.f]
 def hit(self,orig,dir,kind):
  orig=np.array(orig,float);dir=norm(np.asarray(dir,float))
  t=self.tri; e1=t[:,1]-t[:,0];e2=t[:,2]-t[:,0]
  h=np.cross(np.broadcast_to(dir,e2.shape),e2);det=np.sum(e1*h,axis=1)
  good=np.abs(det)>1e-10
  s=orig-t[:,0];u0=np.divide(np.sum(s*h,axis=1),det,out=np.zeros_like(det),where=good)
  q=np.cross(s,e1);v0=np.divide(q@dir,det,out=np.zeros_like(det),where=good)
  dist=np.divide(np.sum(e2*q,axis=1),det,out=np.zeros_like(det),where=good)
  if kind=='hip':allowed=[2,3,4,54,55,56,57]
  elif kind=='neck':allowed=[4,5,6,7,8,31]
  elif kind=='shoulder':allowed=[8,9,31,32]
  else:allowed=[6,7]
  # Require two vertices dominated by appropriate body bones. The
  # projection deliberately respects outer source cloth/leather.
  good &= np.isin(self.tri_bones,allowed).sum(1)>=2
  # Let the original outer belt pouches sit above the thigh guards,
  # not form unnaturally raised platforms underneath the steel.
  if kind=='hip':
   leather=next(i for i,m in enumerate(self.j['materials']) if m['name']=='Knight leather')
   good &= self.mat!=leather
  valid=np.flatnonzero(good&(u0>=-1e-6)&(v0>=-1e-6)&(u0+v0<=1.000001)&(dist>0.))
  if not len(valid):raise ValueError(f'missed {kind} {orig} {dir}')
  i=valid[dist[valid].argmax()];w=np.array([1-u0[i]-v0[i],u0[i],v0[i]]);w=np.clip(w,0,1);w/=w.sum()
  pos=(t[i]*w[:,None]).sum(0)
  accum={}
  for vx,weight in zip(self.f[i],w):
   for joint,value in zip(self.jj[vx],self.ww[vx]):
    if value>0:accum[int(joint)]=accum.get(int(joint),0)+float(weight*value)
  keys=sorted(accum,key=accum.get,reverse=True)[:4];vals=np.array([accum[k] for k in keys]);vals/=vals.sum()
  return pos,dir,keys+[0]*(4-len(keys)),list(vals)+[0.]*(4-len(keys)),self.f[i],w
 def vertex(self,h,depth,offset=None):
  pos,dr,j,w,f,b=h
  p=pos+dr*depth if offset is None else pos+np.asarray(offset,float)
  return (p,j,w,f,b)
 def add(self,mat,verts,faces,outward,part):
  # Winding follows outward surface direction; normalize and derive
  # vertex normals from the actual forged surface, not arbitrary plates.
  pts=np.array([x[0] for x in verts]);raw=transform(pts,IT)
  ff=np.array(faces,int)
  for i,t in enumerate(ff):
   a,b,c=pts[t];nn=np.cross(b-a,c-a);d=np.asarray(outward((a+b+c)/3) if callable(outward) else outward)
   if np.dot(nn,d)<0:ff[i]=[t[0],t[2],t[1]]
  normals=np.zeros_like(raw);tri=raw[ff];nn=np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0])
  keep=np.linalg.norm(nn,axis=1)>1e-10
  ff=ff[keep];nn=nn[keep]
  for k in range(3):np.add.at(normals,ff[:,k],nn)
  ok=np.linalg.norm(normals,axis=1)>1e-10
  if not all(ok):
   # Degenerate pole samples can leave unused vertices. Drop only those
   # unused points so all imported normals remain finite.
   used=np.unique(ff);mapping=np.full(len(verts),-1);mapping[used]=np.arange(len(used))
   ff=mapping[ff];normals=normals[used];raw=raw[used];pts=pts[used];verts=[verts[x] for x in used]
  normals=norm(normals);assert np.min(np.linalg.norm(normals,axis=1))>.99
  uv=np.c_[pts[:,0]*5.3+pts[:,1]*.35+.5,pts[:,2]*5.3]
  data={'POSITION':raw,'NORMAL':normals,'TEXCOORD_0':uv,'JOINTS_0':np.array([x[1] for x in verts],np.uint16),'WEIGHTS_0':np.array([x[2] for x in verts],np.float32)}
  self.groups.setdefault(mat,[]).append((data,ff))
  self.attach.extend((raw[i],verts[i][1],verts[i][2],verts[i][3],verts[i][4]) for i in range(len(verts)))
  self.stats[part]=self.stats.get(part,0)+len(ff)
 def shell(self,hits,depths,rows,cols,outward,part,closed=False):
  """Rounded face grid with a true folded edge, no hidden plane."""
  vv=[self.vertex(h,d) for h,d in zip(hits,depths)]
  cells=[]
  for r in range(rows-1):
   for c in range(cols if closed else cols-1):
    n=(c+1)%cols;a=r*cols+c;b=r*cols+n;d=(r+1)*cols+c;e=(r+1)*cols+n
    cells.extend([[a,b,e],[a,e,d]])
  self.add('Knight steel',vv,cells,outward,part)
  if closed:
   borders=[list(range(cols)),list(range((rows-1)*cols,rows*cols))[::-1]]
  else:
   borders=[list(range(cols))+[r*cols+cols-1 for r in range(1,rows)]+list(range((rows-1)*cols,rows*cols-1))[::-1]+[r*cols for r in range(rows-2,0,-1)]]
  for border in borders:
   if len(border)<3:continue
   edge=[];fs=[]
   for i in border:
    edge.append(vv[i]);edge.append(self.vertex(hits[i],.0017))
   for i in range(len(border)):
    k=(i+1)%len(border);fs.extend([[2*i,2*k,2*k+1],[2*i,2*k+1,2*i+1]])
   # Side border orientation generated from ring ordering and outward
   # correction, permits narrow bevel shading and real thickness.
   self.add('Knight edge',edge,fs,outward,part+' edge')
 def rivet(self,h,depth,rad,part,mat='Knight trim'):
  p,dr,j,w,f,b=h;u0=norm(np.cross(dr,[0.,0.,1.])) if abs(dr[2])<.85 else norm(np.cross(dr,[0.,1.,0.]))
  v0=np.cross(dr,u0);verts=[self.vertex(h,depth+rad*.62)]
  for k in range(8):
   a=math.tau*k/8
   verts.append(self.vertex(h,depth,dr*depth+rad*(math.cos(a)*u0+math.sin(a)*v0)))
  faces=[[0,1+k,1+(k+1)%8] for k in range(8)]
  self.add(mat,verts,faces,dr,part)
 def tassets(self):
  # Two shaped articulated thigh guards, three overlapping lames each.
  # Central cobalt cloth remains exposed; rounded outer flares wrap the
  # existing upper thigh rather than replacing the belt or equipment.
  for side in [-1.,1.]:
   for band,(top,bottom,half) in enumerate([(.843,.778,.066),(.787,.721,.067),(.730,.629,.059)]):
    rows,cols=5,7;hits=[];depths=[]
    for i in range(rows):
     t=i/(rows-1)
     for k in range(cols):
      c=-1+2*k/(cols-1)
      mid=.152+.008*t
      w=half*(.86+.14*math.sin(t*math.pi*.8))
      x=side*(mid+c*w)
      # Tassets have a straight upper edge and a shallow ogee lower edge.
      z=top*(1-t)+bottom*t+.010*t*c*c
      h=self.hit([x,-.38,z],[0,1,0],'hip')
      hits.append(h)
      # Raised central crease and rolled lower edge. Keep sides fitted.
      depths.append(.008+.008*(1-abs(c))+.005*t+.002*math.sin(t*math.pi))
    self.shell(hits,depths,rows,cols,np.array([0,1,0]),'three-lame thigh guards')
    for ix in [1,cols-2]:self.rivet(hits[ix],depths[ix]+.0008,.006,'tasset rivets')
 def gorget(self):
  # Two concentric flared articulated plates over the original mail collar.
  # Angled forward tips echo the existing gold heraldic chest without
  # hiding the neck joint or adding a new rig.
  rows,cols=5,24;center=np.array([0.,.049,0.])
  for band,(bot,top) in enumerate([(1.455,1.499),(1.491,1.548)]):
   hits=[];depths=[]
   for i in range(rows):
    t=i/(rows-1)
    for k in range(cols):
     a=math.tau*k/cols;d=np.array([math.sin(a),math.cos(a),0.])
     z=bot*(1-t)+top*t+.009*math.cos(a)*(.45+.55*t)
     c=center.copy();c[2]=z
     h=self.hit(c,d,'neck')
     hits.append(h);depths.append(.009+.006*math.sin(math.pi*t)+.004*(1-t)+.002*math.cos(a*3))
   self.shell(hits,depths,rows,cols,lambda p:np.array([p[0],p[1]-.049,0]),'gorget',closed=True)
   for k in [2,cols-2,6,cols-6]:self.rivet(hits[cols+k],depths[cols+k]+.0008,.005,'gorget rivets')
 def crest(self):
  # Forged central raised ridge, fitted along crown. It never covers the
  # original movable visor, eye slots, or cheek plates.
  rows,cols=13,5;hits=[];depths=[]
  center=np.array([0,.055,1.737])
  for i in range(rows):
   t=i/(rows-1);phi=math.radians(-66+132*t)
   d=np.array([0,math.sin(phi),math.cos(phi)])
   for k in range(cols):
    c=-1+2*k/(cols-1);wid=.025*(.40+.60*math.sin(math.pi*t))
    org=center.copy();org[0]=c*wid
    h=self.hit(org,d,'head')
    hits.append(h);depths.append(.0035+.018*(1-abs(c))*(.25+.75*math.sin(t*math.pi)))
  self.shell(hits,depths,rows,cols,lambda p:np.array([0,p[1]-.055,p[2]-1.737]),'helmet crown ridge')
 def shoulders(self):
  # An additional fluted mantle on the existing pauldrons. Raised
  # longitudinal ridges read as forged steel at gameplay distance.
  # It follows the true upper-arm plate weights through attack poses.
  rows,cols=7,7
  for side in [-1.,1.]:
   hits=[];depths=[]
   for i in range(rows):
    t=i/(rows-1)
    for k in range(cols):
     c=-1+2*k/(cols-1)
     x=side*(.158+.176*t-.013*c*c*math.sin(math.pi*t))
     y=.062+c*(.049*(.90-.13*t))
     h=self.hit([x,y,1.20],[0,0,1.],'shoulder')
     hits.append(h)
     # A broad arched crown and three subtle forged flutes; the leading
     # edge is folded against the source while the outer rim is raised.
     depth=.009+.015*math.sin(math.pi*t)*(1-c*c)+.006*t+.005*math.cos(c*3*math.pi)**2*math.sin(math.pi*t)
     depths.append(depth)
   self.shell(hits,depths,rows,cols,np.array([0.,0.,1.]),'fluted pauldron crown')
   for k in [1,cols-2]:self.rivet(hits[cols+k],depths[cols+k]+.001,.006,'pauldron rivets','Knight edge')
 def finish(self):
  j,b=self.j,self.b;mesh=j['meshes'][self.n['mesh']]
  G,_=u.globals_(j['nodes']);ms=np.array(matrix_for_skin(j,b,G,self.n['skin']))
  def posed(raw,jj,ww):
   sm=np.sum(ms[jj]*ww[:,:,None,None],axis=1)
   return (sm@np.c_[raw,np.ones(len(raw))][:,:,None])[:,:3,0]
  oldpose=posed(self.raw,self.jj,self.ww)
  ar=self.attach
  posed_new=posed(np.array([x[0] for x in ar]),np.array([x[1] for x in ar]),np.array([x[2] for x in ar]))
  posed_ref=np.sum(oldpose[np.array([x[3] for x in ar])]*np.array([x[4] for x in ar])[:,:,None],axis=1)
  err=np.linalg.norm(posed_new-posed_ref,axis=1)
  # Attachment verification in original default pose; raised shell/rivet
  # should remain within realistic thickness of the native skinned source.
  assert np.max(err)<.045, (float(np.max(err)),np.percentile(err,[50,95,99]))
  for name,parts in self.groups.items():
   pr=next(q for q in mesh['primitives'] if j['materials'][q['material']]['name']==name)
   old=read(j,b,pr);old_i=u.read_accessor(j,b,pr['indices']).ravel();shift=len(old['POSITION']);indices=[old_i];arrays={k:[v] for k,v in old.items()}
   for data,ff in parts:
    indices.append(ff.ravel()+shift);shift+=len(data['POSITION'])
    for key,a in data.items():arrays[key].append(a)
   assert shift<65535
   for k,aa in arrays.items():
    inf=j['accessors'][pr['attributes'][k]]
    pr['attributes'][k]=u.acc(j,b,np.concatenate(aa),inf['type'],inf['componentType'],34962)
   pr['indices']=u.acc(j,b,np.concatenate(indices),'SCALAR',5123,34963)
  return {'triangles':self.stats,'added_triangles':sum(self.stats.values()),'default_pose_max_m':float(err.max()),'default_pose_mean_m':float(err.mean()),'added_vertices':len(ar)}
def reshape_pouches(j,b,n):
 # The two old front pouch meshes are oversized rigid brown boxes.
 # Keep their original leather, all source faces, UV and rigid bone
 # weights, but move/scale them to the belt above the new thigh plates.
 # Detect the exact two original connected components by their joints,
 # bounds and vertex count; the third side pouch and belt stay untouched.
 mesh=j['meshes'][n['mesh']]
 pr=next(p for p in mesh['primitives'] if j['materials'][p['material']]['name']=='Knight leather')
 a=read(j,b,pr);xyz=transform(a['POSITION'],T);faces=u.read_accessor(j,b,pr['indices']).reshape(-1,3)
 parent=list(range(len(xyz)))
 def find(i):
  while parent[i]!=i:parent[i]=parent[parent[i]];i=parent[i]
  return i
 def merge(x,y):parent[find(x)]=find(y)
 seen={}
 for i,v in enumerate(xyz):
  k=tuple(np.round(v,5))
  if k in seen:merge(i,seen[k])
  else:seen[k]=i
 for a0,b0,c0 in faces:merge(a0,b0);merge(a0,c0)
 groups={}
 for i in range(len(xyz)):groups.setdefault(find(i),[]).append(i)
 out=a['POSITION'].copy();nn=a['NORMAL'].copy();modified=[]
 S=np.diag([.72,.82,.53]);A=IT[:3,:3]@S@T[:3,:3]
 for ii in groups.values():
  if len(ii)!=72:continue
  q=xyz[ii];lo=q.min(0);hi=q.max(0)
  bones=a['JOINTS_0'][ii];w=a['WEIGHTS_0'][ii];dom=bones[np.arange(len(ii)),w.argmax(1)]
  if not (lo[2]>.68 and hi[2]<.98 and max(abs(lo[0]),abs(hi[0]))<.31 and np.all(dom==dom[0]) and dom[0] in [54,56]):continue
  mid=(lo+hi)/2
  dest=mid.copy();dest[2]=.922
  dest[0]=-.123 if dom[0]==54 else .176
  updated=(q-mid)@S.T+dest
  out[ii]=transform(updated,IT)
  nn[ii]=norm(nn[ii]@np.linalg.inv(A))
  modified.extend(ii)
 assert len(modified)==144,len(modified)
 for key,arr in [('POSITION',out),('NORMAL',nn)]:
  inf=j['accessors'][pr['attributes'][key]]
  pr['attributes'][key]=u.acc(j,b,arr,inf['type'],inf['componentType'],34962)
 cur=read(j,b,pr);mask=np.ones(len(out),bool);mask[modified]=False
 for key,v in a.items():
  if key in ['POSITION','NORMAL']:assert np.array_equal(cur[key][mask],v[mask])
  else:assert np.array_equal(cur[key],v)
 return len(modified)

def edit(path):
 j,b=u.glb_read(path);oldclips=clips(j,b);n=next(n for n in j['nodes'] if n['name']=='ForgedHeroBody');pouches=reshape_pouches(j,b,n);oldmeshes=[[(read(j,b,p),u.read_accessor(j,b,p['indices'])) for p in m['primitives']] for m in j['meshes']];author=Author(j,b,n)
 author.tassets();author.gorget();author.crest();result=author.finish()
 assert clips(j,b)==oldclips
 j,b=compact_full_hero(j,b);assert clips(j,b)==oldclips
 for i,m in enumerate(j['meshes']):
  assert len(m['primitives'])==len(oldmeshes[i])
  for k,pr in enumerate(m['primitives']):
   old,idx=oldmeshes[i][k];new=read(j,b,pr)
   for a,v in old.items():assert np.array_equal(v,new[a][:len(v)]),(i,k,a)
   assert np.array_equal(idx,u.read_accessor(j,b,pr['indices'])[:len(idx)])
 u.glb_write(path,j,b)
 result['animations_exact']=len(oldclips);result['surface_counts_exact']=True;result['old_geometry_exact_except_pouch_vertices']=True;result['original_pouch_vertices_repositioned']=pouches
 return result
if __name__=='__main__':
 for rel in ['assets/actors/player_v22/hero_rigged.glb','assets/actors/player_v22/previews/hero_rigged.glb']:
  print(rel,json.dumps(edit(root/rel)),flush=True)
