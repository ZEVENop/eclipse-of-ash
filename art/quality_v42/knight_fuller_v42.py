"""Original forged steel fullered Knight longsword, same real 1.2228-m
grip-to-tip silhouette, heel, guard and skin, 2 small material surfaces
for actual recessed 3D fuller and polished bevel. Not a giant anime sword.
Preserve cobalt cloak blendshapes, all 26 runtime native clips and all other
class models. Run on W38+ source.
"""
from pathlib import Path
import sys,copy,json
import numpy as np
p=Path(sys.argv[1]);sys.path.insert(0,str(p/'art'))
import hero_wanderer_polish_v22 as u
from monster_shape_rework_v22 import skin_matrices
from hero_face_polish_v22 import compact_full_hero

def unit(x):return x/np.maximum(np.linalg.norm(x,axis=-1,keepdims=True),1e-10)
def smooth(a,b,x):
 t=np.clip((x-a)/(b-a),0,1);return t*t*(3-2*t)
def put(j,b,values,attrs):
 result={}
 for name,data in values.items():
  old=j['accessors'][attrs[name]]
  result[name]=u.acc(j,b,data,old['type'],old['componentType'],34962)
 return result
def edit(path):
 j,b=u.glb_read(path);G,_=u.globals_(j['nodes']);joints=j['skins'][0]['joints'];bones={j['nodes'][i]['name']:G[i][:3,3] for i in joints}
 g=(bones['Wrist.R']+np.mean([bones[n+'2.R'] for n in ['Index','Middle','Ring','Pinky']],axis=0))*.5
 d=unit(bones['Index2.R']-bones['Pinky2.R']);U=unit(np.cross(d,[0,0,1] if abs(d[2])<.91 else [0,1,0]));V=unit(np.cross(U,d))
 node=next(n for n in j['nodes'] if n.get('name')=='Sword')
 mesh=j['meshes'][node['mesh']]
 pr=next(pr for pr in mesh['primitives'] if j['materials'][pr['material']]['name']=='Knight edge')
 a=pr['attributes'].copy();av={k:u.read_accessor(j,b,i) for k,i in a.items()}
 vv=av['POSITION'];sm=skin_matrices(j,b,node['skin'],G,a)
 world=(sm@np.c_[vv,np.ones(len(vv))][:,:,None])[:,:3,0]
 xyz=np.c_[(world-g)@d,(world-g)@U,(world-g)@V]
 f=u.read_accessor(j,b,pr['indices']).reshape(-1,3).astype(int)
 old_blade=(xyz[:,0]>.1315);old_tri=np.all(old_blade[f],axis=1)
 assert old_tri.sum()==36 and np.all(old_blade[f].sum(1)%3==0),(old_tri.sum(),f.shape)
 rem=f[~old_tri];ids=np.unique(rem);ind=np.full(len(vv),-1,int);ind[ids]=np.arange(len(ids))
 # Original pommel, leather hilt, actual guard remain byte-exact.
 pr['attributes']=put(j,b,{k:arr[ids] for k,arr in av.items()},a)
 pr['indices']=u.acc(j,b,ind[rem].ravel(),'SCALAR',5123,34963)
 stages=np.unique(np.round(xyz[old_blade,0],5))
 widths=[];depths=[]
 for t in stages:
  q=np.abs(xyz[:,0]-t)<.00002
  widths.append(float(np.max(np.abs(xyz[q,1]))));depths.append(float(np.max(np.abs(xyz[q,2]))))
 old_s=stages.copy();assert len(stages)==5
 rings=np.sort(np.r_[stages,.24,.34,.89,.98,1.12])
 # Recessed trough varies along blade; keep the true diamond heel and tip,
 # with visible shoulders and bevels, physically connected all along.
 side=np.array([-1.,-.76,-.32,-.22,-.13,0.,.13,.22,.32,.76,1.])
 full=np.array([0.,.36,.80,.94,.53,.46,.53,.94,.80,.36,0.])
 cross=np.r_[side,side[-2:0:-1]];sg=np.r_[np.ones(len(side)), -np.ones(len(side)-2)]
 shape=np.r_[full,full[-2:0:-1]]
 worldrings=[];params=[]
 for t in rings:
  w=np.interp(t,stages,widths);depth=np.interp(t,stages,depths);blend=smooth(.1968,.34,t)*(1.-smooth(1.015,1.12,t))
  profile=(1.-abs(cross))*(1.-blend)+shape*blend
  pts=g+d*t+cross[:,None]*w*U+(sg*profile*depth)[:,None]*V
  worldrings.append(pts);params.append(blend)
 M=sm[np.where(old_blade)[0][0]];M_inv=np.linalg.inv(M)
 assert np.max(np.abs(sm[old_blade]-M))<1e-8
 joints0=av['JOINTS_0'][old_blade][0];weights0=av['WEIGHTS_0'][old_blade][0]
 # Distinct original materials with same authored texture (no new texture).
 mat=copy.deepcopy(j['materials'][pr['material']]);mat['name']='Knight Forged Longsword Bevel';mat['pbrMetallicRoughness']['baseColorFactor']=[.88,.93,1.,1.];mat['pbrMetallicRoughness']['metallicFactor']=.72;mat['pbrMetallicRoughness']['roughnessFactor']=.42
 mi=len(j['materials']);j['materials'].append(mat)
 groove=copy.deepcopy(mat);groove['name']='Knight Recessed Steel Fuller';groove['pbrMetallicRoughness']['baseColorFactor']=[.50,.58,.72,1.];groove['pbrMetallicRoughness']['roughnessFactor']=.53
 gi=len(j['materials']);j['materials'].append(groove)
 buckets={mi:[],gi:[]};N=len(cross)
 def face(q,material):
  tri=np.asarray(q);normal=unit(np.cross(tri[1]-tri[0],tri[2]-tri[0]));assert np.linalg.norm(normal)>.99
  for x in tri:buckets[material].append((x,normal))
 for r in range(len(rings)-1):
  for s in range(N):
   ni=(s+1)%N
   material=gi if max(abs(cross[s]),abs(cross[ni]))<=.22001 and params[r]+params[r+1]>.6 else mi
   x,y,z,w=worldrings[r][s],worldrings[r][ni],worldrings[r+1][ni],worldrings[r+1][s]
   face([x,y,z],material);face([x,z,w],material)
 for r in [0,len(rings)-1]:
  center=g+d*rings[r]
  for s in range(N):
   ni=(s+1)%N
   pair=[worldrings[r][s],worldrings[r][ni]]
   face([center,pair[1],pair[0]] if r==0 else [center,pair[0],pair[1]],mi)
 for material,pts in buckets.items():
  x=np.array([v[0] for v in pts]);n=np.array([v[1] for v in pts])
  local=(M_inv@np.c_[x,np.ones(len(x))].T).T[:,:3]
  ln=unit((M[:3,:3].T@n.T).T)
  uv=np.c_[(x-g)@U*4.5+(x-g)@V*1.3,(x-g)@d*3.8]
  vals={'POSITION':local,'NORMAL':ln,'TEXCOORD_0':uv,'JOINTS_0':np.tile(joints0,(len(x),1)),'WEIGHTS_0':np.tile(weights0,(len(x),1))}
  mesh['primitives'].append({'attributes':put(j,b,vals,a),'indices':u.acc(j,b,np.arange(len(x)),'SCALAR',5123,34963),'material':material})
 allworld=np.concatenate(worldrings);ax=(allworld-g)@d
 assert abs(ax.max()-xyz[old_blade,0].max())<2e-5
 assert abs(ax.min()-xyz[old_blade,0].min())<2e-5
 assert len(j['animations']) in [1,26]
 assert any('targets'in q for m in j['meshes'] for q in m['primitives'])
 j,b=compact_full_hero(j,b);u.glb_write(path,j,b)
 result={'original_blade_triangles':int(old_tri.sum()),'new_blade_triangles':sum(len(q)//3 for q in buckets.values()),'fuller_triangles':len(buckets[gi])//3,'actual_original_tip':float(xyz[old_blade,0].max()),'actual_new_tip':float(ax.max()),'max_width':float(np.max(2*np.abs((allworld-g)@U))),'unchanged_original_grip_vertices':int(len(ids)),'clips':len(j['animations'])}
 print(path,result)
 return result
if __name__=='__main__':
 out={}
 for path in [p/'assets/actors/player_v22/hero_rigged.glb',p/'assets/actors/player_v22/previews/hero_rigged.glb']:out[str(path.relative_to(p))]=edit(path)
 (p/'QA/v42/AA/fullered_sword_metrics.json').write_text(json.dumps(out,indent=2)+'\n')
