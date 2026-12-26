"""Original weathered adult goblin faces from CC0 Blender Studio anatomical
head mesh. Fit in exact original rig's world-space head coordinates. Old hood,
armour, ear jewelry, body and weapon attachments, bone and clips preserved."""
import sys,json,gzip,math
from pathlib import Path
import numpy as np
P=Path(sys.argv[1]);O=Path(sys.argv[2]);sys.path[:0]=[str(P/'art'),str(P/'art/story_npc_v22')]
import hero_wanderer_polish_v22 as u
import build_story_npcs as npc
from monster_shape_rework_v22 import skin_matrices
from hero_face_polish_v22 import compact_full_hero
from monster_batch_materials_v22 import merge,metrics
from monster_material_rework_v22 import detail,normal_png
source=list(json.loads(gzip.decompress(Path(__file__).with_name('zombie_head_mobile.json.gz').read_bytes())).values());raw=np.array(source[0]['v']);rlo=raw.min(0);rhi=raw.max(0);rspan=rhi-rlo
TAGS={
 'pilot_goblin_scout':(.96,1.,(.090,.135,.045)),
 'b02_13_armored_hobgoblin':(1.04,1.,(.108,.120,.050)),
 'b02_10_goblin_archer':(.89,1.02,(.081,.123,.042)),
 'b02_11_goblin_shaman':(.91,1.045,(.102,.116,.063)),
 'pilot_giant_goblin_chief':(1.115,1.015,(.115,.112,.048)),
 'b02_12_goblin_wolf_rider':(.97,1.,(.084,.115,.039)),
}
def loft_axis(points,radii,axis='x',sides=12):
    points=np.asarray(points);v=[];f=[]
    for i,(p,r) in enumerate(zip(points,radii)):
        for k in range(sides):
            a=k*math.tau/sides
            d=np.array([0,r[0]*math.cos(a),r[1]*math.sin(a)]) if axis=='x' else np.array([r[0]*math.cos(a),0,r[1]*math.sin(a)])
            v.append(p+d)
        if i:
            for k in range(sides):
                a=(i-1)*sides+k;b=(i-1)*sides+(k+1)%sides;c=i*sides+(k+1)%sides;d=i*sides+k
                f.extend([(a,b,c),(a,c,d)])
    return np.asarray(v),np.asarray(f)
for tag,(jaw,height,col) in TAGS.items():
 j,b=u.glb_read(P/'assets/actors'/f'{tag}.glb');G,_=u.globals_(j['nodes']);sk=j['skins'][0];idx=next(i for i,k in enumerate(sk['joints']) if j['nodes'][k]['name']=='Head');h=G[sk['joints'][idx]][:3,3];m=max((j['meshes'][n['mesh']] for n in j['nodes'] if 'mesh'in n and n.get('skin')==0),key=lambda k:len(k['primitives']));keep=[];old=metrics(j)
 # Actual scaled original head poses: Root/Head bone coordinates vary across
 # species; use original world bind together with precise local scale.
 scale=np.linalg.norm(G[sk['joints'][idx]][:3,0])/46.16477
 for pr in m['primitives']:
  a=pr['attributes'];name=j['materials'][pr['material']]['name'];v=u.read_accessor(j,b,a['POSITION']);ix=u.read_accessor(j,b,a['JOINTS_0']);w=u.read_accessor(j,b,a['WEIGHTS_0']);hw=np.sum(np.where(ix==idx,w,0),axis=1);mm=skin_matrices(j,b,0,G,a);q=(mm@np.c_[v,np.ones(len(v))][:,:,None])[:,:3,0];local=(q-h)/scale
  if name in ['Weathered olive skin','Dark dried mouth leather','Amber ochre eye','Black iris','Old ivory tines']:
   tri=u.read_accessor(j,b,pr['indices']).reshape(-1,3).astype(int)
   cut=np.all((hw>.68)[tri],axis=1)
   if name=='Old ivory tines':
    cut &= (np.abs(local[tri].mean(1)[:,0])<.13)&(local[tri].mean(1)[:,2]<-.16)
   if np.any(cut):
    print(tag,name,'remove',int(cut.sum()))
    tri=tri[~cut]
    if not len(tri):continue
    pr['indices']=u.acc(j,b,tri.ravel(),'SCALAR',5123 if len(v)<65536 else 5125,34963)
  keep.append(pr)
 m['primitives']=keep
 def trans(a):
  a=np.asarray(a,float);x=(a[:,0]-(rhi[0]+rlo[0])*.5)/rspan[0];y=(a[:,2]-rlo[2])/rspan[2];z=(a[:,1]-rlo[1])/rspan[1];front=np.clip((.57-z)*3,0,1)
  # Wider lower jaw, compressed forehead, hooked broad nose and forward
  # brow ridge create a goblin anatomy rather than a recolored human.
  chin=.20*np.exp(-((y-.27)/.20)**2);temple=.13*np.exp(-((y-.81)/.18)**2)
  xx=x*.365*jaw*(1+chin-temple)
  yy=-.083+y*.343*height
  # Angled inner brow and downturned lips build an actual hostile expression.
  yy-=.021*np.exp(-((np.abs(x)-.105)/.10)**2-((y-.70)/.09)**2)*front
  yy-=.011*np.exp(-((np.abs(x)-.19)/.085)**2-((y-.30)/.065)**2)*front
  zz=-.249+z*.352
  zz-=.046*np.exp(-(x/.115)**2-((y-.52)/.15)**2)*front
  zz-=.013*np.exp(-((np.abs(x)-.18)/.16)**2-((y-.69)/.082)**2)*front
  zz+=.012*np.exp(-((np.abs(x)-.30)/.13)**2-((y-.47)/.15)**2)*front
  xx+=.003*np.sin(y*17)*front
  return h+np.c_[xx,yy,zz]*scale
 v=trans(raw);f=np.array(source[0]['f'])[:,::-1]
 skin=npc.tex_role(j,b,tag+' weathered olive portrait',col,'skin',0,.94)
 hm,_=detail(tag+'/crease and pores','skin',128);j['materials'][skin]['normalTexture']={'index':u.tex(j,b,normal_png(hm,.17),tag+'_portrait_normal'),'scale':.31}
 eyeball=npc.tex_role(j,b,tag+' old grey sclera',(.16,.155,.095),'skin',0,.5)
 iris=npc.tex_role(j,b,tag+' ochre slit iris',(.19,.095,.016),'skin',0,.44);j['materials'][iris]['emissiveFactor']=[.11,.046,.005]
 pupil=npc.tex_role(j,b,tag+' dark pupil',(.016,.014,.008),'skin',0,.5)
 ivory=next(i for i,m_ in enumerate(j['materials']) if m_['name']=='Old ivory tines')
 x=(v[:,0]-h[0])/(.365*scale);y=((v[:,1]-h[1])/scale+.083)/.343;z=((v[:,2]-h[2])/scale+.249)/.352;front=np.clip((.60-z)*3,0,1)
 sockets=np.exp(-((np.abs(x)-.18)/.14)**2-((y-.57)/.11)**2)*front
 lip=np.exp(-(x/.21)**4-((y-.30)/.053)**2)*front
 cheek=np.exp(-((np.abs(x)-.31)/.12)**2-((y-.40)/.15)**2)*front
 scars=np.exp(-((x+.23-.14*(y-.45))/.022)**2)*np.exp(-((y-.53)/.11)**2)*front
 colors=np.ones((len(v),4));colors[:,:3]*=(.89+.10*np.sin(x*52+y*45)+.048*np.cos(y*95+z*61))[:,None]
 colors[:,:3]*=1-sockets[:,None]*[.60,.68,.61];colors[:,:3]*=1-lip[:,None]*[.42,.51,.43];colors[:,:3]*=1-cheek[:,None]*[.20,.26,.17];colors[:,:3]*=1-scars[:,None]*[.06,.28,.27];colors=np.clip(colors,.12,1)
 parts=[(v,f,skin,colors)]
 for d in source[1:3]:
  ev=trans(np.array(d['v']));ef=np.array(d['f'])[:,::-1];e=ev.mean(0);parts.append((ev,ef,eyeball,None))
  face=(e[0],e[1],ev[:,2].min()-.0015*scale)
  parts.append(npc.disk(face,.010*scale,.001*scale,iris,20));parts.append(npc.disk((face[0],face[1],face[2]-.0008*scale),.0037*scale,.0004*scale,pupil,14))
 # Original large pointed ear silhouette; deliberately curved rather than
 # a stiff cone. Each rim has thin raised cartilage and dark inner skin.
 for side in [-1.,1.]:
  ear_pts=np.array([[side*.143,.13,-.015],[side*.177,.148,-.020],[side*.218,.186,-.009],[side*.267,.229,.012],[side*.281,.25,.025]])*scale+h
  er,ef=loft_axis(ear_pts,np.array([[.052,.023],[.049,.024],[.037,.019],[.016,.008],[.001,.001]])*scale,'x',14)
  if side<0:ef=ef[:,::-1]
  co=np.ones((len(er),4))
  for i in range(len(er)):
   k=i%14;a=k*math.tau/14.;co[i,:3]*=.72+.20*math.cos(a)**2+.06*math.sin(a*2)
  parts.append((er,ef,skin,co))
 # Two restrained lower tusks, retaining distant ivory ear jewelry.
 for side in [-1.,1.]:
  pts=np.array([[side*.081,-.049,-.207],[side*.089,-.022,-.238],[side*.091,.004,-.249],[side*.087,.028,-.249]])*scale+h
  tv,tf=loft_axis(pts,np.array([[.014,.012],[.013,.010],[.008,.006],[.001,.001]])*scale,'y',10);parts.append((tv,tf[:,::-1],ivory,None))
 # Anatomical neck bridges the untouched upper torso and new chin.
 nv,nf=npc.loft_equipment(h[0],h[1],h[2]+.007*scale,[(-.115*scale,.091*scale,.072*scale),(-.055*scale,.112*scale,.101*scale),(.028*scale,.110*scale,.100*scale)],16);parts.append(npc.meshpart(nv,nf,skin))
 npc.append_skinned(j,b,'V25OriginalGoblinPortrait','Head',parts)
 node=j['nodes'][-1];m['primitives']=merge(j,b,m['primitives']+j['meshes'][node['mesh']]['primitives']);root=j['scenes'][j.get('scene',0)]['nodes'][0];j['nodes'][root]['children'].remove(len(j['nodes'])-1);j['nodes'].pop();j['meshes'].pop()
 j,b=compact_full_hero(j,b)
 u.glb_write(O/(tag+'.glb'),j,b);print('GOBLIN25',tag,old,'=>',metrics(j),(O/(tag+'.glb')).stat().st_size)
