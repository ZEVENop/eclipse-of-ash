"""Only original Knight back scabbard leather receives a unique scanned
leather material, continuous longitudinal U/V and original stitched tooling.
Original shape, positions, weights, rig, animations and drawn sword unchanged.
"""
from pathlib import Path
import sys,json,copy,io,hashlib
import numpy as np
from PIL import Image,ImageDraw,ImageFilter
ROOT=Path(sys.argv[1]); SRC=Path(sys.argv[2]); OUT=Path(sys.argv[3])
sys.path.insert(0,str(ROOT/'art'))
import hero_wanderer_polish_v22 as u
from monster_shape_rework_v22 import skin_matrices
W,H=256,1024
def readscan(name):
 return np.asarray(Image.open(SRC/name).convert('RGB').resize((W,512),Image.Resampling.LANCZOS),np.float32)/255.
def repeat(a):
 return np.tile(a,(2,1,1))
def make_maps():
 col=repeat(readscan('brown_leather_albedo_1k.jpg'))
 lum=col@np.array([.2126,.7152,.0722]);rel=np.clip(lum/np.median(lum),.58,1.36)
 base=np.array([.32,.185,.108])[None,None,:]*rel[...,None]
 # Raised piping runs along the two edges of the original leather facing;
 # a hand-sewn line and quiet pressed diamondwork are original decoration.
 stitch=Image.new('L',(W,H));d=ImageDraw.Draw(stitch)
 for x in [32,224]:
  for y in range(20,H-16,26):
   d.line([(x-2,y),(x+2,y+12)],fill=230,width=2)
 border=Image.new('L',(W,H));d=ImageDraw.Draw(border)
 for x in [20,42,214,236]:d.line([(x,12),(x,H-12)],fill=175,width=2)
 tooling=Image.new('L',(W,H));d=ImageDraw.Draw(tooling)
 for y in range(70,H-30,116):
  d.line([(128,y-26),(154,y),(128,y+26),(102,y),(128,y-26)],fill=180,width=2)
  d.line([(128,y-10),(138,y),(128,y+10),(118,y),(128,y-10)],fill=160,width=2)
  for x in [84,172]:d.ellipse((x-2,y-2,x+2,y+2),fill=142)
 seam=np.asarray(stitch.filter(ImageFilter.GaussianBlur(.45)),np.float32)/255.
 edge=np.asarray(border.filter(ImageFilter.GaussianBlur(.55)),np.float32)/255.
 tool=np.asarray(tooling.filter(ImageFilter.GaussianBlur(.5)),np.float32)/255.
 xx=np.linspace(0.,1.,W)[None,:]
 wear=(.08*np.exp(-((xx-.08)/.045)**2)+.08*np.exp(-((xx-.92)/.045)**2))
 base=base*(1.+wear[...,None])*(1.-tool[...,None]*.35)
 base=base*(1.-seam[...,None]*.72)+np.array([.63,.46,.24])*seam[...,None]*.72
 base=base*(1.-edge[...,None]*.37)+np.array([.44,.25,.12])*edge[...,None]*.37
 n=repeat(readscan('brown_leather_nor_gl_1k.jpg'))*2.-1.
 height=(seam*.5+edge*.30-tool*.22)
 dy,dx=np.gradient(height)
 n[:,:,0]+=-dx*1.7;n[:,:,1]+=dy*1.7;n[:,:,2]=np.maximum(n[:,:,2],.25);n/=np.maximum(np.linalg.norm(n,axis=-1,keepdims=True),1e-6)
 rough=repeat(readscan('brown_leather_rough_1k.jpg')).mean(2)
 orm=np.zeros((H,W,3),np.float32);orm[:,:,0]=np.clip(.95-tool*.12,0,1);orm[:,:,1]=np.clip(.69+.30*rough-seam*.07,.55,.99)
 return [base,n*.5+.5,orm]
def add_tex(j,b,name,img):
 b+=b'\0'*((-len(b))%4);start=len(b)
 f=io.BytesIO();Image.fromarray(np.clip(img*255+.5,0,255).astype(np.uint8),'RGB').save(f,format='PNG',compress_level=6);data=f.getvalue();b.extend(data)
 vi=len(j['bufferViews']);j['bufferViews'].append({'buffer':0,'byteOffset':start,'byteLength':len(data)})
 ii=len(j['images']);j['images'].append({'name':name,'bufferView':vi,'mimeType':'image/png'})
 ti=len(j['textures']);j['textures'].append({'source':ii,'name':name,'sampler':0})
 return ti
maps=make_maps()
for name,a in zip(['Leather_Scabbard_Albedo','Leather_Scabbard_Normal','Leather_Scabbard_RoughnessMetal'],maps):
 OUT.mkdir(parents=True,exist_ok=True);Image.fromarray(np.clip(a*255+.5,0,255).astype(np.uint8),'RGB').save(OUT/(name+'.png'))
for rel in ['assets/actors/player_v22/hero_rigged.glb','assets/actors/player_v22/previews/hero_rigged.glb']:
 src=ROOT/rel;j,b=u.glb_read(src);orig=copy.deepcopy(j);prefix=bytes(b)
 node=next(n for n in j['nodes'] if n['name']=='SheathedSword');m=j['meshes'][node['mesh']]
 prim=next(p for p in m['primitives'] if j['materials'][p['material']]['name']=='Knight leather')
 G,_=u.globals_(j['nodes']);at=prim['attributes'];v=u.read_accessor(j,b,at['POSITION']);sm=skin_matrices(j,b,node['skin'],G,at)
 world=(sm@np.c_[v,np.ones(len(v))][:,:,None])[:,:3,0]
 centered=world-world.mean(0)
 _,sing,axes=np.linalg.svd(centered,full_matrices=False)
 long=axes[0].copy();wide=axes[1].copy()
 if long[1]>0:long=-long
 if wide[0]<0:wide=-wide
 # Preserve broadside artwork while lifting fully edge-on triangles out of UV singularity.
 uu=centered@wide;vv=centered@(long+.02*axes[2])
 uv=np.stack([.03+.94*(uu-uu.min())/(uu.max()-uu.min()),.01+.98*(vv-vv.min())/(vv.max()-vv.min())],axis=1)
 idx=u.read_accessor(j,b,prim['indices']).astype(int).reshape(-1,3)
 textri=uv.astype(np.float32)[idx];e=textri[:,1]-textri[:,0];f=textri[:,2]-textri[:,0]
 min_uv_area=float(np.min(np.abs(e[:,0]*f[:,1]-e[:,1]*f[:,0])))
 assert min_uv_area>1e-6, (rel,min_uv_area)
 at['TEXCOORD_0']=u.acc(j,b,uv,'VEC2',5126,34962)
 color,norm,orm=[add_tex(j,b,name,a) for name,a in zip(['Leather Scabbard Albedo','Leather Scabbard Normal','Leather Scabbard RoughnessMetal'],maps)]
 material={'name':'Knight scabbard hand stitched scanned leather','pbrMetallicRoughness':{'baseColorFactor':[1,1,1,1],'baseColorTexture':{'index':color},'metallicFactor':0.,'roughnessFactor':1.,'metallicRoughnessTexture':{'index':orm}},'normalTexture':{'index':norm,'scale':.72},'doubleSided':False}
 mi=len(j['materials']);j['materials'].append(material);prim['material']=mi
 assert all(j[k]==orig[k] for k in ['nodes','skins','animations']);assert all(j['meshes'][i]==orig['meshes'][i] for i in range(len(j['meshes'])) if i!=node['mesh'])
 assert all(j['materials'][i]==orig['materials'][i] for i in range(len(orig['materials'])))
 assert all(j['textures'][i]==orig['textures'][i] for i in range(len(orig['textures'])))
 assert all(j['images'][i]==orig['images'][i] for i in range(len(orig['images'])))
 assert bytes(b[:len(prefix)])==prefix
 oldprim=orig['meshes'][node['mesh']]['primitives'][m['primitives'].index(prim)]
 assert all(prim['attributes'][k]==a for k,a in oldprim['attributes'].items() if k!='TEXCOORD_0')
 assert prim['indices']==oldprim['indices']
 out=OUT/'delta'/rel;out.parent.mkdir(parents=True,exist_ok=True);u.glb_write(out,j,b)
 print(json.dumps({'source':str(src.relative_to(ROOT)),'sha256':hashlib.sha256(out.read_bytes()).hexdigest(),'source_sha256':hashlib.sha256(src.read_bytes()).hexdigest(),'bounds_m':[(float(vv.min()),float(vv.max())),(float(uu.min()),float(uu.max()))],'mesh_triangles':j['accessors'][prim['indices']]['count']//3,'surface_count':len(m['primitives']),'maps':[W,H],'minimum_abs_uv_twice_area':min_uv_area,'skeleton_animation_mesh_and_source_buffers_unchanged_except_scabbard_UV_material':True}))
