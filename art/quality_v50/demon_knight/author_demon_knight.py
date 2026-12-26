"""Preserving game asset patch: actual b05_28 asset; all nodes/skins/animations
and original position/normal/index/weights preserved. Add rounded overlapping
plate surfaces into original steel/trim primitives, UV-aware wing atlas, CC0
real steel and original procedural leather/cloth. No duplicate wings.
"""
import sys,io,json,math,copy,hashlib
from math import sin,pi
from pathlib import Path
import numpy as np
from PIL import Image,ImageFilter,ImageDraw
from scipy.ndimage import gaussian_filter
ROOT=Path(__file__).resolve().parent
P=Path(sys.argv[1]).resolve()
sys.path.insert(0,str(P/'art'))
import hero_wanderer_polish_v22 as u
SRC=P/'assets/actors/b05_28_hollow_winged_knight.glb'
DST=ROOT/'b05_28_hollow_winged_knight.glb'
J,B=u.glb_read(SRC);origj=copy.deepcopy(J);origb=bytes(B)
J0=J;B0=B
# Byte-preserving source arrays; fresh streams appended to original buffer.
def read(pr):return {k:u.read_accessor(J,B,i) for k,i in pr['attributes'].items()}
def png(arr):
 im=Image.fromarray(np.uint8(np.clip(arr,0,255)));o=io.BytesIO();im.save(o,format='PNG',optimize=True);return o.getvalue()
def imsrc(name,role,size=512,space='RGB'):
 f=next((ROOT/'metal_sources'/name).glob('*'+role+'.jpg'));return np.asarray(Image.open(f).convert(space).resize((size,size),Image.Resampling.LANCZOS),float)
def current_image(ix):
 im=J['images'][ix];v=J['bufferViews'][im['bufferView']];a=v.get('byteOffset',0);return Image.open(io.BytesIO(B[a:a+v['byteLength']])).convert('RGB')
def replace_image(ix,arr):
 data=png(arr);J['images'][ix]['bufferView']=u.view(J,B,data);J['images'][ix]['mimeType']='image/png'
def mat(name):return next(m for m in J['materials'] if m['name']==name)
steel=next(m for m in J['materials'] if 'hand forged blued steel' in m['name'])
trim=next(m for m in J['materials'] if 'worn silver metal trim' in m['name'])
mem=next(m for m in J['materials'] if 'weathered wing membrane' in m['name'])
def source_ix(m,field,pr=True):
 t=(m['pbrMetallicRoughness'] if pr else m)[field]['index'];return J['textures'][t]['source']
# Use genuine ambientCG CC0 PBR maps; preserve original albedo filenames
# for clean Godot extracted texture replacements. Color tint in embedded bytes.
for m,asset,palette,rough_lo,rough_hi,met in [(steel,'Metal046A',(42,48,59),.39,.63,.78),(trim,'Metal006',(107,111,120),.35,.58,.82)]:
 a=imsrc(asset,'Color');lum=a@np.array([.2126,.7152,.0722]);tex=np.clip(lum/max(1,np.median(lum)),.60,1.52)
 col=tex[:,:,None]*np.array(palette)[None,None,:]
 replace_image(source_ix(m,'baseColorTexture'),col)
 nor=imsrc(asset,'NormalGL');nix=source_ix(m,'normalTexture',False) if 'normalTexture' in m else None
 if nix is not None:replace_image(nix,nor)
 else:m['normalTexture']={'index':u.tex(J,B,png(nor),'DemonKnight_trim_honed_normal'),'scale':.33}
 m['normalTexture']['scale']=.42 if m is steel else .32
 rough=imsrc(asset,'Roughness',space='L')/255.;lo=float(np.percentile(rough,4));hi=float(np.percentile(rough,96));r=np.clip((rough-lo)/max(.001,hi-lo),0,1);rough=rough_lo+(rough_hi-rough_lo)*r
 metal=np.ones_like(rough)*met
 rm=np.stack([np.ones_like(rough)*255,rough*255,metal*255],axis=-1)
 m['pbrMetallicRoughness']['metallicRoughnessTexture']={'index':u.tex(J,B,png(rm),'DemonKnight_'+('black_steel' if m is steel else 'trim')+'_RoughMetal')}
 m['pbrMetallicRoughness']['metallicFactor']=1.;m['pbrMetallicRoughness']['roughnessFactor']=1.
# Recolor old cloth and skin/leather while retaining source texture. Woven
# cloth finer variegated pattern; no flat RGB material replacement.
rng=np.random.default_rng(8528)
for m,palette in [(next(x for x in J['materials'] if 'woven indigo wool' in x['name']),(34,39,49)),(next(x for x in J['materials'] if 'damask silk' in x['name']),(53,27,34)),(mat('winged muted skin'),(35,29,27)),(mat('winged membrane cartilage'),(47,29,40)),(mat('winged scuffed leather'),(45,30,24)),(mat('winged weathered ash staff'),(57,39,29))]:
 ix=source_ix(m,'baseColorTexture');a=np.asarray(current_image(ix).resize((256,256),Image.Resampling.LANCZOS),float);lum=a@np.array([.2126,.7152,.0722]);d=np.clip(lum/max(1,np.median(lum)),.65,1.4)
 y,x=np.mgrid[:256,:256];grain=gaussian_filter(rng.normal(0,1,(256,256)),.65)*.04
 if 'wool' in m['name'] or 'brocade'in m['name']:
  grain+=.025*np.sin(x*1.75)*np.cos(y*1.7)+.035*np.sin(x*.13+y*.08)
 col=(d+grain)[:,:,None]*np.array(palette)[None,None,:];replace_image(ix,col)
# Wing material atlas is aligned with actual existing wing mesh coordinates.
# No new wing geometry. UV0 on membrane only is replaced, source positions,
# normals, skin and indices byte exact. Existing fingers/ribs remain.
body_node=next(n for n in J['nodes'] if n.get('name')=='Hollow knight ribbed cuirass')
mesh=J['meshes'][body_node['mesh']]
wing=next(pr for pr in mesh['primitives'] if J['materials'][pr['material']] is mem)
wa=read(wing);wp=wa['POSITION'];wing_uv=np.c_[(wp[:,0]+1.75)/3.50,(2.70-wp[:,1])/1.55]
assert np.all(wing_uv>=0) and np.all(wing_uv<=1)
old_uv=J['accessors'][wing['attributes']['TEXCOORD_0']]
wing['attributes']['TEXCOORD_0']=u.acc(J,B,wing_uv,old_uv['type'],old_uv['componentType'],34962)
# Procedural anatomy-aware wrinkles and branch veins across the actual fan.
N=512
v,u0=np.mgrid[0:1:complex(N),0:1:complex(N)];X=(u0*3.5)-1.75;Y=2.70-v*1.55;xx=np.abs(X)
def noise(size):
 a=rng.normal(0,1,(size,size));a=(a-a.min())/(a.max()-a.min());return np.asarray(Image.fromarray(np.uint8(a*255)).resize((N,N),Image.Resampling.BICUBIC),float)/255-.5
n1=noise(8);n2=noise(27);n3=noise(120);fine=rng.normal(0,1,(N,N))*.045
# Main membrane ribs radiate from the original wing wrist. Fan creases follow
# the angle of these anatomical struts; fine veins branch toward tips.
cx,cy=1.06,2.62
theta=np.arctan2(Y-cy,xx-cx);ridge=np.sin(theta*23+1.7*n2+1.5*xx)*.5+.5
fold=np.exp(-((ridge-.92)/.17)**2)*.14
vein=np.zeros_like(X)
def seg(x1,y1,x2,y2,radius,amp):
 d=np.array([x2-x1,y2-y1]);den=float(d@d);t=np.clip(((xx-x1)*d[0]+(Y-y1)*d[1])/max(den,1e-7),0,1)
 dist=np.sqrt((xx-x1-d[0]*t)**2+(Y-y1-d[1]*t)**2)
 return amp*np.exp(-((dist/(radius*(1.-.56*t)))**2))
# Branching fine blood vessels, not duplicate finger bones or wing silhouettes.
for path in [
 [(1.06,2.60),(1.27,2.42),(1.47,2.26),(1.63,2.15)],
 [(1.19,2.47),(1.42,2.54),(1.63,2.56)],
 [(1.29,2.39),(1.40,2.18),(1.49,1.91)],
 [(1.10,2.39),(1.14,2.12),(1.18,1.85),(1.24,1.57)],
 [(1.15,2.13),(1.31,1.98),(1.41,1.76)],
 [(1.05,2.45),(.91,2.24),(.68,2.05),(.51,1.80)],
 [(.93,2.24),(.97,1.98),(1.05,1.70),(1.02,1.38)],
 [(.79,2.12),(.62,1.9),(.40,1.75)],
 ]:
 for k,(a,b) in enumerate(zip(path[:-1],path[1:])):
  vein=np.maximum(vein,seg(*a,*b,.010*(1-.13*k),.80*(1-.15*k)))
# Thin small capillaries, some irregularity on each side.
for i in range(30):
 a=float(rng.uniform(.62,1.45));b=float(rng.uniform(1.55,2.45));dx=float(rng.uniform(-.13,.16));dy=float(rng.uniform(-.2,.12))
 vein=np.maximum(vein,seg(a,b,a+dx,b+dy,.0045,.23))
domain=np.clip((Y-1.15)/1.55,0,1)
wear=np.clip(.95+.17*n1+.22*n2+.21*n3+.10*domain-.15*vein-.19*fold+fine, .62,1.38)
pal=np.array([65.,33.,45.]);col=wear[:,:,None]*pal[None,None,:]
# Slight burgundy translucency impression near membrane tips without alpha.
col+=np.stack([np.maximum(0,xx-.85)*9,domain*2,domain*4],axis=-1)
replace_image(source_ix(mem,'baseColorTexture'),col)
height=.10*n1+.09*n2+.035*n3-.07*fold+.09*vein+fine*.2
dy,dx=np.gradient(height);norm=np.stack([-dx*12,dy*12,np.ones_like(dx)],axis=-1);norm/=np.linalg.norm(norm,axis=-1,keepdims=True)
replace_image(source_ix(mem,'normalTexture',False),(norm*.5+.5)*255)
mem['normalTexture']['scale']=.65
mem['pbrMetallicRoughness']['roughnessFactor']=.82
mem['pbrMetallicRoughness']['metallicFactor']=0.
# Exact original geometry arrays preserved. Author additional armor plates
# into the existing steel/trim surface (no extra draw surfaces).
parts={ 'steel':{'P':[],'N':[],'UV':[],'J':[],'W':[],'F':[]},'trim':{'P':[],'N':[],'UV':[],'J':[],'W':[],'F':[]} }
joint_names={J['nodes'][k]['name']:i for i,k in enumerate(J['skins'][0]['joints'])}
# For surface-conformal detail, actual raw bind triangles and own weights
# interpolated barycentrically from the nearest visible front face.
vs=[];fs=[];js=[];ww=[];ofs=0
for pr in mesh['primitives']:
 a=read(pr);vs.append(a['POSITION']);fs.append(u.read_accessor(J,B,pr['indices']).reshape(-1,3)+ofs);js.append(a['JOINTS_0']);ww.append(a['WEIGHTS_0']);ofs+=len(a['POSITION'])
vs=np.concatenate(vs);fs=np.concatenate(fs);js=np.concatenate(js);ww=np.concatenate(ww);tri=vs[fs];A=tri[:,0,:2];E=tri[:,1,:2]-A;G=tri[:,2,:2]-A;den=E[:,0]*G[:,1]-E[:,1]*G[:,0];ok=np.abs(den)>1e-9
def cast(x,y):
 d=np.array([x,y])-A;s=np.divide(d[:,0]*G[:,1]-d[:,1]*G[:,0],den,out=np.zeros_like(den),where=ok);t=np.divide(E[:,0]*d[:,1]-E[:,1]*d[:,0],den,out=np.zeros_like(den),where=ok)
 hits=np.where(ok&(s>=-1e-5)&(t>=-1e-5)&(s+t<=1.00001))[0]
 if not len(hits):return None
 z=tri[hits,0,2]+s[hits]*(tri[hits,1,2]-tri[hits,0,2])+t[hits]*(tri[hits,2,2]-tri[hits,0,2])
 index=hits[np.argmin(z)];b=np.maximum([1-s[index]-t[index],s[index],t[index]],0);b/=sum(b)
 agg={}
 for v,w in zip(fs[index],b):
  for ji,wi in zip(js[v],ww[v]):
   if wi:agg[int(ji)]=agg.get(int(ji),0)+float(w*wi)
 keys=sorted(agg,key=agg.get,reverse=True)[:4];vals=np.array([agg[x]for x in keys]);vals/=vals.sum()
 return float(np.min(z)),keys+[0]*(4-len(keys)),list(vals)+[0.]*(4-len(keys))
def rigid(name):return [joint_names[name],0,0,0],[1.,0,0,0]
def emit(kind,vs,faces,weights,uv=None):
 q=parts[kind];V=np.asarray(vs,float);F=np.asarray(faces,int)
 # orient forward-facing plate triangles outward -Z.
 ns=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]])
 flip=ns[:,2]>0;F[flip]=F[flip][:,[0,2,1]];ns=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]])
 # smooth beveled plate normals.
 norm=np.zeros_like(V)
 for k in range(3):np.add.at(norm,F[:,k],ns)
 norm/=np.maximum(np.linalg.norm(norm,axis=1,keepdims=True),1e-9)
 q['F'].extend((F+len(q['P'])).ravel().tolist());q['P'].extend(V.tolist());q['N'].extend(norm.tolist())
 q['UV'].extend((np.c_[V[:,0]*2.8,V[:,1]*2.8] if uv is None else uv).tolist())
 q['J'].extend([a for a,b in weights]);q['W'].extend([b for a,b in weights])
def plate(cx,top,bottom,wt,wm,wb,zc0,zc1,curve,joint,point=.015,nx=12,ny=5):
 V=[];F=[]
 for i in range(ny+1):
  t=i/ny;width=np.interp(t,[0,.5,1],[wt,wm,wb]);yy=top+(bottom-top)*t
  for k in range(nx+1):
   a=-1+2*k/nx;x=cx+a*width;y=yy-point*(1-abs(a))*t**3
   # Sculpted domed overlapping surface; curved lateral edge, subtle
   # central keel and a raised bevel at the lower lip.
   z=zc0+(zc1-zc0)*t+curve*abs(a)**1.65-.012*sin(pi*t)-.007*(1-abs(a))**4
   if top>1.90 and joint=='Torso':
    # Actual fluted domed steel surface, continuous smooth mesh; no
    # stuck-on rods. Fade ridges into original plate edges.
    ridges=sum(math.exp(-((a-q)/.075)**2) for q in [-.58,-.29,0,.29,.58])
    z-=.017*ridges*(sin(pi*t)**1.2)
   V.append((x,y,z))
 for i in range(ny):
  for k in range(nx):
   a=i*(nx+1)+k;b=a+1;c=a+nx+1;d=c+1;F.extend([(a,c,b),(b,c,d)])
 W=[rigid(joint)]*len(V);emit('steel',V,F,W)
 # Raised narrow metal bevel rolled around outer silhouette. This is real
 # geometry, not texture imitation; same original trim material.
 border=list(range(nx+1))+[i*(nx+1)+nx for i in range(1,ny+1)]+[ny*(nx+1)+k for k in range(nx-1,-1,-1)]+[i*(nx+1) for i in range(ny-1,0,-1)]
 out=[];faces=[]
 for idx in border:
  x,y,z=V[idx];out.extend([(x,y,z+.003),(cx+(x-cx)*.965, (top+bottom)*.5+(y-(top+bottom)*.5)*.96,z-.006)])
 for k in range(len(border)):
  a=2*k;b=2*((k+1)%len(border));faces.extend([(a,b,a+1),(b,b+1,a+1)])
 emit('trim',out,faces,[rigid(joint)]*len(out))
# Domed upper breastplate with overlapping lower articulated lames. Old plate
# corners and strips untouched under the improved equipment, no deletion.
plate(0,1.947,1.625,.214,.272,.248,-.325,-.374,.050,'Torso',point=.032,nx=32,ny=9)
plate(0,1.676,1.508,.250,.263,.244,-.370,-.394,.041,'Torso',point=.017,nx=12,ny=4)
plate(0,1.562,1.382,.247,.256,.205,-.388,-.383,.040,'Torso',point=.031,nx=12,ny=4)
# Small raised solid rivets at actual layered seams.
def rivet(x,y,z,joint,r=.009):
 V=[(x,y,z-r*.65)];F=[];N=9
 for i in range(N):
  a=i*2*pi/N;V.append((x+r*np.cos(a),y+r*np.sin(a),z))
 for i in range(N):
  a=i*2*pi/N;V.append((x+r*.61*np.cos(a),y+r*.61*np.sin(a),z-r*.56))
 for i in range(N):
  a=1+i;b=1+(i+1)%N;c=1+N+i;d=1+N+(i+1)%N;F.extend([(a,b,c),(b,d,c),(c,d,0)])
 emit('trim',V,F,[rigid(joint)]*len(V))
for sign in [-1,1]:
 for x,y,z in [(.198,1.64,-.347),(.201,1.535,-.366),(.179,1.407,-.356)]:
  rivet(sign*x,y,z,'Torso')
# Curved thigh plates over wool, weighted to original upper leg. Ground
# boots and melee weapon unchanged.
for side,sgn in [('L',-1),('R',1)]:
 x=sgn*.166
 plate(x,1.265,1.021,.081,.101,.088,-.214,-.236,.034,'UpperLeg.'+side,point=.014,nx=8,ny=4)
 plate(x,1.043,.879,.090,.101,.077,-.232,-.243,.028,'UpperLeg.'+side,point=.018,nx=8,ny=4)
# Conformal narrow segmented bands across actual original rounded pauldron
# and visor plates. Each point projects to existing source and inherits its
# face barycentric skin weights, rather than adding or duplicating a wing.
def stripe(samples,halfwidth,kind='steel',lift=.012):
 V=[];W=[]
 for x,y in samples:
  cur=[]
  for dy in [-halfwidth,0,halfwidth]:
   h=cast(x,y+dy)
   if h is None:return
   z,jt,wt=h;cur.append(((x,y+dy,z-(lift if dy==0 else .004)),(jt,wt)))
  for p,w in cur:V.append(p);W.append(w)
 F=[]
 for i in range(len(samples)-1):
  for s in range(2):
   a=3*i+s;F.extend([(a,a+3,a+1),(a+1,a+3,a+4)])
 emit(kind,V,F,W)
for sign in [-1,1]:
 for y in [1.83,1.91,1.99]:
  pts=[(sign*x,y+.05*np.sin((x-.16)/.22*np.pi))for x in np.linspace(.18,.34,8)]
  stripe(pts,.022,'steel',.026)
  stripe([(x,yy+.013)for x,yy in pts],.006,'trim',.031)
 # Raised visor brow edge above original eye slit; no eye/face replacement.
 pts=[(sign*x,2.336+.030*np.sin((x-.04)/.13*pi))for x in np.linspace(.05,.155,7)]
 stripe(pts,.012,'trim',.012)
# Apply added positions/normal/UV/joints/weights/triangles to the original
# existing material primitive. All original arrays remain exact prefixes.
added={}
for kind,m in [('steel',steel),('trim',trim)]:
 pr=next(pr for pr in mesh['primitives'] if J['materials'][pr['material']] is m)
 a=read(pr);q=parts[kind];offset=len(a['POSITION']);ix=u.read_accessor(J,B,pr['indices']).reshape(-1)
 vals={'POSITION':q['P'],'NORMAL':q['N'],'TEXCOORD_0':q['UV'],'JOINTS_0':q['J'],'WEIGHTS_0':q['W']}
 for key,value in vals.items():
  info=J['accessors'][pr['attributes'][key]]
  pr['attributes'][key]=u.acc(J,B,np.concatenate((a[key],np.array(value))),info['type'],info['componentType'],34962)
 info=J['accessors'][pr['indices']]
 pr['indices']=u.acc(J,B,np.concatenate((ix,np.array(q['F'])+offset)),'SCALAR',info['componentType'],34963)
 added[kind]={'vertices':len(q['P']),'triangles':len(q['F'])//3}
# Native skeleton, clip samplers and original vertices verified byte exact.
assert J['nodes']==origj['nodes'];assert J['skins']==origj['skins'];assert J['animations']==origj['animations']
for i,mesh0 in enumerate(origj['meshes']):
 for k,p0 in enumerate(mesh0['primitives']):
  p1=J['meshes'][i]['primitives'][k]
  for key,a0 in p0['attributes'].items():
   if key=='TEXCOORD_0' and p1 is wing:continue
   orig=u.read_accessor(origj,origb,a0);now=u.read_accessor(J,B,p1['attributes'][key]);assert np.array_equal(orig,now[:len(orig)]),(i,k,key)
  orig=u.read_accessor(origj,origb,p0['indices']);now=u.read_accessor(J,B,p1['indices']);assert np.array_equal(orig,now[:len(orig)])
  w=u.read_accessor(J,B,p1['attributes']['WEIGHTS_0']);assert np.max(abs(w.sum(axis=1)-1))<1e-4
tris0=sum(origj['accessors'][p['indices']]['count']//3 for m in origj['meshes'] for p in m['primitives'])
tris1=sum(J['accessors'][p['indices']]['count']//3 for m in J['meshes'] for p in m['primitives'])
assert tris1-tris0<2500
assert len(J['meshes'])==len(origj['meshes'])
assert [len(m['primitives']) for m in J['meshes']]==[len(m['primitives']) for m in origj['meshes']]
u.glb_write(DST,J,B)
result={'source_sha256':hashlib.sha256(SRC.read_bytes()).hexdigest(),'draft_sha256':hashlib.sha256(DST.read_bytes()).hexdigest(),'original_geometry_prefix_exact':True,'nodes_exact':True,'skins_exact':True,'all_animation_json_exact':True,'clips':[a['name']for a in J['animations']],'skin_joints':len(J['skins'][0]['joints']),'triangles_before':tris0,'triangles_after':tris1,'surfaces_before_after':[sum(len(m['primitives'])for m in origj['meshes']),sum(len(m['primitives'])for m in J['meshes'])],'added_geometry':added,'new_wing_geometry':0,'wing_uv_atlas':'existing membrane UV0 only','all_weights_normalized':True}
(ROOT/'author_result.json').write_text(json.dumps(result,indent=2));print(json.dumps(result,indent=2))
