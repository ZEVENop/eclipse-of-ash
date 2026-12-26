"""Replace only existing 42 bright flat potion bottle shells with original
glass and liquid meshes, retain exact centers, bottle heights, corks,
shelves, kettle, bubbles, original static asset role and collisions.
One shared clear glass surface; four original colored surfaces become
liquid. No screen refraction, costly transmission, or external artwork.
"""
from pathlib import Path
import sys,numpy as np,copy,json,io
from PIL import Image
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
root=Path(sys.argv[1]).resolve();sys.path.insert(0,str(root/'art'))
import hero_wanderer_polish_v22 as u
from hero_face_polish_v22 import compact_full_hero
def unit(a):return a/np.maximum(np.linalg.norm(a,axis=-1,keepdims=True),1e-12)
def read(j,b,pr):return {k:u.read_accessor(j,b,i) for k,i in pr['attributes'].items()}
def snapshot(j,b,pr):return {**{k:v.tobytes() for k,v in read(j,b,pr).items()},'ix':u.read_accessor(j,b,pr['indices']).tobytes(),'mat':j['materials'][pr['material']]['name']}
def primitive(j,b,v,n,uv,f,mat):
 a={k:u.acc(j,b,q,'VEC2' if k=='TEXCOORD_0' else 'VEC3',5126,34962) for k,q in [('POSITION',v),('NORMAL',n),('TEXCOORD_0',uv)]}
 return {'attributes':a,'indices':u.acc(j,b,np.asarray(f).ravel(),'SCALAR',5123 if len(v)<65536 else 5125,34963),'material':mat,'mode':4}
class Geometry:
 def __init__(self):self.v=[];self.n=[];self.uv=[];self.f=[]
 def add(self,v,n,uv,f):
  off=len(self.v);self.v.extend(v);self.n.extend(n);self.uv.extend(uv);self.f.extend(np.asarray(f)+off)
 def lathe(self,center,rx,rz,height,profile,nseg=12):
  # Elliptically fitted original bottle envelope. Rounded heel,
  # shoulder and raised neck band are continuous exterior surfaces.
  v=[];n=[];uv=[];fs=[]
  for i,(t,r) in enumerate(profile):
   p0=profile[max(0,i-1)];p1=profile[min(len(profile)-1,i+1)]
   dr=(p1[1]-p0[1])/max(1e-8,(p1[0]-p0[0])*height)
   for k in range(nseg):
    a=2*np.pi*k/nseg;x=np.cos(a);z=np.sin(a)
    v.append(center+np.array([rx*r*x,height*t,rz*r*z]))
    n.append(unit(np.array([x/rx,-r*dr,z/rz]))) # corrected slope below
    n[-1]=unit(np.array([x/rx,-dr,z/rz]))
    uv.append([k/nseg,t])
  for i in range(len(profile)-1):
   for k in range(nseg):
    z=(k+1)%nseg;a=i*nseg+k;b=i*nseg+z;c=(i+1)*nseg+z;d=(i+1)*nseg+k
    fs.extend([(a,d,c),(a,c,b)])
  # Real base and liquid surface: separate flat normal ring from side.
  for idx,sign in [(0,-1),(len(profile)-1,1)]:
   start=len(v);t,r=profile[idx]
   for k in range(nseg):
    a=2*np.pi*k/nseg;v.append(center+np.array([rx*r*np.cos(a),height*t,rz*r*np.sin(a)]));n.append([0.,sign,0.]);uv.append([.5+.5*np.cos(a),.5+.5*np.sin(a)])
   pivot=len(v);v.append(center+np.array([0,height*t,0.]));n.append([0.,sign,0.]);uv.append([.5,.5])
   for k in range(nseg):
    z=(k+1)%nseg;fs.append((pivot,start+z,start+k) if sign>0 else (pivot,start+k,start+z))
  self.add(v,n,uv,fs)
path=root/'assets/world/potion_shop.glb';j,b=u.glb_read(path);nodes=copy.deepcopy(j['nodes'])
colors={'PotionRed':(.26,.031,.021),'PotionGreen':(.052,.20,.075),'PotionPurple':(.125,.053,.24),'PotionBlue':(.035,.137,.265)}
others={n['name']:[snapshot(j,b,p) for p in j['meshes'][n['mesh']]['primitives']] for n in j['nodes'] if 'mesh'in n and not any(n['name'].endswith(k) for k in colors)}
glass=Geometry();bottles=0;bubbles=0;details=[]
for node in j['nodes']:
 if 'mesh' not in node:continue
 role=next((c for c in colors if node['name'].endswith(c)),None)
 if role is None:continue
 mesh=j['meshes'][node['mesh']];pr=mesh['primitives'][0];a=read(j,b,pr);pos=a['POSITION'];ff=u.read_accessor(j,b,pr['indices']).reshape(-1,3).astype(int)
 uni,inv=np.unique(np.round(pos,5),axis=0,return_inverse=True);t=inv[ff]
 graph=coo_matrix((np.ones(t.size),(t.ravel(),np.roll(t,1,axis=1).ravel())),shape=(len(uni),len(uni)))
 k,lab=connected_components(graph,directed=False);labels=lab[inv]
 liquid=Geometry();keep=[]
 for i in range(k):
  ids=np.where(labels==i)[0];pts=pos[ids];lo=pts.min(0);hi=pts.max(0);size=hi-lo
  if size[1]<.20:
   # Existing 12 bubbling elixir components preserved byte-for-byte.
   keep.extend(ff[(labels[ff]==i).all(1)]);bubbles+=1;continue
  center=np.array([(lo[0]+hi[0])*.5,lo[1],(lo[2]+hi[2])*.5]);rx,rz,h=size[0]*.5,size[2]*.5,size[1]
  # Actual bottle with solid rounded heel and a neck lip under original cork.
  shell=[(0,.69),(.065,.91),(.22,1.),(.46,.99),(.59,.85),(.74,.35),(.92,.35),(.965,.43),(1.,.43)]
  glass.lathe(center,rx,rz,h,shell,10)
  seed=int(round((center[0]+3)*1000)+round(center[1]*110)+round(center[2]*300))
  fill=.49+.12*((seed%17)/16.)
  # Complete actual liquid volume with reserved clear neck and thin visible
  # glass base/wall; subdued color instead of full bright emissive silhouette.
  # Interpolate radius at fill height to keep internal surface from intersecting shell.
  def outer(t):return float(np.interp(t,[q[0] for q in shell],[q[1] for q in shell]))
  ir=.86
  content=[(.055,outer(.055)*ir),(.18,outer(.18)*ir),(.43,outer(.43)*ir),(fill-.015,outer(fill-.015)*ir),(fill,outer(fill)*ir*.975)]
  liquid.lathe(center,rx,rz,h,content,10)
  details.append({'color':role,'base':center.tolist(),'size':size.tolist(),'fill':fill});bottles+=1
 if keep:
  keep=np.asarray(keep);ids=np.unique(keep);remap=np.full(len(pos),-1);remap[ids]=np.arange(len(ids))
  liquid.add(a['POSITION'][ids],a['NORMAL'][ids],a['TEXCOORD_0'][ids],remap[keep])
 mesh['primitives']=[primitive(j,b,liquid.v,liquid.n,liquid.uv,liquid.f,pr['material'])]
 mat=j['materials'][pr['material']];mat['pbrMetallicRoughness']['baseColorFactor']=[*colors[role],1.];mat['pbrMetallicRoughness']['roughnessFactor']=.24;mat['pbrMetallicRoughness']['metallicFactor']=.0
 mat['emissiveFactor']=[q*.045 for q in colors[role]];mat['doubleSided']=False
assert bottles==42 and bubbles==12,(bottles,bubbles)
# Actual transparent neutral glass exterior, one shared draw across all
# 42 visible bottles, no screen texture or costly transmission shader.
j['materials'].append({'name':'Alchemy Clear Handblown Glass','pbrMetallicRoughness':{'baseColorFactor':[.49,.60,.64,.30],'metallicFactor':0.,'roughnessFactor':.14},'alphaMode':'BLEND','doubleSided':False})
j['meshes'].append({'name':'potion_shop__ClearGlass','primitives':[primitive(j,b,glass.v,glass.n,glass.uv,glass.f,len(j['materials'])-1)]})
j['nodes'].append({'name':'potion_shop__ClearGlass','mesh':len(j['meshes'])-1});j['scenes'][0]['nodes'].append(len(j['nodes'])-1)
# Original caps are currently sampled from the stall's very dark wood
# texture; isolate only their exact component geometry, never alter the
# timber/shelves. A small original cork-grain image replaces that material.
node=next(n for n in j['nodes'] if n['name']=='potion_shop__Oak')
mesh=j['meshes'][node['mesh']];pr=mesh['primitives'][0];a=read(j,b,pr);pos=a['POSITION'];ff=u.read_accessor(j,b,pr['indices']).reshape(-1,3).astype(int)
uni,inv=np.unique(np.round(pos,5),axis=0,return_inverse=True);t=inv[ff]
graph=coo_matrix((np.ones(t.size),(t.ravel(),np.roll(t,1,axis=1).ravel())),shape=(len(uni),len(uni)))
k,lab=connected_components(graph,directed=False);labels=lab[inv]
cap_ids=[]
for i in range(k):
 ids=np.where(labels==i)[0];pts=pos[ids];lo=pts.min(0);hi=pts.max(0);size=hi-lo
 if len(ids)==54 and max(size)<.15:
  c=(lo+hi)/2
  assert min(np.linalg.norm(c[[0,2]]-np.asarray(d['base'])[[0,2]])+abs(lo[1]-(d['base'][1]+d['size'][1])) for d in details)<.04
  cap_ids.append(i)
assert len(cap_ids)==42
mask=np.isin(labels[ff],cap_ids).all(1)
assert not np.any(np.isin(labels[ff],cap_ids).any(1) != mask)
def subset(faces,material):
 ids=np.unique(faces);remap=np.full(len(pos),-1);remap[ids]=np.arange(len(ids))
 return primitive(j,b,a['POSITION'][ids],a['NORMAL'][ids],a['TEXCOORD_0'][ids],remap[faces],material)
# 64x64 restrained original porous cork grain, PNG embedded in the GLB.
rng=np.random.default_rng(7619);grain=rng.normal(0,8,(64,64));small=rng.random((64,64))<.045;grain[small]-=20
img=np.clip(np.array([148,100,56])[None,None,:]+grain[:,:,None],0,255).astype(np.uint8)
fp=io.BytesIO();Image.fromarray(img,'RGB').save(fp,format='PNG',compress_level=9)
u.align(b);start=len(b);b.extend(fp.getvalue());j['bufferViews'].append({'buffer':0,'byteOffset':start,'byteLength':len(fp.getvalue())})
j['images'].append({'name':'AlchemyCorkGrain','bufferView':len(j['bufferViews'])-1,'mimeType':'image/png'})
j['textures'].append({'source':len(j['images'])-1,'sampler':0})
j['materials'].append({'name':'Alchemy Natural Cork','pbrMetallicRoughness':{'baseColorFactor':[1.,1.,1.,1.],'baseColorTexture':{'index':len(j['textures'])-1},'metallicFactor':0.,'roughnessFactor':.92},'doubleSided':False})
mesh['primitives']=[subset(ff[~mask],pr['material'])]
cap_prim=subset(ff[mask],len(j['materials'])-1)
j['meshes'].append({'name':'potion_shop__Cork','primitives':[cap_prim]})
j['nodes'].append({'name':'potion_shop__Cork','mesh':len(j['meshes'])-1});j['scenes'][0]['nodes'].append(len(j['nodes'])-1)
# Prove both old partitions reproduce the exact old triangles and attributes.
old_faces=sorted(tuple(row) for row in pos[ff].reshape(len(ff),9))
new_faces=[]
for sub in mesh['primitives']+[cap_prim]:
 q=read(j,b,sub)['POSITION'];idx=u.read_accessor(j,b,sub['indices']).reshape(-1,3)
 new_faces.extend(tuple(row) for row in q[idx].reshape(len(idx),9))
assert sorted(new_faces)==old_faces
# Keep cauldron luminous gently without a glaring green plastic disk.
mat=next(m for m in j['materials'] if m['name']=='WaterGreen')
mat['pbrMetallicRoughness']['roughnessFactor']=.34;mat['emissiveFactor']=[.012,.075,.042]
# Compact static accessors/buffer views, retaining every referenced byte.
refs=[]
for mesh in j['meshes']:
 for prim in mesh['primitives']:
  refs.extend((prim['attributes'],k) for k in prim['attributes'])
  refs.append((prim,'indices'))
used=sorted({a[k] for a,k in refs});remap={k:i for i,k in enumerate(used)};j['accessors']=[j['accessors'][k] for k in used]
for a,k in refs:a[k]=remap[a[k]]
views=[a for a in j['accessors']+j['images'] if 'bufferView'in a]
used=sorted({a['bufferView'] for a in views});remap={k:i for i,k in enumerate(used)};dst=bytearray();new=[]
for i in used:
 v=j['bufferViews'][i].copy();start=v.get('byteOffset',0);length=v['byteLength'];u.align(dst);v['byteOffset']=len(dst);dst.extend(b[start:start+length]);new.append(v)
for a in views:a['bufferView']=remap[a['bufferView']]
j['bufferViews']=new;b=dst
assert j['nodes'][:-2]==nodes
assert {n['name']:[snapshot(j,b,p) for p in j['meshes'][n['mesh']]['primitives']] for n in j['nodes'][:-2] if 'mesh'in n and n['name']!='potion_shop__Oak' and not any(n['name'].endswith(k) for k in colors)}=={k:v for k,v in others.items() if k!='potion_shop__Oak'}
u.glb_write(path,j,b)
print('bottles',bottles,'bubbles preserved',bubbles,'glass tris',len(glass.f),'total tris',sum(j['accessors'][p['indices']]['count']//3 for m in j['meshes'] for p in m['primitives']),'old non-bottle geometry exact',len(others),flush=True)
