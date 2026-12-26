"""Original frost wyvern and ember dragon detail upgrade from their own
rigged game meshes. Curved organic refinement (no duplicate Onyx model),
smaller irregular scales, more restrained colors, true conformal nostril
rims and dark pits. Exact old rest vertices, rig, 9 action clips, jaw/foot
contacts, bone weights and distinct proportions retained.
"""
from pathlib import Path
import sys,io,json,collections
import numpy as np
from PIL import Image,ImageFilter
p=Path(sys.argv[1]);sys.path.insert(0,str(p/'art'))
import hero_wanderer_polish_v22 as u
from hero_face_polish_v22 import compact_full_hero
from monster_shape_rework_v22 import matrix_for_skin,skin_matrices
from monster_batch_materials_v22 import merge

def unit(v):return v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-12)
def image(j,b,ix):
 im=j['images'][j['textures'][ix]['source']];v=j['bufferViews'][im['bufferView']];start=v.get('byteOffset',0)
 return Image.open(io.BytesIO(b[start:start+v['byteLength']])).convert('RGB')
def image_replace(j,b,original_index,a,name):
 orig=j['images'][j['textures'][original_index]['source']]
 f=io.BytesIO();Image.fromarray(np.uint8(np.clip(a,0,255)),'RGB').save(f,format='PNG',optimize=True)
 new_index=u.tex(j,b,f.getvalue(),name+'_temporary')
 new_image=j['images'][j['textures'][new_index]['source']]
 orig['bufferView']=new_image['bufferView']
def midpoint_weights(j1,w1,j2,w2):
 d=collections.defaultdict(float)
 for k,w in zip(j1,w1):d[int(k)]+=float(w)*.5
 for k,w in zip(j2,w2):d[int(k)]+=float(w)*.5
 d=sorted(d.items(),key=lambda x:(-x[1],x[0]))[:4];s=sum(v for _,v in d)
 return np.array([k for k,_ in d]+[0]*(4-len(d)),dtype=np.uint16),np.array([w/s for _,w in d]+[0.]*(4-len(d)),dtype=np.float32)
def edit(path):
 j,b=u.glb_read(path);G,_=u.globals_(j['nodes']);node=next(n for n in j['nodes'] if n.get('name')=='DragonSkinnedArt');mesh=j['meshes'][node['mesh']];skin=node['skin']
 mats=np.array(matrix_for_skin(j,b,G,skin));head_i=next(i for i,k in enumerate(j['skins'][skin]['joints']) if j['nodes'][k]['name']=='head')
 frost='frost' in path.name.lower()
 items=[];keys_norm=collections.defaultdict(list)
 old_tri=sum(j['accessors'][pr['indices']]['count']//3 for pr in mesh['primitives'])
 for pr in mesh['primitives']:
  a=pr['attributes'];v=u.read_accessor(j,b,a['POSITION']);n=u.read_accessor(j,b,a['NORMAL']);uv=u.read_accessor(j,b,a['TEXCOORD_0']);jt=u.read_accessor(j,b,a['JOINTS_0']);wt=u.read_accessor(j,b,a['WEIGHTS_0']);f=u.read_accessor(j,b,pr['indices']).reshape(-1,3).astype(int)
  sm=skin_matrices(j,b,skin,G,a);w=(sm@np.c_[v,np.ones(len(v))][:,:,None])[:,:3,0];wn=unit((np.linalg.inv(sm[:,:3,:3]).transpose(0,2,1)@n[:,:,None])[:,:,0])
  name=j['materials'][pr['material']]['name'].lower();refine='scales' in name or 'belly' in name
  key=[tuple(np.round(x,5)) for x in w]
  items.append(dict(pr=pr,a=a,v=v,n=n,uv=uv,jt=jt,wt=wt,f=f,w=w,wn=wn,key=key,name=name,refine=refine))
  if refine:
   for k,nx in zip(key,wn):keys_norm[k].append(nx)
 mean={k:unit(np.unique(np.round(np.asarray(v),5),axis=0).sum(axis=0)) for k,v in keys_norm.items()}
 allw=np.concatenate([d['w'] for d in items]);bounds=(allw.min(0),allw.max(0))
 stats={'source_triangles':old_tri,'original_bounds':[a.tolist() for a in bounds],'midpoint_max_displacement':0.,'nostril_patches':0}
 for d in items:
  if not d['refine']:continue
  pr,a,w,wn,uv,jt,wt=d['pr'],d['a'],d['w'],d['wn'],d['uv'],d['jt'],d['wt'];f=d['f']
  # Keep actual old anchor normals and original positions. Smooth shared
  # new edge normals only (original sharp keratin plates stay hard).
  nn=np.array([mean[k] if np.linalg.norm(mean[k])>.1 and np.dot(mean[k],n)>.45 else n for k,n in zip(d['key'],wn)])
  neww=list(w);newn=list(nn);newuv=list(uv);newj=list(jt);newwt=list(wt);edge={};faces=[]
  def mid(i,k):
   pair=tuple(sorted((int(i),int(k))))
   if pair in edge:return edge[pair]
   point=(w[i]+w[k])*.5;diff=w[k]-w[i];a0=mean[d['key'][i]];a1=mean[d['key'][k]]
   t0=diff-np.dot(diff,a0)*a0;t1=diff-np.dot(diff,a1)*a1
   bend=(t0-t1)*.125 if np.dot(a0,a1)>.32 else np.zeros(3)
   # Existing contact/claws/jaw/muzzle shape remain essentially unchanged.
   if point[1]<.28:bend*=.04
   if point[2]<-2.65:bend*=.20
   length=np.linalg.norm(bend)
   if length>.027:bend*=.027/length
   q=np.clip(point+bend,*bounds)
   stats['midpoint_max_displacement']=max(stats['midpoint_max_displacement'],float(np.linalg.norm(q-point)))
   j2,w2=midpoint_weights(jt[i],wt[i],jt[k],wt[k]);e=len(neww);edge[pair]=e
   neww.append(q);newn.append(unit(nn[i]+nn[k]));newuv.append((uv[i]+uv[k])*.5);newj.append(j2);newwt.append(w2)
   return e
  for i,k,l in f:
   x,y,z=mid(i,k),mid(k,l),mid(l,i)
   faces.extend(((i,x,z),(x,k,y),(z,y,l),(x,y,z)))
  nw=np.asarray(neww);norm=unit(np.asarray(newn));newj=np.asarray(newj,np.uint16);newwt=np.asarray(newwt,np.float32)
  sm=np.sum(mats[newj]*newwt[:,:,None,None],axis=1)
  v=(np.linalg.inv(sm)@np.c_[nw,np.ones(len(nw))][:,:,None])[:,:3,0]
  n=unit((sm[:,:3,:3].transpose(0,2,1)@norm[:,:,None])[:,:,0])
  assert np.max(np.abs(v[:len(d['v'])]-d['v']))<8e-7
  scale=np.array([1.58,1.48]) if 'scales' in d['name'] else np.array([1.30,1.22])
  a['POSITION']=u.acc(j,b,v,'VEC3',5126,34962);a['NORMAL']=u.acc(j,b,n,'VEC3',5126,34962)
  a['TEXCOORD_0']=u.acc(j,b,np.asarray(newuv)*scale,'VEC2',5126,34962)
  a['JOINTS_0']=u.acc(j,b,newj,'VEC4',5123,34962);a['WEIGHTS_0']=u.acc(j,b,newwt,'VEC4',5126,34962)
  pr['indices']=u.acc(j,b,np.asarray(faces,dtype=np.uint32).ravel(),'SCALAR',5123 if len(v)<65536 else 5125,34963)
  # Same existing material maps and names. Soften Frost's grid-like hard
  # contrast; Ember gets irregular charcoal/pigment variation and dark red.
  mat=j['materials'][pr['material']];pbr=mat['pbrMetallicRoughness'];ix=pbr['baseColorTexture']['index'];im=np.asarray(image(j,b,ix),float);med=np.median(im,axis=(0,1))
  if frost:
   rgb=im*.70+med[None,None,:]*.30
   rgb*=np.array([.91,.96,1.02])[None,None,:]
  else:
   rng=np.random.default_rng(442);noise=Image.fromarray(np.uint8(rng.integers(0,255,(12,12)))).resize((im.shape[1],im.shape[0]),Image.Resampling.BICUBIC).filter(ImageFilter.GaussianBlur(9.))
   field=np.asarray(noise,float)/255.;rgb=(im*.86+med[None,None,:]*.14)*(.68+.55*field[:,:,None])
   rgb[:,:,1]*=1.10;rgb[:,:,2]*=1.18
  image_replace(j,b,ix,rgb,mat['name'])
 # Actual nostril geometry follows the existing native weighted upper
 # cranial surface. It is not a floating eye decal or a flame socket change.
 skull=next(d for d in items if 'scales' in d['name'])
 tr=skull['w'][skull['f']];tv=tr[:,:,1:];d1=tv[:,1]-tv[:,0];d2=tv[:,2]-tv[:,0]
 det=d1[:,0]*d2[:,1]-d1[:,1]*d2[:,0];valid=np.abs(det)>1e-12;det=np.where(valid,det,1.)
 def ray(y,z,s):
  r=np.array([y,z])-tv[:,0];q=(r[:,0]*d2[:,1]-r[:,1]*d2[:,0])/det;w=(d1[:,0]*r[:,1]-d1[:,1]*r[:,0])/det
  ok=valid&(q>=-1e-5)&(w>=-1e-5)&(q+w<=1.00001)
  assert ok.any(),(y,z,s)
  xx=tr[:,0,0]+q*(tr[:,1,0]-tr[:,0,0])+w*(tr[:,2,0]-tr[:,0,0])
  return float(xx[ok].max() if s>0 else xx[ok].min())
 dark=next(d for d in items if 'jaw socket'in d['name'] or 'oral socket'in d['name'])
 horn=next(d for d in items if 'horn' in d['name'])
 M=mats[head_i];inv=np.linalg.inv(M);j0=np.array([head_i,0,0,0],np.uint16);w0=np.array([1.,0.,0.,0.])
 bins={dark['pr']['material']:[],horn['pr']['material']:[]}
 def add_face(pts,mat,s):
  pts=np.asarray(pts);n=unit(np.cross(pts[1]-pts[0],pts[2]-pts[0]))
  if n[0]*s<0:pts=pts[[0,2,1]];n=-n
  assert np.linalg.norm(n)>.99
  bins[mat].extend((q,n) for q in pts)
 for s in [-1,1]:
  cy,cz=(3.425,-3.055) if frost else (3.31,-2.931)
  center=np.array([ray(cy,cz,s)+s*.012,cy,cz])
  rings=[]
  for ry,rz,offset in [(.025,.060,.010),(.038,.082,.028),(.050,.096,.006)]:
   points=[]
   for phi in np.linspace(0,2*np.pi,16,endpoint=False):
    y=cy+ry*np.cos(phi)+.012*np.sin(phi);z=cz+rz*np.sin(phi)
    points.append([ray(y,z,s)+s*offset,y,z])
   rings.append(points)
  for k in range(16):
   q=(k+1)%16
   add_face([center,rings[0][k],rings[0][q]],dark['pr']['material'],s)
   for r in range(2):
    add_face([rings[r][k],rings[r+1][k],rings[r+1][q]],horn['pr']['material'],s)
    add_face([rings[r][k],rings[r+1][q],rings[r][q]],horn['pr']['material'],s)
  stats['nostril_patches']+=1
 for mat,rows in bins.items():
  x=np.array([q[0] for q in rows]);nn=np.array([q[1] for q in rows]);v=(inv@np.c_[x,np.ones(len(x))].T).T[:,:3];n=unit((M[:3,:3].T@nn.T).T);luv=np.c_[x[:,2]*3.6,x[:,1]*5.0]
  a={'POSITION':u.acc(j,b,v,'VEC3',5126,34962),'NORMAL':u.acc(j,b,n,'VEC3',5126,34962),'TEXCOORD_0':u.acc(j,b,luv,'VEC2',5126,34962),'JOINTS_0':u.acc(j,b,np.tile(j0,(len(v),1)),'VEC4',5123,34962),'WEIGHTS_0':u.acc(j,b,np.tile(w0,(len(v),1)),'VEC4',5126,34962)}
  if mat==dark['pr']['material'] and 'TEXCOORD_1' in dark['a']:a['TEXCOORD_1']=u.acc(j,b,luv,'VEC2',5126,34962)
  mesh['primitives'].append({'attributes':a,'indices':u.acc(j,b,np.arange(len(v)),'SCALAR',5123,34963),'material':mat})
 mesh['primitives']=merge(j,b,mesh['primitives'])
 stats['new_triangles']=sum(j['accessors'][pr['indices']]['count']//3 for pr in mesh['primitives'])
 stats['surface_count']=len(mesh['primitives']);stats['clips']=len(j['animations']);stats['joints']=len(j['skins'][0]['joints'])
 assert stats['clips']==9 and stats['surface_count']==(8 if frost else 9),stats
 j,b=compact_full_hero(j,b);u.glb_write(path,j,b);print(path,stats);return stats
if __name__=='__main__':
 results={}
 for fn in ['b05_29_frost_wyvern_ice_dragon.glb','b05_30_ember_dragon_fire_dragon.glb']:
  path=p/'assets/actors'/fn
  results[fn]=edit(path)
 (p/'QA/v44/AC/refinement_metrics.json').write_text(json.dumps(results,indent=2)+'\n')
