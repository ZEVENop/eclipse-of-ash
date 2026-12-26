extends Node3D
## Low-cost articulated armored first-person weapon rig: hand wraps the
## original model handle; forearm follows wrist rather than moving sword alone.
var weapon:Node3D
var grip:Node3D
var sleeve:MeshInstance3D
var cuff:MeshInstance3D
var bracer:MeshInstance3D
var base_scale:Vector3
var is_monster:=false
var is_dwarf:=false
var cls_name: String=""
var shield:Node3D
var arrow:Node3D
var left_grip:Node3D
var left_sleeve:MeshInstance3D
var left_bracer:MeshInstance3D
var left_cuff:MeshInstance3D
var string_top:MeshInstance3D
var string_bottom:MeshInstance3D
var bow_ends:=PackedVector3Array([Vector3(-.15,.57,.10),Vector3(-.15,-.57,.10)])
var guard_blend:=0.
var gear_owner:Node3D
var authentic_right:=Vector3(.08,-.035,.05)
var authentic_left:=Vector3(-.065,-.03,.05)
var drink_hand:MeshInstance3D
var drink_hand_wrist:=Vector3.ZERO
var drink_original_visible:Array[Node3D]=[]

func _mat(c:Color,metal:float)->StandardMaterial3D:
 var m:=StandardMaterial3D.new();m.albedo_color=c;m.metallic=metal;m.roughness=.43
 return m

func _box(parent:Node3D,size:Vector3,at:Vector3,material:Material)->MeshInstance3D:
 var n:=MeshInstance3D.new();var mesh:=BoxMesh.new();mesh.size=size;n.mesh=mesh
 n.material_override=material;n.position=at;n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 parent.add_child(n);return n

func _cylinder(parent:Node3D,top:float,bottom:float,material:Material)->MeshInstance3D:
 var n:=MeshInstance3D.new();var c:=CylinderMesh.new();c.top_radius=top;c.bottom_radius=bottom;c.height=1.;c.radial_segments=18
 n.mesh=c;n.material_override=material;n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 parent.add_child(n);return n

func setup(w:Node3D,cls:String,a:Node3D=null)->void:
 weapon=w;base_scale=w.scale;is_monster=cls=="monster";is_dwarf=cls=="dwarf";cls_name=cls;gear_owner=a
 var iron:=_mat(Color(.16,.20,.27) if not is_monster else Color(.12,.075,.25),.70)
 var plate:=_mat(Color(.32,.37,.44) if not is_monster else Color(.26,.15,.60),.68)
 var leather:=_mat(Color(.075,.054,.047) if cls not in ["mage","elf"] else (Color(.28,.22,.36) if cls=="mage" else Color(.26,.31,.16)),.06)
 leather.roughness=.78
 var cloth_class:bool=cls in ["mage","elf"]
 if cloth_class:
  var sleeve_tex:String="res://assets/actors/player_v22/%s_V22_%s_sleeve_original.png"%[cls,cls]
  if ResourceLoader.exists(sleeve_tex):
   leather.albedo_texture=load(sleeve_tex);leather.albedo_color=Color(.84,.81,.82)
  iron.roughness=.70;iron.metallic=.12
  var band_tex:String="res://assets/actors/player_v22/%s_V22_%s_leather_original.png"%[cls,cls]
  if ResourceLoader.exists(band_tex):iron.albedo_texture=load(band_tex);iron.albedo_color=Color(.76,.71,.63)
 # Hand and fingers use unscaled camera-local dimensions, and rotate
 # with the handle. Keep a small human-sized physical grip.
 grip=Node3D.new();grip.name="ArmoredWeaponGrip";add_child(grip)
 _box(grip,Vector3(.135,.128,.105),Vector3(.058,-.025,.026),iron)
 for i in range(4):
  var finger:=_box(grip,Vector3(.09,.027,.050),Vector3(-.015,-.079+i*.033,.021),plate)
  finger.rotation.y=.22
 var thumb:=_box(grip,Vector3(.047,.085,.05),Vector3(.071,.045,-.024),plate)
 thumb.rotation.z=-.45
 sleeve=_cylinder(self,.054 if cloth_class else .08,.078 if cloth_class else .115,leather)
 bracer=_cylinder(self,.037 if cloth_class else .086,.059 if cloth_class else .118,iron)
 cuff=_cylinder(self,.047 if cloth_class else .097,.050 if cloth_class else .097,plate)
 if cls in ["elf","mage","swordsman","dwarf"]:
  left_grip=Node3D.new();left_grip.name="LeftHand";add_child(left_grip)
  _box(left_grip,Vector3(.125,.118,.09),Vector3(-.048,-.022,.025),iron)
  for i in range(4):_box(left_grip,Vector3(.075,.025,.045),Vector3(.015,-.073+i*.03,.02),plate)
  left_sleeve=_cylinder(self,.053 if cloth_class else .077,.076 if cloth_class else .11,leather)
  left_bracer=_cylinder(self,.036 if cloth_class else .083,.057 if cloth_class else .112,iron)
  left_cuff=_cylinder(self,.046 if cloth_class else .093,.049 if cloth_class else .093,plate)
  if is_instance_valid(a) and a.visual.scene_file_path.contains("/player_v22/"):
   var geometry=preload("res://combat/weapon_geometry_v22.gd")
   if cls=="swordsman":
    shield=geometry.build(a,"shield")
    if is_instance_valid(shield):
     add_child(shield)
     _box(shield,Vector3(.048,.27,.019),Vector3(-.09,.015,-.033),leather)
     _box(shield,Vector3(.047,.22,.020),Vector3(.085,.05,-.033),leather)
     _box(shield,Vector3(.20,.04,.019),Vector3(0.,-.08,-.035),iron)
   elif cls=="elf":
    arrow=geometry.build(a,"arrow")
    if is_instance_valid(arrow):add_child(arrow)
    var string_mat:=_mat(Color(.58,.49,.35),.0)
    string_top=_cylinder(weapon,.003,.003,string_mat)
    string_bottom=_cylinder(weapon,.003,.003,string_mat)
    bow_ends=geometry.string_ends(a)
   var parts:Dictionary=geometry.arms(a,cls)
   if cls in ["mage","elf"]:
    var glove:=_mat(Color(.76,.66,.59) if cls=="mage" else Color(.83,.72,.54),.04);glove.roughness=.78
    var tex_path:String="res://assets/actors/player_v22/%s_V22_%s_leather_original.png"%[cls,cls]
    if ResourceLoader.exists(tex_path):glove.albedo_texture=load(tex_path)
    for label in ["hand_R","hand_L"]:
     if parts.has(label):parts[label].material_override=glove
   if parts.has("upper_R"):sleeve.queue_free();sleeve=parts["upper_R"];add_child(sleeve)
   if parts.has("lower_R"):
    if cls in ["mage","elf"]:
     parts["lower_R"].free()
     bracer.material_override=leather
     cuff.material_override=iron
    else:bracer.queue_free();bracer=parts["lower_R"];add_child(bracer);cuff.hide()
   if parts.has("hand_R"):
    for child in grip.get_children():child.hide()
    var exact_hand:MeshInstance3D=parts["hand_R"];grip.add_child(exact_hand);authentic_right=exact_hand.get_meta("wrist_offset",authentic_right)
   if parts.has("upper_L"):left_sleeve.queue_free();left_sleeve=parts["upper_L"];add_child(left_sleeve)
   if parts.has("lower_L"):
    if cls in ["mage","elf"]:
     parts["lower_L"].free()
     left_bracer.material_override=leather
     left_cuff.material_override=iron
    else:left_bracer.queue_free();left_bracer=parts["lower_L"];add_child(left_bracer);left_cuff.hide()
   if parts.has("hand_L"):
    for child in left_grip.get_children():child.hide()
    var exact_left:MeshInstance3D=parts["hand_L"];left_grip.add_child(exact_left);authentic_left=exact_left.get_meta("wrist_offset",authentic_left)
   # Cache only the real right-hand sword-idle curl of this same class.
   # Potion neck has a sword-handle sized radius, unlike an open arrow hand.
   if cls!="swordsman":
    var drink_parts:Dictionary=geometry.arms(a,cls,true)
    if drink_parts.has("hand_R"):
     drink_hand=drink_parts["hand_R"];drink_hand.name="AuthenticDrinkHand"
     drink_hand_wrist=drink_hand.get_meta("wrist_offset",authentic_right)
     for child in grip.get_children():
      if child.visible:
       drink_original_visible.append(child)
       if child is MeshInstance3D:drink_hand.material_override=child.material_override
     grip.add_child(drink_hand);drink_hand.hide()
   var exact_count:=0;var exact_hands:=0
   for label in parts:
    if is_instance_valid(parts[label]):
     exact_count+=1
     if str(label).begins_with("hand_"):exact_hands+=1
   set_meta("authentic_arm_parts",exact_count);set_meta("authentic_hand_parts",exact_hands)
 hide()

func _between(node:MeshInstance3D,a:Vector3,b:Vector3,radius_scale:float=1.0)->void:
 var d:=b-a
 if node.has_meta("segment_length"):
  node.position=a
  node.basis=Basis(Quaternion(Vector3.UP,d.normalized()))*Basis.from_scale(Vector3(radius_scale,d.length()/maxf(.01,float(node.get_meta("segment_length"))),radius_scale))
 else:
  node.position=(a+b)*.5
  node.basis=Basis(Quaternion(Vector3.UP,d.normalized()))*Basis.from_scale(Vector3(radius_scale,d.length(),radius_scale))

# Camera-arms only: a bounded two-link solve keeps authored plates
# from stretching several times their real length at attack extremes.
# The camera shoulder is shifted just enough for the fixed authored
# weapon/grip trajectory; all actual world hit and stamina logic is unchanged.
func _bounded_camera_arm(upper: MeshInstance3D, lower: MeshInstance3D, collar: MeshInstance3D, shoulder: Vector3, wrist: Vector3, pole: Vector3) -> void:
 if not upper.has_meta("segment_length") or not lower.has_meta("segment_length"):
  var fallback_elbow: Vector3 = shoulder.lerp(wrist, 0.5) + pole.normalized() * 0.16
  _between(upper, shoulder, fallback_elbow); _between(lower, fallback_elbow, wrist)
  _between(collar,wrist.lerp(fallback_elbow,.13),wrist.lerp(fallback_elbow,.32))
  return
 var l1: float = float(upper.get_meta("segment_length")) * 1.35
 var l2: float = float(lower.get_meta("segment_length")) * 1.35
 var delta: Vector3 = wrist - shoulder
 if delta.length() < 0.001: delta = Vector3.FORWARD * 0.001
 var axis: Vector3 = delta.normalized()
 var d: float = clampf(delta.length(), absf(l1-l2)+0.003, (l1+l2)*0.96)
 shoulder = wrist - axis*d
 var bend: Vector3 = pole-axis*axis.dot(pole)
 if bend.length_squared()<0.00001: bend=Vector3.DOWN-axis*axis.dot(Vector3.DOWN)
 if bend.length_squared()<0.00001: bend=Vector3.RIGHT-axis*axis.dot(Vector3.RIGHT)
 bend=bend.normalized()
 var along: float = (l1*l1-l2*l2+d*d)/(2.0*d)
 var elbow: Vector3 = shoulder + axis*along + bend*sqrt(maxf(0.0,l1*l1-along*along))
 _between(upper,shoulder,elbow)
 _between(lower,elbow,wrist)
 _between(collar,wrist.lerp(elbow,.13),wrist.lerp(elbow,.32))

func tick(phase:float,mode:int,mounted:bool,moving:float,time:float,guarding:bool=false,ranged:float=-1.,dt:float=1.0/60.0)->void:
 if not is_instance_valid(weapon):return
 if is_instance_valid(drink_hand) and drink_hand.visible:
  drink_hand.hide()
  for child in drink_original_visible:
   if is_instance_valid(child):child.show()
 guard_blend=lerpf(guard_blend,1.0 if guarding else 0.0,1.-exp(-maxf(dt,.001)*16.5))
 if cls_name in ["mage","elf"]:
  _ranged_tick(ranged,mounted,moving,time)
  return
 var hand:=Vector3(.44,-.61,-.91)
 var dir:=Vector3(.42,.87,-.25)
 if phase>=0.:
  var t:=clampf(phase,0.,1.)
  var times:=[0.,.13,.31,.50,.68,.82,1.]
  var dominant:float=-1.0 if mode==1 else 1.0
  var positions:=[hand,Vector3(.31*dominant,-.49,-.92),Vector3(-.53*dominant,-.16,-.84),Vector3(.02,-.42,-1.13),Vector3(.72*dominant,-.51,-.93),Vector3(.65*dominant,-.57,-.86),hand]
  var directions:=[dir,Vector3(-.26*dominant,.92,-.32),Vector3(-.92*dominant,.33,-.22),Vector3(.1*dominant,.10,-1.),Vector3(.97*dominant,-.18,-.24),Vector3(.40*dominant,.76,-.35),dir]
  if mode==2:
   positions=[hand,Vector3(.30,-.28,-.82),Vector3(.0,.18,-.80),Vector3(.05,-.38,-1.15),Vector3(.42,-.73,-.99),Vector3(.45,-.70,-.92),hand]
   directions=[dir,Vector3(-.12,.98,.05),Vector3(-.12,.99,-.09),Vector3(.02,-.25,-1.),Vector3(.52,-.38,-.83),Vector3(.40,.76,-.35),dir]
  for i in range(times.size()-1):
   if t<=float(times[i+1]):
    var f:float=inverse_lerp(float(times[i]),float(times[i+1]),t);f=f*f*(3.-2.*f)
    hand=(positions[i] as Vector3).lerp(positions[i+1],f)
    dir=(directions[i] as Vector3).lerp(directions[i+1],f).normalized()
    break
 else:hand.y+=sin(time*5.0)*minf(moving*.005,.04)
 if guard_blend>.01 and phase<0.:
  hand=hand.lerp(Vector3(.24,-.36,-.96),guard_blend)
  dir=dir.lerp(Vector3(-.68,.68,-.25),guard_blend).normalized()
 if mounted:hand*=.87
 var orient:=Basis(Quaternion(Vector3.UP,dir.normalized()))
 weapon.position=hand;weapon.basis=orient.scaled(base_scale*(.68 if mounted else 1.0))
 grip.position=hand;grip.basis=orient
 var wrist:=hand+orient*authentic_right
 var elbow:=Vector3(.53,-.82,-.49)
 if hand.x<0.:elbow.x=.31
 var shoulder:=Vector3(.69,-1.10,-.23)
 if cls_name == "swordsman":
  _bounded_camera_arm(sleeve,bracer,cuff,shoulder,wrist,Vector3(.62,-.85,.20))
 else:
  _between(sleeve,shoulder,elbow)
  _between(bracer,elbow,wrist)
  _between(cuff,wrist.lerp(elbow,.13),wrist.lerp(elbow,.32))
 if is_instance_valid(left_grip):
  var left_visible:bool=is_instance_valid(shield) or guard_blend>.12
  _left_visible(left_visible)
  var lh:=Vector3(-.58,-.61,-.75).lerp(Vector3(-.28,-.28,-.73),guard_blend)
  if is_dwarf:lh=lh.lerp(hand+Vector3(-.12,-.02,-.04),guard_blend)
  _left_arm(lh,Basis.IDENTITY)
  if is_instance_valid(shield):
   shield.position=lh+Vector3(-.06,.10,-.06)
   shield.basis=Basis(Vector3.UP,PI+.22*(1.-guard_blend)).scaled(Vector3.ONE)
   shield.visible=left_visible

func _left_visible(on:bool)->void:
 if not is_instance_valid(left_grip):return
 left_grip.visible=on;left_sleeve.visible=on;left_bracer.visible=on;left_cuff.visible=on and not left_bracer.has_meta("segment_length")

func _left_arm(hand:Vector3,orientation:Basis)->void:
 if not is_instance_valid(left_grip):return
 left_grip.position=hand;left_grip.basis=orientation
 var wrist:=hand+orientation*authentic_left
 var elbow:=Vector3(-.53,-.70,-.53) if cls_name in ["mage","elf"] else Vector3(-.52,-.78,-.46)
 _between(left_sleeve,Vector3(-.69,-1.08,-.23),elbow)
 _between(left_bracer,elbow,wrist)
 _between(left_cuff,wrist.lerp(elbow,.13),wrist.lerp(elbow,.31))

func _ranged_tick(phase:float,mounted:bool,moving:float,time:float)->void:
 var t:=clampf(phase,0.,1.)
 var progress:float=0. if phase<0. else smoothstep(0.,.43,t)*(1.-smoothstep(.58,.99,t))
 var hand:=Vector3(.43,-.58,-.88)
 var orient:=Basis.IDENTITY
 var right:=hand
 var left:=Vector3(-.43,-.63,-.84)
 if cls_name=="mage":
  hand=hand.lerp(Vector3(.28,-.40,-1.04),progress)
  orient=Basis(Quaternion(Vector3.UP,Vector3(-.13,.92,-.36).lerp(Vector3(-.06,.63,-.77),progress).normalized()))
  right=hand
  left=left.lerp(Vector3(-.24,-.34,-.90),progress)
  _left_visible(progress>.08 or guard_blend>.15)
 else:
  hand=Vector3(-.39,-.38,-.91).lerp(Vector3(-.13,-.20,-1.03),progress)
  orient=Basis(Vector3.BACK,-.05*(1.-progress))
  right=Vector3(.43,-.61,-.88).lerp(Vector3(.10,-.20,-.43),progress)
  left=hand
  _left_visible(true)
 if mounted:hand*=.87;right*=.87;left*=.87
 if phase<0.:hand.y+=sin(time*5.)*minf(moving*.004,.03)
 weapon.position=hand;weapon.basis=orient.scaled(base_scale*(.72 if mounted else 1.))
 var right_orientation:Basis=orient if cls_name=="mage" else Basis(Quaternion(Vector3.UP,Vector3.FORWARD))
 grip.position=right;grip.basis=right_orientation
 var wrist:=right+right_orientation*authentic_right
 var elbow:=Vector3(.54,-.70,-.54)
 _between(sleeve,Vector3(.69,-1.08,-.23),elbow)
 _between(bracer,elbow,wrist);_between(cuff,wrist.lerp(elbow,.13),wrist.lerp(elbow,.31))
 _left_arm(left,orient if cls_name=="elf" else Basis(Vector3.RIGHT,progress*1.22)*Basis(Vector3.BACK,-.27))
 if cls_name=="elf" and is_instance_valid(arrow):
  arrow.visible=phase>=0. and t<.50
  arrow.position=right;arrow.basis=Basis(Quaternion(Vector3.UP,Vector3.FORWARD))
  if is_instance_valid(string_top):
   var center:Vector3=(bow_ends[0]+bow_ends[1])*.5
   var pull:Vector3=weapon.transform.affine_inverse()*right
   var draw:Vector3=center.lerp(pull,progress) if t<.50 else center
   _between(string_top,bow_ends[0],draw)
   _between(string_bottom,bow_ends[1],draw)

# Use existing authored class hands instead of leaving a free-floating
# potion in the first-person camera. The neck is the real grip target.
func drink_pose(bottle_pose:Transform3D,cork_pose:Vector3,cork_weight:float)->void:
 if not is_instance_valid(grip):return
 show()
 if is_instance_valid(weapon):weapon.hide()
 if is_instance_valid(shield):shield.hide()
 if is_instance_valid(arrow):arrow.hide()
 var orient:=bottle_pose.basis.orthonormalized()
 var hand:=bottle_pose*Vector3(0.,.058,0.)
 grip.position=hand;grip.basis=orient
 if is_instance_valid(drink_hand):
  drink_hand.show()
  for child in drink_original_visible:
   if is_instance_valid(child):child.hide()
 var wrist:=hand+orient*(drink_hand_wrist if is_instance_valid(drink_hand) else authentic_right)
 _bounded_camera_arm(sleeve,bracer,cuff,Vector3(.49,-.75,-.16),wrist,Vector3(.52,-.78,.18))
 if is_instance_valid(left_grip):
  var use_left:bool=cork_weight>.05
  _left_visible(use_left)
  if use_left:
   var left_orient:=orient*Basis(Vector3.BACK,PI*.50)
   left_grip.position=cork_pose;left_grip.basis=left_orient
   var lw:=cork_pose+left_orient*authentic_left
   _bounded_camera_arm(left_sleeve,left_bracer,left_cuff,Vector3(-.45,-.74,-.16),lw,Vector3(-.65,-.76,.16))
