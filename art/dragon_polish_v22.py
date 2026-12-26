"""Original dragon focal art refinement and exact skin/material batching.
No new skeleton, no removed geometry, no changed gameplay animations/socket
positions. Near-scale details are attached to the original weighted surfaces.
Use an immutable original directory for reproducible regeneration.
"""
from pathlib import Path
from collections import defaultdict
import ast, math, struct, json, io, hashlib, copy, sys
import numpy as np
from scipy.spatial.transform import Rotation as R
from PIL import Image
from hero_forged_v22 import glb_read,glb_write,acc,read_accessor,globals_,view,align,tex,ROOT
SRC=ROOT/'assets/actors'
NAMES=['b05_29_frost_wyvern_ice_dragon','b05_30_ember_dragon_fire_dragon','b05_31_black_onyx_dragon','b08_48_abyssal_wyrm']
def unit(a):return a/np.maximum(np.linalg.norm(a,axis=-1,keepdims=True),1e-9)
def img_get(j,b,index):
 x=j['images'][j['textures'][index]['source']];v=j['bufferViews'][x['bufferView']];o=v.get('byteOffset',0)
 return np.asarray(Image.open(io.BytesIO(b[o:o+v['byteLength']])).convert('RGB')).astype(np.float32)/255.
def png(a):
 f=io.BytesIO();Image.fromarray(np.clip(a*255,0,255).astype(np.uint8),'RGB').save(f,format='PNG',compress_level=5);return f.getvalue()
def texture(j,b,a,name): return tex(j,b,png(a),name)
def field(rng,n,f):
 y,x=np.indices((n,n));u=x/n*f;v=y/n*f;a=np.floor(u).astype(int)%f;c=np.floor(v).astype(int)%f
 x=(u%1);y=v%1;x=x*x*(3-2*x);y=y*y*(3-2*y);t=rng.random((f,f))
 return (t[c,a]*(1-x)+t[c,(a+1)%f]*x)*(1-y)+(t[(c+1)%f,a]*(1-x)+t[(c+1)%f,(a+1)%f]*x)*y
def smooth(a,b,x):
 t=np.clip((x-a)/(b-a),0,1);return t*t*(3-2*t)
def normal_map(h,strength):
 dy,dx=np.gradient(h);return unit(np.stack([-dx*strength,dy*strength,np.ones_like(dx)],axis=-1))*.5+.5
def roughmetal(shape,rough,metal):
 a=np.ones((*shape,3),np.float32);a[:,:,1]=np.clip(rough,.16,.95);a[:,:,2]=np.clip(metal,0,.7);return a
def texture_refine(j,b,slug):
 # The initial v15 materials were highly metallic and uniformly glossy.
 # Living reptile skin is mostly keratin, with rough grooves and more sheen
 # on raised plates. Frost ice crystals retain their distinct crystalline sheen.
 for idx,m in enumerate(j['materials']):
  p=m['pbrMetallicRoughness'];name=m['name'];n=name.lower();rng=np.random.default_rng(597+idx*73+sum(ord(c) for c in slug))
  if 'wing' in n and ('leather' in n or 'membrane' in n):
   size=512;y,x=np.indices((size,size));u=x/size;v=y/size
   broad=field(rng,size,6);fine=field(rng,size,27);grain=rng.random((size,size))
   # Layered natural membrane tension, long wrinkled folds and branched
   # microvascular striations rather than a glossy flat sail.
   flow=u+(.052*np.sin(v*math.tau*1.5)+.02*np.sin(v*math.tau*4+broad))
   main=np.exp(-((np.sin((flow*7+v*.25)*math.pi))/.12)**2)
   sub=np.exp(-((np.sin((flow*13-v*1.2+fine*.1)*math.pi))/.09)**2)*(.35+.65*broad)
   fibers=(.5+.5*np.cos((flow*36+v*2.5)*math.tau))*.6
   wrinkle=(.5+.5*np.cos((flow*12+v*.8)*math.tau))
   h=.035*main+.018*sub+.012*wrinkle+.005*fibers+.007*fine+.0009*grain
   if 'baseColorTexture' in p:
    old=img_get(j,b,p['baseColorTexture']['index'])
    if old.shape[:2]!=(size,size):old=np.array(Image.fromarray((old*255).astype(np.uint8)).resize((size,size),Image.Resampling.BILINEAR))/255.
   else:
    # glTF linear base factor converted to sRGB pixel texture.
    col=np.array(p.get('baseColorFactor',[.08,.04,.04,1])[:3])
    col=np.where(col<=.00313,col*12.92,1.055*col**(1/2.4)-.055);old=np.broadcast_to(col,(size,size,3)).copy()
   if 'frost' in n:accent=np.array([.12,.23,.31])
   elif 'ember' in n:accent=np.array([.34,.075,.043])
   else:accent=np.array([.20,.05,.08])
   col=old*(.79+.26*broad+.07*fine+.10*wrinkle)[:,:,None]
   col+=accent[None,None,:]*(.13*main+.078*sub)[:,:,None]
   col*=.86+.22*smooth(.10,.82,v)[:,:,None] # gentle edge variation
   p['baseColorTexture']={'index':texture(j,b,col,name+' V22 living vein albedo')}
   p['baseColorFactor']=[1,1,1,1];p['metallicFactor']=1.;p['roughnessFactor']=1.
   p['metallicRoughnessTexture']={'index':texture(j,b,roughmetal((size,size),.76-.13*main+.06*broad,.025),name+' V22 skin roughness')}
   m['normalTexture']={'index':texture(j,b,normal_map(h,13),name+' V22 membrane tension normal'),'scale':.72}
  elif ('scales' in n or 'belly' in n or 'horn' in n or 'hide' in n or 'chitin' in n) and ('mouth' not in n and 'oral' not in n):
   # Organic irregular keratin scale mosaic. Earlier rectangular, bright
   # roof-tile scales were too uniform and high contrast on the torso.
   size=640;y,x=np.indices((size,size));u=x/size;v=y/size
   grain=rng.random((size,size));broad=field(rng,size,9);fine=field(rng,size,41);warp=field(rng,size,18)
   horn='horn' in n;belly='belly' in n
   if 'frost' in n or 'glacial' in n:
    target=np.array([.68,.73,.78]) if not horn else np.array([.59,.65,.70])
    if belly:target=np.array([.63,.69,.72])
   elif 'ember' in n:
    target=np.array([.43,.10,.095]) if not horn else np.array([.19,.095,.077])
    if belly:target=np.array([.36,.079,.068])
   elif 'onyx' in n:
    target=np.array([.122,.137,.160]) if not horn else np.array([.158,.155,.183])
    if belly:target=np.array([.14,.135,.16])
   else:
    lin=np.array(p.get('baseColorFactor',[.06,.04,.06,1])[:3])
    col=np.where(lin<=.00313,lin*12.92,1.055*lin**(1/2.4)-.055)
    if 'baseColorTexture' in p:
     old=img_get(j,b,p['baseColorTexture']['index']);col=np.maximum(np.median(old.reshape(-1,3),axis=0),[.16,.11,.19])
    target=col
   if horn:
    # Horns have longitudinal grain and concentric growth ridges, not scales.
    radial=(.5+.5*np.sin((v*20+.32*np.sin(u*math.tau*2)+warp*.2)*math.tau))
    ridge=radial**3;fiber=.5+.5*np.sin((u*31+v*1.4+fine*.23)*math.tau)
    h=(.035*ridge+.008*fiber+.008*broad+.0018*grain)
    shade=.69+.25*ridge+.12*fiber+.09*broad
    normal=normal_map(h,16);rough=.57+.12*(1-ridge)+.04*fine;metal=.065
    glow=np.zeros((size,size))
   else:
    cols,rows=(15,22) if belly else (25,30)
    # Smooth positional warp and row jitter avoid an obvious tiled brick grid.
    uu=u*cols+(warp-.5)*.32;rr=v*rows+(broad-.5)*.28
    row=np.floor(rr).astype(int);vf=rr%1
    row_shift=rng.uniform(-.17,.17,rows)
    shift=uu+(row%2)*.5+row_shift[row%rows]
    cell=np.floor(shift).astype(int);xf=2*(shift-cell)-1
    celltint=rng.uniform(.82,1.17,(rows,cols));cellwide=rng.uniform(.88,1.09,(rows,cols));celltip=rng.uniform(.85,.99,(rows,cols))
    width=cellwide[row%rows,cell%cols]*(1-.23*smooth(.38,.99,vf))
    arch=.13*(np.abs(xf)**1.9)
    tip=celltip[row%rows,cell%cols]-arch
    dist=np.minimum.reduce([(width-abs(xf))*.48,(vf+.023),(tip-vf)])
    face=smooth(-.030,.09,dist);bevel=smooth(-.012,.16,dist)
    center_ridge=(1-np.clip(abs(xf),0,1))**1.7*smooth(.06,.38,vf)*(1-smooth(.69,.99,vf))
    lip=np.exp(-((dist-.048)/.04)**2)*smooth(.40,.90,vf)*face
    # Micro pores and wear along each scale rather than baked metallic bricks.
    micro=(.5+.5*np.sin((xf*5+vf*3+fine*.8)*math.tau));pores=(grain>.965).astype(float)
    shade=(.60+.24*face+.20*bevel+.08*center_ridge+.06*lip)*celltint[row%rows,cell%cols]*(.92+.14*broad+.025*micro-.035*pores)
    h=.027*bevel+.014*center_ridge+.008*lip+.0035*micro+.002*fine-.002*pores
    normal=normal_map(h,18);rough=.84-.17*bevel-.05*center_ridge+.045*fine;metal=.035
    glow=(1-smooth(-.025,.055,dist))*smooth(.48,.95,vf)*(celltint[row%rows,cell%cols]>.99)*(.43+.45*fine)
   color=np.clip(target[None,None,:]*shade[:,:,None],0,1)
   p['baseColorTexture']={'index':texture(j,b,color,name+' V22 irregular keratin albedo')}
   p['baseColorFactor']=[1,1,1,1];p['metallicFactor']=1.;p['roughnessFactor']=1.
   p['metallicRoughnessTexture']={'index':texture(j,b,roughmetal((size,size),rough,metal),name+' V22 keratin roughness')}
   m['normalTexture']={'index':texture(j,b,normal,name+' V22 keratin normal'),'scale':.76 if not horn else .65}
   if 'emissiveTexture' in m and not horn:
    ec=np.array([.79,.10,.035] if 'ember' in n else [.43,.028,.063]);em=glow[:,:,None]*ec[None,None,:]
    m['emissiveTexture']={'index':texture(j,b,em,name+' V22 aligned scale fissure')}
   if 'extensions' in m and 'KHR_materials_clearcoat' in m['extensions']:m['extensions']['KHR_materials_clearcoat']['clearcoatFactor']=.025 if not horn else .055
  # Eyes/teeth/crest retain the original color and emission. No glow deleted.
def get_parts(j,b):
 for ni,n in enumerate(j['nodes']):
  if 'mesh' not in n:continue
  for p in j['meshes'][n['mesh']]['primitives']:
   yield ni,n,p
def add_scutes(j,b,slug,parts):
 """Original small actual raised scutes following existing skull/neck/body skin.
 Triangles and source surface weights are untouched; added geometry is low
 budget, barycentric-weighted and grouped with existing scale material."""
 rng=np.random.default_rng(283+sum(ord(c) for c in slug));extras=[]
 for ni,n,p in parts:
  nm=n.get('name','').lower();mat=j['materials'][p['material']]['name'].lower()
  if 'abyssal_wyrm' in slug:
   if 'living abyssal_wyrm hide' not in mat:continue
   limit=40
  elif 'cranial skull' in nm:limit=18
  elif 'muscled torso' in nm:limit=36
  elif 'segmented whip tail' in nm:limit=20
  elif 'pelvis thigh' in nm:limit=9
  elif 'foreleg' in nm and 'muscular' in nm:limit=7
  else:continue
  at=p['attributes'];pos=read_accessor(j,b,at['POSITION']).astype(float);norm=read_accessor(j,b,at['NORMAL']).astype(float);uv=read_accessor(j,b,at['TEXCOORD_0']).astype(float);joints=read_accessor(j,b,at['JOINTS_0']);weights=read_accessor(j,b,at['WEIGHTS_0']);idx=read_accessor(j,b,p['indices']).reshape(-1,3)
  v=pos[idx];areas=np.linalg.norm(np.cross(v[:,1]-v[:,0],v[:,2]-v[:,0]),axis=1)*.5;nn=norm[idx].mean(1);center=v.mean(1)
  # Avoid underbelly, inner mouth/limbs, tiny geometry and thin surfaces.
  allowed=np.where((areas>.008)&(nn[:,1]>-.08)&((nn[:,1]>.35)|(abs(nn[:,0])>.65)))[0]
  if 'abyssal_wyrm' in slug:
   skin=j['skins'][n['skin']];head_joint=next(i for i,k in enumerate(skin['joints']) if j['nodes'][k]['name']=='head');jaw_joint=next(i for i,k in enumerate(skin['joints']) if j['nodes'][k]['name']=='jaw')
   allowed=np.array([i for i in allowed if not np.any(np.isin(joints[idx[i],0],[head_joint,jaw_joint]))],dtype=int)
  if len(allowed)==0:continue
  chosen=[];result={'POSITION':[],'NORMAL':[],'TEXCOORD_0':[],'JOINTS_0':[],'WEIGHTS_0':[],'indices':[]}
  for attempt in range(limit*16):
   if len(chosen)>=limit:break
   tid=int(rng.choice(allowed,p=areas[allowed]/areas[allowed].sum()));ids=idx[tid];pv=pos[ids]
   a,bw=rng.uniform(.18,.64,2);bw=min(bw,.85-a);w=np.array([a,bw,1-a-bw])
   c=(pv*w[:,None]).sum(0);normal=unit((norm[ids]*w[:,None]).sum(0))
   # Size relative to original face triangle and stay within original near body.
   size=np.clip(np.sqrt(areas[tid])*.38,.058,.105 if 'cranial' in nm else .14)
   if any(np.linalg.norm(c-prev)<(size+sz)*.98 for prev,sz in chosen):continue
   chosen.append((c,size))
   tangent=unit(np.cross(normal,np.array([0,0,1.] if abs(normal[2])<.92 else [0,1.,0])));bitangent=unit(np.cross(normal,tangent))
   # Curved pointed shingle shape: low profile ridge, irregular rounded
   # corners and tiny tapered tip. Each plate is a continuous surface.
   ring=[(-.68,.22),(-.46,.78),(.40,.81),(.72,.19),(.52,-.53),(0,-1.02),(-.54,-.55)]
   q0=len(result['POSITION']);texuv=(uv[ids]*w[:,None]).sum(0)
   js=defaultdict(float)
   for ri,wi in enumerate(w):
    for k,ww in enumerate(weights[ids[ri]]):
     if ww>0:js[int(joints[ids[ri],k])]+=float(wi*ww)
   selected=sorted(js.items(),key=lambda q:-q[1])[:4];tot=sum(v for k,v in selected);jl=[k for k,v in selected]+[0]*(4-len(selected));wl=[v/tot for k,v in selected]+[0.]*(4-len(selected))
   for x,y in ring:
    result['POSITION'].append(c+(tangent*x+bitangent*y)*size+normal*size*.016)
    result['NORMAL'].append(unit(normal+tangent*x*.16+bitangent*y*.16))
    result['TEXCOORD_0'].append(texuv+[x*size*.21,y*size*.21]);result['JOINTS_0'].append(jl);result['WEIGHTS_0'].append(wl)
   result['POSITION'].append(c+normal*size*.125+bitangent*size*.08)
   result['NORMAL'].append(normal);result['TEXCOORD_0'].append(texuv);result['JOINTS_0'].append(jl);result['WEIGHTS_0'].append(wl)
   for i in range(7):
    k=(i+1)%7
    # ring winding checked against the original surface normal.
    a1=V3(result['POSITION'][q0+i]);a2=V3(result['POSITION'][q0+k]);ac=V3(result['POSITION'][q0+7])
    order=(q0+i,q0+k,q0+7) if np.dot(np.cross(a2-a1,ac-a1),normal)>0 else (q0+k,q0+i,q0+7)
    result['indices'].extend(order)
  if chosen:
   arr={k:np.array(v) for k,v in result.items()};extras.append((ni,p['material'],arr));print('surface detail',slug,n['name'],len(chosen))
 return extras
def face_ridges(j,b,slug,parts):
 # Hand-authored eyelid ridges make the existing eyes feel embedded in a
 # real skull, not separate round glow bulbs. Keep the original iris and
 # sockets unobstructed and retain exact head/jaw skeleton.
 eyes=[]
 for ni,n,p in parts:
  mat=j['materials'][p['material']]['name'].lower()
  if ('eye' in mat and ('cold core' in mat or 'molten' in mat or 'crimson' in mat or 'hottest embers' in mat)):
   eyes.append((ni,n,p))
 if not eyes:return []
 eye_pos=np.concatenate([read_accessor(j,b,p['attributes']['POSITION']) for _,_,p in eyes])
 bone_skin=j['skins'][eyes[0][1]['skin']];head_id=next(i for i,k in enumerate(bone_skin['joints']) if j['nodes'][k]['name']=='head')
 skinmat=next((i for i,m in enumerate(j['materials']) if 'scales' in m['name'].lower() and ('glacier' in m['name'].lower() or 'carbon red' in m['name'].lower() or 'pitch black' in m['name'].lower())),None)
 if skinmat is None:skinmat=next((i for i,m in enumerate(j['materials']) if 'living abyssal_wyrm hide' in m['name'].lower()),0)
 # Existing skin material, same original node coordinate frame and skin.
 ref_node=next((ni for ni,n,p in parts if p['material']==skinmat),eyes[0][0])
 out={'POSITION':[],'NORMAL':[],'TEXCOORD_0':[],'JOINTS_0':[],'WEIGHTS_0':[],'indices':[]}
 def append_tube(points,radii,n=10):
  points=np.asarray(points,float);offset=len(out['POSITION'])
  for i,(c,r) in enumerate(zip(points,radii)):
   tangent=unit(points[min(i+1,len(points)-1)]-points[max(i-1,0)])
   ax=unit(np.cross(tangent,np.array([0,1.,0]) if abs(tangent[1])<.90 else np.array([0,0,1.])))
   ay=unit(np.cross(tangent,ax))
   for k in range(n):
    angle=k*2*np.pi/n;rad=ax*np.cos(angle)+ay*np.sin(angle);pos=c+rad*r
    out['POSITION'].append(pos);out['NORMAL'].append(rad)
    out['TEXCOORD_0'].append([pos[0]*.7+pos[2]*.12,pos[1]*.6+pos[2]*.2])
    out['JOINTS_0'].append([head_id,0,0,0]);out['WEIGHTS_0'].append([1,0,0,0])
  for i in range(len(points)-1):
   for k in range(n):
    q=(k+1)%n;a=offset+i*n+k;b=offset+i*n+q;c=b+n;d=a+n;out['indices'].extend([a,b,c,a,c,d])
 for sign in [-1,1]:
  ep=eye_pos[eye_pos[:,0]*sign>0]
  if len(ep)==0:continue
  c=ep.mean(0);bb=ep.max(0)-ep.min(0);scale=max(.56,min(1.5,np.linalg.norm(bb)/.25))
  # Keep opening over iris visible by anchoring all lid geometry a few
  # centimetres above/below rather than covering the pupil.
  x,y,z=c
  p0=np.array([x-sign*.055*scale,y+.085*scale,z-.14*scale])
  p1=np.array([x+sign*.020*scale,y+.098*scale,z-.075*scale])
  p2=np.array([x+sign*.035*scale,y+.115*scale,z+.012*scale])
  p3=np.array([x-sign*.025*scale,y+.08*scale,z+.155*scale])
  append_tube([p0,p1,p2,p3],[.025*scale,.046*scale,.055*scale,.018*scale],12)
  p0=np.array([x-sign*.050*scale,y-.068*scale,z-.13*scale])
  p1=np.array([x+sign*.019*scale,y-.08*scale,z-.032*scale])
  p2=np.array([x-sign*.012*scale,y-.062*scale,z+.095*scale])
  append_tube([p0,p1,p2],[.014*scale,.026*scale,.012*scale],10)
 print('anatomical eye ridges',slug,len(out['indices'])//3)
 return [(ref_node,skinmat,{k:np.array(v) for k,v in out.items()})] if out['POSITION'] else []

def V3(x):return np.asarray(x,float)
def region_for(j,b,n,p,split):
 if not split:return 'Art'
 name=n.get('name','').lower()
 # Both wing membranes and their long skeletal rays stay together, so
 # native flight surfaces never disappear independently of their anatomy.
 if any(k in name for k in ['wing','wrist','finger nail']):
  x=read_accessor(j,b,p['attributes']['POSITION'])[:,0].mean()
  return 'WingL' if x<0 else 'WingR'
 return 'Body'
def batch(j,b,parts,extra,split=False):
 # Identical scene parent, local transform, skin and material. All source
 # vertices retain positions, normals, UVs, weights and exact triangle order.
 G,parents=globals_(j['nodes']);groups=defaultdict(list);original={}
 for ni,n,p in parts:
  key=(parents.get(ni),n.get('skin'),tuple(np.round(G[ni].ravel(),8)),region_for(j,b,n,p,split),p['material'])
  at={k:read_accessor(j,b,v) for k,v in p['attributes'].items()};at['indices']=read_accessor(j,b,p['indices']).ravel()
  groups[key].append(at);original.setdefault(key,(ni,n))
 for ni,mat,at in extra:
  n=j['nodes'][ni];source=next(p for i,nn,p in parts if i==ni);key=(parents.get(ni),n.get('skin'),tuple(np.round(G[ni].ravel(),8)),region_for(j,b,n,source,split),mat)
  groups[key].append(at)
 # Merge material groups into one skinned mesh per distinct transform/skin.
 by_mesh=defaultdict(list)
 for key,arrays in sorted(groups.items(),key=lambda kv:kv[0][-1]):
  attrs=set.union(*[set(a.keys()) for a in arrays])-{'indices'}
  output={};count=0;ix=[]
  for a in arrays:
   ix.append(a['indices'].astype(np.uint32)+count);count+=len(a['POSITION'])
  for attr in sorted(attrs):
   sample=next(a[attr] for a in arrays if attr in a);data=[]
   for a in arrays:data.append(a[attr] if attr in a else np.zeros((len(a['POSITION']),sample.shape[1]),dtype=sample.dtype))
   merged=np.concatenate(data,0);typ={1:'SCALAR',2:'VEC2',3:'VEC3',4:'VEC4'}[merged.shape[1]]
   comp=5123 if attr=='JOINTS_0' else 5126
   output[attr]=acc(j,b,merged,typ,comp,34962)
  ids=acc(j,b,np.concatenate(ix),'SCALAR',5123 if count<65536 else 5125,34963)
  by_mesh[key[:-1]].append({'attributes':output,'indices':ids,'material':key[-1],'mode':4})
 # Remove original mesh/skin flags but preserve node indices & all animations.
 firsts={}
 for ni,n,p in parts:
  key=(parents.get(ni),n.get('skin'),tuple(np.round(G[ni].ravel(),8)),region_for(j,b,n,p,split))
  firsts.setdefault(key,ni)
 for ni,n,p in parts:
  n.pop('mesh',None);n.pop('skin',None)
 # reuse original node's exact matrix and parent instead of transform guesses
 for k,primitives in by_mesh.items():
  node=j['nodes'][firsts[k]];node['mesh']=len(j['meshes']);node['skin']=k[1]
  node['name']='DragonSkinned'+k[-1];j['meshes'].append({'name':'DragonSkinned'+k[-1],'primitives':primitives})
 # compact all used mesh references, binary accessors and image views
 used=sorted({n['mesh'] for n in j['nodes'] if 'mesh'in n});remap={k:i for i,k in enumerate(used)};j['meshes']=[j['meshes'][i] for i in used]
 for n in j['nodes']:
  if 'mesh'in n:n['mesh']=remap[n['mesh']]
 return j,b
def compact(j,b):
 # Compact textures/material images after repainting; preserve all used data
 # including animation channels and inverse bind matrices bit-for-bit.
 refs=[]
 for m in j['materials']:
  for k in ['baseColorTexture','metallicRoughnessTexture']:
   if k in m.get('pbrMetallicRoughness',{}):refs.append(m['pbrMetallicRoughness'][k])
  for k in ['normalTexture','occlusionTexture','emissiveTexture']:
   if k in m:refs.append(m[k])
 u=sorted({x['index'] for x in refs});r={k:i for i,k in enumerate(u)};j['textures']=[j['textures'][i] for i in u]
 for x in refs:x['index']=r[x['index']]
 u=sorted({x['source'] for x in j['textures']});r={k:i for i,k in enumerate(u)};j['images']=[j['images'][i] for i in u]
 for x in j['textures']:x['source']=r[x['source']]
 refs=[]
 for m in j['meshes']:
  for p in m['primitives']:refs.extend((p['attributes'],k) for k in p['attributes']);refs.append((p,'indices'))
 for x in j['skins']:refs.append((x,'inverseBindMatrices'))
 for a in j['animations']:
  for s in a['samplers']:refs.extend([(s,'input'),(s,'output')])
 u=sorted({o[k] for o,k in refs});r={k:i for i,k in enumerate(u)};j['accessors']=[j['accessors'][i] for i in u]
 for o,k in refs:o[k]=r[o[k]]
 refs=[(x,'bufferView') for x in j['accessors'] if 'bufferView'in x]+[(x,'bufferView') for x in j['images'] if 'bufferView'in x]
 u=sorted({o[k] for o,k in refs});r={k:i for i,k in enumerate(u)};out=bytearray();views=[]
 for k in u:
  v=j['bufferViews'][k].copy();off=v.get('byteOffset',0);l=v['byteLength'];align(out);v['byteOffset']=len(out);out.extend(b[off:off+l]);views.append(v)
 for o,k in refs:o[k]=r[o[k]]
 j['bufferViews']=views
 return j,out
def build(orig,dest,slug,split=False):
 j,b=glb_read(orig/(slug+'.glb'));parts=list(get_parts(j,b));before=sum(j['accessors'][p['indices']]['count']//3 for _,_,p in parts)
 texture_refine(j,b,slug)
 extras=add_scutes(j,b,slug,parts)+face_ridges(j,b,slug,parts)
 j,b=batch(j,b,parts,extras,split and 'abyssal_wyrm' not in slug);j,b=compact(j,b)
 dest.mkdir(parents=True,exist_ok=True);out=dest/(slug+'.glb');glb_write(out,j,b)
 print('DRAGON_ART',slug,'tris',before,'->',sum(j['accessors'][p['indices']]['count']//3 for m in j['meshes'] for p in m['primitives']),'primitives',len(parts),'->',sum(len(m['primitives']) for m in j['meshes']),'bytes',out.stat().st_size)
if __name__=='__main__':
 orig=Path(sys.argv[1]);dest=Path(sys.argv[2]) if len(sys.argv)>2 else SRC
 for n in NAMES:build(orig,dest,n,'--split' in sys.argv)
