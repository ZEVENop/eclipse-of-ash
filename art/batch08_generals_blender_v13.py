"""Batch8: Eclipse General Malakor, Plague Lord, Royal Demon Guard.
Actual skinned CC0 King base + original boss armor, gear and articulated cloth.
"""
import bpy,bmesh,math,os,json,struct,hashlib,sys
from mathutils import Vector,Matrix,Quaternion,Euler
from math import pi,sin,cos
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1];OUT=ROOT/'assets/actors';QA=ROOT/'QA/v13/batch08';QA.mkdir(parents=True,exist_ok=True)
# Shared approved mesh/rig utility library.
src=(ROOT/'art/goblin_pilots_blender_v13.py').read_text().split('\nfor chief in [False,True]:',1)[0]
ns={'__file__':str(ROOT/'art/goblin_pilots_blender_v13.py')};exec(src,ns)
Gear=ns['Gear'];mat=ns['mat'];bp=ns['bp'];get_pose=ns['get_pose']
arc=(ROOT/'art/batch05_arcane_blender_v13.py').read_text().split("\nif __name__=='__main__':",1)[0]
ac={'__file__':str(ROOT/'art/batch05_arcane_blender_v13.py')};exec(arc,ac)
extra_bones=ac['extra_bones'];weighted_mesh=ac['weighted_mesh'];snap=ac['snap'];restore=ac['restore'];bake_action=ac['bake_action'];aim=ac['aim'];decimate=ac['decimate']
sys.path.insert(0,str(ROOT/'art'));import goblin_fit_polish_v13 as fit
MODELS=[('b08_44_eclipse_general_malakor','malakor'),('b08_46_plague_lord','plague'),('b08_49_royal_demon_guard','guard')]
def palette(role):
 if role=='malakor':iron=(.14,.14,.17);edge=(.48,.44,.43);gold=(.60,.34,.14);cloth=(.32,.025,.045);skin=(.32,.21,.21);em=(.85,.035,.025)
 elif role=='plague':iron=(.24,.20,.14);edge=(.43,.35,.22);gold=(.45,.31,.13);cloth=(.18,.19,.095);skin=(.29,.34,.19);em=(.19,.63,.10)
 else:iron=(.11,.12,.15);edge=(.42,.37,.26);gold=(.70,.48,.19);cloth=(.13,.035,.04);skin=(.24,.19,.18);em=(.75,.18,.04)
 return {'iron':mat(role+' dark forged body steel',iron,.69,.78,101),'edge':mat(role+' honed steel edges',edge,.62,.82,102),'gold':mat(role+' age-worn royal gold',gold,.70,.68,103),'cloth':mat(role+' embroidered velvet',cloth,.91,0,104),'darkcloth':mat(role+' worn leather under-armor',(.075,.075,.073),.97,0,105),'shadow':mat(role+' visor shadow',(.027,.020,.021),.96,0,106),'skin':mat(role+' discolored skin',skin,.93,0,107),'rune':mat(role+' supernatural glowing fissure',tuple(max(.04,c*.8) for c in em),.40,.05,108,em),'wood':mat(role+' dark weapon haft',(.18,.11,.065),.92,0,109),'leather':mat(role+' scuffed black leather',(.13,.086,.061),.95,0,110),'bone':mat(role+' ancient bone',(.54,.46,.32),.92,0,111),'rust':mat(role+' corroded iron',(.35,.22,.12),.84,.45,112)}
def prep_bones(arm,role):
 T=bp(arm,'Chest');Hip=bp(arm,'Hips');spec=[]
 if role in ['malakor','plague']:
  for side,sign in [('L',-1),('C',0),('R',1)]:
   p=T+Vector((sign*.22,-.23,.07));q=Hip+Vector((sign*.25,-.29,-.20));r=Vector((sign*.36,-.40,.25))
   spec.append(('Cape.'+side,p,q,'Chest'));spec.append(('CapeTail.'+side,q,r,'Cape.'+side))
 if role=='plague':
  p=bp(arm,'Wrist.L')+Vector((-.05,.035,-.34));spec.append(('CenserSwing',p,p+Vector((0,0,-.15)),'Wrist.L'))
 if spec:extra_bones(arm,spec)
def boss_actions(arm,role):
 old=list(bpy.data.actions);choose=lambda p:next((a for a in old if p in a.name),None)
 idle=choose('|Idle_')
 for tr in arm.animation_data.nla_tracks:tr.mute=True
 arm.animation_data.action=idle;bpy.context.scene.frame_set(5);bpy.context.view_layer.update();base=snap(arm)
 source={'Idle':idle,'Walk':choose('|Walk_'),'Run':choose('|Run_'),'Attack':choose('|Sword_Slash_'),'Heavy':choose('|Sword_Slash_'),'Hit':choose('|HitRecieve_'),'Death':choose('|Death_')}
 outputs={}
 for name,a in source.items():
  end=int(a.frame_range[1]) if a else 28;frames=[]
  for frame in sorted(set(list(range(0,end+1,2))+[end])):
   restore(arm,base);arm.animation_data.action=a;bpy.context.scene.frame_set(frame);bpy.context.view_layer.update()
   t=frame/max(1,end);f=sin(pi*t)
   if name=='Heavy':
    pb=arm.pose.bones['Torso'];pb.rotation_quaternion=pb.rotation_quaternion@Euler((-.08*f,0,.19*f),'XYZ').to_quaternion()
    # Plague General hurls his censer forward with the left arm during a heavy hit.
    if role=='plague' and f>.10:
     p=bp(arm,'UpperArm.L');aim(arm,'UpperArm.L','LowerArm.L',p+Vector((-.18,.33,.12)))
     aim(arm,'LowerArm.L','Wrist.L',bp(arm,'LowerArm.L')+Vector((-.01,.25,.08)))
   if role in ['malakor','plague']:
    amp=.17 if name in ['Run','Walk'] else .07
    if name in ['Attack','Heavy']:amp=.25
    for i,side in enumerate(['L','C','R']):
     b=arm.pose.bones['Cape.'+side];b.rotation_quaternion=Euler((amp*sin(2*pi*t+i*.45),.04*sin(pi*t+i),.035*sin(2*pi*t+i)),'XYZ').to_quaternion()
     b=arm.pose.bones['CapeTail.'+side];b.rotation_quaternion=Euler((amp*.65*cos(2*pi*t+i*.5),.04*sin(2*pi*t),.045*cos(2*pi*t+i)),'XYZ').to_quaternion()
   if role=='plague':
    b=arm.pose.bones['CenserSwing'];b.rotation_quaternion=Euler((.22*sin(2*pi*t),.17*cos(2*pi*t),.12*sin(pi*t)),'XYZ').to_quaternion()
   bpy.context.view_layer.update();frames.append((round(frame*(1.45 if name=='Heavy' else 1.0)),snap(arm)))
  outputs[name]=frames
 arm.animation_data.action=None
 for tr in list(arm.animation_data.nla_tracks):arm.animation_data.nla_tracks.remove(tr)
 for a in old:bpy.data.actions.remove(a)
 actions={}
 for name,frames in outputs.items():
  a=bake_action(arm,name,frames);actions[name]=a
  tr=arm.animation_data.nla_tracks.new();tr.name=name;tr.strips.new(name,0,a);tr.mute=True
 get_pose(arm,actions['Idle']);return actions
def sculpt_bulk(arm,body,role):
 # Expand actual neutral cross-sections; preserve bones and gait. The
 # Plague Lord has a pronounced distended torso and heavy upper arms.
 factor=1.19 if role=='malakor' else 1.52 if role=='plague' else 1.07
 armfactor=1.16 if role=='malakor' else 1.27 if role=='plague' else 1.05
 pts=fit.posed_points(body);names={g.index:g.name for g in body.vertex_groups}
 for v,p in zip(body.data.vertices,pts):
  w={names[g.group]:g.weight for g in v.groups}
  t=sum(w.get(x,0.) for x in ['Chest','Torso','Abdomen','Hips'])
  if t>.12 and w.get('Head',0)+w.get('Neck',0)<.12:
   cy=sum(w.get(x,0)*(arm.matrix_world@arm.pose.bones[x].head).y for x in ['Chest','Torso','Abdomen','Hips'])/t
   p.x*=1+(factor-1)*min(1,t);p.y=cy+(p.y-cy)*(1+(factor-1)*(1.25 if role=='plague' else .75)*min(1,t))
   if role=='plague':p.y+=.055*t
  bone=max(['UpperArm.L','UpperArm.R','LowerArm.L','LowerArm.R'],key=lambda n:w.get(n,0))
  if w.get(bone,0)>.18:
   b=arm.pose.bones[bone];h=arm.matrix_world@b.head;axis=(arm.matrix_world@b.tail-h).normalized();d=p-h;a=axis*d.dot(axis);p=h+a+(d-a)*(1+(armfactor-1)*w[bone])
  if t>.12 or w.get(bone,0)>.18:
   try:v.co=fit.skin_matrix(arm,body,v).inverted()@p
   except ValueError:pass
 body.data.update();bpy.context.view_layer.update()
def body_mesh(arm,role,m):
 for obj in list(bpy.context.scene.objects):
  if obj.type!='MESH':continue
  if not obj.name.startswith(('King_Body','King_Legs','King_Feet')):
   bpy.data.objects.remove(obj,do_unlink=True);continue
  for i,old in enumerate(list(obj.data.materials)):
   n=old.name.lower();key='skin' if 'skin' in n else 'iron' if 'metal' in n else 'darkcloth' if 'brown' in n else 'cloth' if 'blue' in n else 'leather'
   if role=='plague' and key=='iron':key='rust'
   obj.data.materials[i]=m[key]
  bm=bmesh.new();bm.from_mesh(obj.data);bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=.0000025);bm.to_mesh(obj.data);bm.free();obj.data.update()
  ratio=.70 if role=='malakor' else .76 if role=='plague' else .41
  decimate(obj,ratio)
  if 'Body' in obj.name:sculpt_bulk(arm,obj,role)
def cloth_cape(arm,role,m):
 if role=='guard':return
 T,Hip=bp(arm,'Chest'),bp(arm,'Hips');N=19;J=8;v=[];w=[];f=[]
 # Broad cape falls behind the armor in layered crimson folds; tattered
 # lower edge with asymmetry. Three chained bones per side flex with gait.
 for j in range(J):
  t=j/(J-1);z=T.z+.11-(T.z-.22)*t
  width=(.43+.13*sin(pi*t)+.13*t)*(1.11 if role=='plague' else 1.)
  for i in range(N):
   a=i/(N-1)*2-1;x=a*width
   y=T.y-.24-.18*t-.08*cos(a*pi*3)*sin(pi*t)-.10*t*t
   zz=z+(.08*sin(i*2.31)+.06*cos(i*1.17) if j==J-1 else 0)
   v.append(Vector((x,y,zz)))
   side='L' if a<-.25 else 'R' if a>.25 else 'C'
   mix=min(1.,t*2.2);tail=max(0.,(t-.48)/.52)
   w.append({n:v0 for n,v0 in {'Chest':1-mix,'Cape.'+side:mix*(1-tail),'CapeTail.'+side:mix*tail}.items() if v0>.0001})
 for j in range(J-1):
  for i in range(N-1):
   p=j*N+i;q=p+1;f.append((p,q,q+N,p+N))
 weighted_mesh(arm,role+' heavy tattered flowing cape',v,f,w,m['cloth'])
def helmet(arm,role,m):
 H=bp(arm,'Head');h=Gear('Head',arm,role+' unique helm',m)
 if role=='plague':
  # Heavy open-front pestilent hood, rust mask and beaked respirator.
  v=[];f=[];N=20
  for j,(z,rx,ry) in enumerate([(-.09,.24,.20),(.06,.245,.24),(.24,.25,.245),(.34,.12,.13)]):
   for i in range(N):
    a=math.radians(138+264*i/(N-1));v.append(H+Vector((rx*cos(a),-.055+ry*sin(a),z)))
  for j in range(3):
   for i in range(N-1):k=j*N+i;f.append((k,k+1,k+N+1,k+N))
  h.mesh(v,f,'cloth');h.loft(H+Vector((0,-.04,.21)),[(0,.25,.25),(.09,.24,.22),(.19,.12,.13),(.23,.035,.04)],'cloth',16)
  h.ellipsoid(H+Vector((0,.035,.09)),(.16,.14,.18),'skin',16,7)
  for side in [-1,1]:
   p=H+Vector((side*.073,.17,.10));h.ellipsoid(p,(.062,.028,.049),'shadow',12,5);h.ellipsoid(p+Vector((0,.028,0)),(.027,.014,.025),'rune',10,4)
   h.tube(p+Vector((-side*.045,.013,.037)),p+Vector((side*.04,-.014,.04)),.029,.022,'rust',8)
  # Angular plague respirator/iron muzzle with riveted vents.
  c=H+Vector((0,.18,-.015));h.prism(c,[(-.11,.06),(.11,.06),(.09,-.075),(0,-.13),(-.09,-.075)],.10,'rust')
  h.ellipsoid(H+Vector((0,.24,-.045)),(.075,.079,.065),'iron',12,5)
  for i in [-1,0,1]:h.tube(H+Vector((i*.04,.278,-.065)),H+Vector((i*.04,.282,-.025)),.009,.009,'shadow',6)
 else:
  # Distinct angular masks: general crown vs royal sentinel horns.
  h.loft(H+Vector((0,.02,.12)),[(-.11,.19,.16),(.025,.22,.20),(.20,.23,.20),(.31,.19,.18),(.37,.08,.10)],'iron',18)
  h.prism(H+Vector((0,.22,.11)),[(-.17,.12),(.17,.12),(.145,-.12),(0,-.19),(-.145,-.12)],.07,'iron')
  h.prism(H+Vector((0,.265,.14)),[(-.155,.038),(.155,.038),(.11,-.028),(-.11,-.028)],.017,'shadow')
  for side in [-1,1]:
   p=H+Vector((side*.08,.277,.145));h.prism(p,[(-.06,.017),(.06,.017),(.045,-.014),(-.045,-.014)],.011,'rune')
   h.prism(H+Vector((side*.155,.22,.03)),[(-.055,.12),(.055,.12),(.08,-.12),(0,-.18),(-.06,-.08)],.038,'edge' if role=='malakor' else 'gold')
   p=H+Vector((side*.18,-.015,.27));q=p+Vector((side*.12,-.02,.16));r=q+Vector((side*.065,.025,.17))
   h.tube(p,q,.073,.045,'iron' if role=='malakor' else 'gold',10);h.tube(q,r,.045,.007,'edge' if role=='malakor' else 'gold',9)
  if role=='malakor':
   h.loft(H+Vector((0,.02,.28)),[(0,.24,.215),(.035,.245,.22)],'gold',18)
   h.tube(H+Vector((0,0,.34)),H+Vector((0,0,.54)),.055,.010,'gold',10)
  else:
   h.loft(H+Vector((0,.02,.23)),[(0,.235,.215),(.035,.24,.218)],'gold',16)
 h.finish()
def armor(arm,role,m):
 T,Hip=bp(arm,'Torso'),bp(arm,'Hips');boss=role!='guard'
 chest=Gear('Torso',arm,role+' engraved breastplate',m)
 if role=='plague':
  # Bulging layered belly cuirass, attached to expanded body front.
  chest.ellipsoid(T+Vector((0,.25,-.10)),(.43,.25,.40),'rust',18,8)
  for i in range(3):
   c=T+Vector((0,.45,.09-i*.15));chest.prism(c,[(-.32,.065),(0,.11),(.32,.065),(.28,-.07),(0,-.12),(-.28,-.07)],.044,'iron')
   for j in [-1,0,1]:chest.ellipsoid(c+Vector((j*.19,.032,.015)),(.027,.018,.028),'gold',8,4)
  chest.ellipsoid(T+Vector((0,.49,.05)),(.09,.035,.095),'rune',12,5)
 else:
  for i in range(3):
   c=T+Vector((0,.25,.23-i*.14))
   chest.prism(c,[(-.31,.11),(0,.16),(.31,.11),(.27,-.1),(0,-.15),(-.27,-.1)],.085,'iron')
   chest.prism(c+Vector((0,.05,.02)),[(-.25,.045),(0,.09),(.25,.045),(.20,.012),(0,-.015),(-.20,.012)],.022,'gold' if role=='guard' else 'edge')
   for j in [-1,1]:chest.ellipsoid(c+Vector((j*.22,.053,.025)),(.025,.017,.025),'gold',7,3)
  if role=='malakor':
   c=T+Vector((0,.32,.20));chest.ellipsoid(c,(.095,.035,.10),'gold',12,5);chest.ellipsoid(c+Vector((0,.029,0)),(.067,.022,.073),'rune',10,5)
  else:
   c=T+Vector((0,.32,.19));chest.prism(c,[(0,.09),(.075,0),(0,-.09),(-.075,0)],.036,'gold')
 chest.finish()
 belt=Gear('Hips',arm,role+' royal armored waist',m)
 rx=.42 if role=='plague' else .31
 belt.loft(Hip+Vector((0,0,.055)),[(-.06,rx,.26 if role=='plague' else .22),(.055,rx+.015,.27 if role=='plague' else .23)],'darkcloth',16)
 belt.prism(Hip+Vector((0,.29 if role=='plague' else .26,.05)),[(-.10,-.06),(.10,-.06),(.10,.06),(-.10,.06)],.061,'gold')
 belt.finish()
 for side,sign in [('L',-1),('R',1)]:
  b='UpperArm.'+side;g=Gear(b,arm,role+' segmented pauldron '+side,m);p=bp(arm,b)+Vector((sign*.12,.005,.075))
  r=.265 if role=='plague' else .23 if role=='malakor' else .20
  g.ellipsoid(p,(r,.205,.175),'rust' if role=='plague' else 'iron',16 if boss else 12,6 if boss else 5)
  g.ellipsoid(p+Vector((0,0,-.11)),(r+.01,.213,.048),'gold',14 if boss else 12,4)
  for i in range(3):
   q=p+Vector((sign*(.04+i*.073),0,.14));g.tube(q,q+Vector((sign*.10,0,.15 if role!='plague' else .08)),.048,.008,'bone' if role=='plague' else 'edge',9)
  for i in range(4):
   q=p+Vector((sign*(.06+i*.043),.19,-.045));g.ellipsoid(q,(.023,.017,.023),'gold',7,3)
  g.finish()
  e=bp(arm,'LowerArm.'+side);wr=bp(arm,'Wrist.'+side);d=(wr-e).normalized()
  g=Gear('LowerArm.'+side,arm,role+' articulated vambrace '+side,m)
  g.tube(e+d*.04,wr-d*.035,.108 if boss else .088,.084 if boss else .071,'iron' if role!='plague' else 'rust',12)
  g.tube(e+d*.045,e+d*.075,.113 if boss else .093,.113 if boss else .093,'gold',12)
  g.tube(wr-d*.065,wr-d*.035,.092,.092,'gold',12)
  g.finish()
  # Layered hip tassets tied to the real thigh bones, and plated shins.
  th='UpperLeg.'+side
  if arm.pose.bones.get(th):
   p=bp(arm,th);g=Gear(th,arm,role+' thigh tasset '+side,m)
   g.prism(p+Vector((sign*.035,.14,-.10)),[(-.115,.12),(.115,.12),(.105,-.19),(0,-.25),(-.105,-.19)],.055,'iron')
   g.prism(p+Vector((sign*.035,.17,-.15)),[(-.075,.075),(.075,.075),(.055,-.09),(-.055,-.09)],.021,'gold' if role=='guard' else 'edge');g.finish()
  lo='LowerLeg.'+side
  if arm.pose.bones.get(lo):
   p=bp(arm,lo);g=Gear(lo,arm,role+' shin plate '+side,m);g.ellipsoid(p+Vector((0,.055,-.15)),(.108,.10,.22),'iron',12,5)
   g.ellipsoid(p+Vector((0,.095,.025)),(.12,.073,.092),'gold' if role=='guard' else 'edge',10,4);g.finish()
def weapon(arm,role,m):
 p=bp(arm,'Wrist.R')+Vector((.022,.03,-.067));w=Gear('Wrist.R',arm,role+' primary forged weapon',m)
 axis=Vector((.28,0,1)).normalized()
 if role=='guard':
  w.tube(p-axis*.68,p+axis*1.35,.035,.033,'wood',10);w.tube(p-axis*.18,p+axis*.19,.045,.045,'leather',10)
  c=p+axis*1.24
  w.prism(c,[(0,.30),(.08,.05),(.04,-.12),(-.04,-.12),(-.08,.05)],.052,'iron')
  w.prism(c+Vector((0,.035,0)),[(0,.30),(.035,.05),(0,-.09),(-.035,.05)],.014,'gold')
  w.prism(c+Vector((.02,0,-.10)),[(-.04,.08),(.17,.19),(.34,.12),(.39,-.07),(.29,-.19),(.05,-.09)],.065,'iron')
  w.prism(c+Vector((.02,.040,-.10)),[(.17,.19),(.34,.12),(.39,-.07),(.29,-.19),(.25,-.15),(.31,-.07),(.27,.10)],.016,'gold')
 else:
  length=1.44 if role=='malakor' else 1.03
  w.tube(p-axis*.22,p+axis*.11,.042,.040,'leather',12)
  c=p+axis*.10
  w.tube(c+Vector((-.19,0,0)),c+Vector((.19,0,0)),.043,.042,'gold' if role=='malakor' else 'rust',10)
  # Long broad greatsword or corroded, irregular plague blade. Real cutting
  # edge and fuller geometry; design is visual only.
  c=c+axis*.07
  if role=='malakor':
   shape=[(-.10,0),(.10,0),(.14,.24),(.11,.90),(.07,length-.16),(0,length),(-.07,length-.16),(-.11,.90),(-.14,.24)]
  else:shape=[(-.09,0),(.09,0),(.14,.20),(.11,.42),(.17,.55),(.09,.81),(0,length),(-.07,.81),(-.13,.42)]
  # Rotate blade geometry along outward-facing shaft axis in the xz plane.
  angle=math.atan2(axis.x,axis.z)
  def rot(points):return [(x*cos(angle)+z*sin(angle),-x*sin(angle)+z*cos(angle)) for x,z in points]
  w.prism(c,rot(shape),.064,'iron' if role=='malakor' else 'rust')
  w.prism(c+Vector((0,.038,0)),rot([(0,0),(.09,0),(.12,.24),(.10,.75),(0,length),(.038,.75),(.05,.24)]),.015,'edge')
  if role=='malakor':
   for j in range(5):
    q=c+axis*(.20+j*.16)+Vector((0,.046,0));w.prism(q,[(-.035,.025),(.03,.025),(.035,-.025),(-.03,-.02)],.009,'rune')
  w.ellipsoid(p-axis*.20,(.065,.048,.060),'gold',10,4)
 w.finish()
 if role=='plague':
  # Censer actually hangs from independent swinging joint; chain linked
  # in neutral and body weighted to animated CenserSwing bone.
  hand=bp(arm,'Wrist.L')+Vector((-.05,.035,-.06));c=bp(arm,'CenserSwing')
  chain=Gear('Wrist.L',arm,'Plague censer iron links',m)
  for i in range(4):
   q=hand+(c-hand)*(i+.5)/4
   # oval rings using little true cylindrical links
   for j in range(8):
    a=j*pi/4;b=(j+1)*pi/4
    def pos(t):return q+Vector((.032*cos(t) if i%2==0 else 0,.032*cos(t) if i%2 else 0,.047*sin(t)))
    chain.tube(pos(a),pos(b),.010,.010,'iron',5)
  chain.finish()
  cen=Gear('CenserSwing',arm,'Plague Lord rusted hanging censer',m);c=c+Vector((0,0,-.13))
  cen.ellipsoid(c,(.15,.15,.18),'rust',16,7)
  cen.loft(c,[(.065,.155,.155),(.115,.16,.16),(.14,.105,.105)],'gold',16)
  for j in range(8):
   a=j*pi/4;q=c+Vector((.133*cos(a),.133*sin(a),.02))
   cen.ellipsoid(q,(.035,.034,.055),'rune',8,4)
  cen.tube(c+Vector((0,0,.16)),c+Vector((0,0,.24)),.026,.026,'iron',8)
  cen.finish()
def render(arm,name):
 text=src[src.index('def studio('):src.index('\ndef build(')]
 text=text.replace("label='chief' if chief else 'scout'","label=review_id").replace("f'pilot-{label}-{suffix}.png'","f'{label}-{suffix}.png'").replace("scene.cycles.samples=20","scene.cycles.samples=16").replace("resolution_x=900;scene.render.resolution_y=900","resolution_x=800;scene.render.resolution_y=800")
 scope=dict(ns);scope['QA']=QA;scope['review_id']=name;exec(text,scope)
 return scope['studio'](arm,bpy.data.actions['Idle'],[o for o in bpy.context.scene.objects if o.type=='MESH'],False)
def count(path):
 raw=path.read_bytes();l,_=struct.unpack_from('<II',raw,12);d=json.loads(raw[20:20+l])
 return {'triangles':sum(d['accessors'][p.get('indices',p['attributes']['POSITION'])]['count']//3 for m in d['meshes'] for p in m['primitives']),'animations':{a['name']:len(a['channels']) for a in d['animations']},'skins':len(d.get('skins',[])),'bytes':len(raw),'sha256':hashlib.sha256(raw).hexdigest()}
def build(name,role):
 bpy.ops.wm.read_factory_settings(use_empty=True)
 bpy.ops.import_scene.gltf(filepath=str(OUT/'demon_knight.glb'))
 arm=next(o for o in bpy.context.scene.objects if o.type=='ARMATURE')
 idle=next(a for a in bpy.data.actions if '|Idle_' in a.name);get_pose(arm,idle);prep_bones(arm,role)
 a=boss_actions(arm,role);get_pose(arm,a['Idle'])
 m=palette(role);body_mesh(arm,role,m);get_pose(arm,a['Idle'])
 helmet(arm,role,m);armor(arm,role,m);weapon(arm,role,m);cloth_cape(arm,role,m)
 root=arm
 while root.parent:root=root.parent
 if role in ['malakor','plague']:
  root.scale*=1.20 if role=='malakor' else 1.14
 bpy.context.view_layer.update()
 dg=bpy.context.evaluated_depsgraph_get()
 minz=min((o.evaluated_get(dg).matrix_world@v.co).z for o in bpy.context.scene.objects if o.type=='MESH' for v in o.evaluated_get(dg).data.vertices)
 mm=root.matrix_world.copy();mm.translation.z+=.001-minz;root.matrix_world=mm;bpy.context.view_layer.update();get_pose(arm,a['Idle'])
 bpy.ops.wm.save_as_mainfile(filepath=str(QA/(name+'.blend')))
 arm.animation_data.action=None;arm.animation_data.use_nla=True
 for tr in arm.animation_data.nla_tracks:tr.mute=False
 bpy.context.scene.frame_set(0);path=OUT/(name+'.glb')
 bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_animations=True,export_animation_mode='NLA_TRACKS',export_skins=True,export_force_sampling=True,export_apply=False)
 d=count(path);print('B08_GLB',name,d,flush=True);return d
if __name__=='__main__':
 sel=[x for x in MODELS if not os.getenv('B08_ROLE') or x[1]==os.getenv('B08_ROLE')]
 result={}
 for name,role in sel:
  result[name]=build(name,role);(QA/('stats-'+role+'.json')).write_text(json.dumps(result[name],indent=2))
 for name,role in sel:
  bpy.ops.wm.open_mainfile(filepath=str(QA/(name+'.blend')))
  arm=next(o for o in bpy.context.scene.objects if o.type=='ARMATURE')
  result[name]['idle_world_bounds']=render(arm,name);(QA/('stats-'+role+'.json')).write_text(json.dumps(result[name],indent=2))
