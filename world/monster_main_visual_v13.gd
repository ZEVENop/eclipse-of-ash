extends RefCounted
## Distinct main-world monster equipment, attached to actual imported skeletal
## joints. All geometry is fictional forged/leather/cloth decoration. Each
## assembly is cached as a multi-surface low-poly Mesh, not a pile of nodes.
const IDS:=[ "goblin_scout","goblin_archer","goblin_warrior","goblin_bomber","goblin_shaman","giant_goblin_chief","survival_zombie","skeleton_footman","skeleton_archer","undead_knight","graveyard_ghoul","bone_reaper","dark_necromancer","flying_witch","void_warlock","hollow_sage" ]
const HAND_R:=["Wrist.R","Middle1.R","L.DownLeg.001_end","LowerArm.R","L.DownLeg.001"]
const HAND_L:=["Wrist.L","Middle1.L","R.DownLeg.001_end","LowerArm.L","R.DownLeg.001"]
const HEAD:=["Head","head"]
const TORSO:=["Chest","Torso","Body","Hips"]
const HIP:=["Hips","Body"]
const SkeletalPose=preload("res://world/broom_pose.gd")
static var _meshes:Dictionary={}
static var _materials:Dictionary={}
static var _tinted:Dictionary={}

class Kit:
	var parts:Dictionary={}
	func tool(key:String,mat:Material)->SurfaceTool:
		if not parts.has(key):
			var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_material(mat);parts[key]=st
		return parts[key]
	func primitive(key:String,mat:Material,m:PrimitiveMesh,t:Transform3D)->void:
		tool(key,mat).append_from(m,0,t)
	func tube(key:String,mat:Material,a:Vector3,b:Vector3,r0:float,r1:float,segments:int=6)->void:
		var delta:=b-a
		if delta.length()<.0001:return
		var cyl:=CylinderMesh.new();cyl.top_radius=r1;cyl.bottom_radius=r0;cyl.height=delta.length();cyl.radial_segments=segments;cyl.rings=1
		var y:=delta.normalized()
		var x:=Vector3(1,0,0).cross(y).normalized() if absf(y.x)<.92 else Vector3(0,0,1).cross(y).normalized()
		var z:=x.cross(y).normalized()
		primitive(key,mat,cyl,Transform3D(Basis(x,y,z),(a+b)*.5))
	func ball(key:String,mat:Material,p:Vector3,s:Vector3,segments:int=9)->void:
		var m:=SphereMesh.new();m.radius=.5;m.height=1.0;m.radial_segments=segments;m.rings=5
		primitive(key,mat,m,Transform3D(Basis.IDENTITY.scaled(s),p))
	func box(key:String,mat:Material,p:Vector3,s:Vector3,rotation:Vector3=Vector3.ZERO)->void:
		var m:=BoxMesh.new();m.size=s
		primitive(key,mat,m,Transform3D(Basis.from_euler(rotation),p))
	func triangle(key:String,mat:Material,a:Vector3,b:Vector3,c:Vector3)->void:
		var st:=tool(key,mat);var norm:Vector3=(c-a).cross(b-a).normalized()
		if norm.length_squared()<.00001:return
		for p in [a,b,c]:
			st.set_normal(norm);st.set_uv(Vector2(p.x*2.0+.5,p.y*2.0+.5));st.add_vertex(p)
	func prism(key:String,mat:Material,pts:Array,z0:float,z1:float)->void:
		var poly:=PackedVector2Array()
		for p in pts:poly.append(Vector2(p))
		var tris:=Geometry2D.triangulate_polygon(poly)
		for j in range(0,tris.size(),3):
			var a:=poly[tris[j]];var b:=poly[tris[j+1]];var c:=poly[tris[j+2]]
			triangle(key,mat,Vector3(a.x,a.y,z1),Vector3(c.x,c.y,z1),Vector3(b.x,b.y,z1))
			triangle(key,mat,Vector3(a.x,a.y,z0),Vector3(b.x,b.y,z0),Vector3(c.x,c.y,z0))
		for j in range(poly.size()):
			var a:=poly[j];var b:=poly[(j+1)%poly.size()]
			var a0:=Vector3(a.x,a.y,z0);var a1:=Vector3(a.x,a.y,z1)
			var b0:=Vector3(b.x,b.y,z0);var b1:=Vector3(b.x,b.y,z1)
			triangle(key,mat,a0,b0,b1);triangle(key,mat,a0,b1,a1)
	func finish()->ArrayMesh:
		var mesh:=ArrayMesh.new()
		for k in parts:parts[k].commit(mesh)
		return mesh

static func _mat(key:String,color:Color,rough:float=.86,metal:float=0.0,emission:Color=Color.BLACK,texture_path:String="")->StandardMaterial3D:
	if _materials.has(key):return _materials[key]
	var m:=StandardMaterial3D.new();m.resource_name=key;m.albedo_color=color;m.roughness=rough;m.metallic=metal
	if not texture_path.is_empty() and ResourceLoader.exists(texture_path):m.albedo_texture=load(texture_path)
	if emission!=Color.BLACK:
		m.emission_enabled=true;m.emission=emission;m.emission_energy_multiplier=.72
	_materials[key]=m;return m

static func _c(key:String)->StandardMaterial3D:
	match key:
		"steel":return _mat(key,Color(.72,.74,.72),.68,.72,Color.BLACK,"res://assets/actors/mage_Hero forged steel_grain.png")
		"rust":return _mat(key,Color(.56,.41,.31),.84,.48,Color.BLACK,"res://assets/actors/goblin_lv2_Goblin pitted black steel_grain.png")
		"edge":return _mat(key,Color(.73,.65,.5),.72,.63)
		"brass":return _mat(key,Color(.63,.36,.16),.77,.55,Color.BLACK,"res://assets/actors/goblin_lv2_Goblin old copper trim_grain.png")
		"gold":return _mat(key,Color(.82,.62,.23),.58,.68)
		"wood":return _mat(key,Color(.65,.42,.23),.95,0,Color.BLACK,"res://assets/actors/goblin_lv3_goblin_lv3_wood_grain.png")
		"leather":return _mat(key,Color(.49,.30,.21),.95,0,Color.BLACK,"res://assets/actors/goblin_lv2_Goblin boiled leather_grain.png")
		"cloth":return _mat(key,Color(.11,.095,.075),.97)
		"tattered":return _mat(key,Color(.22,.235,.19),.96)
		"purple":return _mat(key,Color(.25,.18,.32),.93)
		"green_cloth":return _mat(key,Color(.26,.34,.21),.96)
		"bone":return _mat(key,Color(.70,.63,.49),.94)
		"bandage":return _mat(key,Color(.58,.52,.40),.95)
		"green":return _mat(key,Color(.19,.52,.22),.44,.16,Color(.22,.7,.29))
		"void":return _mat(key,Color(.22,.105,.37),.46,.15,Color(.39,.17,.72))
		"cyan":return _mat(key,Color(.21,.48,.50),.4,.15,Color(.27,.64,.65))
		"amber":return _mat(key,Color(.83,.32,.09),.60,.06,Color(.96,.29,.045))
		"pot":return _mat(key,Color(.21,.19,.16),.9)
		"rope":return _mat(key,Color(.65,.55,.39),.98)
		"black":return _mat(key,Color(.065,.07,.08),.9)
	return _mat(key,Color(.36,.35,.32))

static func _gear(kind:String)->ArrayMesh:
	if _meshes.has(kind):return _meshes[kind]
	var k:=Kit.new()
	match kind:
		"dagger","sword","cleaver":
			var length:float=.57 if kind=="dagger" else (1.03 if kind=="sword" else 1.38)
			var width:float=.083 if kind=="dagger" else (.105 if kind=="sword" else .22)
			var pts:Array=[Vector2(-width,.08),Vector2(width,.08),Vector2(width*.92,length*.79),Vector2(width*.58,length*.87),Vector2(0,length),Vector2(-width*.65,length*.88),Vector2(-width*.87,length*.54)]
			k.prism("rust",_c("rust"),pts,-.024,.024)
			var edge_pts:Array=[Vector2(width*.59,.12),Vector2(width*.98,.11),Vector2(width*.87,length*.79),Vector2(.008,length),Vector2(width*.48,length*.76)]
			k.prism("edge",_c("edge"),edge_pts,.023,.037)
			k.tube("leather",_c("leather"),Vector3(0,-.22,0),Vector3(0,.05,0),.057,.045,8)
			k.box("brass",_c("brass"),Vector3(0,.07,0),Vector3(width*2.8,.075,.12))
			k.ball("brass",_c("brass"),Vector3(0,-.24,0),Vector3(.115,.10,.11))
			for i in range(3):k.tube("rope",_c("rope"),Vector3(0,-.18+i*.08,0),Vector3(0,-.15+i*.08,0),.06,.06)
		"bow":
			var points:=[Vector3(0,-.76,-.23),Vector3(0,-.54,-.10),Vector3(0,-.32,.02),Vector3.ZERO,Vector3(0,.32,.02),Vector3(0,.54,-.10),Vector3(0,.76,-.23)]
			for i in range(points.size()-1):
				var thick:=.052 if i in [2,3] else .038
				k.tube("wood",_c("wood"),points[i],points[i+1],thick,thick*.83,8)
			k.tube("rope",_c("rope"),points[0],points[-1],.009,.009,5)
			k.tube("leather",_c("leather"),Vector3(0,-.10,0),Vector3(0,.10,0),.071,.071,8)
			k.tube("edge",_c("edge"),Vector3(0,-.02,-.19),Vector3(0,.01,.30),.012,.012,5)
			k.tube("edge",_c("edge"),Vector3(0,.01,.30),Vector3(0,.015,.38),.04,.003,5)
		"quiver":
			k.tube("leather",_c("leather"),Vector3(0,-.42,0),Vector3(0,.36,0),.14,.18,9)
			k.tube("brass",_c("brass"),Vector3(0,.28,0),Vector3(0,.34,0),.183,.183,9)
			for i in range(5):
				var a:=TAU*float(i)/5.0;var p:=Vector3(cos(a)*.095,0,sin(a)*.095)
				k.tube("wood",_c("wood"),p+Vector3.UP*.12,p+Vector3.UP*(.72+i*.025),.014,.011,5)
				k.box("bone",_c("bone"),p+Vector3.UP*(.65+i*.025),Vector3(.07,.13,.015),Vector3(0,a,0))
		"shield","buckler":
			var r:float=.36 if kind=="shield" else .28
			# Disc faces -Z; dents and iron rim around dark wood.
			var circle:Array=[]
			for i in range(12):circle.append(Vector2(cos(i*TAU/12)*r,sin(i*TAU/12)*r))
			k.prism("wood",_c("wood"),circle,-.08,.03)
			for i in range(12):
				var a:=Vector3(circle[i].x,circle[i].y,-.10);var b:=Vector3(circle[(i+1)%12].x,circle[(i+1)%12].y,-.10)
				k.tube("rust",_c("rust"),a,b,.037,.037,6)
			k.ball("steel",_c("steel"),Vector3(0,0,-.11),Vector3(.24,.24,.22))
			for i in range(6):
				var a:=i*TAU/6;k.ball("brass",_c("brass"),Vector3(cos(a)*r*.81,sin(a)*r*.81,-.11),Vector3(.055,.055,.045),6)
		"satchel":
			k.box("leather",_c("leather"),Vector3.ZERO,Vector3(.42,.46,.24),Vector3(.05,.08,-.12))
			k.prism("cloth",_c("cloth"),[Vector2(-.22,.18),Vector2(.22,.18),Vector2(.16,-.09),Vector2(-.18,-.14)],-.165,-.12)
			k.box("brass",_c("brass"),Vector3(0,-.06,-.18),Vector3(.11,.10,.035))
		"ember_orb","bomb_satchel":
			var centers:Array=[Vector3.ZERO] if kind=="ember_orb" else [Vector3(-.25,.1,0),Vector3(.03,-.08,0),Vector3(.29,.11,0)]
			for pos in centers:
				k.ball("pot",_c("pot"),pos,Vector3(.36,.38,.36),10)
				k.tube("brass",_c("brass"),pos+Vector3(0,.13,0),pos+Vector3(0,.23,0),.083,.075,8)
				k.ball("amber",_c("amber"),pos+Vector3(0,.25,0),Vector3(.10,.10,.10),7)
				for j in range(4):
					var a:=j*TAU*.25
					k.tube("amber",_c("amber"),pos+Vector3(cos(a)*.151,-.08,sin(a)*.151),pos+Vector3(cos(a)*.155,.075,sin(a)*.155),.012,.009,5)
		"shaman_staff","necromancer_staff","sage_staff","void_staff":
			var crystal:String="green" if kind=="shaman_staff" else ("cyan" if kind=="sage_staff" else "void")
			var p0:=Vector3(-.03,-.93,0);var p1:=Vector3(.04,.08,0);var p2:=Vector3(-.045,.73,0)
			k.tube("wood",_c("wood"),p0,p1,.065,.05,7);k.tube("wood",_c("wood"),p1,p2,.05,.045,7)
			for side in [-1.0,1.0]:
				k.tube("bone",_c("bone"),p2,p2+Vector3(side*.16,.18,0),.055,.026,6)
				k.tube("bone",_c("bone"),p2+Vector3(side*.16,.18,0),p2+Vector3(side*.21,.41,0),.026,.007,6)
			k.tube("brass",_c("brass"),p2-Vector3.UP*.08,p2+Vector3.UP*.10,.095,.09,8)
			k.tube(crystal,_c(crystal),p2+Vector3.UP*.09,p2+Vector3.UP*.33,.005,.13,5)
			k.tube(crystal,_c(crystal),p2+Vector3.UP*.33,p2+Vector3.UP*.59,.13,.004,5)
			if kind=="sage_staff":
				for i in range(8):
					var a:=i*TAU/8;var b:=(i+1)*TAU/8
					k.tube("gold",_c("gold"),p2+Vector3(cos(a)*.25,.31+sin(a)*.25,0),p2+Vector3(cos(b)*.25,.31+sin(b)*.25,0),.021,.021,5)
		"scythe":
			k.tube("wood",_c("wood"),Vector3(0,-.87,0),Vector3(.03,1.02,0),.051,.044,8)
			k.tube("bone",_c("bone"),Vector3(.03,.88,0),Vector3(.03,1.15,0),.085,.08,8)
			var poly:Array=[Vector2(.03,1.12),Vector2(.33,1.28),Vector2(.75,1.25),Vector2(1.09,1.08),Vector2(1.28,.82),Vector2(1.16,.56),Vector2(.93,.79),Vector2(.65,.91),Vector2(.31,.91),Vector2(.08,.96)]
			k.prism("rust",_c("rust"),poly,-.034,.034)
			k.prism("edge",_c("edge"),[Vector2(.08,.96),Vector2(.31,.91),Vector2(.65,.91),Vector2(.93,.79),Vector2(1.16,.56),Vector2(1.28,.82),Vector2(1.15,.66),Vector2(.91,.84),Vector2(.63,.97),Vector2(.29,.97)],.033,.044)
		"witch_hat","archer_hat","reaper_hood":
			var cloth_key:String="purple" if kind=="witch_hat" else ("green_cloth" if kind=="archer_hat" else "cloth")
			var brim:float=.39 if kind=="witch_hat" else .37
			k.tube(cloth_key,_c(cloth_key),Vector3(0,0,0),Vector3(0,.037,0),brim,brim,14)
			var height:float=.64 if kind=="witch_hat" else (.31 if kind=="reaper_hood" else .22)
			k.tube(cloth_key,_c(cloth_key),Vector3(0,.035,0),Vector3(.045,height*.55,.015),brim*.58,brim*.38,10)
			k.tube(cloth_key,_c(cloth_key),Vector3(.045,height*.55,.015),Vector3(.14,height,.02),brim*.38,.022,9)
			k.tube("leather",_c("leather"),Vector3(0,.045,0),Vector3(.01,.103,0),brim*.61,brim*.58,12)
			k.box("brass",_c("brass"),Vector3(0,.077,-brim*.59),Vector3(.09,.12,.035))
			if kind=="archer_hat":
				k.prism("bone",_c("bone"),[Vector2(.21,.08),Vector2(.4,.30),Vector2(.46,.52),Vector2(.31,.40),Vector2(.26,.24)],-.02,.025)
		"war_cap":
			k.ball("rust",_c("rust"),Vector3(0,.04,0),Vector3(.53,.43,.50),10)
			k.tube("rust",_c("rust"),Vector3(0,-.11,0),Vector3(0,-.075,0),.29,.28,10)
			k.box("brass",_c("brass"),Vector3(0,-.08,-.22),Vector3(.07,.21,.035))
		"antler","sage_crown","bone_crown","void_crown":
			var crystal:String="green" if kind=="antler" else ("cyan" if kind=="sage_crown" else ("void" if kind=="void_crown" else "bone"))
			var trim:String="bone" if kind in ["bone_crown","antler"] else "brass"
			k.tube(trim,_c(trim),Vector3(0,0,0),Vector3(0,.10,0),.36,.36,12)
			for side in [-1.0,1.0]:
				var p0:=Vector3(side*.28,.055,0);var p1:=Vector3(side*.45,.28,.025);var p2:=Vector3(side*.52,.61,.09)
				k.tube(trim,_c(trim),p0,p1,.085,.055,7);k.tube(trim,_c(trim),p1,p2,.055,.005,7)
				k.tube(trim,_c(trim),p1,p1+Vector3(-side*.13,.25,-.04),.039,.005,6)
			k.tube(crystal,_c(crystal),Vector3(0,.10,-.30),Vector3(0,.31,-.30),.03,.12,5)
			k.tube(crystal,_c(crystal),Vector3(0,.31,-.30),Vector3(0,.53,-.29),.12,.005,5)
		"cloak","grave_cloth","witch_cloak","sage_mantle":
			var cloth_key:String="purple" if kind=="witch_cloak" else ("tattered" if kind=="grave_cloth" else "cloth")
			# Draped irregular mantle panel with an angular hem and collar.
			var rows:Array=[]
			for j in range(4):
				var t:=float(j)/3.0;var row:Array=[]
				for i in range(6):
					var u:=float(i)/5.0*2.0-1.0
					var y:float=.15-t*1.00-(.10 if j==3 and i%2==0 else 0.0)
					var x:float=u*(.31+t*.19)
					var z:float=.18+.085*(1.0-u*u)+.06*sin(u*9.0+t*3)
					row.append(Vector3(x,y,z))
				rows.append(row)
			for j in range(3):
				for i in range(5):
					var a:Vector3=rows[j][i];var b:Vector3=rows[j][i+1];var c:Vector3=rows[j+1][i+1];var d:Vector3=rows[j+1][i]
					k.triangle(cloth_key,_c(cloth_key),a,b,c);k.triangle(cloth_key,_c(cloth_key),a,c,d)
					k.triangle(cloth_key,_c(cloth_key),c,b,a);k.triangle(cloth_key,_c(cloth_key),d,c,a)
			if kind=="sage_mantle":
				for side in [-1.0,1.0]:
					k.prism("brass",_c("brass"),[Vector2(side*.18,.08),Vector2(side*.45,.21),Vector2(side*.54,.11),Vector2(side*.42,-.12)],.04,.15)
		"bandage":
			for i in range(3):k.tube("bandage",_c("bandage"),Vector3(0,-.045+i*.055,0),Vector3(0,.005+i*.055,0),.13,.135,8)
		"claws":
			for i in range(3):
				var x:float=(i-1)*.055
				k.tube("bone",_c("bone"),Vector3(x,0,0),Vector3(x,-.10,-.055),.029,.022,5)
				k.tube("bone",_c("bone"),Vector3(x,-.10,-.055),Vector3(x,-.21,-.12),.022,.003,5)
		"void_orb":
			k.ball("void",_c("void"),Vector3.ZERO,Vector3(.32,.32,.32),10)
			for i in range(10):
				var a:=i*TAU/10.0;var b:=(i+1)*TAU/10.0
				k.tube("brass",_c("brass"),Vector3(cos(a)*.25,sin(a)*.25,0),Vector3(cos(b)*.25,sin(b)*.25,0),.019,.019,5)
		"broom_brush":
			for i in range(8):
				var a:=i*TAU/8.0
				k.tube("wood",_c("wood"),Vector3(cos(a)*.045,sin(a)*.045,0),Vector3(cos(a)*.18,sin(a)*.18,.47),.04,.02,6)
			k.tube("rope",_c("rope"),Vector3.ZERO,Vector3(0,0,.13),.095,.112,9)
		_:
			k.box("cloth",_c("cloth"),Vector3.ZERO,Vector3(.12,.12,.12))
	var result:=k.finish();_meshes[kind]=result;return result

static func _bone(sk:Skeleton3D,candidates:Array)->int:
	for key in candidates:
		var idx:=sk.find_bone(str(key))
		if idx>=0:return idx
	return -1

static func _unit(actor:Node3D)->float:
	if actor.rig and is_instance_valid(actor.rig.skeleton):
		var sk:Skeleton3D=actor.rig.skeleton
		var idx:=_bone(sk,HEAD)
		if idx>=0:
			var local:Vector3=actor.to_local(sk.global_transform*sk.get_bone_global_pose(idx).origin)
			return clampf(local.y/1.52,.33,2.45)
	return 1.0

static func _mount_node(actor:Node3D,bones:Array,label:String,offset:Vector3,rot:Vector3,unit:float)->Node3D:
	if not actor.rig or not is_instance_valid(actor.rig.skeleton):return null
	var sk:Skeleton3D=actor.rig.skeleton
	var idx:=_bone(sk,bones)
	if idx<0:return null
	var pose:Transform3D=sk.get_bone_global_pose(idx)
	var bone_world:Transform3D=sk.global_transform*pose
	var anchor:=BoneAttachment3D.new();anchor.name="V13Bone_"+label;sk.add_child(anchor);anchor.bone_idx=idx
	anchor.transform=pose
	var mount:=Node3D.new();mount.name="V13Gear_"+label;anchor.add_child(mount)
	var actor_basis:Basis=actor.global_transform.basis.orthonormalized()
	var wanted:=Transform3D(actor_basis*Basis.from_euler(rot).scaled(Vector3.ONE*unit),bone_world.origin+actor_basis*(offset*unit))
	mount.transform=bone_world.affine_inverse()*wanted
	return mount

static func _attach(actor:Node3D,bones:Array,label:String,kit:String,offset:Vector3,rot:Vector3,unit:float)->Node3D:
	var mount:=_mount_node(actor,bones,label,offset,rot,unit)
	if mount==null:return null
	var mi:=MeshInstance3D.new();mi.name="RoleMesh_"+kit;mi.mesh=_gear(kit);mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;mount.add_child(mi)
	return mount

static func _hide(actor:Node3D,names:Array)->void:
	if not is_instance_valid(actor.visual):return
	for label in names:
		var n:Node=actor.visual.find_child(str(label),true,false)
		if n is Node3D:n.hide()

static func _recolor(actor:Node3D,record:Dictionary)->void:
	var id:String=str(record.id);var tint:Color=record.tint;var emit:Color=record.emission
	for raw in actor.visual.find_children("*","MeshInstance3D",true,false):
		var node:=raw as MeshInstance3D
		if not node.mesh:continue
		for i in range(node.mesh.get_surface_count()):
			var orig:=node.get_active_material(i) as StandardMaterial3D
			if not is_instance_valid(orig):continue
			var nm:=orig.resource_name.to_lower()
			var key:=str(orig.get_instance_id())+":"+id
			if _tinted.has(key):node.set_surface_override_material(i,_tinted[key]);continue
			var m:=orig.duplicate() as StandardMaterial3D
			if "skin" in nm or "orc_main" in nm or "orc_secondary" in nm:
				if id=="graveyard_ghoul":
					m.albedo_texture=null;m.albedo_color=Color(.39,.43,.32)
				elif id=="survival_zombie":m.albedo_color=Color(.54,.62,.38)
				elif id.begins_with("goblin") or id=="giant_goblin_chief":m.albedo_color=m.albedo_color*Color.WHITE.lerp(tint,.28)
				else:m.albedo_color=m.albedo_color*Color(.84,.80,.84)
			elif id=="undead_knight":
				if "steel" in nm or "metal" in nm or "gold" in nm:m.albedo_color=Color(.34,.32,.25);m.roughness=.93;m.metallic=.48
				else:m.albedo_color=m.albedo_color*Color(.45,.48,.45)
			elif id in ["dark_necromancer","void_warlock","hollow_sage","flying_witch"]:
				if "metal" not in nm and "eye" not in nm and "gold" not in nm:m.albedo_color=m.albedo_color*Color.WHITE.lerp(tint,.50)
			elif id.begins_with("skeleton") or id=="bone_reaper":m.albedo_color=m.albedo_color*Color.WHITE.lerp(tint,.30);m.roughness=.96
			elif id=="graveyard_ghoul":m.albedo_color=m.albedo_color*Color(.48,.58,.40)
			if "eye" in nm and "black" not in nm and "brow" not in nm and id in ["graveyard_ghoul","undead_knight","hollow_sage","dark_necromancer","void_warlock"]:
				m.emission_enabled=true;m.emission=emit;m.emission_energy_multiplier=.45
			_tinted[key]=m;node.set_surface_override_material(i,m)

static func _animation(actor:Node3D,state:String,aliases:Array)->void:
	if not actor.rig:return
	var clip:String=actor.rig._resolve(aliases)
	if not clip.is_empty():actor.rig.clips[state]=StringName(clip)

static func _profile(actor:Node3D,record:Dictionary,signature:String)->void:
	actor.set_meta("main_visual_v13",str(record.id))
	actor.set_meta("appearance_profile",signature)
	actor.set_meta("visual_equipment_v13",str(record.weapon))
	actor.set_meta("visual_color_v13",record.tint)
	var u:=_unit(actor)
	var id:String=str(record.id)
	var tall:bool=id in ["flying_witch","void_warlock","hollow_sage","bone_reaper","goblin_shaman","giant_goblin_chief"]
	actor.set_meta("visual_height",u*(2.76 if tall else 2.22))

static func _broom_brush(actor:Node3D,record:Dictionary)->void:
	var broom:Node3D=actor.get_meta("broom",null)
	if not is_instance_valid(broom):return
	var brush:=MeshInstance3D.new();brush.name="V13Gear_BoundBroomBrush";brush.mesh=_gear("broom_brush");brush.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	broom.add_child(brush)
	brush.rotation.x=-PI*.5;brush.position=Vector3(0,float(record.scale)*.65,0);brush.scale=Vector3.ONE*float(record.scale)

static func apply(actor:Node3D,record:Dictionary)->void:
	var id:=str(record.get("id",""))
	if not id in IDS or not is_instance_valid(actor.visual) or not actor.rig or actor.has_meta("main_visual_v13"):return
	_recolor(actor,record)
	var u:=_unit(actor)
	var r:=Vector3.ZERO
	match id:
		"goblin_scout":
			_hide(actor,["Orc_Weapon"])
			_attach(actor,HAND_R,"ScoutDagger","dagger",Vector3(0,0,-.035),Vector3(-.25,0,-.54),u)
			_attach(actor,HIP,"ScoutLeatherPouch","satchel",Vector3(-.43,-.22,.10),r,u*.59)
			_profile(actor,record,"Lean masked goblin scout · leather satchel and chipped dagger")
		"goblin_archer":
			_hide(actor,["Orc_Weapon"])
			_attach(actor,HAND_L,"GoblinRecurveBow","bow",Vector3(0,0,-.03),Vector3(0,PI*.5,.08),u)
			_attach(actor,TORSO,"GoblinBackQuiver","quiver",Vector3(.40,.03,.43),Vector3(.18,0,-.40),u)
			_attach(actor,HEAD,"GoblinFeatherCap","archer_hat",Vector3(0,.48,.03),Vector3(0,0,-.09),u*1.13)
			_animation(actor,"ranged",["weapon","punch"])
			_profile(actor,record,"Bare-faced forest archer · recurved bow, quiver and feather cap")
		"goblin_warrior":
			_hide(actor,["Orc_Weapon"])
			_attach(actor,HAND_R,"WarriorRustSword","sword",Vector3(0,0,-.05),Vector3(-.25,0,-.42),u)
			_attach(actor,HAND_L,"WarriorIronShield","shield",Vector3(-.02,.10,-.10),Vector3(0,.05,-.05),u)
			_profile(actor,record,"Armored warrior · rusty broad blade and timber iron-rim shield")
		"goblin_bomber":
			_hide(actor,["Orc_Weapon","GoblinPauldronR"])
			_attach(actor,HAND_R,"HeldEmberBomb","ember_orb",Vector3(0,-.03,-.04),r,u)
			_attach(actor,TORSO,"BomberSatchel","bomb_satchel",Vector3(0,-.30,-.60),r,u*.80)
			_attach(actor,HIP,"BomberLeatherPack","satchel",Vector3(.38,-.10,.43),Vector3(0,.32,.12),u)
			_profile(actor,record,"Scavenger bomber · glowing fantasy ember orb, bandolier and satchel")
		"goblin_shaman":
			_hide(actor,["Orc_Weapon"])
			_attach(actor,HAND_R,"ShamanGreenStaff","shaman_staff",Vector3(0,.04,-.02),Vector3(.03,0,-.15),u)
			_attach(actor,HEAD,"ShamanAntlerTotem","antler",Vector3(0,.53,.04),r,u)
			_attach(actor,TORSO,"ShamanTatteredMantle","grave_cloth",Vector3(0,.17,.27),r,u)
			_animation(actor,"spell",["wave","weapon","punch"])
			_profile(actor,record,"Shaman · green crystal staff, carved antler crown and ragged mantle")
		"giant_goblin_chief":
			_hide(actor,["Orc_Weapon"])
			_attach(actor,HAND_R,"ChiefChippedGreatblade","cleaver",Vector3(0,0,-.05),Vector3(-.18,0,-.48),u)
			_attach(actor,HAND_L,"ChiefWarShield","shield",Vector3(-.01,.08,-.12),r,u*1.13)
			_attach(actor,TORSO,"ChiefRoyalWarMantle","sage_mantle",Vector3(0,.22,.45),r,u)
			_profile(actor,record,"Giant original jagged crown, plate pauldron, huge chipped cleaver and shield")
		"survival_zombie":
			_attach(actor,TORSO,"ZombieTornCoat","grave_cloth",Vector3(.12,.03,.10),Vector3(.09,0,-.18),u*.9)
			_attach(actor,HAND_R,"ZombieWristRags","bandage",Vector3(0,.08,0),r,u*.55)
			_attach(actor,HAND_L,"ZombieWristRagsL","bandage",Vector3(0,.08,0),r,u*.55)
			_animation(actor,"attack",["punch_right","punch_left"])
			_profile(actor,record,"Unarmed infected human · worn torn coat, wrist bandages and dead skin")
		"skeleton_footman":
			_attach(actor,HAND_R,"SkeletonFootSword","sword",Vector3(0,0,-.03),Vector3(-.18,0,-.32),u)
			_attach(actor,HAND_L,"SkeletonBrokenShield","buckler",Vector3(.03,.10,-.10),Vector3(0,-.08,.12),u)
			_attach(actor,HEAD,"SkeletonDentedCap","war_cap",Vector3(0,.47,0),r,u)
			_profile(actor,record,"Actual skeletal foot soldier · dented helmet, rusty sword and buckler")
		"skeleton_archer":
			_attach(actor,HAND_L,"SkeletonLongBow","bow",Vector3(0,0,-.04),Vector3(0,PI*.5,.06),u)
			_attach(actor,TORSO,"SkeletonBackQuiver","quiver",Vector3(.30,.14,.22),Vector3(.15,0,-.44),u)
			_attach(actor,HEAD,"SkeletonArcherHood","archer_hat",Vector3(0,.50,0),r,u)
			_animation(actor,"ranged",["skeleton_attack","attack"])
			_profile(actor,record,"Actual light skeletal archer · bow, quiver and weathered hood")
		"undead_knight":
			_hide(actor,["King_Head"])
			var skull_mount:=_mount_node(actor,HEAD,"AncientSkull",Vector3(0,.155,-.035),r,u*.26)
			if is_instance_valid(skull_mount) and ResourceLoader.exists("res://assets/actors/monster_skull_v13.glb"):
				var skull:Node3D=load("res://assets/actors/monster_skull_v13.glb").instantiate();skull_mount.add_child(skull)
				for part in skull.find_children("*","MeshInstance3D",true,false):
					part.name="RoleMesh_licensedSkull";part.material_override=_c("bone");part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			else:
				_attach(actor,HEAD,"UndeadBoneMask","war_cap",Vector3(0,.12,0),r,u*.70)
			_attach(actor,TORSO,"UndeadKnightMantle","grave_cloth",Vector3(0,.18,.22),r,u)
			_profile(actor,record,"Original steel knight armor, actual CC0 skeletal skull under helmet and tattered burial cloak")
		"graveyard_ghoul":
			_hide(actor,["Orc_Weapon","GoblinFaceGuard"])
			actor.visual.scale.x*=.80;actor.visual.scale.z*=.92
			_attach(actor,HAND_R,"GhoulLongTalonsR","claws",Vector3(0,-.10,-.06),r,u*1.10)
			_attach(actor,HAND_L,"GhoulLongTalonsL","claws",Vector3(0,-.10,-.06),r,u*1.10)
			_attach(actor,TORSO,"GhoulRaggedBack","grave_cloth",Vector3(.08,.02,.25),Vector3(.10,0,-.22),u*.75)
			_animation(actor,"attack",["punch","weapon"])
			_profile(actor,record,"Pale narrow-backed grave ghoul · exposed face, long talons and ragged skin-gray mantle")
		"bone_reaper":
			_attach(actor,HAND_R,"ReaperCurvedScythe","scythe",Vector3(0,.05,-.02),Vector3(0,0,-.14),u)
			_attach(actor,HEAD,"ReaperBoneCrown","bone_crown",Vector3(0,.52,0),r,u*.91)
			_attach(actor,TORSO,"ReaperLongShroud","cloak",Vector3(0,.14,.15),r,u*1.15)
			_profile(actor,record,"Tall skeletal reaper · curved forged scythe, bone crown and long burial shroud")
		"dark_necromancer":
			_attach(actor,HAND_R,"NecromancerSoulStaff","necromancer_staff",Vector3(0,.08,-.04),Vector3(.02,0,-.12),u)
			_attach(actor,HEAD,"NecromancerBoneCirclet","bone_crown",Vector3(0,.26,0),r,u*.70)
			_attach(actor,TORSO,"NecromancerRitualMantle","cloak",Vector3(0,.15,.20),r,u)
			_profile(actor,record,"Dark hooded necromancer · crooked bone crystal staff and obsidian ritual mantle")
		"flying_witch":
			_hide(actor,["ArcaneStaff","ArcanePointedHat"])
			_attach(actor,HEAD,"WitchPointedHat","witch_hat",Vector3(0,.27,0),Vector3(.02,0,-.09),u)
			_attach(actor,TORSO,"WitchRaggedCape","witch_cloak",Vector3(0,.12,.19),Vector3(-.12,0,0),u*.86)
			_broom_brush(actor,record)
			_profile(actor,record,"Flying witch · real pointed hat, tattered violet cape, bound straw broom")
		"void_warlock":
			_attach(actor,HEAD,"VoidWarlockHorns","void_crown",Vector3(0,.24,.0),r,u*.80)
			_attach(actor,HAND_R,"VoidFocalOrb","void_orb",Vector3(0,-.03,-.04),r,u)
			_attach(actor,TORSO,"VoidWarlockLongMantle","cloak",Vector3(0,.12,.20),r,u)
			_broom_brush(actor,record)
			_profile(actor,record,"Void warlock · dark split mantle, violet horn circlet and contained orbiting crystal")
		"hollow_sage":
			_attach(actor,HEAD,"SageCeremonialCrown","sage_crown",Vector3(0,.27,0),r,u)
			_attach(actor,HAND_R,"SageCrystalStaff","sage_staff",Vector3(0,.07,-.03),Vector3(.02,0,-.11),u)
			_attach(actor,TORSO,"SageCeremonialMantle","sage_mantle",Vector3(0,.10,.18),r,u)
			_profile(actor,record,"Hollow Sage boss · tall turquoise crystal staff, horned ceremonial crown and armored mantle")

static func animate(actor:Node3D,record:Dictionary,dt:float,moving:bool)->void:
	if not is_instance_valid(actor) or not actor.has_meta("main_visual_v13"):return
	var id:=str(record.id)
	if id in ["goblin_archer","skeleton_archer"]:
		# The imported walk/attack animation remains authoritative. During
		# its actual ranged action, position the same elbow/hand bones into
		# a bow-holding/drawing posture, rather than swinging a bow like a club.
		if not actor.rig or not is_instance_valid(actor.rig.skeleton):return
		var sk:Skeleton3D=actor.rig.skeleton
		var active:bool=actor.rig.action_locked and actor.rig.current_state=="ranged"
		if not active:
			if bool(actor.get_meta("v13_archery_pose",false)):
				sk.clear_bones_global_pose_override();actor.set_meta("v13_archery_pose",false)
			return
		var timer:float=float(actor.get_meta("archery_pose_tick",.1))+dt
		if timer<.065:actor.set_meta("archery_pose_tick",timer);return
		actor.set_meta("archery_pose_tick",0.0);actor.set_meta("v13_archery_pose",true)
		sk.clear_bones_global_pose_override();sk.force_update_all_bone_transforms()
		if id=="goblin_archer":
			SkeletalPose._limb(sk,actor,"UpperArm.L","LowerArm.L","Middle1.L",Vector3(-.38,-.04,-1.0),Vector3(-.04,.03,-1.0))
			SkeletalPose._limb(sk,actor,"UpperArm.R","LowerArm.R","Middle1.R",Vector3(.8,-.04,-.35),Vector3(-.92,.12,-.35))
		else:
			SkeletalPose._limb(sk,actor,"R.UpperLeg.001","R.DownLeg.001","R.DownLeg.001_end",Vector3(-.38,-.04,-1.0),Vector3(-.04,.03,-1.0))
			SkeletalPose._limb(sk,actor,"L.UpperLeg.001","L.DownLeg.001","L.DownLeg.001_end",Vector3(.8,-.04,-.35),Vector3(-.92,.12,-.35))
		sk.force_update_all_bone_transforms()
		return
	# All attached equipment follows the real skin through BoneAttachment3D.
	# Only the ghoul has a tiny locomotion silhouette adjustment, rate-limited
	# for old mobile hardware. No additional particles or per-frame scene setup.
	if id!="graveyard_ghoul" or not actor.rig or not is_instance_valid(actor.rig.skeleton):return
	var timer:float=float(actor.get_meta("ghoul_visual_tick",0.0))+dt
	if timer<.10:actor.set_meta("ghoul_visual_tick",timer);return
	actor.set_meta("ghoul_visual_tick",0.0)
	var sk:Skeleton3D=actor.rig.skeleton
	for name_ in ["UpperArm.L","UpperArm.R","LowerArm.L","LowerArm.R"]:
		var i:=sk.find_bone(name_)
		if i>=0:sk.set_bone_pose_scale(i,Vector3(1.0,1.05 if moving else 1.02,1.0))
