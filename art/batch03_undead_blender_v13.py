"""Batch 3 authored dark-fantasy undead models. Licensed Quaternius base rigs,
real skinned meshes, original equipment and fully baked skeletal clips."""
import bpy,bmesh,math,os,json,struct,hashlib
from mathutils import Vector,Matrix,Quaternion,Euler
from math import pi,sin,cos
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1];OUT=ROOT/'assets/actors';QA=ROOT/'QA/v13/batch03';QA.mkdir(parents=True,exist_ok=True)
src=(ROOT/'art/goblin_pilots_blender_v13.py').read_text().split('\nfor chief in [False,True]:',1)[0]
ns={'__file__':str(ROOT/'art/goblin_pilots_blender_v13.py')};exec(src,ns)
Gear=ns['Gear'];mat=ns['mat'];bp=ns['bp'];get_pose=ns['get_pose']
MODELS=[('b03_14_risen_skeleton_warrior','skeleton'),('b03_15_skeleton_crossbowman','crossbow'),('b03_16_crypt_zombie','zombie'),('b03_17_cursed_wraith_banshee','wraith'),('b03_18_bone_knight','knight')]
def mats(role):
 return {'bone':mat(role+' weathered ivory bone',(.59,.54,.42),.89,0,61),'bone2':mat(role+' marrow shadow',(.35,.30,.23),.95,0,62),'iron':mat(role+' pitted dark iron',(.25,.26,.27),.75,.66,63),'edge':mat(role+' worn steel blade',(.57,.57,.52),.60,.78,64),'brass':mat(role+' tarnished bronze',(.55,.33,.11),.85,.55,65),'wood':mat(role+' gravewood',(.22,.14,.078),.91,0,66),'leather':mat(role+' rotten leather',(.19,.13,.085),.97,0,67),'cloth':mat(role+' crypt charcoal cloth',(.11,.13,.14),.97,0,68),'shroud':mat(role+' twilight shroud',(.12,.18,.23),.93,0,69),'lightcloth':mat(role+' faded blue gray fabric',(.20,.23,.23),.96,0,70),'eye':mat(role+' ghostly cold eyes',(.09,.41,.54),.48,0,71,(.04,.46,.65)),'dark':mat(role+' socket shadow',(.034,.038,.042),.98,0,72),'skin':mat(role+' pallid corpse skin',(.28,.33,.26),.94,0,73),'bruise':mat(role+' cold discoloration',(.18,.19,.19),.95,0,74)}
def snap(arm):return {b.name:tuple(b.matrix_basis.decompose()) for b in arm.pose.bones}
def restore(arm,base):
 for b in arm.pose.bones:
  loc,rot,scale=base[b.name];b.rotation_mode='QUATERNION';b.location=loc;b.rotation_quaternion=rot;b.scale=scale
 bpy.context.view_layer.update()
def arm_world_aim(arm,name,child,target):
 b=arm.pose.bones[name];h=arm.matrix_world@b.head
 tail=arm.matrix_world@arm.pose.bones[child].head if child else arm.matrix_world@b.tail
 delta=(tail-h).normalized().rotation_difference((Vector(target)-h).normalized()).to_matrix().to_4x4()
 b.matrix=arm.matrix_world.inverted()@Matrix.Translation(h)@delta@Matrix.Translation(-h)@arm.matrix_world@b.matrix;bpy.context.view_layer.update()
def bake_action(arm,name,frames):
 a=bpy.data.actions.new(name);a.use_fake_user=True
 for b in arm.pose.bones:
  for n,(p,dim) in enumerate([('location',3),('rotation_quaternion',4),('scale',3)]):
   for i in range(dim):
    f=a.fcurves.new('pose.bones["'+b.name+'"].'+p,index=i,action_group=b.name)
    f.keyframe_points.add(len(frames))
    for j,(frame,vals) in enumerate(frames):
     f.keyframe_points[j].co=(frame,vals[b.name][n][i]);f.keyframe_points[j].interpolation='LINEAR'
    f.update()
 return a
def source_actions(arm,role):
 old=list(bpy.data.actions)
 def choose(pattern):
  return next((a for a in old if pattern in a.name),None)
 skel=role!='zombie'
 source_idle=choose('Skeleton_Idle' if skel else '|Idle_')
 for t in arm.animation_data.nla_tracks:t.mute=True
 arm.animation_data.action=source_idle
 # Capture the source importer pose's missing channels before clip reset.
 bpy.context.scene.frame_set(5);bpy.context.view_layer.update();base=snap(arm)
 source={
  'Idle':source_idle,'Walk':choose('Skeleton_Running' if skel else '|Walk_'),
  'Run':choose('Skeleton_Running' if skel else '|Run_'),
  'Attack':choose('Skeleton_Attack' if skel else '|Punch_Right_'),
  'Heavy':choose('Skeleton_Attack' if skel else '|Punch_Left_'),
  'Hit':choose('Skeleton_Hit' if skel else '|HitRecieve_'),
  'Death':choose('Skeleton_Death' if skel else '|Death_')
 }
 # Store all original motion samples before removing source tracks.
 outputs={}
 for name,a in source.items():
  special=(role=='wraith' and name!='Death') or (role=='crossbow' and name in ['Attack','Heavy']) or (role=='zombie' and name=='Idle') or a is None
  frames=[]
  if special:
   length=48 if name=='Idle' else 25
   for frame in [0,6,12,19,25] if length==25 else [0,12,24,36,48]:
    restore(arm,base);t=frame/length;f=sin(pi*t)
    if role=='wraith':
     h=arm.pose.bones['Hips'];h.location+=Vector((0,0,.001*sin(2*pi*t)))
     b=arm.pose.bones['Torso'];b.rotation_quaternion=b.rotation_quaternion@Euler((.045*sin(2*pi*t),.06*sin(pi*t),.035*sin(2*pi*t)),'XYZ').to_quaternion()
     if name in ['Attack','Heavy'] and f>.05:
      for side,sign in [('L',1),('R',-1)]:
       upper=side+'.UpperLeg.001';lower=side+'.DownLeg.001';shoulder=bp(arm,upper)
       arm_world_aim(arm,upper,lower,shoulder+Vector((sign*.13,.27,.12))*max(f,.05))
     if name=='Hit':h.rotation_quaternion=h.rotation_quaternion@Euler((.11*f,0,.12*f),'XYZ').to_quaternion()
    elif role=='crossbow' and name in ['Attack','Heavy']:
     if f>.05:
      for side,sign in [('R',-1),('L',1)]:
       upper=side+'.UpperLeg.001';lower=side+'.DownLeg.001';shoulder=bp(arm,upper)
       arm_world_aim(arm,upper,lower,shoulder+Vector((-sign*.08,.30,.015)))
    elif role=='zombie' and name=='Idle':
     # Hunched shoulders, arms hanging forward, asymmetric corpse idle.
     torso=arm.pose.bones['Torso'];torso.rotation_quaternion=torso.rotation_quaternion@Euler((.11,.045,.025*sin(2*pi*t)),'XYZ').to_quaternion()
     for side,sgn in [('L',-1),('R',1)]:
      shoulder=bp(arm,'UpperArm.'+side)
      arm_world_aim(arm,'UpperArm.'+side,'LowerArm.'+side,shoulder+Vector((sgn*.12,.12,-.25)))
    else:
     b=arm.pose.bones['Torso'];b.rotation_quaternion=b.rotation_quaternion@Euler((.12*f,0,.12*f),'XYZ').to_quaternion()
    bpy.context.view_layer.update();frames.append((frame,snap(arm)))
  else:
   arm.animation_data.action=a;start,end=map(int,a.frame_range)
   for frame in sorted(set(list(range(start,end+1,2))+[end])):
    restore(arm,base);bpy.context.scene.frame_set(frame);bpy.context.view_layer.update()
    # Skeleton source is running; Walk retimes to a slower march.
    target=round((frame-start)*(1.35 if skel and name=='Walk' else 1.0))
    frames.append((target,snap(arm)))
  outputs[name]=frames
 # The original Actions belong to source rigs; new clips explicitly contain
 # every bone track and no inherited bind-pose gaps.
 arm.animation_data.action=None
 for t in list(arm.animation_data.nla_tracks):arm.animation_data.nla_tracks.remove(t)
 for a in old:bpy.data.actions.remove(a)
 new={}
 for name,frames in outputs.items():
  new[name]=bake_action(arm,name,frames)
 for name,a in new.items():
  tr=arm.animation_data.nla_tracks.new();tr.name=name;tr.strips.new(name,0,a);tr.mute=True
 get_pose(arm,new['Idle'])
 return new
def decimate(obj,ratio):
 bpy.ops.object.select_all(action='DESELECT');obj.select_set(True);bpy.context.view_layer.objects.active=obj
 d=obj.modifiers.new('MobileBudgetRetopo','DECIMATE');d.ratio=ratio;d.use_collapse_triangulate=True
 while obj.modifiers.find(d.name)>0:bpy.ops.object.modifier_move_up(modifier=d.name)
 bpy.ops.object.modifier_apply(modifier=d.name)
def skeleton_gear(arm,role,m):
 H,T,Hip=bp(arm,'Head'),bp(arm,'Torso'),bp(arm,'Hips')
 # Actual existing skull is kept; shaded inset sockets and focused glow.
 eye=Gear('Head',arm,role+' socket glow',m)
 for side in [-1,1]:
  p=H+Vector((side*.085,.19,.185));eye.ellipsoid(p,(.052,.020,.036),'dark',8,3);eye.ellipsoid(p+Vector((0,.020,0)),(.018,.010,.018),'eye',7,3)
 eye.finish()
 h=Gear('Head',arm,role+' headgear',m)
 if role in ['wraith','crossbow']:
  # Hood shell with open face arch; never intersect forehead/sockets.
  v=[];faces=[];N=16
  for j,(z,rx,ry) in enumerate([(.045,.259,.265),(.18,.282,.285),(.31,.275,.255),(.43,.08,.09)]):
   for i in range(N):
    theta=math.radians(142+256*i/(N-1))
    v.append(H+Vector((rx*cos(theta),-.035+ry*sin(theta),z)))
  for j in range(3):
   for i in range(N-1):k=j*N+i;faces.append((k,k+1,k+N+1,k+N))
  h.mesh(v,faces,'shroud' if role=='wraith' else 'cloth')
  h.loft(H+Vector((0,-.028,.31)),[(0,.27,.27),(.08,.26,.25),(.19,.13,.13),(.23,.03,.03)],'shroud' if role=='wraith' else 'cloth',12)
 elif role=='knight':
  h.loft(H+Vector((0,-.03,.30)),[(0,.275,.28),(.10,.28,.28),(.22,.18,.19),(.28,.06,.075)],'iron',14)
  h.loft(H+Vector((0,.00,.30)),[(0,.285,.29),(.035,.285,.29)],'brass',14)
  for side in [-1,1]:
   p=H+Vector((side*.22,.04,.28));h.tube(p,p+Vector((side*.12,-.01,.21)),.055,.01,'bone',8)
   h.prism(H+Vector((side*.20,.13,.12)),[(-.065,.13),(.065,.13),(.07,-.10),(0,-.17),(-.05,-.10)],.048,'iron')
 elif role=='skeleton':
  h.loft(H+Vector((0,-.03,.30)),[(0,.273,.28),(.10,.275,.28),(.21,.16,.17),(.26,.07,.08)],'iron',10)
  h.loft(H+Vector((0,-.02,.30)),[(0,.285,.29),(.032,.285,.29)],'brass',10)

 h.finish()
 if role=='wraith':
  # Layered uneven draping shroud. Torso and lower shroud are independent
  # deform sections, animated by the floating rig (not a particle billboard).
  cape=Gear('Torso',arm,'Wraith tattered mantle',m)
  cape.loft(T+Vector((0,-.025,.21)),[(-.24,.30,.24),(.13,.30,.27),(.26,.29,.25),(.37,.24,.20)],'shroud',16);cape.finish()
  skirt=Gear('Hips',arm,'Wraith torn floating shroud',m)
  c=Hip+Vector((0,-.01,.04));v=[];N=20
  for j,(z,rx,ry) in enumerate([(0.25,.29,.23),(-.05,.31,.22),(-.30,.42,.26),(-.44,.48,.28)]):
   for k in range(N):
    a=k*2*pi/N;zz=z+(0.09*sin(k*2.17)+.065*cos(k*1.38) if j==3 else 0)
    v.append(c+Vector((rx*cos(a),ry*sin(a),zz)))
  f=[(j*N+k,j*N+(k+1)%N,(j+1)*N+(k+1)%N,(j+1)*N+k) for j in range(3) for k in range(N)]
  skirt.mesh(v,f,'cloth');skirt.finish()
  for side in ['L','R']:
   g=Gear(side+'.UpperLeg.001',arm,'Wraith ragged sleeve '+side,m);e=bp(arm,side+'.UpperLeg.001');sign=1 if side=='L' else -1
   g.prism(e+Vector((sign*.055,.015,-.085)),[(-.10,.11),(.10,.11),(.12,-.13),(0,-.18),(-.095,-.14)],.13,'shroud');g.finish()

  return
 # Actual foot bones and articulated knees: the source skeleton has
 # stump-like ends; add metatarsal/phalange shapes weighted to its shin.
 for side in ['L','R']:
  p=bp(arm,side+'.DownLeg')
  foot=Gear(side+'.DownLeg',arm,role+' skeletal foot '+side,m)
  center=Vector((p.x,p.y+.035,.063))
  foot.ellipsoid(center,(.077,.11,.048),'bone',8,4)
  for i in [-1,0,1]:
   q=center+Vector((i*.036,.064,-.018));foot.tube(q,q+Vector((i*.008,.065,0)),.016,.012,'bone',6)
  foot.finish()
  joint=Gear(side+'.DownLeg',arm,role+' knee joint '+side,m);joint.ellipsoid(p,(.066,.064,.065),'bone',8,3);joint.finish()
  elbow=Gear(side+'.DownLeg.001',arm,role+' elbow joint '+side,m);elbow.ellipsoid(bp(arm,side+'.DownLeg.001'),(.057,.055,.057),'bone',8,3);elbow.finish()
 # Equipment real bone-attached, mesh armor fits the rib cage rather than
 # concealing the skeletal anatomy of warrior and crossbowman.
 torso=Gear('Torso',arm,role+' chest harness',m)
 if role=='knight':
  for i in range(3):
   p=T+Vector((0,.18,.24-i*.11))
   torso.prism(p,[(-.27,.10),(0,.14),(.27,.10),(.24,-.10),(0,-.15),(-.24,-.10)],.06,'iron')
   torso.prism(p+Vector((0,.038,.04)),[(-.20,.02),(0,.05),(.20,.02),(.17,-.03),(0,-.03),(-.17,-.03)],.018,'brass')
 else:
  for sign in [-1,1]:
   torso.tube(T+Vector((sign*.17,.17,.26)),T+Vector((-sign*.16,.16,-.12)),.022,.023,'leather',7)
  if role=='skeleton':torso.prism(T+Vector((0,.18,.11)),[(-.15,.09),(.15,.09),(.11,-.11),(-.11,-.11)],.045,'iron')
 torso.finish()
 belt=Gear('Hips',arm,role+' waist',m)
 belt.loft(Hip+Vector((0,0,.045)),[(-.03,.23,.16),(.04,.235,.17)],'leather',12)
 belt.prism(Hip+Vector((0,.18,.06)),[(-.06,-.03),(.06,-.03),(.06,.04),(-.06,.04)],.04,'brass');belt.finish()
 if role=='knight':
  for side,sign in [('L',1),('R',-1)]:
   sh=Gear(side+'.UpperLeg.001',arm,'Bone knight spiked shoulder '+side,m);p=bp(arm,side+'.UpperLeg.001')
   sh.ellipsoid(p+Vector((sign*.09,.025,.09)),(.19,.18,.14),'iron',12,5)
   sh.ellipsoid(p+Vector((sign*.09,.035,.055)),(.20,.19,.05),'brass',12,3)
   for i in range(3):q=p+Vector((sign*(.05+i*.058),0,.17));sh.tube(q,q+Vector((sign*.08,0,.13)),.04,.004,'bone',7)
   sh.finish()
   fore=Gear(side+'.DownLeg.001',arm,'Knight vambrace '+side,m);e=bp(arm,side+'.DownLeg.001')
   fore.ellipsoid(e+Vector((sign*.035,.025,-.10)),(.095,.09,.16),'iron',10,4);fore.finish()
   leg=Gear(side+'.DownLeg',arm,'Knight greave '+side,m);q=bp(arm,side+'.DownLeg')
   leg.ellipsoid(q+Vector((0,.04,-.09)),(.10,.09,.16),'iron',10,4);leg.finish()
 # Grip inferred from actual source forearm span in neutral. Bone-bound.
 p=bp(arm,'R.DownLeg.001')+Vector((-.065,.025,-.22))
 if role=='crossbow':
  cross=Gear('R.DownLeg.001',arm,'Crossbow stock and prod',m)
  cross.prism(p+Vector((0,.035,.025)),[(-.05,-.04),(.05,-.04),(.055,.035),(-.045,.035)],.38,'wood')
  center=p+Vector((0,.21,.04));cross.tube(p+Vector((0,-.20,.04)),center,.032,.035,'wood',8)
  for side in [-1,1]:
   q=center+Vector((side*.20,-.045,0));r=center+Vector((side*.26,-.13,0))
   cross.tube(center,q,.018,.015,'iron',7);cross.tube(q,r,.015,.011,'iron',7)
   cross.tube(r,p+Vector((0,-.08,.04)),.004,.004,'leather',5)
  cross.tube(p+Vector((0,-.13,.095)),p+Vector((0,.34,.095)),.009,.009,'wood',6)
  cross.tube(p+Vector((0,.34,.095)),p+Vector((0,.40,.095)),.021,.003,'edge',6)
  cross.finish()
  q=Gear('Torso',arm,'Crossbowman bolt case',m);c=T+Vector((.17,-.16,-.04));q.tube(c,c+Vector((.04,0,.33)),.07,.075,'leather',9)
  for i in range(3):r=c+Vector(((i-1)*.04,0,.30));q.tube(r,r+Vector((0,0,.16)),.006,.006,'wood',5)
  q.finish()
 else:
  sword=Gear('R.DownLeg.001',arm,role+' rusted blade',m)
  sword.tube(p-Vector((0,0,.10)),p+Vector((0,0,.05)),.025,.024,'leather',8)
  sword.tube(p+Vector((-.10,0,.04)),p+Vector((.10,0,.04)),.021,.021,'brass',8)
  length=.65 if role=='knight' else .48
  sword.prism(p+Vector((0,0,.05)),[(-.055,0),(.055,0),(.06,length-.10),(0,length),(-.06,length-.10)],.035,'iron')
  sword.prism(p+Vector((0,.021,.05)),[(0,0),(.055,0),(.06,length-.10),(0,length),(.022,length-.10)],.014,'edge');sword.finish()
  sh=Gear('L.DownLeg.001',arm,role+' scarred shield',m);q=bp(arm,'L.DownLeg.001')+Vector((.055,.095,-.15))
  radius=.30 if role=='knight' else .20
  for r,y,depth,key in [(radius,.01,.065,'iron'),(radius*.86,.06,.035,'wood')]:
   sh.tube(q+Vector((0,y-depth/2,0)),q+Vector((0,y+depth/2,0)),r,r,key,14 if role=='knight' else 10)
  sh.ellipsoid(q+Vector((0,.10,0)),(.062,.045,.062),'brass',10,4)
  for i in range(6):
   a=i*pi/3;sh.ellipsoid(q+Vector((radius*.91*cos(a),.061,radius*.91*sin(a))),(.014,.014,.014),'brass',5,3)
  sh.finish()
def zombie_mesh(arm,m):
 meshes=[x for x in bpy.context.scene.objects if x.type=='MESH' and x.name.startswith('Farmer')]
 for o in meshes:
  if 'Head' in o.name:
   bpy.data.objects.remove(o,do_unlink=True);continue
  for i,old in enumerate(list(o.data.materials)):
   n=old.name.lower();key='skin' if 'skin' in n else 'dark' if ('eyebrow' in n or 'red' in n) else 'eye' if 'eye' in n else 'leather' if 'brown' in n else 'lightcloth' if 'blue' in n else 'cloth'
   o.data.materials[i]=m[key]
  # GLB UV seam duplicates must be welded before decimation, or collar/
  # trouser triangles collapse as isolated faces, leaving gaps.
  bm=bmesh.new();bm.from_mesh(o.data);bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=.0000025)
  bm.to_mesh(o.data);bm.free();o.data.update()
  decimate(o,.35 if 'Body' in o.name else .42)
 H=bp(arm,'Head');T=bp(arm,'Torso');Hip=bp(arm,'Hips')
 # Original pallid anatomical head sculpt: no farmer hat, deep sockets,
 # narrowed nose bridge, chin/jaw, sunken lips, asymmetry and scarred cheeks.
 face=Gear('Head',arm,'Crypt zombie sculpted corpse head',m)
 face.ellipsoid(H+Vector((0,.035,.08)),(.13,.126,.185),'skin',12,7)
 face.ellipsoid(H+Vector((0,.092,-.032)),(.108,.103,.090),'skin',10,5)
 for side in [-1,1]:
  p=H+Vector((side*.064,.15,.085));face.ellipsoid(p,(.043,.024,.029),'bruise',8,4)
  face.ellipsoid(p+Vector((0,.020,0)),(.019,.012,.015),'eye',7,3)
  face.tube(p+Vector((-side*.042,.003,.028)),p+Vector((side*.043,-.014,.039)),.024,.021,'skin',6)
  face.ellipsoid(H+Vector((side*.115,.024,.048)),(.028,.039,.061),'skin',7,4)
 face.prism(H+Vector((0,.165,.04)),[(-.023,.055),(.023,.055),(.034,-.034),(0,-.045),(-.035,-.034)],.038,'skin')
 face.tube(H+Vector((-.068,.175,-.060)),H+Vector((.057,.174,-.068)),.012,.011,'dark',7)
 face.finish()
 rag=Gear('Torso',arm,'Crypt zombie torn collar',m);rag.prism(T+Vector((0,.14,.24)),[(-.15,.08),(.12,.05),(.08,-.12),(.035,-.16),(-.04,-.07),(-.12,-.15)],.025,'cloth');rag.finish()
 for side,sign in [('L',-1),('R',1)]:
  g=Gear('LowerArm.'+side,arm,'Crypt zombie ragged wrist '+side,m);p=bp(arm,'Wrist.'+side);e=bp(arm,'LowerArm.'+side);d=(e-p).normalized()
  g.tube(p+d*.025,p+d*.071,.051,.055,'leather',8);g.finish()

def remove_wraith_lower(body):
 # Skull, hands and upper ribs remain real skeleton; floating shroud has
 # no protruding leg bones or visible treadmill walk.
 ev=body.evaluated_get(bpy.context.evaluated_depsgraph_get())
 coords=[ev.matrix_world@v.co for v in ev.data.vertices]
 bm=bmesh.new();bm.from_mesh(body.data);bm.faces.ensure_lookup_table()
 fs=[f for f in bm.faces if max(coords[v.index].z for v in f.verts)<.72 and max(abs(coords[v.index].x) for v in f.verts)<.27]
 bmesh.ops.delete(bm,geom=fs,context='FACES_ONLY');bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS');bm.to_mesh(body.data);bm.free()
def render(arm,name):
 text=src[src.index('def studio('):src.index('\ndef build(')]
 text=text.replace("label='chief' if chief else 'scout'","label=review_id").replace("f'pilot-{label}-{suffix}.png'","f'{label}-{suffix}.png'").replace("scene.cycles.samples=20","scene.cycles.samples=12").replace("resolution_x=900;scene.render.resolution_y=900","resolution_x=720;scene.render.resolution_y=720")
 if 'wraith' in name:text=text.replace('floor=minimum[2]','floor=0.0')
 scope=dict(ns);scope['QA']=QA;scope['review_id']=name;exec(text,scope)
 return scope['studio'](arm,bpy.data.actions['Idle'],[o for o in bpy.context.scene.objects if o.type=='MESH'],False)
def count(path):
 raw=path.read_bytes();l,_=struct.unpack_from('<II',raw,12);d=json.loads(raw[20:20+l])
 return {'triangles':sum(d['accessors'][p.get('indices',p['attributes']['POSITION'])]['count']//3 for m in d['meshes'] for p in m['primitives']),'animations':{a['name']:len(a['channels']) for a in d['animations']},'skins':len(d.get('skins',[])),'bytes':len(raw),'sha256':hashlib.sha256(raw).hexdigest()}
def build(name,role):
 bpy.ops.wm.read_factory_settings(use_empty=True)
 bpy.ops.import_scene.gltf(filepath=str(OUT/('villager.glb' if role=='zombie' else 'undead.glb')))
 arm=next(o for o in bpy.context.scene.objects if o.type=='ARMATURE')
 for o in list(bpy.context.scene.objects):
  if o.type=='MESH' and not (o.name.startswith('Farmer') if role=='zombie' else o.name=='Cylinder.001'):bpy.data.objects.remove(o,do_unlink=True)
 a=source_actions(arm,role);get_pose(arm,a['Idle']);m=mats(role)
 if role=='zombie':zombie_mesh(arm,m)
 else:
  body=next(x for x in bpy.context.scene.objects if x.type=='MESH')
  for i in range(len(body.data.materials)):body.data.materials[i]=m['bone']
  if role=='wraith':remove_wraith_lower(body)
  if role in ['skeleton','crossbow','wraith']:decimate(body,.70 if role!='wraith' else .62)
  skeleton_gear(arm,role,m)
 # Grounded neutral mesh, or deliberately hovering shroud above ground.
 bpy.context.view_layer.update();dg=bpy.context.evaluated_depsgraph_get()
 minz=min((o.evaluated_get(dg).matrix_world@v.co).z for o in bpy.context.scene.objects if o.type=='MESH' for v in o.evaluated_get(dg).data.vertices)
 dz=(.20 if role=='wraith' else .001)-minz
 root=arm
 while root.parent:root=root.parent
 mm=root.matrix_world.copy();mm.translation.z+=dz;root.matrix_world=mm;bpy.context.view_layer.update()
 get_pose(arm,a['Idle'])
 bpy.ops.wm.save_as_mainfile(filepath=str(QA/(name+'.blend')))
 arm.animation_data.action=None;arm.animation_data.use_nla=True
 for tr in arm.animation_data.nla_tracks:tr.mute=False
 bpy.context.scene.frame_set(0)
 path=OUT/(name+'.glb')
 bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_animations=True,export_animation_mode='NLA_TRACKS',export_skins=True,export_force_sampling=True,export_apply=False)
 d=count(path);print('B03_GLB',name,d,flush=True);return d
if __name__=='__main__':
 sel=[x for x in MODELS if not os.getenv('B03_ROLE') or x[1]==os.getenv('B03_ROLE')]
 result={}
 for name,role in sel:
  result[name]=build(name,role);(QA/('stats-'+role+'.json')).write_text(json.dumps(result[name],indent=2))
 for name,role in sel:
  bpy.ops.wm.open_mainfile(filepath=str(QA/(name+'.blend')))
  arm=next(o for o in bpy.context.scene.objects if o.type=='ARMATURE')
  result[name]['idle_world_bounds']=render(arm,name)
  (QA/('stats-'+role+'.json')).write_text(json.dumps(result[name],indent=2))
