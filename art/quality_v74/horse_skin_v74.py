"""CC-BY 3.0 b2przemo horse coat geometry, original source 76528 Horse.
Decimated and anatomically aligned to the existing 50-bind player rig.
Existing mane, tail, eyes, tack and animation drivers unchanged.
"""
from pathlib import Path
import sys,json,collections
import numpy as np
from scipy.interpolate import RBFInterpolator
from scipy.spatial import cKDTree
from scipy.sparse import coo_matrix
from PIL import Image
import io
base=Path(__file__).resolve().parent
project=Path(sys.argv[1])
sys.path.insert(0,str(project/'art'))
import hero_wanderer_polish_v22 as u
from hero_face_polish_v22 import compact_full_hero
from monster_shape_rework_v22 import matrix_for_skin,skin_matrices,unit
geo=np.load(base/'horse_geometry.npz')
# World coordinates with forward -Z from source Blender's -Y.
v=geo['v'][:,[0,2,1]].copy();f=geo['f'][:,[0,2,1]].copy()
# Align central, foot/head and saddle contact landmarks in sagittal plane.
src=np.array([
 [0,-.415],[.25,-.36],[.49,-.40],[.68,-.43],[.95,-.47],[1.25,-.59],[1.49,-.55],
 [0,.593],[.25,.68],[.47,.72],[.75,.64],[.94,.56],[1.16,.67],[1.41,.58],
 [1.38,0.02],[1.41,-.25],[.83,-.02],[1.05,0.10],
 [1.45,-.75],[1.67,-.93],[1.72,-1.06],[1.60,-1.15],[1.35,-1.28],[1.40,-1.32],
 [1.88,-1.08],[1.76,-1.00],[1.16,.93],
])
dst=np.array([
 [0,-.65],[.31,-.63],[.537,-.635],[.78,-.61],[1.08,-.58],[1.40,-.61],[1.67,-.60],
 [0,.779],[.31,.83],[.603,.835],[.90,.58],[1.03,.43],[1.34,.62],[1.59,.56],
 [1.51,.02],[1.57,-.26],[.94,-.02],[1.17,.10],
 [1.66,-.80],[1.90,-1.03],[1.99,-1.14],[1.88,-1.32],[1.60,-1.51],[1.66,-1.56],
 [2.16,-1.16],[2.02,-1.11],[1.28,.91],
])
warp=RBFInterpolator(src,dst, kernel='thin_plate_spline',smoothing=.0005)
w=v.copy();w[:,1:]=warp(v[:,1:])
# Preserve real ground contact exactly; broaden hoof spacing naturally, body remains.
# Below the knee, use a local joint-axis fit rather than free-form RBF.
# This preserves each hoof section and straight cannon bone geometry in the real gait.
for front in [True,False]:
 mask=(v[:,2]<-.1) if front else (v[:,2]>=-.1)
 h=v[:,1]
 sy=np.array([-.02,0.,.25,.49,.68,.94]) if front else np.array([-.02,0.,.25,.47,.68,.94])
 ty=np.array([0.,.016,.31,.537,.78,1.08]) if front else np.array([0.,.016,.31,.603,.85,1.03])
 sz=np.array([-.415,-.415,-.36,-.40,-.43,-.47]) if front else np.array([.593,.593,.68,.72,.65,.56])
 tz=np.array([-.65,-.65,-.64,-.636,-.625,-.613]) if front else np.array([.779,.779,.83,.835,.58,.43])
 blend=np.clip((.80-h)/.20,0,1)*mask;blend=blend*blend*(3-2*blend)
 hy=np.interp(h,sy,ty);cz=np.interp(h,sy,sz);tzv=np.interp(h,sy,tz)+(v[:,2]-cz)*.87
 w[:,1]=w[:,1]*(1-blend)+hy*blend
 w[:,2]=w[:,2]*(1-blend)+tzv*blend
w[:,1]-=min(0.,w[:,1].min())
w[:,0]*=1.07+.07*np.clip((.9-v[:,1])/.9,0,1)
# Native variant original.
path=project/'assets/actors/player_v37/knight_warhorse.glb'
j,b=u.glb_read(path);G,_=u.globals_(j['nodes']);node=next(n for n in j['nodes'] if n.get('name')=='Horse')
mesh=j['meshes'][node['mesh']];skin=node['skin']
replace={'horse_rigged_main','horse_rigged_main_dark','horse_rigged_main_light','horse_rigged_muzzle','horse_rigged_hooves'}
old=[];materials={};keep=[]
for pr in mesh['primitives']:
 name=j['materials'][pr['material']]['name'];materials[name]=pr['material']
 if name not in replace:keep.append(pr);continue
 a=pr['attributes'];vv=u.read_accessor(j,b,a['POSITION']);sm=skin_matrices(j,b,skin,G,a)
 xyz=(sm@np.c_[vv,np.ones(len(vv))][:,:,None])[:,:3,0]
 old.append((xyz,u.read_accessor(j,b,a['JOINTS_0']),u.read_accessor(j,b,a['WEIGHTS_0'])))
oldv=np.concatenate([x[0] for x in old]);oj=np.concatenate([x[1] for x in old]);ow=np.concatenate([x[2] for x in old])
# Deduplicate seam positions before nearest blending, avoid redundant weights.
_,ids=np.unique(np.round(oldv,5),axis=0,return_index=True);oldv=oldv[ids];oj=oj[ids];ow=ow[ids]
kdt=cKDTree(oldv);dd,ii=kdt.query(w,k=8)
dense=np.zeros((len(w),50))
for k in range(8):
 factor=1./np.maximum(dd[:,k],.018)**2
 for bidx in range(4):np.add.at(dense,(np.arange(len(w)),oj[ii[:,k],bidx]),factor*ow[ii[:,k],bidx])
dense/=dense.sum(1,keepdims=True)
# Anatomical topology smoothing for neighboring vertices on the actual coat, NOT across legs.
edges=np.concatenate([f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]]);edges=np.unique(np.sort(edges,axis=1),axis=0)
rr=np.r_[edges[:,0],edges[:,1]];cc=np.r_[edges[:,1],edges[:,0]];A=coo_matrix((np.ones(len(rr)),(rr,cc)),shape=(len(w),len(w))).tocsr();deg=np.asarray(A.sum(1)).ravel()
for _ in range(2):dense=dense*.68+(A@dense)/np.maximum(1,deg[:,None])*.32
# Never transfer a leg to the opposite side.
for i,nidx in enumerate(j['skins'][skin]['joints']):
 name=j['nodes'][nidx]['name']
 if name.endswith('.L') and any(q in name for q in ['Leg','FF','Shoulder']):dense[(w[:,0]>.035)&(w[:,1]<1.15),i]=0
 if name.endswith('.R') and any(q in name for q in ['Leg','FF','Shoulder']):dense[(w[:,0]<-.035)&(w[:,1]<1.15),i]=0
jj=np.argsort(dense,axis=1)[:,-4:][:,::-1].astype(np.uint16);ww=np.take_along_axis(dense,jj,axis=1);ww/=ww.sum(1,keepdims=True)
assert np.isfinite(ww).all()
# Minimize visible edge stretch under the exact ORIGINAL native imported
# Idle, Walk, Gallop and Gallop_Jump poses. Four weights stay on their
# source-selected bind joints, no synthetic pose or new rig.
from scipy.optimize import minimize
data=json.loads((base/'native_horse_poses.json').read_text())
names=[j['nodes'][i]['name'] for i in j['skins'][skin]['joints']]
assert data['names']==names
native_rest=np.array(data['rest'])
frames=np.array([data['states'][mode][k] for mode,ks in [('idle',[0,6]),('walk',[1,3,5,8,10,12]),('run',[1,3,5,7,9,11]),('jump',[1,3,5,7,9,11])] for k in ks])
move=frames@np.linalg.inv(native_rest)[None,:,:,:]
# the source native rest-world coordinate agrees with actual source GLB
# skinning. Relative matrices directly transform real authored positions.
pts=np.einsum('pvkij,vj->pvki',move[:,jj,:,:],np.c_[w,np.ones(len(w))])[...,:3]
e0,e1=edges.T
lens=np.linalg.norm(w[e0]-w[e1],axis=1)
valid=lens>.003;e0=e0[valid];e1=e1[valid];lens=lens[valid]
# Sparse incidence for fast gradient accumulation.
E=coo_matrix((np.r_[np.ones(len(e0)),-np.ones(len(e0))],(np.r_[np.arange(len(e0)),np.arange(len(e0))],np.r_[e0,e1])),shape=(len(e0),len(w))).tocsr()
r0=np.maximum(ww,.0005);r0/=r0.sum(1,keepdims=True)
reg=np.full(len(w),.00030)
reg[(w[:,1]<.35)|((w[:,2]<-1.14)&(w[:,1]>1.55))]=.0030
# Weight anatomical anchors, body silhouette and exact original attachment
# areas strongly; optimize excessive local shear at the moving joint spans.
reg[(w[:,1]>1.38)&(np.abs(w[:,2])<.34)]=.004
calls=[0]
def fun(logits):
 q=logits.reshape(-1,4);q=q-q.max(1,keepdims=True);wts=np.exp(q);wts/=wts.sum(1,keepdims=True)
 pp=np.einsum('pvkc,vk->pvc',pts,wts)
 delta=pp[:,e0]-pp[:,e1];ln=np.linalg.norm(delta,axis=2);err=ln-lens[None,:]
 # A short edge may compress harmlessly; penalize true excessive stretch
 # and visible compression. Absolute mm outside tolerance matter most.
 tol=.0035+.15*lens
 excess=np.maximum(np.abs(err)-tol,0.)
 loss_per=excess**2 + 750*excess**4
 loss=float(loss_per.sum()/len(frames)+(reg[:,None]*(wts-r0)**2).sum())
 dln=(2*excess+3000*excess**3)*np.sign(err)/len(frames)
 gradedge=delta*(dln/np.maximum(ln,1e-8))[:,:,None]
 gp=(E.T@gradedge.transpose(1,0,2).reshape(len(e0),-1)).reshape(len(w),len(frames),3).transpose(1,0,2)
 gw=np.einsum('pvc,pvkc->vk',gp,pts)+2*reg[:,None]*(wts-r0)
 grad=wts*(gw-(gw*wts).sum(1,keepdims=True))
 if calls[0]%20==0:print('OPT_WEIGHTS',calls[0],round(loss,7),'max_abs_edge',np.max(np.abs(err)),flush=True)
 calls[0]+=1
 return loss,grad.ravel()
res=minimize(fun,np.log(r0).ravel(),jac=True,method='L-BFGS-B',options={'maxiter':65,'maxls':12,'ftol':1e-8,'gtol':1e-5})
q=res.x.reshape(-1,4);q-=q.max(1,keepdims=True);ww=np.exp(q);ww/=ww.sum(1,keepdims=True)
print('OPT_WEIGHTS DONE',res.nit,res.fun,res.message,flush=True)

# Recompute physically consistent normals AFTER warp, based on actual triangular surface.
no=np.zeros_like(w)
norm=np.cross(w[f[:,1]]-w[f[:,0]],w[f[:,2]]-w[f[:,0]])
for k in range(3):np.add.at(no,f[:,k],norm)
no=unit(no)
# Use existing procedural fur grain and complete atlas chart; actual 5 regions are distinguished by anatomy.
c=v[f].mean(1)
group=np.full(len(f),'horse_rigged_main',dtype='U32')
group[(c[:,1]>1.55)&(c[:,2]<-.99)]='horse_rigged_main_dark'
group[(c[:,1]>1.73)&(c[:,2]<-.90)]='horse_rigged_main_light'
group[(c[:,1]<1.46)&(c[:,1]>1.10)&(c[:,2]<-1.15)]='horse_rigged_muzzle'
group[c[:,1]<.075]='horse_rigged_hooves'
# Material count remains 15. True original rider saddle, chamfron, eyes, hair, reins untouched.
matrices=np.array(matrix_for_skin(j,b,G,skin));sm=np.sum(matrices[jj]*ww[:,:,None,None],axis=1)
vv=(np.linalg.inv(sm)@np.c_[w,np.ones(len(w))][:,:,None])[:,:3,0]
nn=unit((sm[:,:3,:3].transpose(0,2,1)@no[:,:,None])[:,:,0])
uv=np.c_[w[:,2]*1.80+w[:,0]*.48,w[:,1]*2.15+w[:,0]*.63]
new=[]
for name in sorted(replace):
 faces=f[group==name];ix=np.unique(faces);remap=np.full(len(v),-1);remap[ix]=np.arange(len(ix))
 attrs={'POSITION':u.acc(j,b,vv[ix],'VEC3',5126,34962),'NORMAL':u.acc(j,b,nn[ix],'VEC3',5126,34962),'TEXCOORD_0':u.acc(j,b,uv[ix],'VEC2',5126,34962),
 'JOINTS_0':u.acc(j,b,jj[ix],'VEC4',5123,34962),'WEIGHTS_0':u.acc(j,b,ww[ix],'VEC4',5126,34962)}
 new.append({'attributes':attrs,'indices':u.acc(j,b,remap[faces].ravel(),'SCALAR',5123,34963),'material':materials[name]})
# Lift a true charcoal coat under actual ambient and directional light, retain
# original fur detail, no emissive. Hooves and muzzle are darker naturally.
colors={'horse_rigged_main':([61,65,73],.55),'horse_rigged_main_dark':([54,58,65],.59),
 'horse_rigged_main_light':([65,68,77],.57),'horse_rigged_muzzle':([40,41,46],.64),
 'horse_rigged_hooves':([39,37,42],.61),'horse_rigged_hair':([32,34,40],.70)}
for name,(color,rough) in colors.items():
 m=j['materials'][materials[name]];pr=m['pbrMetallicRoughness']
 im=j['images'][j['textures'][pr['baseColorTexture']['index']]['source']]
 bv=j['bufferViews'][im['bufferView']];start=bv.get('byteOffset',0)
 raw=np.asarray(Image.open(io.BytesIO(b[start:start+bv['byteLength']])).convert('RGB'),float)
 lum=raw@np.array([.2126,.7152,.0722]);contrast=np.clip(lum/max(1,np.median(lum)),.68,1.42)**.63
 rgb=np.clip(contrast[:,:,None]*np.asarray(color)[None,None,:],0,255).astype(np.uint8)
 buf=io.BytesIO();Image.fromarray(rgb).save(buf,format='PNG',optimize=True)
 pr['baseColorTexture']={'index':u.tex(j,b,buf.getvalue(),'BH_Horse_'+name+'_Albedo')}
 pr['roughnessFactor']=rough;pr['metallicFactor']=0.0
# Re-seat the existing original black eye mesh on the newly shaped face.
for eye in keep:
 name=j['materials'][eye['material']]['name']
 if name not in ['horse_rigged_eye_black','horse_rigged_eye_white']:continue
 a=eye['attributes'];p=u.read_accessor(j,b,a['POSITION']);sm_e=skin_matrices(j,b,skin,G,a)
 ew=(sm_e@np.c_[p,np.ones(len(p))][:,:,None])[:,:3,0]
 for side in [-1,1]:
  ids=side*ew[:,0]>0
  center=ew[ids].mean(0);candidates=w[(side*w[:,0]>.03)&(abs(w[:,1]-center[1])<.08)&(abs(w[:,2]-center[2])<.08)]
  if len(candidates)<2:continue
  dist=np.linalg.norm(candidates[:,1:]-center[1:],axis=1)
  near=candidates[dist<min(.035,max(.009,float(dist.min())+.01))]
  if len(near):
   sx=side*(max(side*near[:,0])+.004);shift=np.clip(sx-center[0],-.040,.045);ew[ids,0]+=shift
 local=(np.linalg.inv(sm_e)@np.c_[ew,np.ones(len(ew))][:,:,None])[:,:3,0]
 a['POSITION']=u.acc(j,b,local,'VEC3',5126,34962)
mesh['primitives']=new+keep
j,b=compact_full_hero(j,b);u.glb_write(Path(sys.argv[2]),j,b)
print(json.dumps({'vertices':len(v),'triangles':len(f),'warp_bounds':[w.min(0).tolist(),w.max(0).tolist()],'nearest_distance_percentile':np.percentile(dd[:,0],[50,95,99,100]).tolist(),'surfaces':sum(len(j['meshes'][n['mesh']]['primitives']) for n in j['nodes'] if 'mesh'in n), 'groups':{name:int((group==name).sum()) for name in sorted(replace)}},indent=2))
