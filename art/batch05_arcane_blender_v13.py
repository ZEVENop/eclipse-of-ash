"""Batch5 arcane models: authored skinned cloth, animated magic book,
articulated membrane wings, role-specific equipment. Blender 4.3."""
import bpy,bmesh,math,os,json,struct,hashlib
from mathutils import Vector,Matrix,Quaternion,Euler
from math import pi,sin,cos
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1];OUT=ROOT/'assets/actors';QA=ROOT/'QA/v13/batch05';QA.mkdir(parents=True,exist_ok=True)
src=(ROOT/'art/goblin_pilots_blender_v13.py').read_text().split('\nfor chief in [False,True]:',1)[0]
ns={'__file__':str(ROOT/'art/goblin_pilots_blender_v13.py')};exec(src,ns)
Gear=ns['Gear'];mat=ns['mat'];bp=ns['bp'];get_pose=ns['get_pose']
und=(ROOT/'art/batch03_undead_blender_v13.py').read_text().split("\nif __name__=='__main__':",1)[0]
us={'__file__':str(ROOT/'art/batch03_undead_blender_v13.py')};exec(und,us)
snap=us['snap'];restore=us['restore'];bake_action=us['bake_action'];aim=us['arm_world_aim'];decimate=us['decimate']
MODELS=[('b05_25_coven_witch','witch'),('b05_26_dark_warlock','warlock'),('b05_27_necromancer','necro'),('b05_28_hollow_winged_knight','winged')]
def palette(role):
 colors={'witch':((.12,.13,.16),(.23,.10,.21),(.51,.45,.39)),'warlock':((.065,.065,.085),(.21,.10,.35),(.32,.27,.28)),'necro':((.11,.055,.16),(.25,.13,.33),(.42,.38,.32)),'winged':((.08,.085,.10),(.19,.07,.14),(.28,.26,.25))}
 cloth,accent,skin=colors[role]
 return {'cloth':mat(role+' dark woven wool',cloth,.96,0,81),'accent':mat(role+' worn silk trim',accent,.88,0,82),'skin':mat(role+' muted skin',skin,.86,0,83),'hair':mat(role+' ash hair',(.075,.065,.055),.95,0,84),'shadow':mat(role+' deep eye shadow',(.035,.026,.035),.98,0,85),'iris':mat(role+' cold luminous gaze',(.32,.12,.57),.56,0,86,(.33,.06,.64)),'iron':mat(role+' obsidian forged steel',(.17,.18,.22),.64,.75,87),'edge':mat(role+' sharpened iron rim',(.43,.42,.45),.59,.79,88),'brass':mat(role+' aged brass filigree',(.58,.37,.16),.75,.66,89),'wood':mat(role+' weathered ash staff',(.18,.12,.075),.94,0,90),'leather':mat(role+' scuffed leather',(.16,.105,.075),.96,0,91),'bone':mat(role+' grave ivory',(.60,.54,.42),.87,0,92),'rune':mat(role+' violet rune crystal',(.32,.12,.65),.42,.08,93,(.39,.10,.8)),'paper':mat(role+' ancient parchment',(.62,.51,.32),.95,0,94),'wing':mat(role+' leathery bat membrane',(.115,.065,.115),.95,0,95),'wingvein':mat(role+' membrane cartilage',(.19,.14,.18),.87,0,96)}
def extra_bones(arm,spec):
 # spec entries are visible neutral pose world coordinates; convert back
 # into source parent bind space before adding true deform bones.
 transforms={}
 for n,head,tail,parent in spec:
  if parent in transforms:base=transforms[parent]
  else:
   p=arm.pose.bones[parent];base=arm.matrix_world@p.bone.matrix_local@p.matrix.inverted()@arm.matrix_world.inverted()
  transforms[n]=base
 bpy.ops.object.select_all(action='DESELECT');arm.select_set(True);bpy.context.view_layer.objects.active=arm;bpy.ops.object.mode_set(mode='EDIT')
 for n,h,t,parent in spec:
  b=arm.data.edit_bones.new(n);b.parent=arm.data.edit_bones[parent]
  b.head=arm.matrix_world.inverted()@transforms[n]@Vector(h);b.tail=arm.matrix_world.inverted()@transforms[n]@Vector(t)
 bpy.ops.object.mode_set(mode='OBJECT');bpy.context.view_layer.update()
def weighted_mesh(arm,name,positions,faces,weights,material):
 # Convert visible pose points to bind coordinates for mixed skin weights.
 mats={}
 for bname in {n for w in weights for n in w}:
  p=arm.pose.bones[bname];mats[bname]=arm.matrix_world@p.matrix@p.bone.matrix_local.inverted()@arm.matrix_world.inverted()
 coords=[]
 for p,w in zip(positions,weights):
  M=Matrix(((0,0,0,0),(0,0,0,0),(0,0,0,0),(0,0,0,0)))
  for n,value in w.items():M+=mats[n]*value
  coords.append(M.inverted()@Vector(p))
 mesh=bpy.data.meshes.new(name);mesh.from_pydata(coords,[],faces);mesh.update();obj=bpy.data.objects.new(name,mesh);bpy.context.scene.collection.objects.link(obj)
 mesh.materials.append(material)
 for p in mesh.polygons:p.use_smooth=True
 uv=mesh.uv_layers.new(name='UVMap')
 for p in mesh.polygons:
  for li in p.loop_indices:
   v=positions[mesh.loops[li].vertex_index];uv.data[li].uv=(v.x*2+v.y*.3,v.z*2+v.y*.4)
 for n in mats:
  g=obj.vertex_groups.new(name=n)
  for i,w in enumerate(weights):
   if n in w:g.add([i],w[n],'REPLACE')
 obj.parent=arm;obj.matrix_parent_inverse=arm.matrix_world.inverted();obj.matrix_world=Matrix.Identity(4)
 mod=obj.modifiers.new('Animated cloth/wing skin','ARMATURE');mod.object=arm
 return obj
def prepare_extras(arm,role):
 H,T,Hip=bp(arm,'Head'),bp(arm,'Torso'),bp(arm,'Hips');spec=[]
 if role!='winged':
  for k in range(4):
   a=k*pi/2+pi/4
   p=Hip+Vector((.10*cos(a),.10*sin(a),.02));q=Vector((p.x*2,p.y*2,.18))
   spec.append(('Cloth'+str(k),p,q,'Hips'))
  if role=='warlock':
   c=T+Vector((-.43,.32,.05));spec.append(('FloatingBook',c,c+Vector((0,0,.14)),'Torso'))
 else:
  root=bp(arm,'Chest')
  for side,sgn in [('L',-1),('R',1)]:
   p=root+Vector((sgn*.22,-.23,.04));el=root+Vector((sgn*.69,-.32,.47));wr=root+Vector((sgn*1.06,-.46,.84))
   tips=[root+Vector((sgn*1.68,-.43,.69)),root+Vector((sgn*1.52,-.49,.02)),root+Vector((sgn*1.02,-.37,-.56))]
   spec.append(('WingUpper.'+side,p,el,'Chest'));spec.append(('WingFore.'+side,el,wr,'WingUpper.'+side))
   for i,t in enumerate(tips):spec.append((f'WingFinger{i}.{side}',wr,t,'WingFore.'+side))
 extra_bones(arm,spec)
 return spec
def human_actions(arm,role):
 old=list(bpy.data.actions)
 choose=lambda pat:next((a for a in old if pat in a.name),None)
 idle=choose('|Idle_')
 for tr in arm.animation_data.nla_tracks:tr.mute=True
 arm.animation_data.action=idle;bpy.context.scene.frame_set(5);bpy.context.view_layer.update();base=snap(arm)
 src={'Idle':idle,'Walk':choose('|Walk_'),'Run':choose('|Run_'),'Attack':choose('|Punch_Right_'),'Heavy':choose('|Punch_Left_'),'Hit':choose('|HitRecieve_'),'Death':choose('|Death_')}
 # Sword source clips when available for knight.
 if role=='winged':
  sw=next((a for a in old if 'Sword_Attack' in a.name or 'Sword_Slash' in a.name),None)
  if sw:src['Attack']=sw;src['Heavy']=sw
 result={}
 for name,a in src.items():
  caster=role!='winged' and name in ['Attack','Heavy']
  length=28 if caster else int(a.frame_range[1]) if a else 24
  samples=[]
  for frame in sorted(set(list(range(0,length+1,3))+[length])):
   restore(arm,base)
   if a and not caster:
    arm.animation_data.action=a;bpy.context.scene.frame_set(frame);bpy.context.view_layer.update()
   else:arm.animation_data.action=None;bpy.context.scene.frame_set(frame);bpy.context.view_layer.update();restore(arm,base)
   t=frame/max(1,length);f=sin(pi*t)
   if caster and f>.08:
    R=bp(arm,'UpperArm.R');L=bp(arm,'UpperArm.L')
    aim(arm,'UpperArm.R','LowerArm.R',R+Vector((.13,.22,.18 if role!='warlock' else .09)))
    aim(arm,'LowerArm.R','Wrist.R',bp(arm,'LowerArm.R')+Vector((-.04,.18,.16)))
    aim(arm,'UpperArm.L','LowerArm.L',L+Vector((-.13,.22,.10)))
    aim(arm,'LowerArm.L','Wrist.L',bp(arm,'LowerArm.L')+Vector((.04,.18,.12)))
   if role!='winged':
    for k in range(4):
     b=arm.pose.bones['Cloth'+str(k)];amp=.16 if name in ['Walk','Run'] else .07
     b.rotation_quaternion=Quaternion((1,0,0,0))@Euler((amp*sin(2*pi*t+k*1.57),.06*cos(2*pi*t+k),.035*sin(2*pi*t+k)),'XYZ').to_quaternion()
    if role=='warlock':
     b=arm.pose.bones['FloatingBook'];b.location=Vector((0,.0004*sin(2*pi*t),.0005*sin(2*pi*t)));b.rotation_quaternion=Euler((.10*sin(2*pi*t),.12*cos(2*pi*t),.12*sin(pi*t)),'XYZ').to_quaternion()
   else:
    for side,sign in [('L',-1),('R',1)]:
     amp=.18 if name in ['Walk','Run'] else .10
     u=arm.pose.bones['WingUpper.'+side];v=arm.pose.bones['WingFore.'+side]
     u.rotation_quaternion=Euler((amp*sin(2*pi*t),sign*.20*f if name in ['Attack','Heavy'] else sign*.06*sin(2*pi*t),sign*.12*sin(2*pi*t)),'XYZ').to_quaternion()
     v.rotation_quaternion=Euler((.11*sin(2*pi*t),sign*.12*f,sign*.10*sin(2*pi*t)),'XYZ').to_quaternion()
     for i in range(3):
      b=arm.pose.bones[f'WingFinger{i}.{side}'];b.rotation_quaternion=Euler((.05*sin(2*pi*t+i*.7),0,sign*.08*f),'XYZ').to_quaternion()
   bpy.context.view_layer.update();samples.append((frame,snap(arm)))
  result[name]=samples
 arm.animation_data.action=None
 for tr in list(arm.animation_data.nla_tracks):arm.animation_data.nla_tracks.remove(tr)
 for a in old:bpy.data.actions.remove(a)
 out={}
 for name,frames in result.items():
  a=bake_action(arm,name,frames);out[name]=a;tr=arm.animation_data.nla_tracks.new();tr.name=name;tr.strips.new(name,0,a);tr.mute=True
 get_pose(arm,out['Idle']);return out
def body_mesh(arm,role,m):
 for obj in list(bpy.context.scene.objects):
  if obj.type!='MESH':continue
  keep=obj.name.startswith(('King_Body','King_Legs','King_Feet')) if role=='winged' else obj.name.startswith(('Medieval_Body','Medieval_Feet'))
  if not keep:bpy.data.objects.remove(obj,do_unlink=True);continue
  for i,old in enumerate(list(obj.data.materials)):
   n=old.name.lower();key='skin' if 'skin' in n else 'iron' if 'metal' in n else 'brass' if 'gold' in n else 'leather' if 'brown' in n else 'accent' if 'blue' in n else 'cloth'
   if role!='winged' and key=='iron':key='cloth'
   if role=='winged' and key=='leather':key='cloth'
   obj.data.materials[i]=m[key]
  bm=bmesh.new();bm.from_mesh(obj.data);bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=.0000025);bm.to_mesh(obj.data);bm.free();obj.data.update()
  ratio=.43 if role=='winged' else .28 if 'Body' in obj.name else .35
  decimate(obj,ratio)
def robe(arm,role,m):
 Hip=bp(arm,'Hips');N=24;v=[];w=[];faces=[]
 length=Hip.z-.18
 for j,(z,rx,ry) in enumerate([(Hip.z+.06,.205,.175),(Hip.z-.14,.25,.21),(Hip.z-length*.57,.31,.34),(Hip.z-length,.40,.43)]):
  for k in range(N):
   a=k*2*pi/N;wave=1+.09*cos(6*a)
   if role=='warlock' and j>1:rx*=1.0 # dimensions below applied per vertex
   width=(.88 if role=='warlock' else 1.06 if role=='necro' else 1.) if j>1 else 1.
   zz=z+((.09 if role=='necro' else .045)*sin(k*2.37) if j==3 else 0)
   v.append(Vector((Hip.x+rx*cos(a)*wave*width,Hip.y+ry*sin(a)*wave*width,zz)))
   if j==0:w.append({'Hips':1.});continue
   angle=(a-pi/4)%(2*pi)/(pi/2);i=int(angle)%4;f=angle-int(angle);mix=[.0,.45,.80,1.0][j]
   weights={'Hips':1-mix,'Cloth'+str(i):mix*(1-f),'Cloth'+str((i+1)%4):mix*f};w.append({n:value for n,value in weights.items() if value>.001})
 for j in range(3):
  for k in range(N):
   q=j*N+k;r=j*N+(k+1)%N;faces.append((q,r,r+N,q+N))
 weighted_mesh(arm,role+' articulated pleated robe',v,faces,w,m['cloth'] if role in ['witch','warlock'] else m['accent'])
 belt=Gear('Hips',arm,role+' fitted waist belt',m)
 belt.loft(Hip+Vector((0,0,.045)),[(-.035,.23,.195),(.025,.23,.195)],'leather',12)
 belt.prism(Hip+Vector((0,.205,.04)),[(-.055,-.03),(.055,-.03),(.055,.04),(-.055,.04)],.032,'brass');belt.finish()
def head_face(arm,role,m):
 H=bp(arm,'Head');g=Gear('Head',arm,role+' sculpted face',m)
 if role=='witch':
  g.ellipsoid(H+Vector((0,.045,.095)),(.122,.114,.165),'skin',12,6)
  g.ellipsoid(H+Vector((0,.095,-.005)),(.091,.097,.082),'skin',10,4)
  for side in [-1,1]:
   p=H+Vector((side*.055,.145,.085));g.ellipsoid(p,(.037,.018,.020),'shadow',8,3);g.ellipsoid(p+Vector((0,.016,0)),(.016,.007,.014),'iris',7,3)
   g.tube(p+Vector((-side*.036,.007,.025)),p+Vector((side*.03,-.015,.032)),.015,.012,'hair',6)
   h=H+Vector((side*.115,-.022,.125));g.ellipsoid(h,(.053,.075,.17),'hair',8,4)
   g.tube(h-Vector((0,0,.05)),h+Vector((side*.035,-.015,-.25)),.045,.015,'hair',7)
  g.prism(H+Vector((0,.166,.04)),[(-.015,.05),(.015,.05),(.022,-.03),(0,-.036),(-.025,-.03)],.027,'skin')
  g.tube(H+Vector((-.045,.176,-.035)),H+Vector((.044,.176,-.035)),.008,.008,'shadow',6)
 elif role=='warlock':
  g.ellipsoid(H+Vector((0,.045,.095)),(.136,.12,.17),'skin',12,6)
  for side in [-1,1]:
   p=H+Vector((side*.062,.16,.08));g.ellipsoid(p,(.047,.023,.030),'shadow',8,4);g.ellipsoid(p+Vector((0,.020,0)),(.02,.008,.014),'iris',7,3)
   g.tube(p+Vector((-side*.033,.007,.035)),p+Vector((side*.042,-.01,.04)),.024,.018,'skin',7)
  g.ellipsoid(H+Vector((0,.145,-.032)),(.075,.045,.068),'shadow',8,4)
  g.prism(H+Vector((0,.17,.025)),[(-.020,.06),(.020,.06),(.035,-.035),(0,-.04),(-.035,-.035)],.036,'skin')
  g.tube(H+Vector((-.047,.183,-.057)),H+Vector((.050,.183,-.056)),.012,.012,'shadow',7)
 elif role=='necro':
  # Bone mask with carved cheek arches and detached lower jaw.
  g.ellipsoid(H+Vector((0,.04,.11)),(.138,.130,.16),'bone',12,6)
  g.prism(H+Vector((0,.15,-.018)),[(-.105,.07),(.105,.07),(.082,-.08),(.045,-.105),(-.045,-.105),(-.082,-.08)],.066,'bone')
  for side in [-1,1]:
   p=H+Vector((side*.061,.156,.085));g.ellipsoid(p,(.050,.024,.046),'shadow',9,4);g.ellipsoid(p+Vector((0,.022,0)),(.014,.008,.015),'iris',7,3)
   g.tube(H+Vector((side*.11,.122,.07)),H+Vector((side*.077,.170,-.027)),.036,.022,'bone',7)
  g.prism(H+Vector((0,.182,.015)),[(-.027,.033),(.027,.033),(.016,-.022),(-.016,-.022)],.012,'shadow')
  g.prism(H+Vector((0,.19,-.063)),[(-.065,.02),(.065,.02),(.06,-.014),(-.06,-.014)],.012,'shadow')
  for i in range(5):
   p=H+Vector(((i-2)*.025,.20,-.064));g.tube(p,p+Vector((0,0,-.025)),.011,.010,'bone',5)
 g.finish()
 head=Gear('Head',arm,role+' hat or hood',m)
 if role=='witch':
  c=H+Vector((0,-.018,.225))
  head.loft(c,[(-.018,.34,.29),(.008,.34,.29),(.028,.25,.24)],'cloth',16)
  head.loft(c,[(.025,.19,.18),(.13,.15,.15),(.25,.105,.11),(.39,.045,.06)],'cloth',14)
  head.tube(c+Vector((0,-.018,.34)),c+Vector((.075,-.065,.51)),.054,.006,'cloth',8)
  head.loft(c,[(.037,.20,.19),(.074,.20,.19)],'accent',14)
  head.prism(c+Vector((0,.199,.055)),[(-.042,-.027),(.042,-.027),(.042,.027),(-.042,.027)],.018,'brass')
 else:
  # Draped open-front hood with a deep face window.
  v=[];faces=[];N=16
  for j,(z,rx,ry) in enumerate([(-.08,.19,.17),(.04,.205,.21),(.20,.21,.20),(.31,.085,.095)]):
   for i in range(N):
    a=math.radians(140+260*i/(N-1));v.append(H+Vector((rx*cos(a),-.035+ry*sin(a),z)))
  for j in range(3):
   for i in range(N-1):k=j*N+i;faces.append((k,k+1,k+N+1,k+N))
  head.mesh(v,faces,'cloth')
  head.loft(H+Vector((0,-.03,.215)),[(0,.205,.21),(.07,.18,.18),(.17,.03,.03)],'cloth',12)
  if role=='warlock':
   for side in [-1,1]:
    a=H+Vector((side*.15,-.025,.22));b=a+Vector((side*.10,-.04,.12));c=b+Vector((side*.025,.02,.11));head.tube(a,b,.060,.036,'iron',8);head.tube(b,c,.036,.007,'bone',7)
 head.finish()
def arcane_equipment(arm,role,m):
 T,Hip=bp(arm,'Torso'),bp(arm,'Hips')
 mantle=Gear('Torso',arm,role+' sanctum mantle',m)
 if role=='warlock':
  mantle.loft(T+Vector((0,0,.20)),[(-.08,.29,.20),(.02,.31,.22),(.11,.25,.17)],'accent',12)
  for i in range(3):
   c=T+Vector(((i-1)*.13,.21,.11))
   mantle.prism(c,[(0,.05),(.025,0),(0,-.05),(-.025,0)],.018,'rune')
 elif role=='necro':
  mantle.loft(T+Vector((0,0,.17)),[(-.09,.28,.20),(.07,.27,.21),(.13,.20,.15)],'cloth',12)
  for side in [-1,1]:
   p=T+Vector((side*.17,.14,.15));mantle.tube(p,p+Vector((side*.04,.03,-.16)),.022,.017,'bone',7)
   mantle.prism(T+Vector((side*.12,.21,-.06)),[(-.045,.07),(.045,.07),(.037,-.12),(-.018,-.17)],.020,'accent')
 else:
  mantle.loft(T+Vector((0,0,.18)),[(-.07,.27,.18),(.03,.29,.19),(.13,.20,.15)],'accent',12)
  mantle.tube(T+Vector((-.13,.17,.17)),T+Vector((.13,.17,-.03)),.023,.022,'leather',7)
 mantle.finish()
 if role=='warlock':
  # Real separate bone kept above open palm, rotating/bobbing independent
  # of hand with all seven skeletal clips; open book has cover/page spread.
  c=bp(arm,'FloatingBook');book=Gear('FloatingBook',arm,'Levitation Grimoire',m)
  for side in [-1,1]:
   p=c+Vector((side*.085,.015,(-.022 if side==-1 else .022)))
   book.prism(p,[(-.09,-.085),(.09,-.085),(.09,.085),(-.09,.085)],.038,'leather')
   book.prism(p+Vector((0,.027,.008)),[(-.083,-.073),(.083,-.073),(.083,.073),(-.083,.073)],.018,'paper')
   for j in range(3):
    q=p+Vector((0,.038,-.045+j*.040));book.tube(q+Vector((-.055,0,0)),q+Vector((.052,0,0)),.003,.003,'shadow',5)
  book.tube(c+Vector((0,.004,-.085)),c+Vector((0,.004,.09)),.025,.025,'brass',8)
  book.prism(c+Vector((0,.053,.02)),[(0,.03),(.025,0),(0,-.03),(-.025,0)],.008,'rune');book.finish()
 else:
  p=bp(arm,'Wrist.R')+Vector((.012,.022,-.065));st=Gear('Wrist.R',arm,role+' twisted magic staff',m)
  pts=[p+Vector((.35,.015,-.75)),p+Vector((.22,.01,-.35)),p,p+Vector((.08,0,.30)),p+Vector((.15,.02,.59)),p+Vector((.22,.025,.73))]
  for i in range(len(pts)-1):st.tube(pts[i],pts[i+1],.022+.006*(i%2),.022+.006*((i+1)%2),'wood',7)
  c=pts[-1]+Vector((0,0,.085))
  st.ellipsoid(c,(.066,.067,.075),'rune' if role=='witch' else 'bone',10,4)
  for side in [-1,1]:
   a=pts[-2];b=c+Vector((side*.095,0,-.06));q=c+Vector((side*.06,.01,.085));st.tube(a,b,.024,.019,'bone' if role=='necro' else 'wood',7);st.tube(b,q,.019,.006,'bone' if role=='necro' else 'wood',7)
  if role=='necro':
   for side in [-1,1]:st.ellipsoid(c+Vector((side*.023,.052,.018)),(.018,.009,.018),'shadow',6,3)
   st.prism(c+Vector((0,.067,-.028)),[(-.026,.01),(.026,.01),(.022,-.018),(-.022,-.018)],.008,'shadow')
  st.finish()
def wing_gear(arm,m):
 # Membrane panels are curved/scalloped tessellations between actual
 # articulated finger spars. Shared edge positions use shared weights.
 for side,sign in [('L',-1),('R',1)]:
  root=bp(arm,'WingUpper.'+side);el=bp(arm,'WingFore.'+side);wr=bp(arm,'WingFinger0.'+side)
  tips=[arm.matrix_world@arm.pose.bones[f'WingFinger{i}.{side}'].tail for i in range(3)]
  upper='WingUpper.'+side;fore='WingFore.'+side
  for bone,a,b,r1,r2 in [(upper,root,el,.062,.045),(fore,el,wr,.044,.030)]+[(f'WingFinger{i}.{side}',wr,tips[i],.026,.010) for i in range(3)]:
   g=Gear(bone,arm,bone+' raised wing spar',m);g.tube(a,b,r1,r2,'wingvein',8);g.ellipsoid(a,(r1*1.13,r1,r1),'wingvein',8,3);g.finish()
  pos=[];weights=[];faces=[]
  def patch(a,b,c,wa,wb,wc,edge=True):
   N=6;start=len(pos);indices={}
   for i in range(N+1):
    for j in range(N+1-i):
     x=i/N;y=j/N;z=1-x-y;p=a*z+b*x+c*y
     if edge and x+y>.001:
      u=x/(x+y);p+=(a-(b*u+c*(1-u)))*((.24*sin(pi*u)+.06*sin(3*pi*u))*(x+y)**2)
     p.y-=.16*sin(pi*x)*sin(pi*y)
     w={}
     for factor,ws in [(z,wa),(x,wb),(y,wc)]:
      for k,v in ws.items():w[k]=w.get(k,0)+factor*v
     indices[i,j]=len(pos);pos.append(p);weights.append({n:v for n,v in w.items() if v>.0001})
   for i in range(N):
    for j in range(N-i):
     tri=(indices[i,j],indices[i+1,j],indices[i,j+1])
     if not (edge and (i,j) in [(3,2),(2,3)]):faces.append(tri if sign>0 else tri[::-1])
     if j<N-i-1:
      tri=(indices[i+1,j],indices[i+1,j+1],indices[i,j+1]);faces.append(tri if sign>0 else tri[::-1])
  for i in range(2):
   patch(wr,tips[i],tips[i+1],{fore:1.},{f'WingFinger{i}.{side}':1.},{f'WingFinger{i+1}.{side}':1.})
  patch(wr,tips[-1],root,{fore:1.},{f'WingFinger2.{side}':1.},{upper:1.})
  patch(wr,root,el,{fore:1.},{upper:1.},{upper:1.},False)
  weighted_mesh(arm,'Scalloped articulated bat membrane '+side,pos,faces,weights,m['wing'])
def knight_equipment(arm,m):
 H,T,Hip=bp(arm,'Head'),bp(arm,'Torso'),bp(arm,'Hips')
 h=Gear('Head',arm,'Hollow obsidian closed helmet',m)
 h.loft(H+Vector((0,.04,.11)),[(-.09,.18,.15),(.035,.20,.18),(.19,.21,.19),(.30,.16,.17),(.34,.08,.09)],'iron',14)
 h.prism(H+Vector((0,.205,.11)),[(-.16,.12),(.16,.12),(.145,-.12),(0,-.18),(-.145,-.12)],.06,'iron')
 h.prism(H+Vector((0,.243,.13)),[(-.145,.025),(.145,.025),(.095,-.017),(-.095,-.017)],.016,'shadow')
 for side in [-1,1]:
  p=H+Vector((side*.075,.257,.13));h.prism(p,[(-.04,.012),(.04,.012),(.03,-.011),(-.03,-.011)],.009,'rune')
  p=H+Vector((side*.18,-.03,.25));h.tube(p,p+Vector((side*.08,-.02,.17)),.065,.015,'edge',8)
 h.finish()
 chest=Gear('Torso',arm,'Hollow knight ribbed cuirass',m)
 for i in range(3):
  c=T+Vector((0,.23,.22-i*.14));chest.prism(c,[(-.28,.11),(0,.15),(.28,.11),(.24,-.10),(0,-.15),(-.24,-.10)],.07,'iron')
  chest.prism(c+Vector((0,.044,.015)),[(-.21,.05),(0,.085),(.21,.05),(.20,.01),(0,-.005),(-.20,.01)],.018,'edge')
 chest.finish()
 for side,sign in [('L',-1),('R',1)]:
  sh=Gear('UpperArm.'+side,arm,'Hollow knight spiked pauldrons '+side,m);p=bp(arm,'UpperArm.'+side)
  sh.ellipsoid(p+Vector((sign*.13,.02,.08)),(.22,.18,.15),'iron',12,5)
  for i in range(3):
   q=p+Vector((sign*(.06+i*.075),-.025,.18));sh.tube(q,q+Vector((sign*.10,0,.14)),.052,.005,'edge',7)
  sh.finish()
 p=bp(arm,'Wrist.R')+Vector((.015,.018,-.05));w=Gear('Wrist.R',arm,'Hollow knight obsidian halberd',m)
 axis=Vector((.27,0,1)).normalized()
 w.tube(p-axis*.72,p+axis*1.34,.035,.034,'wood',8)
 w.tube(p-axis*.14,p+axis*.15,.045,.045,'leather',8)
 c=p+axis*1.23;w.prism(c,[(0,.32),(.09,.06),(.045,-.10),(-.045,-.10),(-.09,.06)],.057,'iron')
 w.prism(c+Vector((0,.03,.01)),[(0,.32),(.026,.025),(0,-.08),(-.02,.025)],.014,'edge')
 w.prism(c+Vector((.02,0,-.10)),[(-.04,.09),(.16,.18),(.32,.09),(.37,-.07),(.28,-.20),(.06,-.09)],.064,'iron')
 w.prism(c+Vector((.02,.039,-.10)),[(.16,.18),(.32,.09),(.37,-.07),(.28,-.20),(.24,-.15),(.31,-.07),(.26,.09)],.015,'edge')
 w.finish()
 wing_gear(arm,m)
def render(arm,name):
 text=src[src.index('def studio('):src.index('\ndef build(')]
 text=text.replace("label='chief' if chief else 'scout'","label=review_id").replace("f'pilot-{label}-{suffix}.png'","f'{label}-{suffix}.png'").replace("scene.cycles.samples=20","scene.cycles.samples=12").replace("resolution_x=900;scene.render.resolution_y=900","resolution_x=720;scene.render.resolution_y=720")
 scope=dict(ns);scope['QA']=QA;scope['review_id']=name;exec(text,scope)
 return scope['studio'](arm,bpy.data.actions['Idle'],[o for o in bpy.context.scene.objects if o.type=='MESH'],False)
def count(path):
 raw=path.read_bytes();l,_=struct.unpack_from('<II',raw,12);d=json.loads(raw[20:20+l])
 return {'triangles':sum(d['accessors'][p.get('indices',p['attributes']['POSITION'])]['count']//3 for m in d['meshes'] for p in m['primitives']),'animations':{a['name']:len(a['channels']) for a in d['animations']},'skins':len(d.get('skins',[])),'bytes':len(raw),'sha256':hashlib.sha256(raw).hexdigest()}
def build(name,role):
 bpy.ops.wm.read_factory_settings(use_empty=True)
 bpy.ops.import_scene.gltf(filepath=str(OUT/(('demon_knight' if role=='winged' else 'necromancer' if role=='necro' else role)+'.glb')))
 arm=next(o for o in bpy.context.scene.objects if o.type=='ARMATURE')
 old=next(a for a in bpy.data.actions if '|Idle_' in a.name)
 get_pose(arm,old);prepare_extras(arm,role)
 a=human_actions(arm,role);get_pose(arm,a['Idle'])
 m=palette(role);body_mesh(arm,role,m)
 get_pose(arm,a['Idle'])
 if role=='winged':knight_equipment(arm,m)
 else:robe(arm,role,m);head_face(arm,role,m);arcane_equipment(arm,role,m)
 bpy.context.view_layer.update();dg=bpy.context.evaluated_depsgraph_get()
 minz=min((o.evaluated_get(dg).matrix_world@v.co).z for o in bpy.context.scene.objects if o.type=='MESH' for v in o.evaluated_get(dg).data.vertices)
 root=arm
 while root.parent:root=root.parent
 mm=root.matrix_world.copy();mm.translation.z+=.001-minz;root.matrix_world=mm
 bpy.context.view_layer.update();get_pose(arm,a['Idle'])
 bpy.ops.wm.save_as_mainfile(filepath=str(QA/(name+'.blend')))
 arm.animation_data.action=None;arm.animation_data.use_nla=True
 for tr in arm.animation_data.nla_tracks:tr.mute=False
 bpy.context.scene.frame_set(0)
 path=OUT/(name+'.glb')
 bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_animations=True,export_animation_mode='NLA_TRACKS',export_skins=True,export_force_sampling=True,export_apply=False)
 d=count(path);print('B05_GLB',name,d,flush=True);return d
if __name__=='__main__':
 sel=[x for x in MODELS if not os.getenv('B05_ROLE') or x[1]==os.getenv('B05_ROLE')]
 result={}
 for name,role in sel:
  result[name]=build(name,role);(QA/('stats-'+role+'.json')).write_text(json.dumps(result[name],indent=2))
 for name,role in sel:
  bpy.ops.wm.open_mainfile(filepath=str(QA/(name+'.blend')))
  arm=next(o for o in bpy.context.scene.objects if o.type=='ARMATURE')
  result[name]['idle_world_bounds']=render(arm,name);(QA/('stats-'+role+'.json')).write_text(json.dumps(result[name],indent=2))
