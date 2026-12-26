"""Original playable knight and dwarf armor. No imported character mesh reused.
Existing licensed rig, inverse bind matrices, and animations stay unchanged.
New human-proportioned, articulated equipment modeled in authored rest pose.
Output skin matrices are verified, and materials are batched across bones.
"""
from pathlib import Path
import ast, math, hashlib, io, struct, json, gzip
import numpy as np
from scipy.spatial.transform import Rotation as R, Slerp
from copy import deepcopy
from PIL import Image
from hero_preview_pack import prune
ROOT=Path(__file__).resolve().parent.parent
SRC=ROOT/'assets/actors'; DEST=SRC/'player_v22'
tree=ast.parse((ROOT/'art/rigged_variants.py').read_text())
defs=[n for n in tree.body if isinstance(n,ast.FunctionDef) or isinstance(n,ast.Assign) and any(isinstance(x,ast.Name) and x.id in {'SIZES','CT'} for x in n.targets)]
exec(compile(ast.Module(defs,type_ignores=[]),'rigged_variants_utilities','exec'))
V=lambda a:np.asarray(a,float)
PI=math.pi; TAU=2*PI
def unit(a):
 a=V(a);return a/max(1e-10,np.linalg.norm(a))
def mix(a,b,t):return V(a)*(1-t)+V(b)*t
def _png(a):
 out=io.BytesIO()
 Image.fromarray(np.clip(a*255,0,255).astype(np.uint8),'RGB').save(out,format='PNG',optimize=True)
 return out.getvalue()
def texture_maps(name,base,kind,rough,metal):
 n=256; y,x=np.indices((n,n))
 r=np.random.default_rng(int(hashlib.sha256(name.encode()).hexdigest()[:8],16))
 grain=r.normal(0,1,(n,n));broad=np.zeros((n,n))
 for f in [4,12,32,64]:
  field=r.random((f,f));broad+=(field[(y*f//n)%f,(x*f//n)%f]-.5)*({4:.16,12:.11,32:.05,64:.024}[f])
 pat=1+broad+grain*.023;height=np.zeros((n,n));rg=np.zeros((n,n))
 if kind=='metal':
  # The forging has small hammered valleys, steel brush scratches and worn
  # high spots. Geometry remains the primary silhouette, not fake decals.
  pat+=.036*np.sin(x*.63+y*.11)+.018*np.sin(x*.09+y*.37)
  height=.014*broad+.0025*grain+.007*np.sin(x*.63+y*.11)
  rg+=.18*broad+.02*grain
  for k in range(110):
   a,b=r.integers(0,n,2);length=int(r.integers(3,29));xx=(a+np.arange(length))%n;yy=(b+np.arange(length)//5)%n
   strength=r.uniform(.08,.26);pat[yy,xx]+=strength;height[yy,xx]-=strength*.016;rg[yy,xx]-=.09
 elif kind in ('cloth','leather','skin'):
  if kind=='cloth':
   weave=np.sin(x*TAU/5)*np.cos(y*TAU/4);pat+=.065*weave+.032*np.sin(y*TAU/3)
   height=.009*weave+.004*np.sin(y*TAU/3)+.004*broad
  elif kind=='leather':
   grain_pattern=np.sin(x*.41+y*.21)*np.cos(y*.61-x*.17);pat+=.05*grain_pattern
   height=.008*grain_pattern+.004*broad+.0015*grain
  else:
   pat+=.025*np.sin(x*.23+y*.18)+.022*np.cos(y*.68-x*.35);height=.0025*grain+.006*broad
  rg+=.05*broad
 elif kind=='mail':
  row=y//10;xx=((x+row%2*6)%12)-6;yy=y%10-5
  d=np.sqrt((xx/5)**2+(yy/3.9)**2);ring=np.exp(-((d-1)/.23)**2)
  pat=.40+ring*.98+grain*.035+np.maximum(0,yy)*.016
  height=.036*ring+.002*broad;rg+=.13*(1-ring)
 elif kind=='wood':
  streak=np.sin(x*.13+.7*np.sin(y*.047))+.65*np.sin(x*.43+.3*np.sin(y*.024))
  pat+=.14*streak;height=.015*streak
 elif kind=='beard':
  strand=np.sin(x*.96+.5*np.sin(y*.08))+.4*np.sin(x*2.2+y*.04)
  pat+=.13*strand;height=.014*strand
 color=np.clip(pat[:,:,None]*np.array(base)[None,None,:],0,1)
 # Export normal in glTF tangent-space convention. Blended variation
 # remains subtle on the low poly silhouettes, sharpest on iron/mail.
 dy,dx=np.gradient(height);normal=np.stack([-dx*23,dy*23,np.ones_like(dx)],axis=-1);normal/=np.linalg.norm(normal,axis=-1,keepdims=True);normal=normal*.5+.5
 mr=np.ones((n,n,3));mr[:,:,1]=np.clip(rough+rg,.13,.99);mr[:,:,2]=np.clip(metal+.025*broad,0,1)
 return _png(color),_png(normal),_png(mr)
def material(j,b,name,color,kind,metal,rough):
 albedo,normal,mr=texture_maps(name,color,kind,rough,metal)
 tx=tex(j,b,albedo,name+' Albedo');nt=tex(j,b,normal,name+' Normal');mt=tex(j,b,mr,name+' RoughnessMetal')
 m={'name':name,'pbrMetallicRoughness':{'baseColorFactor':[1,1,1,1],'baseColorTexture':{'index':tx},'metallicFactor':1.,'roughnessFactor':1.,'metallicRoughnessTexture':{'index':mt}},'normalTexture':{'index':nt,'scale':.52 if kind=='metal' else (.83 if kind=='mail' else .36)},'doubleSided':False}
 j['materials'].append(m);return len(j['materials'])-1
def loft_axis(points, radii, n=16, ref=None, caps=True, ripple=0.):
 p=[V(v) for v in points];axis=unit(p[-1]-p[0]);ref=V(ref if ref is not None else ([0,0,1] if abs(axis[2])<.94 else [1,0,0]))
 u=unit(np.cross(axis,ref));w=unit(np.cross(axis,u))
 verts=[];faces=[]
 for k,(c,r) in enumerate(zip(p,radii)):
  a,b=(r,r) if isinstance(r,(int,float)) else r
  for i in range(n):
   t=i*TAU/n;f=1+ripple*math.sin(t*5+k*.53)
   verts.append(tuple(c+u*a*math.cos(t)*f+w*b*math.sin(t)*f))
 for k in range(len(p)-1):
  for i in range(n):
   t=(i+1)%n;faces.append((k*n+i,k*n+t,(k+1)*n+t,(k+1)*n+i))
 if caps:faces += [tuple(reversed(range(n))),tuple(range((len(p)-1)*n,len(p)*n))]
 return verts,faces
def armor_y(cx,cz,rings,n=20,keel=.0,fold=.0,caps=True):
 # rings: absolute y, half-width, depth, optional front/back center shift
 vs=[];fs=[]
 for k,row in enumerate(rings):
  y,rx,rz=row[:3];dz=row[3] if len(row)>3 else 0
  for i in range(n):
   a=i*TAU/n;s=math.sin(a);c=math.cos(a); dr=1+fold*(.55*math.cos(7*a+k*.11)+.45*math.sin(4*a-k*.3))
   front=max(0,-s);vs.append((cx+rx*c*dr,y,cz+dz+rz*s*dr-keel*front**7))
 for k in range(len(rings)-1):
  for i in range(n):
   t=(i+1)%n;fs.append((k*n+i,(k+1)*n+i,(k+1)*n+t,k*n+t))
 if caps:fs += [tuple(range(n)),tuple(reversed(range((len(rings)-1)*n,len(rings)*n)))]
 return vs,fs
def ellipsoid(c,sc,n=14,m=9):
 c=V(c);sc=V(sc);vs=[];fs=[]
 for j in range(m+1):
  lat=-PI/2+PI*j/m;r=math.cos(lat)
  for i in range(n):
   a=i*TAU/n;vs.append(tuple(c+sc*V([r*math.cos(a),math.sin(lat),r*math.sin(a)])))
 for j in range(m):
  for i in range(n):
   k=(i+1)%n;fs.append((j*n+i,(j+1)*n+i,(j+1)*n+k,j*n+k))
 return vs,fs
def beveled_shape(outline,center,u,v,normal,depth=.017,bevel=.008,roundness=.96,bow=0.):
 # outline CCW local x,y; face is forward along normal; gently convex with
 # perimeter bevel and sculpted dome, rather than plain extruded block.
 center,u,v,normal=V(center),unit(u),unit(v),unit(normal);n=len(outline)
 if sum(outline[i][0]*outline[(i+1)%n][1]-outline[(i+1)%n][0]*outline[i][1] for i in range(n))<0:outline=list(reversed(outline))
 mean=np.mean(outline,axis=0);vs=[];fs=[]
 for scale,z in [(1.,-depth*.5),(1.,depth*.5-bevel),(roundness,depth*.5)]:
  for q in outline:
   x,y=mean+(V(q)-mean)*scale;vs.append(tuple(center+u*x+v*y+normal*z))
 fi=len(vs);vs.append(tuple(center+u*mean[0]+v*mean[1]+normal*(depth*.5+bow)))
 fs.append(tuple(reversed(range(n))))
 for j in range(2):
  for i in range(n):
   k=(i+1)%n;fs.append((j*n+i,j*n+k,(j+1)*n+k,(j+1)*n+i))
 for i in range(n):fs.append((2*n+i,2*n+(i+1)%n,fi))
 return vs,fs
class Forge:
 def __init__(self,j,b,tag):
  self.j,self.b,self.tag=j,b,tag;self.G,_=globals_(j['nodes']);self.names={n.get('name'):i for i,n in enumerate(j['nodes'])}
  self.skin=j['skins'][0];self.invbind=read_accessor(j,b,self.skin['inverseBindMatrices']);self.mats={}
  self.batches={};self.cache={}
 def P(self,n):return self.G[self.names[n]][:3,3].copy()
 def mat(self,key,color,kind='metal',metal=.58,rough=.48):
  self.mats[key]=material(self.j,self.b,('Knight' if self.tag=='hero_rigged' else 'Dwarf')+' '+key,color,kind,metal,rough)
 def transform(self,weights):
  key=tuple((k,round(w,4)) for k,w in weights)
  if key not in self.cache:
   ids=[self.skin['joints'].index(self.names[k]) for k,w in weights]
   m=sum(w*self.G[self.names[k]]@self.invbind[i].reshape(4,4).T for (k,w),i in zip(weights,ids))
   im=np.linalg.inv(m);self.cache[key]=(im,np.linalg.inv(im[:3,:3]).T,ids,[w for k,w in weights])
  return self.cache[key]
 def add(self,bone,geometry,mat,smooth=True,node='ForgedHeroBody',weights=None,colors=None):
  verts,faces=geometry
  if not verts or not faces:return
  p=np.array(verts,float);tr=[]
  for f in faces:
   for i in range(1,len(f)-1):
    a,c,d=f[0],f[i],f[i+1];normal=np.cross(p[c]-p[a],p[d]-p[a])
    if np.linalg.norm(normal)>1e-10:tr.append((a,c,d,unit(normal)))
  no=np.zeros_like(p)
  if smooth:
   for a,c,d,n in tr:
    no[[a,c,d]]+=n
   no/=np.maximum(1e-9,np.linalg.norm(no,axis=1))[:,None]
  batch=self.batches.setdefault(node,{}).setdefault(self.mats[mat],{k:[] for k in ['p','n','uv','j','w','ix','c']})
  # Split only sharp edges; indexed smooth lofts keep vertex budget modest.
  mapping={}
  for a,c,d,n in tr:
   for q in (a,c,d):
    k=q if smooth else (q,tuple(np.round(n,4)))
    if k not in mapping:
     wgt=weights[q] if weights else [(bone,1.)]
     im,nt,joint,ww=self.transform(wgt)
     pos=(im@np.r_[p[q],1])[:3];normal=unit(nt@(no[q] if smooth else n))
     mapping[k]=len(batch['p']);batch['p'].append(pos);batch['n'].append(normal)
     # Genuine procedural UV in local material world coordinates; periodic textures.
     world=p[q];batch['uv'].append([world[0]*3.6+world[2]*2.1,world[1]*4.4+world[2]*.65])
     batch['j'].append(joint+[0]*(4-len(joint)));batch['w'].append(ww+[0.]*(4-len(ww)));batch['c'].append(colors[q] if colors is not None else [1.,1.,1.,1.])
    batch['ix'].append(mapping[k])
 def pipe(self,bone,a,b,rings,mat,node='ForgedHeroBody',n=14,smooth=True):
  self.add(bone,loft_axis([mix(a,b,t) for t,r in rings],[r for t,r in rings],n),mat,smooth,node)
 def shape(self,bone,outline,center,u,v,norm,mat,depth=.02,bevel=.005,bow=.005,node='ForgedHeroBody',smooth=False):
  self.add(bone,beveled_shape(outline,center,u,v,norm,depth,bevel,.94,bow),mat,smooth,node)
 def oval(self,bone,center,size,mat,node='ForgedHeroBody',n=12,m=8):self.add(bone,ellipsoid(center,size,n,m),mat,True,node)
 def commit(self):
  # Remove every old visual mesh, not rig, rest transforms or animation tracks.
  for index,node in enumerate(self.j['nodes']):
   if 'mesh'in node:
    node.pop('mesh');node.pop('skin',None)
    node['name']=f'RetiredV19Visual{index}'
  for name,parts in self.batches.items():
   prims=[]
   for m,p in parts.items():
    attrs={a:acc(self.j,self.b,p[k],typ,comp,34962) for a,k,typ,comp in [('POSITION','p','VEC3',5126),('NORMAL','n','VEC3',5126),('TEXCOORD_0','uv','VEC2',5126),('JOINTS_0','j','VEC4',5123),('WEIGHTS_0','w','VEC4',5126)]}
    if np.min(p['c'])<.9999:attrs['COLOR_0']=acc(self.j,self.b,p['c'],'VEC4',5126,34962)
    ix=acc(self.j,self.b,p['ix'],'SCALAR',5123 if len(p['p'])<65536 else 5125,34963)
    prims.append({'attributes':attrs,'indices':ix,'material':m,'mode':4})
   self.j['meshes'].append({'name':name,'primitives':prims})
   self.j['nodes'].append({'name':name,'mesh':len(self.j['meshes'])-1,'skin':0})
   self.j['nodes'][self.j['scenes'][0]['nodes'][0]]['children'].append(len(self.j['nodes'])-1)

def articulated_shell(a,b,rows,arc=105,keel=.009,n=16,thickness=.012,front=(0,0,-1)):
 """Curved plate with true bevel lips, open back for leather and hinge."""
 a,b=V(a),V(b);axis=unit(b-a);f=unit(V(front)-axis*np.dot(front,axis));u=unit(np.cross(axis,f))
 vs=[];fs=[];R=len(rows);N=n+1
 for inside in [False,True]:
  for t,rx,rz in rows:
   pos=mix(a,b,t)
   for i in range(N):
    angle=math.radians(arc)*(2*i/n-1)
    ww=max(.005,rx-(thickness if inside else 0));dd=max(.005,rz-(thickness if inside else 0))
    k=keel*max(0,math.cos(angle))**6
    vs.append(tuple(pos+u*(math.sin(angle)*ww)+f*(math.cos(angle)*dd+k)))
 stride=R*N
 for row in range(R-1):
  for i in range(n):
   v0=row*N+i;v1=v0+1;v2=v1+N;v3=v0+N
   # orient outside by dot with outward radial.
   m=(V(vs[v0])+V(vs[v1])+V(vs[v2]))/3.-mix(a,b,(rows[row][0]+rows[row+1][0])*.5)
   normal=np.cross(V(vs[v1])-V(vs[v0]),V(vs[v2])-V(vs[v0]))
   q=(v0,v1,v2,v3) if np.dot(m,normal)>0 else (v3,v2,v1,v0)
   fs.append(q);fs.append(tuple(stride+v for v in reversed(q)))
 for row in [0,R-1]:
  for i in range(n):
   a0=row*N+i;b0=a0+1;fs.append((a0,b0,b0+stride,a0+stride) if row==0 else (b0,a0,a0+stride,b0+stride))
 for i in [0,n]:
  for row in range(R-1):
   a0=row*N+i;b0=a0+N;fs.append((a0,b0,b0+stride,a0+stride) if i==0 else (b0,a0,a0+stride,b0+stride))
 return vs,fs
def shell_plate(F,bone,a,b,rows,mat='steel',front=(0,0,-1),arc=105,n=16,keel=.009,th=.012):
 steps=max(10,round(n*.75)) if F.tag=='dwarf' else n
 F.add(bone,articulated_shell(a,b,rows,arc,keel,steps,th,front),mat)
def stitch_line(F,bone,a,b,mat='trim',step=.024,r=.0025,node='ForgedHeroBody'):
 a,b=V(a),V(b);d=unit(b-a);n=max(1,int(np.linalg.norm(b-a)/step))
 for i in range(n):
  p=mix(a,b,(i+.2)/n);q=p+d*step*.45
  F.add(bone,loft_axis([p,q],[r,r],5),'trim' if mat=='trim' else mat,True,node)
def foot_mesh(center,fwd,side,stations,s,offset=0.):
 f=V(center);n=16;vs=[];fs=[]
 # stations in foot local longitudinal direction: radius changes with
 # actual toe, instep and heel anatomy. Flat underside in ground plane.
 for t,width,height,bottom in stations:
  for i in range(n):
   a=i*TAU/n;y=bottom+height*max(0.,math.sin(a))
   vs.append(tuple(f+fwd*t*s+side*(math.cos(a)*width*s)+V([0,y*s-f[1]+offset,0])))
 for k in range(len(stations)-1):
  for i in range(n):
   q=(i+1)%n;fs.append((k*n+i,k*n+q,(k+1)*n+q,(k+1)*n+i))
 fs+=[tuple(reversed(range(n))),tuple(range((len(stations)-1)*n,len(stations)*n))]
 return vs,fs
def trim_band(F,bone,a,b,t,r,mat='edge',n=14,th=.035):
 F.pipe(bone,a,b,[(t,r),(t+th,r)],mat,n=n)
def draw_body(F,dwarf):
 P=F.P; s=.755 if dwarf else 1.;bulk=1.19 if dwarf else 1.
 # adult body width mostly determined by bone positions; dwarf torso more massive.
 chest=P('Chest');hip=P('Hips');neck=P('Neck');head=P('Head')
 cx=chest[0];cz=chest[2]+.008*s
 # Quilted fabric + chain under the separate polished torso cuirass.
 F.add('Torso',armor_y(cx,cz,[(hip[1]-.04*s,.137*s*bulk,.096*s),(hip[1]+.08*s,.161*s*bulk,.105*s),(chest[1]-.055*s,.209*s*bulk,.130*s),(chest[1]+.095*s,.188*s*bulk,.113*s),(neck[1]-.025*s,.088*s,.075*s)],22,fold=.025),'mail')
 # Waist and layered abdominal lames move separately with abdomen.
 for k in range(3):
  y=hip[1]+(.05+k*.075)*s
  r=(.148+.011*k)*s*bulk
  F.add('Abdomen',armor_y(cx,cz,[(y-.012*s,r,.106*s),(y+.012*s,r+.007*s,.127*s),(y+.065*s,r+.016*s,.133*s)],22,keel=.018*s,caps=False),'steel')
  F.add('Abdomen',armor_y(cx,cz,[(y-.016*s,r+.003*s,.110*s),(y-.005*s,r+.006*s,.116*s)],22,keel=.018*s,caps=False),'edge')
 # Rounded breastplate tapered and curved over adult ribcage.
 rows=[(chest[1]-.235*s,.165*s*bulk,.119*s),(chest[1]-.19*s,.174*s*bulk,.127*s),(chest[1]-.06*s,.211*s*bulk,.147*s),(chest[1]+.035*s,.225*s*bulk,.142*s),(chest[1]+.098*s,.190*s*bulk,.117*s),(neck[1]-.014*s,.087*s*bulk,.075*s)]
 F.add('Chest',armor_y(cx,cz,rows,28,keel=.025*s),'steel')
 # Collar and reinforced edge seam, subtle engraved centerpiece.
 F.add('Chest',armor_y(cx,cz,[rows[-2],(neck[1]-.03*s,.103*s*bulk,.086*s)],28,keel=.012*s,caps=False),'edge')
 F.add('Neck',armor_y(neck[0],neck[2],[(neck[1]-.05*s,.073*s,.069*s),(head[1]+.01*s,.074*s,.073*s)],18,caps=False),'mail')
 # Fine forged breast ridge and curved reinforcement marks, no toy-like
 # detachable pectoral blocks: the sculpted cuirass is one continuous shell.
 fz=cz-.174*s
 for sign in [-1,1]:
  path=[(cx+sign*.172*s,chest[1]+.062*s,cz-.091*s),
        (cx+sign*.136*s,chest[1]+.025*s,cz-.130*s),
        (cx+sign*.077*s,chest[1]-.041*s,cz-.160*s),
        (cx+sign*.023*s,chest[1]-.066*s,fz)]
  F.add('Chest',loft_axis(path,[.006*s,.005*s,.004*s,.003*s],8),'edge')
 # narrow crest embossed on central chest, not glowing cartoon emblem.
 crest=[(0,.037),(.026,.012),(.015,-.034),(0,-.048),(-.015,-.034),(-.026,.012)]
 F.shape('Chest',[(x*s,y*s) for x,y in crest],(cx,chest[1]+.008*s,fz-.021*s),(-1,0,0),(0,1,0),(0,0,-1),'trim',.009*s,.002*s,.004*s)
 # thick defensive belt, buckle and leather pouch.
 by=hip[1]+.015*s
 F.add('Hips',armor_y(hip[0],hip[2],[(by-.095*s,.152*s*bulk,.106*s),(by-.045*s,.165*s*bulk,.113*s),(by+.034*s,.167*s*bulk,.112*s)],24,fold=.035),'mail')
 F.add('Hips',armor_y(hip[0],hip[2],[(by-.025*s,.165*s*bulk,.120*s),(by+.034*s,.177*s*bulk,.120*s)],24),'leather')
 F.shape('Hips',[(x*s,y*s) for x,y in [(-.038,-.025),(.038,-.025),(.045,.024),(-.045,.024)]],(hip[0],by,hip[2]-.13*s),(-1,0,0),(0,1,0),(0,0,-1),'trim',.017*s,.004*s,.004*s)
 F.shape('Hips',[(x*s,y*s) for x,y in [(-.023,-.014),(.023,-.014),(.027,.014),(-.027,.014)]],(hip[0],by,hip[2]-.143*s),(-1,0,0),(0,1,0),(0,0,-1),'leather',.005*s,.002*s)
 # Split fabric skirt, folds and actual overlying articulated tassets.
 for side,sgn in [('L',-1),('R',1)]:
  upper=P('UpperLeg.'+side);knee=P('LowerLeg.'+side);foot=P('Foot.'+side)
  thigh_radius=(.094 if not dwarf else .115)*s*bulk
  # Separate fitted textile thighs, shin guards and knee.
  F.pipe('UpperLeg.'+side,upper,knee,[(.02,(thigh_radius,.092*s*bulk)),(.30,(thigh_radius*1.12,.101*s*bulk)),(.70,(thigh_radius*.92,.083*s*bulk)),(1.05,(.067*s*bulk,.071*s*bulk))],'cloth')
  F.pipe('LowerLeg.'+side,knee,foot,[(0,(.068*s*bulk,.075*s)),(.27,(.082*s*bulk,.082*s)),(.69,(.065*s*bulk,.058*s)),(.98,(.051*s*bulk,.060*s))],'mail')
  # Leather skirt plate with fabric folds flowing around upper thigh.
  front=mix(upper,knee,.24)+V([sgn*.022*s,0,-.096*s])
  ux=unit(V([1,0,0]));uy=unit(upper-knee)
  un=unit(np.cross(-ux,uy))
  tasset=[(-.092,.075),(.092,.075),(.108,-.035),(.073,-.124),(-.065,-.119),(-.102,-.046)]
  if not dwarf:F.shape('UpperLeg.'+side,[(x*s*bulk,y*s) for x,y in tasset],front,-ux,uy,un,'leather',.020*s,.005*s,.018*s)
  # Overlapping curved thigh plates strapped around the adult thigh
  # instead of floating rectangular boxes on the cloth front.
  if not dwarf:
   for t in [.035,.17,.305]:
    rr=.111*s-(t*.016*s)
    shell_plate(F,'UpperLeg.'+side,upper,knee,[(t,rr*.86,rr*.82),(t+.03,rr,rr*.95),(t+.13,rr*.97,rr*.95),(t+.18,rr*.79,rr*.86)],front=(sgn*.33,0,-.94),arc=77,keel=.009*s,th=.008*s,n=15)
  else:
   for t in [.18,.55]:
    rr=.103*s*bulk
    trim_band(F,'UpperLeg.'+side,upper,knee,t,(rr,rr*.87),'leather',n=14,th=.055)
    pos=mix(upper,knee,t+.03)+V([sgn*rr,0,-.02*s])
    F.oval('UpperLeg.'+side,pos,(.008*s,.013*s,.014*s),'trim',n=10,m=6)
  # Anatomical poleyn: pointed forward knee shell, side hinge and visible
  # mail at the actual articulation. Avoid ball-like mechanical joints.
  kneea=mix(upper,knee,.88);kneeb=mix(knee,foot,.22)
  shell_plate(F,'LowerLeg.'+side,kneea,kneeb,[(.04,.063*s*bulk,.065*s),(.23,.085*s*bulk,.087*s),(.48,.090*s*bulk,.095*s),(.71,.071*s*bulk,.083*s),(.93,.056*s*bulk,.063*s)],front=(0,0,-1),arc=110,keel=.026*s,th=.013*s)
  # outer wing and visible dark mechanical hinge head
  wing_center=knee+V([sgn*.069*s*bulk,.005*s,-.026*s])
  F.shape('LowerLeg.'+side,[(x*s,y*s) for x,y in [(-.038,.032),(.022,.046),(.046,-.002),(.020,-.051),(-.035,-.031)]],wing_center,(0,0,sgn),(0,1,0),(-sgn,0,0),'edge',.017*s,.004*s,.013*s)
  F.oval('LowerLeg.'+side,knee+V([sgn*.089*s*bulk,0,-.024*s]),(.007*s,.011*s,.011*s),'trim',n=10,m=6)
  # Front greave has a central keel, narrow ankle, and an open leather rear.
  shell_plate(F,'LowerLeg.'+side,knee,foot,[(.15,.069*s*bulk,.076*s),(.22,.083*s*bulk,.083*s),(.46,.077*s*bulk,.072*s),(.73,.063*s*bulk,.057*s),(.91,.047*s*bulk,.056*s)],front=(0,0,-1),arc=109,keel=.014*s,th=.010*s)
  for t,r in [(.28,.078),(.75,.063)]:
   trim_band(F,'LowerLeg.'+side,knee,foot,t,(r*s*bulk,.069*s),'leather',th=.075)
   F.oval('LowerLeg.'+side,mix(knee,foot,t+.04)+V([sgn*r*s*bulk,0,.015*s]),(.010*s,.013*s,.012*s),'trim',n=10,m=6)
  # Foot boot anatomically tapered; layered flat sole, raised instep and
  # overlapping shell sabatons wrap toe instead of round clogs.
  f=foot;forward=unit([sgn*.17,0,-1]);right=unit(np.cross([0,1,0],forward))
  stations=[(-.065,.043,.051,.008),(-.045,.058,.092,.008),(.005,.065,.120,.008),(.052,.071,.091,.008),(.107,.073,.066,.008),(.158,.061,.047,.008),(.185,.030,.028,.008),(.192,.007,.012,.008)]
  F.add('Foot.'+side,foot_mesh(f,forward,right,stations,s),'leather')
  sole=[(q,w*1.015,.009,.003) for q,w,h,y in stations]
  F.add('Foot.'+side,foot_mesh(f,forward,right,sole,s),'shadow')
  for lo,hi,width,height in [(.018,.072,.062,.11),(.061,.118,.071,.084),(.105,.160,.066,.065),(.149,.188,.049,.048)]:
   q=f+forward*lo*s;q[1]=.012*s;r=f+forward*hi*s;r[1]=.012*s
   shell_plate(F,'Foot.'+side,q,r,[(0.,width*s*.94,height*s*.93),(.20,width*s,height*s),(.83,width*s*.91,height*s*.86),(1.,width*s*.80,height*s*.75)],front=(0,1,0),arc=93,keel=.004*s,th=.008*s,n=12)
  for sg in [-1,1]:
   ca=f+right*sg*.048*s+forward*(-.025*s);ca[1]=.092*s
   F.oval('Foot.'+side,ca,(.009*s,.013*s,.011*s),'trim',n=10,m=6)
  # Upper arms, shoulder pieces shaped over actual hinged limb.
  upper=P('UpperArm.'+side);elbow=P('LowerArm.'+side);wrist=P('Wrist.'+side)
  F.pipe('UpperArm.'+side,upper,elbow,[(-.30,(.055*s*bulk,.061*s)),(-.22,(.078*s*bulk,.079*s)),(-.02,(.085*s*bulk,.085*s)),(.26,(.090*s*bulk,.083*s)),(.78,(.068*s*bulk,.062*s)),(1.08,(.058*s*bulk,.054*s))],'mail')
  # Shoulder cap sculpted toward outer joint, with articulated lames ending
  # in narrow silver bevels and brown leather hinge strips.
  shoulder_radius=(.106 if side=='R' else .117)*s*bulk
  outside=unit([sgn*.82,.34,-.34])
  cap_center=upper+V([sgn*.040*s,.031*s,-.014*s])
  cap_u=unit([0,0,-1]);cap_v=unit([sgn*.89,-.45,0]);cap_n=unit(np.cross(cap_u,cap_v))
  F.shape('UpperArm.'+side,[(x*s*bulk,y*s) for x,y in [(-.064,-.065),(.065,-.061),(.094,-.009),(.069,.041),(0,.058),(-.078,.043)]],cap_center,cap_u,cap_v,cap_n,'steel',.026*s,.005*s,.022*s)
  for k in range(3):
   t=-.22+k*.25;rr=shoulder_radius*(1-.13*k)
   rows=[(t,(rr*.67),(rr*.70)),(t+.11,rr,rr*.96),(t+.26,rr*.94,rr*.92),(t+.39,rr*.74,rr*.78)]
   shell_plate(F,'UpperArm.'+side,upper,elbow,rows,front=outside,arc=114,keel=.014*s,th=.010*s,n=18)
   shell_plate(F,'UpperArm.'+side,upper,elbow,[(t+.30,rr*.88,rr*.88),(t+.35,rr*.81,rr*.84)],mat='edge',front=outside,arc=113,keel=.014*s,th=.009*s,n=18)
  ea=mix(upper,elbow,.85);eb=mix(elbow,wrist,.26)
  shell_plate(F,'LowerArm.'+side,ea,eb,[(.05,.044*s,.051*s),(.29,.065*s*bulk,.078*s),(.56,.068*s*bulk,.076*s),(.85,.045*s,.047*s)],front=outside,arc=108,keel=.013*s,th=.009*s,n=16)
  F.pipe('LowerArm.'+side,elbow,wrist,[(.03,(.055*s*bulk,.057*s)),(.25,(.067*s*bulk,.060*s)),(.67,(.053*s*bulk,.052*s)),(.96,(.042*s*bulk,.048*s))],'mail',n=14)
  shell_plate(F,'LowerArm.'+side,elbow,wrist,[(.11,.056*s*bulk,.061*s),(.22,.073*s*bulk,.077*s),(.55,.070*s*bulk,.067*s),(.83,.052*s*bulk,.054*s),(.95,.045*s*bulk,.046*s)],front=outside,arc=123,keel=.013*s,th=.009*s)
  trim_band(F,'LowerArm.'+side,elbow,wrist,.23,(.077*s*bulk,.073*s),'leather',n=16,th=.055)
  trim_band(F,'LowerArm.'+side,elbow,wrist,.84,(.050*s*bulk,.054*s),'leather',th=.06,n=16)
  # Hand palm is a real sculpted volume, with individually rigged fingers.
  second=np.mean([P(n+'2.'+side) for n in ['Index','Middle','Ring','Pinky']],axis=0)
  palm=mix(wrist,second,.53); palm_axis=unit(second-wrist)
  F.pipe('Wrist.'+side,wrist,second,[(0,(.039*s,.046*s)),(.22,(.044*s*bulk,.051*s)),(.70,(.046*s*bulk,.052*s)),(1.02,(.031*s*bulk,.043*s))],'leather')
  # Outer gauntlet plate hugging palm, no glove mitten block.
  F.oval('Wrist.'+side,palm+V([sgn*.023*s,0,0]),(.027*s,.054*s,.043*s),'steel',n=12,m=7)
  for idx,fn in enumerate(['Index','Middle','Ring','Pinky','Thumb']):
   seq=[P(fn+str(k)+'.'+side) for k in range(1,4)]
   endname=fn+'4.'+side
   if endname in F.names:seq.append(P(endname))
   else:seq.append(seq[-1]+unit(seq[-1]-seq[-2])*.024*s)
   if fn!='Thumb':seq[0]=mix(wrist,seq[1],.54)+V([0,0,(idx-1.5)*.005*s])
   radius=s*(.014 if fn in ['Index','Pinky'] else .016)
   for k in range(3):
    a,b=seq[k],seq[k+1];bone=fn+str(k+1)+'.'+side
    r=radius*(1-.14*k)
    if np.linalg.norm(b-a)<.004:continue
    F.pipe(bone,a,b,[(-.07,(r*.78,r*.9)),(.11,(r,r)),(.82,(r*.88,r*.87)),(1.08,(r*.63,r*.67))],'leather',n=8)
    if k<2:F.pipe(bone,a,b,[(.20,(r*1.02,r*1.02)),(.72,(r*1.0,r*.95))],'steel',n=8)
  # discrete leather belt utility satchel fixed on back of hip.
  if side=='L':F.oval('Hips',hip+V([-.15*s*bulk,-.035*s,.094*s]),(.068*s,.083*s,.045*s),'leather',n=12,m=8)

def cloth_forge(F,dwarf):
 P=F.P;s=.755 if dwarf else 1.;hip=P('Hips');chest=P('Chest')
 # Original split tabard/apron, shaped real fabric with longitudinal folds.
 # Upper edge pinned by the belt; lower corners follow the corresponding thigh.
 for side,sign in [('L',-1),('R',1)]:
  upper=P('UpperLeg.'+side);knee=P('LowerLeg.'+side)
  vs=[];fs=[];weights=[];n=14;rows=8
  for j in range(rows):
   t=j/(rows-1)
   y=hip[1]+.005*s-t*(.35 if dwarf else .39)*s
   x=hip[0]+sign*(.063*s+t*.027*s)
   z=hip[2]-(.135+.018*t)*s
   # At full length follow the original posed thigh (not a vertical square).
   z+=t*.62*(knee[2]-upper[2]);x+=t*.58*(knee[0]-upper[0])
   half=(.061+(.023 if dwarf else .012)*t)*s
   for k in range(n):
    q=k/(n-1)*2-1;fold=.009*s*math.sin(q*PI*2.5)+.004*s*math.sin(q*PI*4.1)
    yy=y+(.016*s*math.sin(k*1.9)+.008*s*q if j==rows-1 else 0.)
    vs.append((x+q*half,yy,z+fold*(.2+.8*t)))
    w=min(.84,max(0.,(t-.12)*.95))
    weights.append([('Hips',1-w),('UpperLeg.'+side,w)] if w>.001 else [('Hips',1.)])
  for j in range(rows-1):
   for k in range(n-1):
    a=j*n+k;fs.append((a,a+1,a+n+1,a+n))
  # Two fabric sides in actual GLTF, since skirt can be seen from behind.
  F.j['materials'][F.mats['leather' if dwarf else 'cloth']]['doubleSided']=True
  F.add('Hips',(vs,fs),'leather' if dwarf else 'cloth',True,weights=weights)
 # Short, weathered shoulder cloak on the Knight, swept to one side to clear
 # the diagonal stowed sword. Dwarf wears a rugged leather shoulder apron.
 if not dwarf:
  for seated,node in [(False,'ThickTatteredCloak'),(True,'CampfireFoldedCloak')]:
   vs=[];fs=[];weights=[];n=24;rows=14
   for j in range(rows):
    t=j/(rows-1);y=chest[1]+.078-t*(.60 if seated else .82)
    width=.16+.08*t
    for k in range(n):
     q=2*k/(n-1)-1; x=chest[0]+q*width-.035*t
     # Slightly curved shoulder drape, deep folds and ragged sewn edge.
     z=chest[2]+.172+.030*t+.024*math.cos(q*TAU*1.8)+.015*math.cos(q*TAU*3.1+j*.09)
     yy=y+(.045*math.sin(k*1.7)+.028*math.sin(k*.51) if j==rows-1 else .022*abs(q)*t)
     vs.append((x,yy,z))
     w=min(.78,max(0.,(t-.20)*1.18));weights.append([('Chest',1-w),('Torso',w)] if w>.001 else [('Chest',1.)])
   for j in range(rows-1):
    for k in range(n-1):
     a=j*n+k;fs.append((a,a+n,a+n+1,a+1))
   # Thin woven folds; two-sided woven fabric survives all camera angles.
   F.add('Chest',(vs,fs),'cloth',True,node,weights)
   for k in range(0,n-2,3):
    a=V(vs[k])+V([0,-.012,.004]);b=V(vs[k+2])+V([0,-.012,.004]);stitch_line(F,'Chest',a,b,'trim',.022,.0019,node)
  for sg in [-1,1]:F.oval('Chest',(chest[0]+sg*.144,chest[1]+.071,chest[2]-.106),(.020,.019,.012),'trim',n=12,m=6)

def rounded_outline(poly,rounds=2):
 pts=[V(p) for p in poly]
 for _ in range(rounds):
  new=[]
  for i,a in enumerate(pts):
   b=pts[(i+1)%len(pts)];new.extend([mix(a,b,.14),mix(a,b,.86)])
  pts=new
 return [tuple(p) for p in pts]
def dwarf_face(center):
 """Single continuous adult facial surface: forehead, cheekbones, nose
 bridge/tip, recessed eye sockets and chin built into the same anatomical
 loft. No separate toy spheres sitting on cheeks."""
 x,y,z=center;n=48
 rows=[(-.021,.048,.048),(-.005,.061,.059),(.012,.073,.064),(.025,.080,.069),(.039,.088,.073),(.052,.092,.075),(.064,.093,.076),(.076,.093,.078),(.089,.091,.078),(.103,.088,.075),(.116,.087,.074),(.133,.080,.069),(.152,.067,.061),(.173,.046,.053),(.183,.016,.019)]
 vs=[];fs=[]
 for yy,rx,rz in rows:
  for i in range(n):
   a=i*TAU/n;xx=rx*math.cos(a);q=math.sin(a);front=max(0.,-q)
   nose=.038*math.exp(-((yy-.066)/.021)**2)+.023*math.exp(-((yy-.095)/.038)**2)
   bulge=nose*math.exp(-(xx/.017)**2)*front**3
   cheek=.013*math.exp(-((abs(xx)-.051)/.022)**2-((yy-.047)/.022)**2)*front
   brow=.009*math.exp(-((abs(xx)-.043)/.026)**2-((yy-.111)/.013)**2)*front
   recess=.012*math.exp(-((abs(xx)-.043)/.022)**2-((yy-.088)/.010)**2)*front
   lip=.009*math.exp(-(xx/.038)**2-((yy-.025)/.009)**2)*front
   vs.append((x+xx,y+yy,z+rz*q-bulge-cheek-brow-lip+recess))
 for j in range(len(rows)-1):
  for i in range(n):
   q=(i+1)%n;fs.append((j*n+i,(j+1)*n+i,(j+1)*n+q,j*n+q))
 fs.extend([tuple(range(n)),tuple(reversed(range((len(rows)-1)*n,len(rows)*n)))])
 return vs,fs
def helmet_knight(F):
 h=F.P('Head');x,y,z=h
 # restrained bascinet: tapered face shell and shaped dome. 2.9-head-height
 # contour from neck to top; eye slit is a real shadow recess between plates.
 rings=[(y+.012,.078,.079),(y+.062,.100,.094),(y+.133,.117,.106),(y+.178,.119,.111),(y+.219,.108,.105),(y+.257,.087,.077),(y+.286,.055,.043,-.011),(y+.309,.015,.017,-.021)]
 F.add('Head',armor_y(x,z,rings,32,keel=.006),'steel')
 # visor lower curved jaw, projecting central ridge; complete face but no horns.
 face=[(-.089,.055),(-.108,.102),(-.106,.147),(-.079,.154),(0,.146),(.079,.154),(.106,.147),(.108,.102),(.089,.055),(.045,.026),(0,.017),(-.045,.026)]
 F.shape('Head',rounded_outline(face),(x,y,z-.112),(-1,0,0),(0,1,0),(0,0,-1),'steel',.036,.007,.033,smooth=True)
 # Visor central forged ridge and slightly pointed snout.
 F.shape('Head',rounded_outline([(-.019,.15),(.019,.15),(.031,.084),(0,.022),(-.031,.084)]),(x,y,z-.140),(-1,0,0),(0,1,0),(0,0,-1),'steel',.014,.004,.017,smooth=True)
 # recess behind narrow brow slit: a dark non-emissive narrow aperture.
 slit=[(-.101,.155),(-.078,.165),(0,.160),(.078,.165),(.101,.155),(.092,.144),(0,.148),(-.092,.144)]
 F.shape('Head',slit,(x,y,z-.137),(-1,0,0),(0,1,0),(0,0,-1),'shadow',.007,.001,.004)
 brow=[(-.112,.175),(-.10,.192),(-.055,.197),(0,.190),(.055,.197),(.10,.192),(.112,.175),(.088,.163),(0,.168),(-.088,.163)]
 F.shape('Head',rounded_outline(brow),(x,y,z-.119),(-1,0,0),(0,1,0),(0,0,-1),'steel',.022,.004,.014,smooth=True)
 F.add('Head',loft_axis([(x,y+.204,z-.110),(x,y+.252,z-.078),(x,y+.291,z-.038),(x,y+.305,z+.017)],[.006,.005,.004,.003],8),'edge')
 # rivets and breathing perforations: black recessed apertures on faceplate.
 for sign in [-1,1]:
  for i in range(4):
   F.oval('Head',(x+sign*(.023+.016*i),y+.088+.010*(i%2),z-.152),(.0045,.006,.003),'shadow',n=8,m=5)
  F.oval('Head',(x+sign*.110,y+.140,z-.071),(.009,.014,.010),'trim',n=10,m=6)
 # neck mail skirt meets the gorget rather than floating helmet.
 F.add('Neck',armor_y(x,z,[(y-.130,.156,.108),(y-.103,.140,.108),(y-.070,.112,.095),(y-.033,.106,.093),(y+.027,.102,.094)],28,caps=False),'mail')
 F.add('Neck',armor_y(x,z,[(y-.127,.159,.112),(y-.110,.147,.110),(y-.097,.130,.102)],28,caps=False),'steel')

def helmet_dwarf(F):
 h=F.P('Head');x,y,z=h;s=.78
 # Actual adult anatomy retopologized from Blender Studio CC0 base meshes.
 # The local license/source is documented in art/story_npc_v22/LICENSE.md.
 # Retarget shape only, not skeleton, animation or attachment transforms.
 raw=json.loads(gzip.decompress((ROOT/'art/dwarf_adult_head_v22.json.gz').read_bytes()))
 source=list(raw.values())
 top=y+.180;sx=.95;sy=.80;sz=.80
 def transform(a):
  a=np.array(a,float);v=a.copy()
  v[:,0]=x+(a[:,0]-1.4627)*sx
  v[:,1]=top-(.88030738-a[:,2])*sy
  v[:,2]=z+(a[:,1]+.062)*sz
  return v
 v=transform(source[0]['v']);f=np.array(source[0]['f'])[:,::-1]
 n=np.zeros_like(v);nor=np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]])
 for k in range(3):np.add.at(n,f[:,k],nor)
 n/=np.maximum(1e-8,np.linalg.norm(n,axis=1)[:,None])
 eyes=[transform(a['v']) for a in source[1:3]];iris=[transform(a['v']) for a in source[3:5]]
 eyec=[a.mean(0) for a in eyes];eye_y=float(np.mean([a[1] for a in eyec]))
 # Natural face variation painted as vertex color on the existing real
 # skin mesh: lips, cheek flush, brow and tired eye sockets.
 colors=np.ones((len(v),4))
 xx=v[:,0]-x;yy=v[:,1]-eye_y;front=np.clip((z-v[:,2]-.010)/.065,0,1)
 lip=np.exp(-((yy+.047)/.006)**2-(xx/.028)**4)*front
 cheek=np.exp(-((np.abs(xx)-.048)/.022)**2-((yy+.025)/.030)**2)*front
 under=np.exp(-((np.abs(xx)-.031)/.020)**2-((yy+.009)/.011)**2)*front
 colors[:,:3]*=1-lip[:,None]*np.array([.08,.29,.22])
 colors[:,:3]*=1-cheek[:,None]*np.array([.012,.105,.09])
 colors[:,:3]*=1-under[:,None]*np.array([.11,.15,.10])
 colors[:,:3]*=(.97+.025*np.sin(v[:,0]*95+v[:,1]*49)+.015*np.sin(v[:,2]*141-v[:,1]*76))[:,None]
 F.add('Head',(v.tolist(),f.tolist()),'skin',True,colors=np.clip(colors,.3,1.))
 # Actual sculpted inset eye sockets, sclera and iris geometry with real depth;
 # the brow shadow and eyelids are part of the adult head itself.
 for i in range(2):
  ef=np.array(source[1+i]['f'])[:,::-1];F.add('Head',(eyes[i].tolist(),ef.tolist()),'ivory')
  rf=np.array(source[3+i]['f'])[:,::-1]
  # The base mesh's iris originally lies beneath the transparent corneal
  # bulge; the portable opaque mobile sclera needs iris moved onto it.
  iris[i][:,2]+=float(eyes[i][:,2].min()-iris[i][:,2].min())-.00135
  F.add('Head',(iris[i].tolist(),rf.tolist()),'leather')
  center=iris[i].mean(0);depth=float(iris[i][:,2].min())-.00065
  rr=.0024
  pupil=[(rr*math.cos(a*TAU/16),rr*math.sin(a*TAU/16)) for a in range(16)]
  F.shape('Head',pupil,(center[0],center[1],depth),(-1,0,0),(0,1,0),(0,0,-1),'shadow',.0008,.0002,.0004,smooth=True)
 # Narrow brow follows exact forehead geometry, avoiding separate round disks.
 for sign in [-1,1]:
  points=[]
  for t in np.linspace(0,1,9):
   px=x+sign*(.017+.039*t);py=eye_y+.014+.004*math.sin(PI*t)-.003*t
   ds=((v[:,0]-px)/.02)**2+((v[:,1]-py)/.014)**2
   q=np.argsort(ds)[:7];pz=float(np.min(v[q,2]))-.001
   points.append((px,py,pz))
  F.add('Head',loft_axis(points,[.0017+.0015*math.sin(PI*i/8.) for i in range(9)],8),'beard')
 # Shaped beard base follows the authentic jaw surface, with real lower
 # face and lip geometry retained behind it. Overlaid wavy locks add depth.
 mask=(yy<-.052)&(yy>-.115)&(abs(xx)<.078)&(v[:,2]<z-.009)
 mask &=~((abs(xx)<.027)&(yy>-.065))
 bf=f[np.all(mask[f],axis=1)]
 if len(bf):
  ids=np.unique(bf);remap=np.full(len(v),-1,dtype=int);remap[ids]=np.arange(len(ids))
  F.add('Head',((v[ids]+n[ids]*.005).tolist(),remap[bf].tolist()),'beard')
 # Dwarf beard is a continuous flowing mass following jaw geometry; the
 # thinner curved locks emerge from its lower edge, not isolated flat strips.
 F.add('Head',armor_y(x,z-.063,[(y-.067,.022,.016),(y-.049,.044,.027),(y-.023,.067,.039),(y+.008,.073,.047),(y+.033,.069,.037),(y+.044,.046,.025)],28,keel=.006,fold=.09),'beard')
 for i in range(19):
  xx=(i-9)/9;length=.058+.023*(1-abs(xx))+.013*math.sin(i*1.91)
  start=V([x+xx*.067,y+.035-.011*abs(xx),z-.087+.008*math.cos(i*2.1)])
  points=[]
  for j in range(5):
   t=j/4.
   points.append(start+V([xx*.017*t+.006*math.sin(i*1.8+t*3.6)*t,-length*t,-.024*math.sin(PI*t*.9)+.007*math.sin(i*.7+t*5)*t]))
  radius=.0085+.002*math.sin(i*.91)**2
  F.add('Head',loft_axis(points,[radius*(1-.78*(j/4.)**1.8) for j in range(5)],8,ripple=.12),'beard' if i%5 else 'beard_light')
 for sign in [-1,1]:
  start=(x+sign*.008,y+.050,z-.092);end=(x+sign*.059,y+.034,z-.079)
  for k in range(5):
   a=V(start)+V([0,-k*.003,-k*.002]);b=V(end)+V([0,-k*.004,k*.002]);F.add('Head',loft_axis([a,mix(a,b,.55)+V([0,-.005,-.004]),b],[.0045,.006,.0018],8),'beard_light' if k==2 else 'beard')
 # Iron kettle helmet, practical nasal and cheek armor.
 F.add('Head',armor_y(x,z,[(y+.112,.098,.096),(y+.132,.109,.105),(y+.191,.103,.099),(y+.224,.078,.073),(y+.241,.032,.032)],28,keel=.006),'steel')
 F.add('Head',armor_y(x,z,[(y+.113,.129,.116),(y+.122,.132,.117),(y+.137,.119,.108)],30,caps=False),'trim')
 F.shape('Head',[(-.014,.005),(.014,.005),(.016,.125),(-.016,.125)],(x,y,z-.101),(-1,0,0),(0,1,0),(0,0,-1),'steel',.011,.003,.012)
 for sg in [-1,1]:
  F.shape('Head',[(-.039,-.035),(.033,-.025),(.034,.060),(-.043,.058)],(x+sg*.091,y+.063,z-.012),(0,0,sg),(0,1,0),(-sg,0,0),'steel',.018,.004,.01)
  F.oval('Head',(x+sg*.118,y+.118,z-.017),(.006,.009,.008),'edge',n=10,m=6)

def sword(F,node,bone,grip,d,stowed=False):
 d=unit(d);g=V(grip);u=unit(np.cross(d,[0,0,1] if abs(d[2])<.91 else [0,1,0]));v=unit(np.cross(u,d))
 # Grip, guard, hilt; lengths chosen to read as 1m longsword at 1.82m tall.
 F.add(bone,loft_axis([g-d*.115,g-d*.095,g+d*.085,g+d*.104],[.024,.022,.019,.025],12),'leather',True,node)
 for t in np.linspace(-.09,.08,7):
  F.add(bone,loft_axis([g+d*t,g+d*(t+.007)],[.024,.024],12),'trim',True,node)
 F.add(bone,loft_axis([g-d*.145,g-d*.127,g-d*.109],[.021,.033,.025],12),'edge',True,node)
 F.shape(bone,[(-.108,-.015),(-.077,-.026),(-.044,-.013),(.044,-.013),(.077,-.026),(.108,-.015),(.103,.015),(.043,.022),(-.043,.022),(-.103,.015)],g+d*.118,u,d,v,'steel',.024,.006,.004,node)
 # 2D tapered blade and diamond cross section. Scabbard has visible leather
 # throat and chape; blade is not pointed up through the character.
 length=.80
 stages=[(.132,.038,.008),(.18,.040,.009),(.49,.034,.008),(.81,.026,.006),(.94,.001,.002)] if not stowed else [(.13,.043,.018),(.18,.043,.019),(.49,.037,.017),(.82,.030,.014),(.94,.004,.008)]
 vs=[];fs=[]
 for t,w,depth in stages:
  c=g+d*t
  vs.extend([tuple(c-u*w),tuple(c+v*depth),tuple(c+u*w),tuple(c-v*depth)])
 for k in range(len(stages)-1):
  for i in range(4):
   j=(i+1)%4;fs.append((k*4+i,k*4+j,(k+1)*4+j,(k+1)*4+i))
 fs.extend([tuple(reversed(range(4))),tuple(range((len(stages)-1)*4,len(stages)*4))])
 F.add(bone,(vs,fs),'leather' if stowed else 'edge',False,node)
 # steel central fuller / scabbard throat bands.
 for t in ([.16,.46,.84] if stowed else []):
  F.shape(bone,[(-.04,-.014),(.04,-.014),(.036,.015),(-.036,.015)],g+d*t,u,d,v,'trim',.044,.004,.002,node)

def shield(F):
 a=F.P('LowerArm.L');b=F.P('Wrist.L');c=mix(a,b,.49)+V([-.05,0,-.12])
 norm=unit([-.48,0,-.88]);u=unit(np.cross([0,1,0],norm));v=V([0,1,0])
 outline=[(-.205,.250),(-.100,.281),(.100,.281),(.205,.250),(.193,.071),(.15,-.11),(.085,-.23),(0,-.29),(-.085,-.23),(-.15,-.11),(-.193,.071)]
 F.shape('LowerArm.L',outline,c,u,v,norm,'steel',.045,.012,.046,'KnightHeaterShield')
 # leather-backed wooden shield with modest forged rim.
 F.shape('LowerArm.L',[(x*.88,y*.91) for x,y in outline],c+norm*.025,u,v,norm,'cloth',.013,.004,.035,'KnightHeaterShield')
 crest=[(0,.102),(.019,.034),(.064,.02),(.022,-.012),(0,-.108),(-.022,-.012),(-.064,.02),(-.019,.034)]
 F.shape('LowerArm.L',crest,c+norm*.067,u,v,norm,'edge',.011,.003,.008,'KnightHeaterShield')
 for i,(x,y) in enumerate(outline):
  F.oval('LowerArm.L',c+u*x*.92+v*y*.92+norm*.024,(.007,.007,.007),'trim','KnightHeaterShield',n=8,m=5)
  a=c+u*x*.81+v*y*.85+norm*.045;xx,yy=outline[(i+1)%len(outline)];b=c+u*xx*.81+v*yy*.85+norm*.045
  stitch_line(F,'LowerArm.L',a,b,'trim',.029,.002,'KnightHeaterShield')

def axe(F):
 bone='Wrist.R';node='StoneforgeWarhammer';w=F.P(bone);second=np.mean([F.P(i+'2.R') for i in ['Index','Middle','Ring','Pinky']],axis=0)
 g=mix(w,second,.5);d=unit([.88867852,.32792605,-.32049179]);u=unit(V([0,1,0])-d*d[1]);v=unit(np.cross(u,d))
 c=g+d*.39
 # Practical ash handle with leather-gripped lower portion.
 F.add(bone,loft_axis([g-d*.22,g-d*.13,g,g+d*.34,g+d*.51],[.020,.023,.021,.019,.019],12),'wood',True,node)
 F.add(bone,loft_axis([g-d*.14,g-d*.10,g+d*.09,g+d*.12],[.023,.027,.025,.023],12),'leather',True,node)
 F.add(bone,loft_axis([g-d*.24,g-d*.22,g-d*.20],[.017,.026,.021],12),'edge',True,node)
 F.add(bone,loft_axis([c-d*.065,c-d*.052,c+d*.077,c+d*.09],[.040,.044,.044,.037],12),'steel',True,node)
 # Distinct broad, convex single cutting blade, sharply tapered bevel.
 # Local +u is outward cutting side. Back side short forged poll.
 poly=[(-.044,-.059),(.03,-.072),(.079,-.105),(.119,-.135),(.151,-.151),(.177,-.131),(.198,-.096),(.211,-.052),(.216,-.007),(.214,.041),(.203,.088),(.180,.125),(.150,.146),(.119,.130),(.079,.103),(.03,.069),(-.044,.057)]
 F.shape(bone,poly,c,u,d,v,'steel',.045,.009,.007,node)
 edge=[(.151,-.151),(.177,-.131),(.198,-.096),(.211,-.052),(.216,-.007),(.214,.041),(.203,.088),(.180,.125),(.150,.146),(.147,.119),(.166,.102),(.180,.072),(.188,.038),(.190,-.007),(.183,-.047),(.171,-.083),(.154,-.112)]
 F.shape(bone,edge,c+v*.010,u,d,v,'edge',.021,.007,.001,node)
 F.shape(bone,[(-x,y) for x,y in edge],c-v*.010,-u,d,-v,'edge',.021,.007,.001,node)
 # Actual narrow poll, not symmetric hammer.
 poll=[(-.037,-.045),(-.091,-.032),(-.094,.039),(-.04,.052)]
 F.shape(bone,poll,c,u,d,v,'steel',.047,.007,.005,node)
def compact(j,b,dest,preview=False):
 # Preserve all 26 animations in the playable asset (idle-only preview).
 temp=dest.with_suffix('.temp.glb');glb_write(temp,j,b)
 if preview:prune(temp,dest)
 else:
  # compact all referenced mesh/accessor data without changing node or joint indices
  j0,b0=glb_read(temp)
  used=sorted({n['mesh'] for n in j0['nodes'] if 'mesh'in n});remap={k:i for i,k in enumerate(used)}
  j0['meshes']=[j0['meshes'][k] for k in used]
  for n in j0['nodes']:
   if 'mesh'in n:n['mesh']=remap[n['mesh']]
  usedmat=sorted({p['material'] for m in j0['meshes'] for p in m['primitives']});rm={k:i for i,k in enumerate(usedmat)}
  j0['materials']=[j0['materials'][k] for k in usedmat]
  for m in j0['meshes']:
   for p in m['primitives']:p['material']=rm[p['material']]
  trefs=[]
  for m in j0['materials']:
   for k in ['baseColorTexture','metallicRoughnessTexture']:
    if k in m['pbrMetallicRoughness']:trefs.append(m['pbrMetallicRoughness'][k])
   if 'normalTexture' in m:trefs.append(m['normalTexture'])
  usedt=sorted({q['index'] for q in trefs});rt={k:i for i,k in enumerate(usedt)};j0['textures']=[j0['textures'][k] for k in usedt]
  for q in trefs:q['index']=rt[q['index']]
  usedi=sorted({t['source'] for t in j0['textures']});ri={k:i for i,k in enumerate(usedi)};j0['images']=[j0['images'][k] for k in usedi]
  for t in j0['textures']:t['source']=ri[t['source']]
  refs=[]
  for m in j0['meshes']:
   for p in m['primitives']:refs += [(p['attributes'],k) for k in p['attributes']]+[(p,'indices')]
  for sk in j0['skins']:refs.append((sk,'inverseBindMatrices'))
  for a in j0['animations']:
   for samp in a['samplers']:refs += [(samp,'input'),(samp,'output')]
  u=sorted({o[k] for o,k in refs});re={k:i for i,k in enumerate(u)};j0['accessors']=[j0['accessors'][k] for k in u]
  for o,k in refs:o[k]=re[o[k]]
  refs=[(a,'bufferView') for a in j0['accessors'] if 'bufferView'in a]+[(a,'bufferView') for a in j0['images'] if 'bufferView'in a]
  u=sorted({o[k] for o,k in refs});re={k:i for i,k in enumerate(u)};new=bytearray();views=[]
  for k in u:
   v=j0['bufferViews'][k].copy();a=v.get('byteOffset',0);l=v['byteLength'];align(new);v['byteOffset']=len(new);new.extend(b0[a:a+l]);views.append(v)
  for o,k in refs:o[k]=re[o[k]]
  j0['bufferViews']=views;glb_write(dest,j0,new)
 temp.unlink()
def preview_pose(path):
 # Preview only: hold the same weapon in a readable relaxed presentation pose.
 # Gameplay rig & clips remain byte-for-byte original. This modifies only the
 # preview idle wrist track, no hidden alternate mesh or changed weapon.
 j,b=glb_read(path);G,pa=globals_(j['nodes']);N={x.get('name'):i for i,x in enumerate(j['nodes'])}
 w=N['Wrist.R'];source=unit(G[N['Index2.R']][:3,3]-G[N['Pinky2.R']][:3,3])
 a=j['animations'][0];tracks={}
 for ch in a['channels']:
  samp=a['samplers'][ch['sampler']];ts=read_accessor(j,b,samp['input']).ravel();vs=read_accessor(j,b,samp['output'])
  tracks[(ch['target']['node'],ch['target']['path'])]=(samp,ts,vs)
 if (w,'rotation') in tracks:
  samp,ts,vs=tracks[w,'rotation']
 else:
  ts=np.linspace(0,max(t[-1] for q,t,v in tracks.values()),31,dtype=np.float32);samp=None
 out=[]
 for tick in ts:
  ns=deepcopy(j['nodes'])
  for (i,k),(sam,t,v) in tracks.items():
   tt=min(t[-1],max(t[0],tick))
   if k=='rotation':
    val=Slerp(t,R.from_quat(v))(tt).as_quat() if len(t)>1 else v[0]
   else:val=[np.interp(tt,t,v[:,z]) for z in range(v.shape[1])]
   ns[i][k]=list(val)
  H,_=globals_(ns)
  current=unit(H[w][:3,:3]@np.linalg.inv(G[w][:3,:3])@source)
  target=unit([.76,.28,-.59])
  wanted=qalign(current,target)@rotunit(H[w]);local=rotunit(H[pa[w]]).T@wanted
  q=R.from_matrix(local).as_quat()
  if out and np.dot(out[-1],q)<0:q=-q
  out.append(q)
 # Replace accessor payload in-place, preserving compact preview resources.
 if samp is None:
  a['samplers'].append({'input':acc(j,b,ts,'SCALAR'),'output':acc(j,b,out,'VEC4'),'interpolation':'LINEAR'})
  a['channels'].append({'sampler':len(a['samplers'])-1,'target':{'node':w,'path':'rotation'}})
 else:
  old=j['accessors'][samp['output']];v=j['bufferViews'][old['bufferView']];array=np.ndarray((old['count'],4),dtype='<f4',buffer=b,offset=v.get('byteOffset',0)+old.get('byteOffset',0),strides=(v.get('byteStride',16),4));array[:]=out
 glb_write(path,j,b)
def build(tag):
 dwarf=tag=='dwarf';j,b=glb_read(SRC/(tag+'.glb'));F=Forge(j,b,tag)
 F.mat('steel',(.22,.25,.28) if not dwarf else (.29,.265,.215),'metal',.62,.53)
 F.mat('edge',(.40,.42,.42) if not dwarf else (.43,.39,.29),'metal',.67,.45)
 F.mat('trim',(.38,.30,.18) if not dwarf else (.46,.33,.16),'metal',.54,.62)
 F.mat('mail',(.22,.23,.225),'mail',.44,.64)
 F.mat('leather',(.16,.095,.062) if not dwarf else (.25,.15,.092),'leather',.02,.88)
 F.mat('cloth',(.25,.093,.075) if not dwarf else (.20,.21,.12),'cloth',.0,.94)
 F.mat('shadow',(.025,.027,.026),'cloth',.0,.9)
 if dwarf:
  F.mat('skin',(.47,.32,.22),'skin',0,.85);F.mat('ivory',(.62,.57,.50),'skin',0,.42)
  F.mat('beard',(.17,.091,.046),'beard',0,.93);F.mat('beard_light',(.32,.194,.106),'beard',0,.93);F.mat('wood',(.24,.13,.068),'wood',0,.86)
 draw_body(F,dwarf)
 cloth_forge(F,dwarf)
 if dwarf:helmet_dwarf(F);axe(F)
 else:
  helmet_knight(F);shield(F)
  w=F.P('Wrist.R');s2=np.mean([F.P(n+'2.R') for n in ['Index','Middle','Ring','Pinky']],axis=0);g=mix(w,s2,.5)
  sword(F,'Sword','Wrist.R',g,F.P('Index2.R')-F.P('Pinky2.R'))
  grip=V([-.30,1.52,.17]);tip=V([.27,.72,.20]);sword(F,'SheathedSword','Chest',grip,tip-grip,True)
 F.commit()
 DEST.mkdir(exist_ok=True);(DEST/'previews').mkdir(exist_ok=True)
 out=DEST/(tag+'.glb');compact(j,b,out);prev=DEST/'previews'/(tag+'.glb');prune(out,prev)
 if not dwarf:preview_pose(prev)
 source,_=glb_read(out);tri=sum(source['accessors'][p['indices']]['count']//3 for m in source['meshes'] for p in m['primitives']);draws=sum(len(m['primitives']) for m in source['meshes'])
 print(tag,'written',out.stat().st_size,'triangles',tri,'draw primitives',draws,'clips',len(source['animations']))
if __name__=='__main__':
 for tag in ['hero_rigged','dwarf']:build(tag)
