extends RefCounted
## Data-driven demon realm silhouettes. Imported humanoid/boss skeletal rigs
## remain animated; the four non-humanoid beasts use articulation tailored to
## their anatomy. Batches/materials/primitive meshes are reused by roster ID.
## No per-monster DynamicLight, expensive particles or new external assets.
static var _primitive:Dictionary={}
static var _materials:Dictionary={}
static var _batches:Dictionary={}
static var _tinted:Dictionary={}
const PROCEDURAL:=["hellhound","brimstone_hound","blood_bat_fiend","magma_golem"]

static func _mat(color:Color,glow:Color=Color(0,0,0,0),metal:float=0.0)->StandardMaterial3D:
 var key:=color.to_html()+":"+glow.to_html()+":"+str(metal)
 if _materials.has(key):return _materials[key]
 var m:=StandardMaterial3D.new();m.albedo_color=color;m.roughness=.67 if metal<.2 else .34;m.metallic=metal
 if glow.a>0.0:
  m.emission_enabled=true;m.emission=glow;m.emission_energy_multiplier=1.28
 _materials[key]=m;return m
static func _mesh(shape:String)->Mesh:
 if _primitive.has(shape):return _primitive[shape]
 var mesh:Mesh
 match shape:
  "sphere":
   var v:=SphereMesh.new();v.radius=1.0;v.height=2.0;v.radial_segments=9;v.rings=5;mesh=v
  "cone","taper","cylinder":
   var v:=CylinderMesh.new();v.height=1.0;v.bottom_radius=1.0;v.top_radius=0.0 if shape=="cone" else (.55 if shape=="taper" else 1.0);v.radial_segments=7;v.rings=0;mesh=v
  "ring":
   var v:=TorusMesh.new();v.inner_radius=.86;v.outer_radius=1.0;v.rings=16;v.ring_segments=5;mesh=v
  "rock","gem","blade","shield":
   # Faceted solid convex mesh; tapered upper/lower points and alternating
   # irregular side faces make crags, crystal cuts and edged blades.
   var rings:=[Vector3(0,-.65,0),Vector3(.76,-.25,0),Vector3(.98,.18,.08),Vector3(.60,.62,-.02),Vector3(0,.92,0)]
   if shape=="gem":rings=[Vector3(0,-1,0),Vector3(.54,-.35,0),Vector3(1,.05,0),Vector3(.58,.50,0),Vector3(0,1.0,0)]
   elif shape=="blade":rings=[Vector3(0,-.5,0),Vector3(.72,-.32,0),Vector3(.89,.22,0),Vector3(.62,.45,0),Vector3(0,.64,0)]
   elif shape=="shield":rings=[Vector3(0,-1,0),Vector3(.72,-.52,0),Vector3(1,.12,0),Vector3(.90,.58,0),Vector3(0,.82,0)]
   var count:=6 if shape=="rock" else 4
   var verts:Array[Vector3]=[]
   for q in range(rings.size()):
    var r:Vector3=rings[q]
    for j in range(count):
     var ang:=TAU*float(j)/count+(.26 if shape=="rock" and q%2==1 else PI*.25 if shape=="shield" else 0.0)
     var irregular:=1.0+.16*sin(float(j*3+q*5)) if shape=="rock" else 1.0
     verts.append(Vector3(cos(ang)*r.x*irregular,r.y+.03*sin(j+q) if shape=="rock" else r.y,sin(ang)*r.x*irregular+r.z))
   var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_smooth_group(-1)
   for i in range(rings.size()-1):
    for j in range(count):
     var a:=i*count+j;var b:=i*count+(j+1)%count;var c:=(i+1)*count+j;var d:=(i+1)*count+(j+1)%count
     for k in [a,b,c,b,d,c]:st.add_vertex(verts[k])
   st.generate_normals();mesh=st.commit()
  _:
   var v:=BoxMesh.new();v.size=Vector3.ONE;mesh=v
 _primitive[shape]=mesh;return mesh
static func _part(parts:Array,shape:String,pos:Vector3,size:Vector3,material:Material,rot:Vector3=Vector3.ZERO)->void:
 parts.append([_mesh(shape),Transform3D(Basis.from_euler(rot)*Basis.from_scale(size),pos),material])
static func _seg(parts:Array,a:Vector3,b:Vector3,r:float,mat:Material,shape:String="cylinder")->void:
 var d:=b-a
 if d.length()<.001:return
 var q:=Quaternion(Vector3.UP,d.normalized())
 parts.append([_mesh(shape),Transform3D(Basis(q)*Basis.from_scale(Vector3(r,d.length(),r)),(a+b)*.5),mat])
static func _batch(parent:Node3D,key:String,parts:Array,shadow:bool=false)->MeshInstance3D:
 if parts.is_empty():return null
 var merged:ArrayMesh
 if _batches.has(key):merged=_batches[key]
 else:
  var groups:Dictionary={}
  for p in parts:
   if not groups.has(p[2]):groups[p[2]]=[]
   groups[p[2]].append(p)
  merged=ArrayMesh.new()
  for material in groups:
   var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
   for p in groups[material]:
    var source:Mesh=p[0]
    for si in range(source.get_surface_count()):st.append_from(source,si,p[1])
   st.set_material(material);st.commit(merged)
  _batches[key]=merged
 var n:=MeshInstance3D.new();n.name=key;n.mesh=merged
 n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 parent.add_child(n);return n
static func _node(parent:Node3D,name_:String,p:Vector3=Vector3.ZERO)->Node3D:
 var n:=Node3D.new();n.name=name_;parent.add_child(n);n.position=p;return n
static func _palette(rec:Dictionary)->Dictionary:
 var tint:Color=rec.get("tint",Color("#512b31"));var e:Color=rec.get("emission",Color("#ff6633"))
 var obs:=tint.lerp(Color("#130e18"),.46)
 return {"skin":_mat(tint),"dark":_mat(obs,Color(0,0,0,0),.11),"bone":_mat(tint.lerp(Color("#e8caad"),.64),Color(0,0,0,0),.08),"armor":_mat(tint.lerp(Color("#181821"),.48),Color(0,0,0,0),.68),"metal":_mat(tint.lerp(Color("#b7aeb7"),.50),Color(0,0,0,0),.82),"red":_mat(tint.lerp(e,.38)),"glow":_mat(e,e),"energy":_mat(e.darkened(.24),e),"cloth":_mat(tint.darkened(.23)),"black":_mat(Color("#100c14"))}
static func _prop(actor:Node3D,bones:Array,label:String,offset:Vector3,scale_:float)->Node3D:
 # Keep real skeletal attachments exactly at the imported animated bone,
 # while converting authored meter-sized props to skeleton-local units.
 var ref:Node3D
 var anchor_world:Vector3
 if actor.rig and is_instance_valid(actor.rig.skeleton):
  var sk:Skeleton3D=actor.rig.skeleton
  for bone in bones:
   var bi:=sk.find_bone(str(bone))
   if bi<0:continue
   var bone_world:=sk.global_transform*sk.get_bone_global_pose(bi)
   var att:=BoneAttachment3D.new();att.name="DemonAttach_"+label;sk.add_child(att);att.bone_idx=bi
   var p:=Node3D.new();p.name=label;att.add_child(p)
   var desired:=Transform3D(actor.global_transform.basis.orthonormalized().scaled(Vector3.ONE*scale_),bone_world.origin+actor.global_transform.basis.orthonormalized()*(offset*scale_))
   p.transform=bone_world.affine_inverse()*desired
   return p
 if is_instance_valid(actor.visual):
  for bone in bones:
   var found:Node=actor.visual.find_child(str(bone),true,false)
   if found is Node3D:ref=found;break
 if is_instance_valid(ref):anchor_world=ref.global_position+actor.global_transform.basis.orthonormalized()*(offset*scale_)
 else:
  ref=actor
  # fallback anchors for legacy non-skeletal meshes
  var fallback:=Vector3(0,1.3,0)
  if "Head" in bones:fallback.y=1.72
  elif "Wrist.R" in bones:fallback=Vector3(.38,.95,-.10)
  elif "Wrist.L" in bones:fallback=Vector3(-.38,.95,-.10)
  elif "Hips" in bones:fallback.y=.91
  anchor_world=actor.to_global((fallback+offset)*scale_)
 var p:=_node(ref,label)
 p.global_transform=Transform3D(actor.global_transform.basis.orthonormalized().scaled(Vector3.ONE*scale_),anchor_world)
 return p
static func _paint(actor:Node3D,rec:Dictionary)->void:
 if not is_instance_valid(actor.visual):return
 var tint:Color=rec.get("tint",Color("#512b31"));var glow:Color=rec.get("emission",Color("#ff6633"))
 var id:String=rec.id
 for raw in actor.visual.find_children("*","MeshInstance3D",true,false):
  var mesh:=raw as MeshInstance3D
  if not is_instance_valid(mesh.mesh):continue
  # Realm demons are obsidian, blood and fire instead of inherited starcloth.
  if mesh.material_override is ShaderMaterial:mesh.material_override=null
  for i in range(mesh.mesh.get_surface_count()):
   var source:=mesh.mesh.surface_get_material(i) as StandardMaterial3D
   if not is_instance_valid(source):continue
   var name_=source.resource_name.to_lower()+" "+str(mesh.name).to_lower()
   var key:String=str(source.get_instance_id())+":"+id+":"+name_
   if not _tinted.has(key):
    var m:=source.duplicate() as StandardMaterial3D
    var mix_tint:=tint
    if "skin" in name_ or "face" in name_:mix_tint=tint.lerp(Color.WHITE,.53)
    elif "gold" in name_ or "beak" in name_ or "feather" in name_:mix_tint=tint.lerp(Color.WHITE,.57)
    elif "iron" in name_ or "metal" in name_ or "steel" in name_:mix_tint=tint.lerp(Color.WHITE,.24)
    if id=="demon_king" and ("metal" in name_ or "demon" in name_):mix_tint=Color("#36252d")
    if id=="fallen_falcon" and ("silver" in name_ or "wing" in name_ or "feather" in name_):mix_tint=Color("#e7d8ec")
    m.albedo_color=source.albedo_color*mix_tint
    if "eye" in name_ or "rune" in name_ or "seal" in name_ or "crystal" in name_ or "eclipse ember" in name_:
     m.emission_enabled=true;m.emission=glow;m.emission_energy_multiplier=.55 if id=="fire_imp" else 1.15
    _tinted[key]=m
   mesh.set_surface_override_material(i,_tinted[key])
static func _hide(actor:Node3D,tokens:Array)->void:
 if not is_instance_valid(actor.visual):return
 for n in actor.visual.find_children("*","MeshInstance3D",true,false):
  var nm:=str(n.name).to_lower()
  for key in tokens:
   if str(key).to_lower() in nm:n.hide();break
static func _hide_default_weapons(a:Node3D)->void:
 _hide(a,["sword","sheathed","weapon","royalspear","kaellongbow","archerarrow","archerquiver","royalshield"])
 if "pivots" in a:
  a.pivots.erase("Sword");a.pivots.erase("SheathedSword")
static func _horn(parts:Array,side:float,start:Vector3,height:float,base_r:float,mat:Material,forward:float=-.10)->void:
 var mid:=start+Vector3(side*height*.43,height*.47,forward*.35)
 var tip:=start+Vector3(side*height*.61,height,forward)
 _seg(parts,start,mid,base_r,mat,"taper");_seg(parts,mid,tip,base_r*.64,mat,"cone")
static func _crown(actor:Node3D,rec:Dictionary,p:Dictionary,s:float)->void:
 var id:String=rec.id
 var k:String=str(rec.get("crown","none"))
 if k=="none":return
 var root:=_prop(actor,["Head"],"HeadRegalia",Vector3(0,.12,0),s);var parts:Array=[]
 if k=="hood":
  # Angular cowl enclosing the silhouette and a pointed face shroud.
  _part(parts,"sphere",Vector3(0,.045,.055),Vector3(.24,.27,.22),p.cloth)
  _part(parts,"rock",Vector3(0,.04,-.18),Vector3(.17,.23,.075),p.dark)
  _part(parts,"box",Vector3(-.07,.055,-.24),Vector3(.075,.035,.025),p.glow)
  _part(parts,"box",Vector3(.07,.055,-.24),Vector3(.075,.035,.025),p.glow)
 elif k=="mask":
  _part(parts,"shield",Vector3(0,.015,-.19),Vector3(.23,.27,.075),p.metal)
  _part(parts,"blade",Vector3(0,.045,-.255),Vector3(.055,.19,.032),p.glow)
  _part(parts,"box",Vector3(-.095,.07,-.25),Vector3(.10,.028,.023),p.black)
  _part(parts,"box",Vector3(.095,.07,-.25),Vector3(.10,.028,.023),p.black)
 elif k=="legendary":
  _part(parts,"ring",Vector3(0,.19,0),Vector3(.29,.16,.28),p.armor)
  for side in [-1.0,1.0]:
   _horn(parts,side,Vector3(side*.20,.13,.035),.57,.14,p.armor,-.10)
   _horn(parts,side,Vector3(side*.10,.19,-.16),.32,.10,p.metal,-.11)
   _seg(parts,Vector3(side*.17,.17,.17),Vector3(side*.27,.47,.21),.09,p.armor,"cone")
  _seg(parts,Vector3(0,.17,-.22),Vector3(0,.58,-.18),.105,p.metal,"cone")
  _part(parts,"gem",Vector3(0,.31,-.28),Vector3(.11,.16,.08),p.glow)
 elif k in ["rift","falcon","bone","general"]:
  # Each high-tier title has recognizably different head regalia.
  if k=="rift":
   _part(parts,"ring",Vector3(0,.28,.02),Vector3(.34,.34,.34),p.energy,Vector3(PI*.5,0,0))
   for side in [-1.0,1.0]:_horn(parts,side,Vector3(side*.15,.11,.0),.42,.085,p.metal,.12)
   _part(parts,"gem",Vector3(0,.43,-.07),Vector3(.09,.14,.07),p.glow)
  elif k=="falcon":
   for side in [-1.0,1.0]:
    _horn(parts,side,Vector3(side*.19,.08,.04),.43,.10,p.bone,.16)
    _part(parts,"blade",Vector3(side*.23,.045,.10),Vector3(.095,.28,.055),p.metal,Vector3(.24,0,side*.65))
  elif k=="bone":
   for side in [-1.0,1.0]:
    _horn(parts,side,Vector3(side*.17,.10,0),.31,.095,p.bone,.02)
    _seg(parts,Vector3(side*.20,.09,.06),Vector3(side*.32,.19,.14),.06,p.bone,"cone")
   _part(parts,"gem",Vector3(0,.24,-.20),Vector3(.11,.15,.08),p.glow)
  else:
   _part(parts,"ring",Vector3(0,.18,0),Vector3(.28,.17,.26),p.metal)
   for side in [-1.0,1.0]:_horn(parts,side,Vector3(side*.18,.13,.01),.43,.11,p.armor,-.11)
   _part(parts,"blade",Vector3(0,.30,-.16),Vector3(.10,.27,.07),p.glow)
 else:
  var h:=.34 if k=="horns" else .28
  if id=="fire_imp":h=.53
  if id=="hellfire_berserker":h=.48
  if id=="ash_stalker":h=.38
  for side in [-1.0,1.0]:_horn(parts,side,Vector3(side*.15,.07,0),h,.085 if h<.4 else .105,p.bone if id=="fire_imp" else p.armor,-.10)
  _part(parts,"gem",Vector3(0,.13,-.21),Vector3(.055,.085,.042),p.glow)
 _batch(root,id+"_crown_"+k,parts)
static func _weapon(actor:Node3D,rec:Dictionary,p:Dictionary,s:float,side:float,kind:String)->void:
 var id:String=rec.id
 var suffix:="R" if side>0 else "L"
 var hand:=_prop(actor,["Wrist."+suffix,"LowerArm."+suffix,"Arm_"+suffix],"Held_"+kind+"_"+suffix,Vector3(0,-.10,-.04),s)
 var parts:Array=[]
 if "claw" in kind:
  for j in range(3):
   var x:=(float(j)-1.0)*.06
   _seg(parts,Vector3(x,-.04,-.03),Vector3(x*1.25,-.36,-.05),.027,p.metal,"cone")
   _seg(parts,Vector3(x*1.25,-.36,-.05),Vector3(x*1.6,-.43,-.15),.016,p.glow,"cone")
 elif "axe" in kind:
  _seg(parts,Vector3(0,-.21,0),Vector3(0,.65,0),.052,p.dark)
  _part(parts,"blade",Vector3(.17,.53,0),Vector3(.27,.32,.072),p.metal,Vector3(0,0,-.42))
  _part(parts,"blade",Vector3(-.17,.53,0),Vector3(.27,.32,.072),p.armor,Vector3(0,0,.42))
  _part(parts,"blade",Vector3(.29,.58,-.02),Vector3(.08,.16,.075),p.glow)
 elif "staff" in kind or "spear" in kind:
  var is_spear:bool="spear" in kind
  _seg(parts,Vector3(0,-.35,0),Vector3(0,1.04 if is_spear else .86,0),.045,p.dark)
  _seg(parts,Vector3(0,.58,0),Vector3(0,.91,0),.072,p.metal,"taper")
  if is_spear:
   _part(parts,"blade",Vector3(0,1.33,0),Vector3(.15,.52,.06),p.metal)
   _part(parts,"blade",Vector3(0,1.32,-.06),Vector3(.045,.38,.025),p.glow)
  else:
   _part(parts,"gem",Vector3(0,1.16,0),Vector3(.16,.26,.16),p.glow)
   _part(parts,"ring",Vector3(0,1.13,0),Vector3(.24,.29,.24),p.metal,Vector3(PI*.5,0,0))
   for r in [-1.0,1.0]:
    _seg(parts,Vector3(r*.045,.84,0),Vector3(r*.20,1.20,0),.052,p.armor,"cone")
   if "plague" in kind:
    _part(parts,"rock",Vector3(0,.99,.09),Vector3(.18,.20,.18),p.bone)
    _part(parts,"sphere",Vector3(0,1.31,0),Vector3(.11,.13,.11),p.energy)
   if "rift" in kind:
    _part(parts,"ring",Vector3(0,1.13,0),Vector3(.35,.35,.35),p.energy,Vector3(PI*.5,.52,0))
 elif "fang" in kind or "fist" in kind:pass
 else:
  var lng:=.64
  if "dagger" in kind or "twin" in kind:lng=.43
  if "great" in kind or "demon" in kind:lng=1.20
  if "mirror" in kind:lng=.91
  _seg(parts,Vector3(0,-.22,0),Vector3(0,.17,0),.045,p.dark)
  _part(parts,"box",Vector3(0,.19,0),Vector3(.31 if lng>.8 else .24,.055,.10),p.metal)
  _part(parts,"blade",Vector3(0,.22+lng*.52,0),Vector3(.13 if lng>.8 else .085,lng,.05),p.metal)
  _part(parts,"blade",Vector3(0,.24+lng*.48,-.04),Vector3(.045,lng*.90,.022),p.glow)
  _part(parts,"gem",Vector3(0,-.22,0),Vector3(.065,.075,.065),p.energy)
  if id=="demon_king":
   _part(parts,"box",Vector3(0,.14,0),Vector3(.47,.10,.19),p.armor)
   for q in [-1.0,1.0]:_seg(parts,Vector3(q*.17,.16,0),Vector3(q*.33,.34,0),.075,p.metal,"cone")
 _batch(hand,id+"_weapon_"+kind+"_"+suffix,parts)
static func _shoulders(actor:Node3D,rec:Dictionary,p:Dictionary,s:float,heavy:bool=false)->void:
 var id:String=rec.id
 for side in [-1.0,1.0]:
  var suffix:="R" if side>0 else "L"
  var node:=_prop(actor,["Shoulder."+suffix,"UpperArm."+suffix,"Arm_"+suffix],"ArmoredShoulder"+suffix,Vector3(side*.10,.025,0),s)
  var parts:Array=[]
  _part(parts,"rock",Vector3(side*.08,.08,.0),Vector3(.28 if heavy else .20,.16,.23),p.armor)
  _seg(parts,Vector3(side*.17,.14,.02),Vector3(side*.35,.32,.03),.083 if heavy else .055,p.metal,"cone")
  if heavy:
   _seg(parts,Vector3(side*.07,.14,.15),Vector3(side*.18,.41,.18),.092,p.armor,"cone")
   _part(parts,"gem",Vector3(side*.12,.10,-.16),Vector3(.08,.09,.055),p.glow)
  _batch(node,id+"_shoulder"+suffix,parts)
static func _chest(actor:Node3D,rec:Dictionary,p:Dictionary,s:float)->void:
 var id:String=rec.id
 var node:=_prop(actor,["Chest","Torso","Body"],"DemonChestRelic",Vector3(0,0,-.19),s)
 var parts:Array=[]
 if id=="soul_devourer":
  _part(parts,"ring",Vector3(0,.0,-.04),Vector3(.25,.25,.25),p.metal,Vector3(PI*.5,0,0))
  _part(parts,"gem",Vector3(0,.0,-.10),Vector3(.14,.19,.09),p.glow)
  for side in [-1.0,1.0]:
   for j in range(3):_seg(parts,Vector3(side*.20,-.18+j*.13,.02),Vector3(side*.08,-.13+j*.13,-.16),.032,p.bone,"taper")
 elif id=="demon_king":
  _part(parts,"shield",Vector3(0,.0,-.005),Vector3(.28,.32,.09),p.armor)
  _part(parts,"gem",Vector3(0,.03,-.11),Vector3(.12,.20,.07),p.glow)
  for side in [-1.0,1.0]:
   _seg(parts,Vector3(side*.08,.12,-.12),Vector3(side*.24,.30,-.11),.045,p.glow,"taper")
   _seg(parts,Vector3(side*.09,-.10,-.11),Vector3(side*.28,-.24,-.10),.031,p.energy,"taper")
 elif id=="cursed_cultist" or id=="marrow_plague_weaver":
  _part(parts,"ring",Vector3(0,.0,-.06),Vector3(.20,.20,.20),p.metal,Vector3(PI*.5,0,0))
  _part(parts,"gem",Vector3(0,.0,-.10),Vector3(.09,.14,.08),p.glow)
 elif id=="demon_general_ignis":
  _part(parts,"shield",Vector3(0,.03,-.04),Vector3(.22,.25,.09),p.metal)
  _part(parts,"blade",Vector3(0,.02,-.13),Vector3(.06,.22,.025),p.glow)
 else:
  _part(parts,"gem",Vector3(0,.0,-.05),Vector3(.08,.12,.055),p.glow)
 _batch(node,id+"_chest",parts)
static func _wing_mesh(side:float,span:float,height:float)->ArrayMesh:
 var key:="wing_surface_"+str(side)+":"+str(span)+":"+str(height)
 if _batches.has(key):return _batches[key]
 var v:=[Vector3.ZERO,Vector3(side*span*.32,height*.52,.03),Vector3(side*span,height*.30,.13),Vector3(side*span*.79,-height*.38,.20),Vector3(side*span*.56,-height*.20,.17),Vector3(side*span*.41,-height*.78,.12),Vector3(side*span*.20,-height*.53,.04),Vector3(side*.08,-height*.36,.02)]
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_smooth_group(-1)
 for i in range(1,v.size()-1):
  for k in [0,i,i+1,0,i+1,i]:st.add_vertex(v[k])
 st.generate_normals();var mesh:=st.commit()
 _batches[key]=mesh;return mesh
static func _wings(parent:Node3D,id:String,p:Dictionary,span:float,height:float,state:Dictionary)->void:
 var wings:Array=[]
 for side in [-1.0,1.0]:
  var pivot:=_node(parent,"WingPivot"+str(side),Vector3(side*.18,.08,.08))
  var parts:Array=[]
  parts.append([_wing_mesh(side,span,height),Transform3D.IDENTITY,p.cloth])
  for j in [1,2,3,5,7]:
   var end:=PI*.25
   var tips:=[Vector3(side*span*.32,height*.52,.03),Vector3(side*span,height*.30,.13),Vector3(side*span*.79,-height*.38,.20),Vector3(side*span*.41,-height*.78,.12),Vector3(side*.08,-height*.36,.02)]
   var target:Vector3=tips[[1,2,3,5,7].find(j)]
   _seg(parts,Vector3.ZERO,target,.039,p.bone if id=="blood_bat_fiend" else p.armor,"taper")
  _seg(parts,Vector3(side*span*.32,height*.52,.03),Vector3(side*span,height*.30,.13),.045,p.red,"taper")
  _seg(parts,Vector3(side*span,height*.30,.13),Vector3(side*span*1.04,height*.40,.14),.035,p.bone,"cone")
  _batch(pivot,id+"_wing_"+str(side),parts);wings.append([pivot,side])
 state.wings=wings
static func _aura(actor:Node3D,rec:Dictionary,p:Dictionary,s:float,state:Dictionary,height:float)->void:
 var id:String=rec.id
 if int(rec.get("tier",1))<5:return
 var aura:String=str(rec.get("aura",""))
 if aura=="none" or aura.is_empty():return
 var pivot:=_node(actor,"DemonAura_"+aura,Vector3(0,.045*s,0));pivot.scale=Vector3.ONE*s
 var parts:Array=[]
 # Sparse embers/rune circle rather than opaque disk or costly particle fog.
 _part(parts,"ring",Vector3.ZERO,Vector3(.70,.045,.70),p.energy)
 for i in range(6):
  var ang:=TAU*float(i)/6.0
  _part(parts,"gem",Vector3(cos(ang)*.76,.07,sin(ang)*.76),Vector3(.065,.15,.065),p.glow,Vector3(0,ang,0))
 _batch(pivot,id+"_aura_"+aura,parts);state.aura=pivot
 if id in ["vespera_rift_mistress","kaelen_mirror_mask","soul_devourer","marrow_plague_weaver"]:
  var orbit:=_node(actor,"OrbitingRelics",Vector3(0,height*.68,0));orbit.scale=Vector3.ONE*s
  var o:Array=[]
  for i in range(3):
   var ang:=TAU*float(i)/3.0
   _part(o,"gem",Vector3(cos(ang)*.67,.05,sin(ang)*.67),Vector3(.10,.22,.1),p.glow,Vector3(.24,ang,-.15))
  _batch(orbit,id+"_orbit",o);state.orbit=orbit

static func _hound(actor:Node3D,id:String,p:Dictionary,s:float,state:Dictionary)->float:
 var brim:=id=="brimstone_hound"
 var root:=_node(actor,"DemonHoundBody");root.scale=Vector3.ONE*s
 actor.visual=root;actor.rig=null;state.root=root
 var body:=_node(root,"Torso");state.body=body
 var parts:Array=[]
 _part(parts,"sphere",Vector3(0,.88,-.18),Vector3(.39 if brim else .32,.40,.69),p.dark)
 _part(parts,"sphere",Vector3(0,.86,.36),Vector3(.32,.30,.43),p.skin)
 _part(parts,"sphere",Vector3(0,.99,-.58),Vector3(.37,.43,.37),p.skin,Vector3(-.35,0,0))
 _part(parts,"sphere",Vector3(0,.75,-.63),Vector3(.29,.23,.33),p.red)
 for side in [-1.0,1.0]:
  _part(parts,"rock",Vector3(side*.29,1.10,-.45),Vector3(.21,.20,.32),p.armor)
  _seg(parts,Vector3(side*.20,1.13,-.37),Vector3(side*.33,1.34,-.13),.09,p.bone if brim else p.dark,"cone")
 for j in range(6):
  var z:=-.47+float(j)*.17
  _seg(parts,Vector3(0,1.16,z),Vector3(0,1.33+(0.10 if brim else 0.0),z+.09),.078 if brim else .052,p.armor,"cone")
  if brim:
   _part(parts,"gem",Vector3(0,1.12,z-.03),Vector3(.045,.055,.075),p.glow)
   for side in [-1.0,1.0]:_part(parts,"rock",Vector3(side*.26,.93,z),Vector3(.15,.18,.20),p.armor,Vector3(.1,0,side*.2))
 _batch(body,id+"_torso",parts,true)
 var neck:=_node(body,"NeckPivot",Vector3(0,1.08,-.63));state.head=neck
 var h:Array=[]
 _part(h,"sphere",Vector3(0,.04,-.23),Vector3(.30 if brim else .25,.245,.35),p.skin)
 _part(h,"sphere",Vector3(0,-.065,-.58),Vector3(.175,.13,.33),p.dark)
 _part(h,"sphere",Vector3(0,-.025,-.84),Vector3(.115,.077,.08),p.black)
 for side in [-1.0,1.0]:
  _part(h,"gem",Vector3(side*.205,.065,-.43),Vector3(.068,.035,.040),p.glow,Vector3(0,side*.38,side*.24))
  _part(h,"rock",Vector3(side*.20,.12,-.39),Vector3(.10,.064,.10),p.armor,Vector3(0,side*.20,side*.2))
  _seg(h,Vector3(side*.16,.18,-.17),Vector3(side*.29,.51,-.07),.124 if brim else .102,p.dark,"cone")
  _seg(h,Vector3(side*.15,-.07,-.62),Vector3(side*.15,-.24,-.60),.052,p.bone,"cone")
  if brim:_horn(h,side,Vector3(side*.22,.15,-.13),.39,.10,p.bone,.08)
 _batch(neck,id+"_skull",h,true)
 var jaw:=_node(neck,"BiteJaw",Vector3(0,-.15,-.27));state.jaw=jaw
 var jparts:Array=[]
 _part(jparts,"sphere",Vector3(0,.0,-.31),Vector3(.17,.105,.29),p.dark)
 for side in [-1.0,1.0]:
  for i in range(3):_seg(jparts,Vector3(side*.12,.02,-.15-float(i)*.11),Vector3(side*.12,.10,-.17-float(i)*.11),.032,p.bone,"cone")
 _batch(jaw,id+"_bitejaw",jparts)
 var legs:Array=[]
 for front in [true,false]:
  for side in [-1.0,1.0]:
   var hip:=_node(body,"Leg_"+str(front)+"_"+str(side),Vector3(side*.28,.83,-.43 if front else .43))
   var thigh:Array=[];_part(thigh,"sphere",Vector3(0,-.14,0),Vector3(.17,.25,.17),p.skin)
   if brim:_part(thigh,"rock",Vector3(0,-.13,-.09),Vector3(.15,.20,.13),p.armor)
   _batch(hip,id+"_upper_"+str(front),thigh,true)
   var shin:=_node(hip,"Knee",Vector3(0,-.32,.12 if not front else -.04))
   var shins:Array=[];_seg(shins,Vector3.ZERO,Vector3(0,-.32,-.12 if not front else .02),.105,p.dark,"taper")
   _part(shins,"rock",Vector3(0,-.38,-.13),Vector3(.12,.095,.19),p.skin)
   for toe in [-1.0,0.0,1.0]:_seg(shins,Vector3(toe*.064,-.36,-.20),Vector3(toe*.064,-.40,-.32),.035,p.bone,"cone")
   _batch(shin,id+"_shin_"+str(front),shins,true)
   legs.append([hip,shin,side,front])
 state.legs=legs
 var tail:=_node(body,"TailPivot",Vector3(0,.97,.66));state.tail=tail
 var t:Array=[];_seg(t,Vector3.ZERO,Vector3(0,.20,.42),.13,p.dark,"taper");_seg(t,Vector3(0,.20,.42),Vector3(.08,.40,.80),.09,p.skin,"cone")
 if brim:_seg(t,Vector3(.08,.37,.71),Vector3(-.04,.51,.94),.07,p.glow,"cone")
 _batch(tail,id+"_tail",t,true)
 return (1.60 if brim else 1.48)*s

static func _bat(actor:Node3D,id:String,p:Dictionary,s:float,state:Dictionary)->float:
 var root:=_node(actor,"BloodBatAnatomy");root.scale=Vector3.ONE*s;actor.visual=root;actor.rig=null;state.root=root
 var body:=_node(root,"BatFlightBody",Vector3(0,.94,0));state.body=body
 var b:Array=[]
 _part(b,"sphere",Vector3(0,.20,0),Vector3(.24,.40,.22),p.skin)
 _part(b,"sphere",Vector3(0,.39,-.02),Vector3(.32,.25,.23),p.dark)
 _part(b,"gem",Vector3(0,.28,-.20),Vector3(.08,.13,.05),p.glow)
 _part(b,"sphere",Vector3(0,-.12,0),Vector3(.19,.23,.16),p.dark)
 _batch(body,id+"_body",b,true)
 var head:=_node(body,"BatHead",Vector3(0,.52,-.03));state.head=head
 var h:Array=[];_part(h,"sphere",Vector3(0,.08,-.11),Vector3(.22,.23,.22),p.skin)
 _part(h,"sphere",Vector3(0,-.01,-.26),Vector3(.13,.105,.12),p.dark)
 for side in [-1.0,1.0]:
  _seg(h,Vector3(side*.12,.16,-.02),Vector3(side*.24,.56,.03),.12,p.dark,"cone")
  _seg(h,Vector3(side*.105,.19,-.095),Vector3(side*.20,.44,-.03),.07,p.red,"cone")
  _part(h,"gem",Vector3(side*.12,.105,-.275),Vector3(.061,.032,.036),p.glow,Vector3(0,side*.15,side*.22))
  _part(h,"rock",Vector3(side*.12,.16,-.25),Vector3(.10,.059,.07),p.dark,Vector3(0,0,side*.21))
  _seg(h,Vector3(side*.078,-.04,-.31),Vector3(side*.08,-.15,-.30),.037,p.bone,"cone")
 _batch(head,id+"_head",h,true)
 var wingroot:=_node(body,"BatWingShoulders",Vector3(0,.36,.02))
 _wings(wingroot,id,p,1.55,.85,state)
 var legs:Array=[]
 for side in [-1.0,1.0]:
  var leg:=_node(body,"BatTalons",Vector3(side*.13,-.20,0));var t:Array=[]
  _seg(t,Vector3.ZERO,Vector3(side*.06,-.27,.08),.08,p.skin,"taper")
  _seg(t,Vector3(side*.06,-.27,.08),Vector3(side*.08,-.43,-.11),.055,p.dark,"taper")
  for i in range(3):_seg(t,Vector3(side*.08+(i-1)*.045,-.43,-.11),Vector3(side*.08+(i-1)*.065,-.50,-.25),.03,p.bone,"cone")
  _batch(leg,id+"_talon"+str(side),t,true);legs.append([leg,side])
 state.bat_legs=legs
 return 1.97*s

static func _golem(actor:Node3D,id:String,p:Dictionary,s:float,state:Dictionary)->float:
 var root:=_node(actor,"MagmaGolemAnatomy");root.scale=Vector3.ONE*s;actor.visual=root;actor.rig=null;state.root=root
 var torso:=_node(root,"StoneTorso",Vector3(0,1.12,0));state.body=torso
 var b:Array=[]
 _part(b,"sphere",Vector3(0,.40,0),Vector3(.51,.58,.36),p.dark)
 for i in range(7):
  var a:=TAU*float(i)/7
  _part(b,"rock",Vector3(cos(a)*.40,.50+sin(float(i))*.21,sin(a)*.26),Vector3(.36,.52,.33),p.armor,Vector3(.2*sin(a),a,.2*cos(a)))
 _part(b,"rock",Vector3(0,.87,.16),Vector3(.63,.28,.38),p.armor)
 _part(b,"gem",Vector3(0,.46,-.49),Vector3(.14,.22,.085),p.glow)
 for side in [-1.0,1.0]:
  _seg(b,Vector3(side*.06,.49,-.50),Vector3(side*.29,.70,-.43),.027,p.glow,"taper")
  _seg(b,Vector3(side*.12,.35,-.48),Vector3(side*.29,.17,-.39),.022,p.glow,"taper")
 _part(b,"rock",Vector3(0,-.02,0),Vector3(.46,.28,.30),p.skin)
 _batch(torso,id+"_magma_torso",b,true)
 var head:=_node(torso,"GolemHead",Vector3(0,1.02,-.02));state.head=head
 var h:Array=[];_part(h,"rock",Vector3(0,.18,0),Vector3(.32,.35,.30),p.dark)
 _part(h,"rock",Vector3(0,.30,-.07),Vector3(.35,.15,.25),p.armor)
 for side in [-1.0,1.0]:_part(h,"gem",Vector3(side*.14,.18,-.24),Vector3(.11,.075,.07),p.glow)
 _part(h,"box",Vector3(0,.02,-.19),Vector3(.28,.055,.075),p.glow)
 _batch(head,id+"_magma_head",h,true)
 var arms:Array=[];var legs:Array=[]
 for side in [-1.0,1.0]:
  var arm:=_node(torso,"GolemArm",Vector3(side*.66,.74,0))
  var arm_parts:Array=[];_part(arm_parts,"sphere",Vector3(0,-.21,0),Vector3(.30,.41,.28),p.dark)
  _seg(arm_parts,Vector3(-.18,-.10,-.27),Vector3(.10,-.38,-.31),.032,p.energy,"taper")
  _part(arm_parts,"rock",Vector3(0,-.15,-.02),Vector3(.43,.47,.40),p.dark,Vector3(.25,.2,side*.24))
  _part(arm_parts,"rock",Vector3(side*.06,.10,.03),Vector3(.38,.31,.33),p.armor)
  _batch(arm,id+"_arm",arm_parts,true)
  var fist:=_node(arm,"GolemFist",Vector3(0,-.53,0))
  var fp:Array=[];_part(fp,"sphere",Vector3(0,-.22,0),Vector3(.30,.36,.29),p.dark)
  _part(fp,"rock",Vector3(0,-.24,-.05),Vector3(.38,.39,.38),p.dark)
  _part(fp,"rock",Vector3(0,-.50,-.05),Vector3(.43,.35,.39),p.armor)
  for i in range(3):_part(fp,"gem",Vector3((i-1)*.16,-.47,-.34),Vector3(.045,.09,.038),p.glow)
  _batch(fist,id+"_fist",fp,true)
  arms.append([arm,fist,side])
  var leg:=_node(root,"GolemLeg",Vector3(side*.31,1.15,0))
  var lp:Array=[];_part(lp,"sphere",Vector3(0,-.38,0),Vector3(.25,.42,.22),p.dark)
  _seg(lp,Vector3(-.13,-.30,-.28),Vector3(.15,-.54,-.31),.032,p.energy,"taper")
  _part(lp,"rock",Vector3(0,-.22,0),Vector3(.35,.42,.31),p.dark)
  _part(lp,"rock",Vector3(0,-.65,.01),Vector3(.30,.34,.29),p.armor)
  _part(lp,"rock",Vector3(0,-.99,-.14),Vector3(.34,.19,.45),p.skin)
  _batch(leg,id+"_leg",lp,true);legs.append([leg,side])
 state.golem_arms=arms;state.golem_legs=legs
 return 2.72*s

static func _shield(actor:Node3D,id:String,p:Dictionary,s:float)->void:
 var root:=_prop(actor,["Wrist.L","LowerArm.L","Arm_L"],"ObsidianGuard",Vector3(-.04,-.12,-.12),s)
 var b:Array=[]
 _part(b,"shield",Vector3(0,-.13,-.055),Vector3(.33,.42,.10),p.armor)
 _part(b,"shield",Vector3(0,-.12,-.12),Vector3(.26,.34,.065),p.dark)
 _part(b,"gem",Vector3(0,-.12,-.18),Vector3(.105,.15,.08),p.glow)
 for side in [-1.0,1.0]:_seg(b,Vector3(side*.20,-.02,-.04),Vector3(side*.31,.17,-.03),.05,p.metal,"cone")
 _batch(root,id+"_shield",b)
static func _book(actor:Node3D,id:String,p:Dictionary,s:float)->void:
 var root:=_prop(actor,["Wrist.L","LowerArm.L","Arm_L"],"CursedGrimoire",Vector3(0,-.05,-.06),s)
 var b:Array=[]
 _part(b,"box",Vector3(0,-.05,0),Vector3(.30,.22,.08),p.cloth,Vector3(.12,0,.18))
 _part(b,"box",Vector3(0,-.05,-.047),Vector3(.26,.18,.032),p.bone)
 _part(b,"box",Vector3(0,-.05,-.068),Vector3(.28,.19,.022),p.dark)
 _part(b,"gem",Vector3(0,-.05,-.09),Vector3(.065,.085,.02),p.glow)
 _seg(b,Vector3(-.12,.045,-.075),Vector3(.12,.045,-.075),.018,p.metal)
 _batch(root,id+"_book",b)
static func _cape(actor:Node3D,id:String,p:Dictionary,s:float,length_:float=1.05)->void:
 var root:=_prop(actor,["Chest","Torso","Body"],"RaggedMantle",Vector3(0,.12,.23),s)
 var points:=[Vector3(-.37,.13,0),Vector3(.37,.13,0),Vector3(.48,-length_*.82,.14),Vector3(.20,-length_,.25),Vector3(.02,-length_*.68,.23),Vector3(-.20,-length_*.96,.22),Vector3(-.43,-length_*.80,.14),Vector3(0,-.42,.18)]
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_smooth_group(-1)
 for i in range(points.size()-1):
  var j:=(i+1)%(points.size()-1)
  for k in [i,j,7,j,i,7]:st.add_vertex(points[k])
 st.generate_normals();var parts:Array=[[st.commit(),Transform3D.IDENTITY,p.cloth]]
 _seg(parts,Vector3(-.35,.13,.025),Vector3(.35,.13,.025),.041,p.metal)
 _seg(parts,Vector3(-.33,-.03,.05),Vector3(-.38,-length_*.72,.17),.028,p.red)
 _seg(parts,Vector3(.33,-.03,.05),Vector3(.39,-length_*.73,.17),.028,p.red)
 _batch(root,id+"_ragged_mantle",parts)
static func _banner(actor:Node3D,id:String,p:Dictionary,s:float)->void:
 var node:=_prop(actor,["Chest","Torso","Body"],"InfernalBanner",Vector3(.29,.20,.24),s)
 var b:Array=[]
 _seg(b,Vector3(0,-.58,.08),Vector3(0,1.16,.08),.04,p.metal)
 _seg(b,Vector3(0,1.16,.08),Vector3(0,1.39,.08),.07,p.glow,"cone")
 _part(b,"box",Vector3(.23,.78,.08),Vector3(.48,.60,.025),p.red)
 _part(b,"blade",Vector3(.25,.44,.08),Vector3(.18,.19,.024),p.cloth)
 _part(b,"gem",Vector3(.23,.82,.05),Vector3(.13,.19,.022),p.glow)
 _batch(node,id+"_banner",b)
static func _stalk_spines(actor:Node3D,id:String,p:Dictionary,s:float,state:Dictionary,plague:bool=false)->void:
 var node:=_prop(actor,["Chest","Torso","Body"],"BackSpines",Vector3(0,.08,.18),s)
 var parts:Array=[]
 if plague:
  for side in [-1.0,1.0]:
   for j in range(3):
    var a:=Vector3(side*.14,-.30+j*.23,.05);var b:=Vector3(side*(.49+j*.06),.12+j*.17,.18);var c:=Vector3(side*(.83+j*.04),-.13+j*.17,.24)
    _seg(parts,a,b,.055,p.bone,"taper");_part(parts,"sphere",b,Vector3(.064,.064,.064),p.energy);_seg(parts,b,c,.041,p.bone,"cone")
 else:
  for j in range(5):
   var y:=-.36+float(j)*.17
   _seg(parts,Vector3(0,y,.03),Vector3(0,y+.11,.30+.03*j),.073,p.armor,"cone")
   for side in [-1.0,1.0]:_seg(parts,Vector3(side*.14,y,.05),Vector3(side*.33,y+.07,.22),.042,p.bone,"cone")
 _batch(node,id+"_back_spines",parts)
static func _imp_tail(actor:Node3D,id:String,p:Dictionary,s:float,state:Dictionary)->void:
 var tail:=_prop(actor,["Hips","Body"],"ImpBarbedTail",Vector3(0,-.13,.18),s)
 var parts:Array=[];_seg(parts,Vector3.ZERO,Vector3(0,-.13,.31),.07,p.red,"taper");_seg(parts,Vector3(0,-.13,.31),Vector3(.13,.04,.57),.048,p.skin,"taper")
 _part(parts,"blade",Vector3(.14,.12,.63),Vector3(.09,.15,.055),p.energy,Vector3(.35,0,-.26))
 _batch(tail,id+"_barbed_tail",parts)
 state.tail=tail;state.tail_base=tail.rotation

static func apply(actor:Node3D,record:Dictionary)->void:
 if record.is_empty() or not record.has("id"):return
 var id:String=record.id
 var s:=maxf(.25,float(record.get("scale",1.0)))
 if actor.has_meta("demon_visual_state"):return
 var p:=_palette(record)
 var state:Dictionary={"id":id,"phase":0.0,"scale":s}
 var height:=2.20*s
 if id in PROCEDURAL:
  # Procedural beasts are purpose-built animated geometry, not scaled
  # humanoid skins. The roster intentionally supplies empty initial GLB.
  if is_instance_valid(actor.visual):
   actor.visual.hide();actor.visual.queue_free()
  if actor.rig and is_instance_valid(actor.rig.player):actor.rig.player.active=false
  actor.rig=null;actor.pivots.clear();actor.base.clear()
  match id:
   "hellhound","brimstone_hound":height=_hound(actor,id,p,s,state)
   "blood_bat_fiend":height=_bat(actor,id,p,s,state)
   "magma_golem":height=_golem(actor,id,p,s,state)
 else:
  _paint(actor,record)
  _hide_default_weapons(actor)
  _hide(actor,["DemonHornCrown","GoblinKingCrown","GalaxyMantle"])
  if id=="fire_imp":_hide(actor,["GoblinRankCuirass","GoblinPauldron"])
  if id=="ash_stalker":_hide(actor,["DemonPauldron","HeroTemperedShoulder","HeroTemperedTasset"])
  if id=="kaelen_mirror_mask":_hide(actor,["DemonPauldron","HeroTemperedShoulder"])
  if id=="demon_king":
   # Existing demon armor plus extra heavy crowned silhouette.
   actor.visual.scale.x*=1.12;height=2.85*s
  var weapon:String=str(record.get("weapon","greatsword"))
  _crown(actor,record,p,s)
  if weapon not in ["fangs","fists","none"]:
   _weapon(actor,record,p,s,1.0,weapon)
   if weapon in ["claws","axes","twin_blades"]:_weapon(actor,record,p,s,-1.0,weapon)
  _chest(actor,record,p,s)
  match id:
   "fire_imp":
    _imp_tail(actor,id,p,s,state);height=2.55*s
   "ash_stalker":
    _stalk_spines(actor,id,p,s,state);height=2.32*s
   "cursed_cultist":
    _book(actor,id,p,s);_cape(actor,id,p,s,.91)
   "obsidian_demon_knight":
    _shoulders(actor,record,p,s,true);_shield(actor,id,p,s)
   "hellfire_berserker":
    _shoulders(actor,record,p,s,true);_stalk_spines(actor,id,p,s,state)
   "crimson_spear_fiend":
    _shoulders(actor,record,p,s,false);_shield(actor,id,p,s)
   "abyssal_pyromancer":
    _cape(actor,id,p,s,1.10);_book(actor,id,p,s)
   "shadow_assassin":
    _cape(actor,id,p,s,.73)
    var sh:=_prop(actor,["Shoulder.L","UpperArm.L"],"AsymmetricAssassinShoulder",Vector3(-.11,.08,0),s)
    var sp:Array=[];_part(sp,"rock",Vector3(-.05,0,0),Vector3(.23,.15,.25),p.dark)
    _seg(sp,Vector3(-.10,.08,.0),Vector3(-.34,.19,.05),.07,p.metal,"cone");_batch(sh,id+"_asymmetric",sp)
   "soul_devourer":
    _shoulders(actor,record,p,s,true);_cape(actor,id,p,s,.92);_stalk_spines(actor,id,p,s,state)
   "winged_dread_knight":
    # Replace legacy decorative astral wings with demon membranous ones.
    if actor.has_meta("wings"):
     var old=actor.get_meta("wings")
     if is_instance_valid(old):old.queue_free()
     actor.remove_meta("wings")
    var wingroot:=_prop(actor,["Chest","Torso"],"DreadWingRoots",Vector3(0,.18,.23),s)
    _wings(wingroot,id,p,1.40,.77,state);_shoulders(actor,record,p,s,true)
   "marrow_plague_weaver":
    _stalk_spines(actor,id,p,s,state,true);_cape(actor,id,p,s,1.12)
   "vespera_rift_mistress":
    _cape(actor,id,p,s,1.08);_book(actor,id,p,s)
   "demon_general_ignis":
    _shoulders(actor,record,p,s,true);_banner(actor,id,p,s);_cape(actor,id,p,s,.94)
   "kaelen_mirror_mask":
    _shoulders(actor,record,p,s,false);_weapon(actor,record,p,s,-1.0,"mirror_blade")
    _cape(actor,id,p,s,.91)
   "fallen_falcon":
    # Retains the actual imported FalconWingGear and silver beak silhouette.
    _shoulders(actor,record,p,s,false);_cape(actor,id,p,s,.73)
   "demon_king":
    _shoulders(actor,record,p,s,true);_cape(actor,id,p,s,1.32);_stalk_spines(actor,id,p,s,state)
 _aura(actor,record,p,s,state,height)
 actor.set_meta("demon_visual_state",state)
 actor.set_meta("demon_visual_id",id)
 actor.set_meta("visual_height",height)
 actor.set_meta("demon_visual_weapon",str(record.get("weapon","none")))
 actor.set_meta("demon_visual_crown",str(record.get("crown","none")))
 actor.set_meta("demon_visual_aura",str(record.get("aura","none")))

static func animate(actor:Node3D,dt:float,moving:bool,attacking:bool)->void:
 if not actor.has_meta("demon_visual_state"):return
 var state:Dictionary=actor.get_meta("demon_visual_state")
 var id:String=state.id
 state.phase+=maxf(0.0,dt)*(7.5 if moving else 2.0);var ph:float=state.phase
 var gait:=sin(ph)*(1.0 if moving else .075)
 var attack:=sin(clampf(actor.attack,0.0,1.0)*PI) if attacking else 0.0
 if id in ["hellhound","brimstone_hound"]:
  var body:Node3D=state.body
  body.position.y=.035*absf(sin(ph)) if moving else .015*sin(ph)
  body.rotation.x=-.11*attack
  for item in state.legs:
   var hip:Node3D=item[0];var knee:Node3D=item[1];var side:float=item[2];var front:bool=item[3]
   var stride:=gait*side*(1.0 if front else -1.0)
   hip.rotation.x=.52*stride
   knee.rotation.x=.30*maxf(0.0,-stride)
  state.head.rotation.x=-.10*sin(ph*.6)-.18*attack
  state.jaw.rotation.x=-.73*attack-.025*(1.0+sin(ph*1.3))
  state.tail.rotation.y=.28*sin(ph*.72)
  state.tail.rotation.x=.08*sin(ph)
 elif id=="blood_bat_fiend":
  state.body.position.y=.94+.14*sin(ph*1.4)
  state.body.rotation.x=-.13*attack
  state.head.rotation.x=.10*sin(ph*.7)-.18*attack
  for leg in state.bat_legs:
   leg[0].rotation.x=.15+.34*attack+.13*gait*float(leg[1])
 elif id=="magma_golem":
  state.body.position.y=1.12+.075*absf(sin(ph))
  state.body.rotation.y=.045*gait
  state.head.rotation.y=.10*sin(ph*.35)
  for item in state.golem_arms:
   item[0].rotation.x=.34*gait*float(item[2])-.70*attack
   item[0].rotation.z=float(item[2])*.12*attack
   item[1].rotation.x=.25*attack
  for item in state.golem_legs:item[0].rotation.x=.36*gait*float(item[1])
 if state.has("wings"):
  var amp:=.65 if id=="blood_bat_fiend" else .38
  var flap:=sin(ph*(1.75 if id=="blood_bat_fiend" else 1.0))*amp
  for w in state.wings:
   var pivot:Node3D=w[0];var side:float=w[1]
   pivot.rotation.z=side*(.13+flap)
   pivot.rotation.y=side*(.12+.18*cos(ph*1.6))
 if state.has("tail_base") and is_instance_valid(state.tail):
  state.tail.rotation=state.tail_base+Vector3(.10*sin(ph*.6),.24*sin(ph*.92),.08*sin(ph))
 if state.has("aura") and is_instance_valid(state.aura):state.aura.rotation.y=ph*.13
 if state.has("orbit") and is_instance_valid(state.orbit):
  state.orbit.rotation.y=ph*.33;state.orbit.rotation.z=.10*sin(ph*.4)
