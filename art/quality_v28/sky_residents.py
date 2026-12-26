"""Original mature arcane portraits, tailored pleats and forged sky guard trim.
All seven authored combat clips and original bone matrices are retained.
CC0 anatomical head subsets already attributed in art/HERO_FACE_V22_LICENSE.md.
Run against the original pre-M actor files, writing to a separate directory.
"""
from pathlib import Path
import sys,json,gzip,math
import numpy as np
P=Path(sys.argv[1]);O=Path(sys.argv[2]);O.mkdir(parents=True,exist_ok=True)
sys.path[:0]=[str(P/'art'),str(P/'art/story_npc_v22')]
import hero_wanderer_polish_v22 as u
import build_story_npcs as npc
from hero_classes_rebuild_v22 import Builder,vertical,cord,plate,rings,ease
from monster_shape_rework_v22 import skin_matrices
from hero_face_polish_v22 import compact_full_hero
from monster_batch_materials_v22 import merge,metrics
from monster_material_rework_v22 import detail,normal_png
TAGS={'b05_25_coven_witch':'witch','b05_26_dark_warlock':'warlock','b05_28_hollow_winged_knight':'winged'}
def add_normal(j,b,mat,tag,kind,scale=.25):
 hm,_=detail(tag,kind,128);j['materials'][mat]['normalTexture']={'index':u.tex(j,b,normal_png(hm,.17),tag.replace('/','_')+'_normal'),'scale':scale}
def recolor(j,b,i,name,color,kind,metal=0,rough=.84):
 k=npc.tex_role(j,b,name,color,kind,metal,rough);j['materials'][i]=j['materials'].pop();assert k==len(j['materials'])
def rg(B,c,ys,rx,rz,m,w,n=36,fold=.06,arc=None):
 # vertical() expects bottom-to-top winding. The robe is specified top-down.
 if ys[0]>ys[-1]:ys,rx,rz=ys[::-1],rx[::-1],rz[::-1]
 vertical(B,c,ys,rx,rz,m,w,n,fold,arc)
for tag,role in TAGS.items():
 j,b=u.glb_read(P/'assets/actors'/f'{tag}.glb');old=metrics(j);G,_=u.globals_(j['nodes']);sk=j['skins'][0];names=[j['nodes'][k]['name'] for k in sk['joints']];ih=names.index('Head');h=G[sk['joints'][ih]][:3,3]
 B=Builder(j,b);hip=B.pos('Hips');chest=B.pos('Chest');torso=B.pos('Torso')
 m=max((j['meshes'][n['mesh']] for n in j['nodes'] if 'mesh'in n and n.get('skin')==0),key=lambda k:len(k['primitives']))
 mat={x['name'].removeprefix(role+' '):i for i,x in enumerate(j['materials'])}
 def idx(s):return mat[s]
 # Replace original too-dark diffuse cloth with softer richly dyed fabrics.
 if role=='witch':cloth_col=(.075,.12,.19);accent_col=(.13,.24,.32);skin_col=(.46,.31,.25);hair_col=(.31,.28,.24)
 elif role=='warlock':cloth_col=(.065,.10,.19);accent_col=(.17,.12,.26);skin_col=(.46,.32,.23);hair_col=(.37,.36,.32)
 else:cloth_col=(.095,.13,.18);accent_col=(.18,.075,.055)
 cloth=idx('dark woven wool');accent=idx('worn silk trim')
 recolor(j,b,cloth,tag+' woven indigo wool',cloth_col,'cloth',0,.9);j['materials'][cloth]['doubleSided']=True;add_normal(j,b,cloth,tag+'/wool','cloth',.23)
 recolor(j,b,accent,tag+' damask silk and woven brocade',accent_col,'cloth',0,.76);j['materials'][accent]['doubleSided']=True;add_normal(j,b,accent,tag+'/brocade','cloth',.25)
 if role!='winged':
  brass=idx('aged brass filigree');recolor(j,b,brass,tag+' antique brass',(.42,.27,.10),'metal',.63,.56)
  skin=idx('muted skin');recolor(j,b,skin,tag+' natural aged skin',skin_col,'skin',0,.83);add_normal(j,b,skin,tag+'/portrait_skin','skin',.20)
  leather=idx('scuffed leather');recolor(j,b,leather,tag+' oxblood leather',(.115,.069,.043),'leather',0,.88)
 else:
  iron=idx('obsidian forged steel');edge=idx('sharpened iron rim');brass=edge
  recolor(j,b,iron,tag+' hand forged blued steel',(.16,.19,.22),'metal',.62,.48);add_normal(j,b,iron,tag+'/worn_steel','metal',.24)
  recolor(j,b,edge,tag+' worn silver metal trim',(.29,.30,.27),'metal',.66,.40)
  wing=idx('leathery bat membrane');recolor(j,b,wing,tag+' weathered wing membrane',(.14,.077,.085),'leather',0,.86);add_normal(j,b,wing,tag+'/wing_membrane','leather',.20)
 # Cut only old head-weighted face/hat/helmet, leaving arm and body geometry.
 kept=[]
 face_mats=set(mat.values()) if role=='winged' else {idx(k) for k in ['muted skin','deep eye shadow','cold luminous gaze','dark woven wool','worn silk trim','aged brass filigree','ash hair','obsidian forged steel','grave ivory'] if k in mat}
 for pr in m['primitives']:
  a=pr['attributes'];v=u.read_accessor(j,b,a['POSITION']);ji=u.read_accessor(j,b,a['JOINTS_0']);w=u.read_accessor(j,b,a['WEIGHTS_0']);hw=np.sum(np.where(ji==ih,w,0),axis=1);sm=skin_matrices(j,b,0,G,a);q=(sm@np.c_[v,np.ones(len(v))][:,:,None])[:,:3,0]
  f=u.read_accessor(j,b,pr['indices']).reshape(-1,3).astype(int)
  cut=np.zeros(len(f),bool)
  if pr['material'] in face_mats:
   cut|=np.all((hw>.68)[f],axis=1)
  if role!='winged' and pr['material'] in [accent,idx('violet rune crystal')]:
   tw=np.sum(np.where(ji==names.index('Torso'),w,0),axis=1)
   # Retire the rigid polygon shoulder disc and oversize rune diamonds.
   # Staff / grimoire runes use other bones and remain untouched.
   cut|=np.all((tw>.92)[f],axis=1)
  if role!='winged' and pr['material']==cloth:
   ci=[names.index('Cloth'+str(k)) for k in range(4)]
   cw=np.sum(np.where(np.isin(ji,ci),w,0),axis=1)
   # Remove only previous skirt faces, its top Hips-only ring remains only
   # if not part of a cloth-weighted triangle.
   cut|=np.any((cw>.1)[f],axis=1)
  if cut.any():
   print(tag,'cut',j['materials'][pr['material']]['name'],int(cut.sum()))
   f=f[~cut]
   if not len(f):continue
   pr['indices']=u.acc(j,b,f.ravel(),'SCALAR',5123 if len(v)<65536 else 5125,34963)
  kept.append(pr)
 m['primitives']=kept
 if role!='winged':
  source=P/'art/quality_v23/female_head_mobile.json.gz' if role=='witch' else P/'art/hero_male_head_mobile_v22.json.gz'
  d=list(json.loads(gzip.decompress(source.read_bytes())).values());raw=np.array(d[0]['v']);rlo=raw.min(0);rhi=raw.max(0);rspan=rhi-rlo
  # Anatomical adult head, resized to original neutral jaw and crown bounds.
  height=.288 if role=='witch' else .295;width=.183 if role=='witch' else .194;depth=.207 if role=='witch' else .220
  def trans(a):
   a=np.asarray(a);x=(a[:,0]-(rhi[0]+rlo[0])*.5)/rspan[0];y=(a[:,2]-rlo[2])/rspan[2];z=(a[:,1]-rlo[1])/rspan[1]
   front=np.clip((.6-z)*3,0,1);xx=x*width*(1-.07*np.exp(-((y-.44)/.17)**2)*front)
   zz=-.176+z*depth;zz-=.007*np.exp(-(x/.16)**2-((y-.49)/.12)**2)*front
   return h+np.c_[xx,-.048+y*height,zz]
  v=trans(raw);f=np.array(d[0]['f'])[:,::-1];n=npc.normal_array(v,f);x=(v[:,0]-h[0])/width;y=(v[:,1]-h[1]+.048)/height;z=(v[:,2]-h[2]+.176)/depth;front=np.clip((.60-z)*3,0,1)
  sockets=np.exp(-((np.abs(x)-.18)/.13)**2-((y-.57)/.12)**2)*front;lip=np.exp(-(x/.19)**4-((y-.30)/.049)**2)*front
  color=np.ones((len(v),4));color[:,:3]*=(.96+.035*np.sin(x*62+y*38)+.025*np.cos(z*59-y*82))[:,None];color[:,:3]*=1-sockets[:,None]*np.array([.22,.31,.29]);color[:,:3]*=1-lip[:,None]*np.array([.14,.33,.27]);color=np.clip(color,.35,1)
  hair=npc.tex_role(j,b,tag+' silver hair fibers',hair_col,'hair',0,.84)
  eye=npc.tex_role(j,b,tag+' natural sclera',(.45,.42,.34),'skin',0,.44)
  iris=npc.tex_role(j,b,tag+' old hazel iris',(.16,.10,.041),'skin',0,.38)
  pupil=npc.tex_role(j,b,tag+' pupil',(.009,.009,.008),'skin',0,.35)
  parts=[(v,f,skin,color)]
  for e in d[1:3]:
   ev=trans(np.array(e['v']));ef=np.array(e['f'])[:,::-1];c=ev.mean(0);parts.append((ev,ef,eye,None));p=(c[0],c[1],ev[:,2].min()-.001)
   parts.append(npc.disk(p,.0067,.0011,iris,22));parts.append(npc.disk((p[0],p[1],p[2]-.0006),.0026,.0003,pupil,16))
  scalp=(y>.81)|((z>.53)&(y>.34))|((np.abs(x)>.38)&(y>.56));hv,hf,ids=npc.crop_mesh(v,f,scalp)
  parts.append((hv+n[ids]*.0038,hf,hair,None))
  # Anatomical neck closes exposed transition to original costume.
  nv,nf=npc.loft_equipment(h[0],h[1],h[2]+.01,[(-.12,.054,.053),(-.065,.052,.050),(-.022,.061,.051)],20);parts.append(npc.meshpart(nv,nf,skin))
  if role=='warlock':
   beard=(y<.34)&(y>.02)&(np.abs(x)<.43)&(z<.46)&~((np.abs(x)<.16)&(y>.26));bv,bf,ids=npc.crop_mesh(v,f,beard);parts.append((bv+n[ids]*.004,bf,hair,None))
  npc.append_skinned(j,b,'MAdultArcaneFace','Head',parts)
  # Genuine folded headwear follows existing Head bone.
  if role=='witch':
   c=h+np.array([0,0,.015]);ys=h[1]+np.array([.165,.183,.205,.226,.253,.315,.38,.445,.50]);rx=[.285,.30,.26,.145,.136,.105,.075,.035,.004];rz=[.245,.26,.218,.145,.135,.11,.08,.045,.004]
   rg(B,c,ys,rx,rz,cloth,'Head',48,.075)
   rg(B,c,[h[1]+.223,h[1]+.244,h[1]+.258],[.147,.144,.140],[.147,.144,.14],accent,'Head',36,.03)
   plate(B,c+[0,.241,-.151],.027,.026,.008,brass,'Head',16)
   # Hair locks across curved ears with authored asymmetric taper.
   for s in [-1,1]:
    for k in range(3):
     a=h+np.array([s*(.078+.010*k),.17,-.009+.018*k]);mid=h+np.array([s*(.104+.008*k),.034,.018+.018*k]);end=h+np.array([s*(.11+.011*k),-.16+.014*k,.035+.02*k])
     rings(B,[a,mid,end],[(.023,.018),(.023,.018),(.003,.003)],hair,'Head',12,fold=.14)
  else:
   c=h+np.array([0,0,.024]);ys=h[1]+np.array([-.13,-.055,.025,.105,.18,.255,.30,.355]);rx=[.22,.164,.127,.132,.135,.12,.075,.006];rz=[.17,.145,.136,.143,.157,.15,.093,.004]
   arc=(-math.pi*.24,math.pi*1.24)
   rg(B,c,ys,rx,rz,cloth,'Head',40,.09,arc)
   for a in arc:
    pts=[[c[0]+r*math.cos(a),yy,c[2]+z*math.sin(a)] for yy,r,z in zip(ys,rx,rz)]
    cord(B,pts,.006,accent,'Head',8)
   # Continuous sculpted elder beard. Cross-sections taper into a
   # single softly scalloped point instead of disconnected flat tubes.
   beard_center=h+np.array([0,0,-.129])
   by=h[1]+np.array([-.275,-.244,-.184,-.120,-.065,-.023,.002])
   bx=[.003,.020,.040,.054,.067,.073,.055]
   bz=[.003,.012,.019,.025,.026,.021,.009]
   rg(B,beard_center,by,bx,bz,hair,'Head',36,.12)
   for side in [-1,1]:
    for k in range(3):
     a=h+np.array([side*(.027+.013*k),-.016,-.147+.008*k])
     mid=h+np.array([side*(.025+.009*k),-.092,-.151+.005*k])
     end=h+np.array([side*(.012+.006*k),-.20+.020*k,-.135+.007*k])
     rings(B,[a,mid,end],[(.010,.006),(.010,.006),(.001,.001)],hair,'Head',10,fold=.10)
  # Layered full garment with angular-smooth draped pleats. Weighted to
  # original four cloth bones; preserves walk and cast sways.
  ys=[hip[1]+.06,hip[1]-.03,hip[1]-.17,hip[1]-.34,hip[1]-.53,hip[1]-.69, .19]
  radii=[.185,.209,.235,.255,.294,.325,.35];zr=[.17,.185,.21,.23,.26,.28,.30]
  def ww(v):
   a=math.atan2(v[2]-hip[2],v[0]-hip[0]);# actual cloth anchors start right/front and wind clockwise in XZ.
   ang=((a+math.pi*.25)%math.tau)/(math.pi*.5);j0=int(ang)%4;t=ang-int(ang);mix=ease((hip[1]+.02-v[1])/.61)*.91
   # anchor ordering: +X/-Z, -X/-Z, -X/+Z, +X/+Z
   c0=(-j0)%4;c1=(-j0-1)%4
   return {'Hips':1-mix,'Cloth'+str(c0):mix*(1-t),'Cloth'+str(c1):mix*t}
  # Open-front riding coat: genuine gap around the leg swing, rather
  # than closed cylinder geometry intersecting boots during locomotion.
  coat_arc=(-math.pi*.24,math.pi*1.24)
  rg(B,hip,ys,radii,zr,cloth,ww,48,.125,coat_arc)
  rg(B,hip,[ys[-1]+.008,ys[-1]+.034,ys[-1]+.052],[.353,.349,.345],[.303,.302,.298],accent,ww,48,.09,coat_arc)
  for angle in coat_arc:
   pts=[[hip[0]+r*math.cos(angle),yy,hip[2]+z*math.sin(angle)] for yy,r,z in zip(ys,radii,zr)]
   cord(B,pts,.008,accent,ww,8)
   cord(B,[[p[0]+math.cos(angle)*.008,p[1],p[2]-.003] for p in pts],.0024,brass,ww,6)
  # Preserve the original continuous leather cuirass and sleeve geometry:
  # a second overlapping torso shell clips during casts. Stitch the actual
  # original textile and leather with material detail instead.
  add_normal(j,b,leather,tag+'/worked_leather','leather',.26)
  # A shaped shoulder cape uses the torso and chest, with layered woven hem.
  c=chest+np.array([0,0,.012]);yy=chest[1]+np.array([-.145,-.085,-.015,.065,.125,.174]);rr=[.285,.275,.253,.213,.154,.090];zz=[.208,.198,.183,.15,.125,.084]
  arc=(-math.pi*.32,math.pi*1.32)
  rg(B,c,yy,rr,zz,accent,'Chest',36,.12,arc)
  for a in arc:
   pts=[[c[0]+r*math.cos(a),y,c[2]+z*math.sin(a)] for y,r,z in zip(yy,rr,zz)]
   cord(B,pts,.005,brass,'Chest',7)
  # Ancient brass clasps, physically small and shadowed.
  for s in [-1,1]:
   plate(B,c+[s*.070,.032,-.145],.018,.021,.008,brass,'Chest',16)
  if role=='warlock':
   # Real skinned grimoire already exists; reduce its thickness and scale
   # around its own bind pivot rather than add a second floating prop.
   book=next(n for n in j['nodes'] if n['name']=='Levitation Grimoire' and 'mesh'in n)
   pivot=B.pos('FloatingBook')
   for pr in j['meshes'][book['mesh']]['primitives']:
    a=pr['attributes'];p=u.read_accessor(j,b,a['POSITION']);sm=skin_matrices(j,b,0,G,a);q=(sm@np.c_[p,np.ones(len(p))][:,:,None])[:,:3,0]
    q=pivot+(q-pivot)*.82
    pw=(np.linalg.inv(sm)@np.c_[q,np.ones(len(q))][:,:,None])[:,:3,0]
    a['POSITION']=u.acc(j,b,pw,'VEC3',target=34962)
   # rebalance paper from old overly dark gold to pale vellum.
   recolor(j,b,idx('ancient parchment'),tag+' antique vellum',(.62,.52,.35),'cloth',0,.91)
 else:
  # Fitted medieval sallet, bevelled visor and real narrow slit. Preserve
  # original wing rig / halberd, armour and flight animations.
  c=h+np.array([0,0,.015]);ys=h[1]+np.array([-.055,.015,.08,.16,.24,.315,.366,.39]);rx=[.13,.16,.178,.177,.169,.137,.085,.002];rz=[.15,.17,.176,.177,.17,.137,.087,.003]
  rg(B,c,ys,rx,rz,iron,'Head',40,.027,(-math.pi*.23,math.pi*1.23))
  # Closed forged crown over the upper front, matching rear sallet shell.
  rg(B,c,h[1]+np.array([.226,.24,.315,.366,.39]),[.17,.169,.137,.085,.002],[.171,.17,.137,.087,.003],iron,'Head',28,.026,(math.pi*1.23,math.pi*1.77))
  # Beveled face plates with separation between visor segments.
  rg(B,c,h[1]+np.array([-.044,.015,.071,.108]),[.117,.151,.148,.137],[.159,.188,.197,.198],iron,'Head',30,.018,(math.pi*1.20,math.pi*1.80))
  rg(B,c,h[1]+np.array([.137,.169,.212,.244]),[.145,.163,.162,.152],[.201,.205,.182,.158],iron,'Head',30,.021,(math.pi*1.20,math.pi*1.80))
  for side in [-1,1]:
   pts=[h+np.array([side*.11,-.035,-.125]),h+np.array([side*.16,.078,-.101]),h+np.array([side*.17,.19,-.048]),h+np.array([side*.13,.29,.008])]
   cord(B,pts,.007,edge,'Head',8)
  # Central raised ridge and brass/silver fasteners.
  cord(B,[h+[0,.145,-.198],h+[0,.226,-.178],h+[0,.317,-.103],h+[0,.382,-.018]],.009,edge,'Head',9)
  dark=idx('deep eye shadow');plate(B,h+[0,.123,-.173],.108,.019,.007,dark,'Head',24)
  for s in [-1,1]:
   plate(B,h+[s*.139,.125,-.135],.013,.014,.007,edge,'Head',12)
  # Reinforced breastplate trim tied to the original chest bone.
  for s in [-1,1]:
   pts=[chest+[s*.19,.14,-.105],chest+[s*.13,.02,-.19],chest+[s*.07,-.115,-.185],chest+[0,-.20,-.145]]
   cord(B,pts,.008,edge,'Chest',8)
 B.flush('MArcaneDressAndForging')
 # Keep original two rendered node meshes; batch new portrait/cloth into
 # existing body with identical skin and transform.
 root=j['scenes'][j.get('scene',0)]['nodes'][0]
 while j['nodes'][-1]['name'].startswith('M'):
  node=j['nodes'][-1];m['primitives']=merge(j,b,m['primitives']+j['meshes'][node['mesh']]['primitives']);j['nodes'][root]['children'].remove(len(j['nodes'])-1);j['nodes'].pop();j['meshes'].pop()
 j,b=compact_full_hero(j,b);u.glb_write(O/f'{tag}.glb',j,b)
 print('ARCANE28',tag,old,'=>',metrics(j))
