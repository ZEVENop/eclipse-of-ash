extends RefCounted
# Mobile-friendly shared primitives; each silhouette has its own body plan.
static var _meshes:Dictionary={}
static var _materials:Dictionary={}
static var _grain:NoiseTexture2D
static var _fur_texture:NoiseTexture2D
static var _batches:Dictionary={}

# Merge geometry within a single animated joint and a single material.
# The mesh cache is shared across repeated enemies, while each joint stays
# an independent transform for locomotion/attack animation.
static func _batch(root:Node3D,p:Node3D,id:String)->void:
	var groups:Dictionary={}
	for child in p.get_children():
		if child is MeshInstance3D:
			var mi:MeshInstance3D=child
			if mi.mesh==null or mi.mesh.get_surface_count()!=1 or mi.material_override==null:continue
			var key:Material=mi.material_override
			if not groups.has(key):groups[key]=[]
			groups[key].append(mi)
		elif child is Node3D:_batch(root,child,id)
	for mat in groups:
		var meshes:Array=groups[mat]
		if meshes.size()<2:continue
		var cache_key:String=id+":"+str(root.get_path_to(p))+":"+str(mat.get_instance_id())
		var combined:ArrayMesh
		if _batches.has(cache_key):combined=_batches[cache_key]
		else:
			var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for mi in meshes:st.append_from(mi.mesh,0,mi.transform)
			combined=st.commit();_batches[cache_key]=combined
		var batch:=MeshInstance3D.new();batch.mesh=combined;batch.material_override=mat;p.add_child(batch)
		for mi in meshes:p.remove_child(mi);mi.queue_free()


static func _surface(c:Color,style:String,rough:float=.90)->StandardMaterial3D:
	var key:String="beast_texture:"+style+str(c)
	if _materials.has(key):return _materials[key]
	var m:=StandardMaterial3D.new();m.albedo_color=c;m.roughness=rough;m.metallic=0.0;m.metallic_specular=.18
	match style:
		"bark":
			m.albedo_texture=load("res://assets/cosmic/face_tree_Ancient_Furrowed_Bark_albedo.png")
			m.uv1_triplanar=true;m.uv1_scale=Vector3(2,2,2)
		"stone":
			m.albedo_texture=load("res://assets/world/cliff_CliffRock.png")
			m.uv1_triplanar=true;m.uv1_scale=Vector3(2,2,2)
		"iron":
			m.albedo_texture=load("res://assets/actors/monster_monster_metal_dark_grain.png")
			m.metallic=.52;m.roughness=.73
		"fur":
			if _fur_texture==null:
				var noise:=FastNoiseLite.new();noise.frequency=.13;noise.fractal_octaves=4;noise.fractal_gain=.7
				var palette:=Gradient.new();palette.colors=PackedColorArray([Color(.16,.16,.16),Color(.50,.50,.50),Color.WHITE]);palette.offsets=PackedFloat32Array([0.0,.52,1.0])
				_fur_texture=NoiseTexture2D.new();_fur_texture.width=256;_fur_texture.height=128;_fur_texture.noise=noise;_fur_texture.color_ramp=palette;_fur_texture.seamless=true
			m.albedo_texture=_fur_texture;m.uv1_scale=Vector3(2.4,1,1)
		"moss":
			m.albedo_texture=load("res://assets/cosmic/face_tree_Ancient_Furrowed_Bark_albedo.png")
	_materials[key]=m
	return m

static func _mesh(kind:String)->Mesh:
	if _meshes.has(kind):return _meshes[kind]
	var m:Mesh
	match kind:
		"orb":
			var s:=SphereMesh.new()
			s.radial_segments=18;s.rings=12;s.radius=.5;s.height=1.0;m=s
		"rock","bark","wedge":
			var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var rad:=PackedFloat32Array([.29,.46,.49,.43,.23])
			var ys:=PackedFloat32Array([-.5,-.30,.06,.34,.5])
			var count:int=9 if kind=="rock" else 7
			for j in range(rad.size()-1):
				for i in range(count):
					var a:=TAU*i/count;var b:=TAU*(i+1)/count
					var wobble_a:float=1.0+.13*sin(a*3.0+j*1.7)
					var wobble_b:float=1.0+.13*sin(b*3.0+j*1.7)
					var wobble_c:float=1.0+.13*sin(a*3.0+(j+1)*1.7)
					var wobble_d:float=1.0+.13*sin(b*3.0+(j+1)*1.7)
					var v0:=Vector3(cos(a)*rad[j]*wobble_a,ys[j],sin(a)*rad[j]*wobble_a)
					var v1:=Vector3(cos(b)*rad[j]*wobble_b,ys[j],sin(b)*rad[j]*wobble_b)
					var v2:=Vector3(cos(a)*rad[j+1]*wobble_c,ys[j+1],sin(a)*rad[j+1]*wobble_c)
					var v3:=Vector3(cos(b)*rad[j+1]*wobble_d,ys[j+1],sin(b)*rad[j+1]*wobble_d)
					for v in [v0,v1,v2,v2,v1,v3]:
						st.set_smooth_group(-1 if kind=="rock" else 0);st.set_uv(Vector2(atan2(v.z,v.x)/TAU+.5,v.y+.5));st.add_vertex(v)
			for i in range(count):
				var a:=TAU*i/count;var b:=TAU*(i+1)/count
				for v in [Vector3(0,-.5,0),Vector3(cos(b)*rad[0],-.5,sin(b)*rad[0]),Vector3(cos(a)*rad[0],-.5,sin(a)*rad[0]),Vector3(0,.5,0),Vector3(cos(a)*rad[4],.5,sin(a)*rad[4]),Vector3(cos(b)*rad[4],.5,sin(b)*rad[4])]:
					st.set_smooth_group(-1);st.set_uv(Vector2(v.x+.5,v.z+.5));st.add_vertex(v)
			st.index();st.generate_normals();m=st.commit()
		"gel":
			var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var radius:=PackedFloat32Array([0,.36,.49,.51,.49,.42,.30,.16,0])
			var heights:=PackedFloat32Array([0,.015,.09,.22,.43,.64,.82,.96,1.0])
			for j in range(radius.size()-1):
				for i in range(24):
					var a:=TAU*i/24.0;var b:=TAU*(i+1)/24.0
					var v0:=Vector3(cos(a)*radius[j],heights[j],sin(a)*radius[j])
					var v1:=Vector3(cos(b)*radius[j],heights[j],sin(b)*radius[j])
					var v2:=Vector3(cos(a)*radius[j+1],heights[j+1],sin(a)*radius[j+1])
					var v3:=Vector3(cos(b)*radius[j+1],heights[j+1],sin(b)*radius[j+1])
					var vertices: Array[Vector3]=[v0,v1,v2,v2,v1,v3]
					var rows: Array[int]=[j,j,j+1,j+1,j,j+1]
					var angles: Array[float]=[a,b,a,a,b,b]
					for k in range(6):
						var index:int=rows[k];var low:int=maxi(0,index-1);var high:int=mini(radius.size()-1,index+1)
						var dy:float=heights[high]-heights[low];var dr:float=radius[high]-radius[low]
						var theta:float=angles[k]
						var n:=Vector3(cos(theta)*dy,-dr,sin(theta)*dy).normalized()
						if index==0:n=Vector3.DOWN
						elif index==radius.size()-1:n=Vector3.UP
						st.set_normal(n);st.set_uv(Vector2(theta/TAU,heights[index]));st.add_vertex(vertices[k])
			st.index();m=st.commit()
		"horn":
			var c:=CylinderMesh.new()
			c.top_radius=.025;c.bottom_radius=.5;c.height=1;c.radial_segments=9;c.rings=1;m=c
		"ring":
			var r:=TorusMesh.new()
			r.inner_radius=.42;r.outer_radius=.5;r.rings=16;r.ring_segments=5;m=r
		"box":m=BoxMesh.new()
		_:
			var c:=CylinderMesh.new()
			c.top_radius=.38;c.bottom_radius=.5;c.height=1;c.radial_segments=10;m=c
	_meshes[kind]=m
	return m

static func _mat(c:Color,metal:float=0.0,glow:float=0.0,rough:float=.68)->StandardMaterial3D:
	var key: String=str(c)+str(metal)+str(glow)+str(rough)
	if _materials.has(key):return _materials[key]
	var m:=StandardMaterial3D.new()
	m.albedo_color=c;m.metallic=metal;m.roughness=rough
	if rough>.30 and c.a>=.99:
		if _grain==null:
			var noise:=FastNoiseLite.new();noise.frequency=.055;noise.fractal_octaves=3
			var palette:=Gradient.new();palette.colors=PackedColorArray([Color(.44,.44,.44),Color.WHITE])
			_grain=NoiseTexture2D.new();_grain.width=128;_grain.height=128;_grain.noise=noise;_grain.color_ramp=palette;_grain.seamless=true;_grain.generate_mipmaps=true
		m.albedo_texture=_grain
	if c.a<.99:
		m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode=BaseMaterial3D.CULL_DISABLED
	if glow>0.0:
		m.emission_enabled=true;m.emission=Color(c.r,c.g,c.b);m.emission_energy_multiplier=glow
	_materials[key]=m
	return m

static func _node(p:Node3D,n:String,pos:Vector3)->Node3D:
	var a:=Node3D.new();a.name=n;p.add_child(a);a.position=pos;return a

static func _part(p:Node3D,k:String,pos:Vector3,s:Vector3,mat:Material)->MeshInstance3D:
	var m:=MeshInstance3D.new();m.mesh=_mesh(k);m.material_override=mat;p.add_child(m);m.position=pos;m.scale=s
	return m

static func _seg(p:Node3D,k:String,a:Vector3,b:Vector3,w:float,mat:Material,depth:float=-1)->MeshInstance3D:
	var d:=b-a
	var m:=_part(p,k,(a+b)*.5,Vector3(w,d.length(),w if depth<0 else depth),mat)
	m.quaternion=Quaternion(Vector3.UP,d.normalized())
	return m

static func _eyes(p:Node3D,y:float,z:float,x:float,size:float,mat:Material)->void:
	for s in [-1,1]:
		_part(p,"orb",Vector3(s*x,y,z),Vector3(size,size*.72,size*.53),mat)

static func _rig(actor,record:Dictionary)->Node3D:
	var scale:Vector3=actor.visual.scale if is_instance_valid(actor.visual) else Vector3.ONE*float(record.get("scale",1.0))
	if is_instance_valid(actor.visual):
		var old:Node3D=actor.visual;actor.remove_child(old);old.queue_free()
	actor.rig=null;actor.pivots.clear();actor.base.clear()
	var r:=_node(actor,"BestiaryBody",Vector3.ZERO)
	r.scale=scale;actor.visual=r
	var id:String=str(record.get("id",""))
	var height:float=1.5 if id.ends_with("_slime") else float({"shadow_wolf":1.8,"cave_spider_queen":1.6,"moss_treant":2.85,"stone_gargoyle":2.9,"horned_minotaur":3.0}.get(id,2.5))
	actor.set_meta("visual_height",height*scale.y)
	actor.set_meta("beast_id",str(record.get("id","")))
	actor.set_meta("beast_root",r)
	actor.set_meta("beast_phase",0.0)
	return r

static func _slime(r:Node3D,id:String)->void:
	var colors:Dictionary={"water_slime":Color(.11,.56,.83,.70),"forest_slime":Color(.16,.39,.12),"poison_slime":Color(.21,.69,.28,.86),"fire_slime":Color(.44,.055,.012),"golden_slime":Color(.89,.61,.10),"giant_king_slime":Color(.12,.35,.68,.91)}
	var c:Color=colors[id]
	var metal:float=.82 if id=="golden_slime" else .06
	var glow:float=.25 if id=="water_slime" else (.65 if id in ["poison_slime","fire_slime"] else 0.0)
	var skin:=_mat(c,metal,glow,.18)
	var mound:=_node(r,"SlimeMound",Vector3.ZERO)
	_part(mound,"gel",Vector3.ZERO,Vector3(1.73,1.07,1.45),skin)
	# Slimes read as living elemental masses rather than toy heads.
	var dark:=_mat(Color(.035,.055,.055),.05,0,.15)
	if id in ["forest_slime","poison_slime","giant_king_slime"]:_eyes(mound,.62,-.60,.28,.075,dark)
	var core:=_mat(Color(.65,.94,1) if id=="water_slime" else c.lightened(.45),metal,.35,.28)
	match id:
		"water_slime":
			_part(mound,"orb",Vector3(0,.50,-.03),Vector3(.38,.39,.38),core)
			for i in range(2):_part(mound,"ring",Vector3(0,.13+i*.05,0),Vector3(1.65+i*.12,.13,1.49+i*.13),core)
		"forest_slime":
			var moss:=_mat(Color(.06,.19,.06),0,0,.96)
			for i in range(9):
				var a:=float(i)*2.399
				_part(mound,"orb",Vector3(cos(a)*.56,.88+(i%3)*.06,sin(a)*.40),Vector3(.28,.12,.21),moss)
		"poison_slime":
			var toxin:=_mat(Color(.48,.09,.71,.8),.0,1.0,.20)
			for i in range(6):
				var a:=float(i)*1.047
				_part(mound,"orb",Vector3(cos(a)*.58,.78+float(i%3)*.11,sin(a)*.43),Vector3.ONE*(.12+.035*(i%3)),toxin)
		"fire_slime":
			var magma:=_mat(Color(1,.25,.015),.1,1.9,.37)
			for i in range(9):
				var a:=float(i)*2.399
				var pos:=Vector3(cos(a)*.66,.39+.19*(i%3),sin(a)*.56)
				_part(mound,"orb",pos,Vector3(.18,.16,.15),magma)
		"golden_slime":
			for i in range(4):
				_part(mound,"orb",Vector3(-.4+i*.28,.97+sin(i)*.04,-.17),Vector3(.12,.10,.12),core)
		"giant_king_slime":
			var gold:=_mat(Color(.86,.56,.10),.78,0,.28)
			var red:=_mat(Color(.73,.03,.055),.4,.4,.18)
			_part(mound,"ring",Vector3(0,1.03,0),Vector3(.85,.18,.85),gold)
			for i in range(8):
				var a:=TAU*i/8.0
				var v:=Vector3(cos(a)*.37,1.03,sin(a)*.37)
				_seg(mound,"horn",v,v+Vector3(0,.28,0),.16,gold)
			_part(mound,"orb",Vector3(0,1.10,-.36),Vector3(.14,.16,.12),red)

static func _wolf(r:Node3D)->void:
	var fur:=_surface(Color(.37,.39,.43),"fur");var mane:=_surface(Color(.22,.25,.31),"fur");var claws:=_mat(Color(.25,.22,.19),0.,0.,.88);var eye:=_mat(Color(.50,.11,.18),0.,.75,.60);var bone:=_mat(Color(.62,.57,.44),0.,0.,.81)
	_part(r,"orb",Vector3(0,.91,.04),Vector3(.65,.66,1.61),fur)
	_part(r,"orb",Vector3(0,1.03,-.57),Vector3(.81,.88,.89),mane)
	_seg(r,"wedge",Vector3(0,.95,-.65),Vector3(0,1.28,-1.01),.68,fur)
	for i in range(6):
		var z:float=-.58+i*.19
		_seg(r,"horn",Vector3(0,1.24,z),Vector3(0,1.47-.027*i,z+.12),.20,mane)
	var h:=_node(r,"BeastHead",Vector3(0,1.25,-.99))
	_part(h,"wedge",Vector3(0,.13,-.14),Vector3(.49,.45,.61),fur)
	_seg(h,"wedge",Vector3(0,.12,-.21),Vector3(0,-.06,-.79),.32,mane,.29)
	_part(h,"wedge",Vector3(0,-.12,-.59),Vector3(.28,.10,.38),fur)
	_part(h,"wedge",Vector3(0,-.04,-.80),Vector3(.19,.12,.11),claws)
	for side in [-1,1]:
		_seg(h,"horn",Vector3(side*.18,.27,-.03),Vector3(side*.30,.64,.08),.20,fur,.10)
		_seg(h,"horn",Vector3(side*.145,-.06,-.52),Vector3(side*.145,-.20,-.61),.055,bone)
		_seg(h,"wedge",Vector3(side*.10,.24,-.34),Vector3(side*.25,.15,-.39),.12,mane)
	_eyes(h,.145,-.382,.187,.065,eye)
	for i in range(4):
		var side:float=-1.0 if i%2==0 else 1.0;var front:bool=i<2
		var l:=_node(r,"BeastLeg%d"%i,Vector3(side*.255,.90,-.60 if front else .57))
		_seg(l,"orb",Vector3.ZERO,Vector3(0,-.43,.11 if front else .23),.31,fur)
		_seg(l,"wedge",Vector3(0,-.36,.11),Vector3(0,-.79,-.05),.15,mane)
		_part(l,"wedge",Vector3(0,-.78,-.13),Vector3(.24,.18,.35),fur)
		for j in range(3):_seg(l,"horn",Vector3(-.08+j*.08,-.79,-.25),Vector3(-.08+j*.08,-.84,-.34),.050,claws)
	var tail:=_node(r,"BeastTail",Vector3(0,.91,.76))
	_seg(tail,"wedge",Vector3.ZERO,Vector3(0,.10,.81),.33,mane)
	_seg(tail,"horn",Vector3(0,.07,.6),Vector3(0,-.21,1.04),.28,fur)

static func _spider(r:Node3D)->void:
	var carapace:=_mat(Color(.12,.062,.115),.25,0,.38);var plates:=_mat(Color(.24,.105,.21),.20,0,.48);var joint:=_mat(Color(.065,.045,.055),.1);var eye:=_mat(Color(1,.09,.14),0,1.8)
	_part(r,"orb",Vector3(0,.78,.65),Vector3(1.6,1.33,1.8),carapace)
	_part(r,"orb",Vector3(0,.66,-.36),Vector3(.95,.80,1.0),plates)
	for i in range(5):
		_part(r,"orb",Vector3(0,1.31-.055*absf(i-2),.05+i*.23),Vector3(.38,.15,.15),plates)
	for i in range(8):
		var side:float=-1.0 if i%2==0 else 1.0
		var j:float=floori(i/2.0)
		var l:=_node(r,"BeastLeg%d"%i,Vector3(side*.34,.68,-.62+j*.42))
		var knee:=Vector3(side*(.91+sin(j)*.23),.55,(j-1.5)*.22)
		var foot:=Vector3(side*(1.49+sin(j)*.30),-.62,(j-1.5)*.43)
		_seg(l,"tube",Vector3.ZERO,knee,.24,carapace)
		_part(l,"orb",knee,Vector3.ONE*.26,joint)
		_seg(l,"horn",knee,foot,.25,plates)
	for i in range(4):
		var x:=float(i-1.5)*.16
		_part(r,"orb",Vector3(x,.78+(.07 if i in [1,2] else 0),-.77),Vector3.ONE*.125,eye)
	for s in [-1,1]:
		_seg(r,"horn",Vector3(s*.26,.54,-.70),Vector3(s*.17,.15,-1.05),.22,plates)

static func _treant(r:Node3D)->void:
	var bark:=_surface(Color(.76,.67,.48),"bark");var wood:=_surface(Color(.86,.76,.55),"bark");var moss:=_surface(Color(.24,.40,.10),"moss");var leaf:=_surface(Color(.32,.45,.15),"moss");var eye:=_mat(Color(.57,.69,.18),0,.65,.85)
	_part(r,"bark",Vector3(0,1.12,0),Vector3(.83,1.58,.61),bark)
	for i in range(6):
		var a:=TAU*i/6.0
		_seg(r,"horn",Vector3(cos(a)*.40,.43,sin(a)*.31),Vector3(cos(a)*.70,.02,sin(a)*.57),.29,wood)
		_seg(r,"bark",Vector3(cos(a)*.41,.55,sin(a)*.28),Vector3(cos(a)*.36,1.87,sin(a)*.28),.12,wood)
	_part(r,"bark",Vector3(0,1.76,-.13),Vector3(.56,.66,.59),wood)
	_eyes(r,1.83,-.42,.13,.065,eye)
	for i in range(5):
		var x:=cos(float(i)*2.399)*.42
		var z:=sin(float(i)*2.399)*.34
		_seg(r,"horn",Vector3(x*.5,1.89,z*.5),Vector3(x,2.64+float(i%3)*.12,z),.24,bark)
		_seg(r,"horn",Vector3(x,2.15,z),Vector3(x*1.75,2.60+float(i%3)*.14,z*1.75),.125,bark)
		_part(r,"rock",Vector3(x*1.2,2.38+float(i%3)*.12,z*1.2),Vector3(.42,.22,.43),leaf if i%2==0 else moss)
	for s in [-1,1]:
		var arm:=_node(r,"BeastArm%d"%int(s>0),Vector3(s*.39,1.48,0))
		_seg(arm,"bark",Vector3.ZERO,Vector3(s*.53,-.43,.07),.35,bark)
		_seg(arm,"bark",Vector3(s*.53,-.43,.07),Vector3(s*.72,-.98,-.13),.28,wood)
		for k in range(3):
			_seg(arm,"horn",Vector3(s*.71,-.85,k*.09-.20),Vector3(s*.94,-1.18,k*.14-.32),.115,bark)
		_part(arm,"rock",Vector3(s*.51,-.16,.04),Vector3(.39,.23,.35),moss)
		var l:=_node(r,"BeastLeg%d"%int(s>0),Vector3(s*.26,.59,0))
		_seg(l,"bark",Vector3.ZERO,Vector3(s*.19,-.52,-.11),.34,bark)
		_part(l,"bark",Vector3(s*.16,-.52,-.19),Vector3(.43,.18,.57),wood)

static func _wing(p:Node3D,s:float,skin:Material,edge:Material)->void:
	var a:=Vector3.ZERO;var b:=Vector3(s*.63,.63,.03);var c:=Vector3(s*1.53,.30,.20);var d:=Vector3(s*1.02,-.41,.26);var e:=Vector3(s*.57,-.24,.16);var f:=Vector3(s*.10,-.57,.08)
	var mesh:=ArrayMesh.new();var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in [a,b,c,a,c,d,a,d,e,a,e,f]:st.add_vertex(v)
	st.generate_normals();mesh=st.commit()
	var mi:=MeshInstance3D.new();mi.mesh=mesh;mi.material_override=skin;p.add_child(mi)
	for v in [b,c,d,f]:_seg(p,"horn",a,v,.09,edge)
	_seg(p,"tube",b,c,.095,edge)

static func _biped(r:Node3D,id:String)->void:
	var garg:=id=="stone_gargoyle"
	var skin:=_surface(Color(.60,.64,.70),"stone") if garg else _surface(Color(.47,.31,.20),"fur")
	var detail:=_surface(Color(.72,.76,.81),"stone") if garg else _surface(Color(.58,.38,.21),"fur")
	var dark:=_surface(Color(.70,.63,.55),"iron")
	var horns:=_mat(Color(.52,.54,.56) if garg else Color(.66,.55,.37),.15,0,.61)
	var eye:=_mat(Color(.45,.62,.74) if garg else Color(.90,.12,.025),0,.65,.80)
	_part(r,"rock" if garg else "wedge",Vector3(0,1.20,0),Vector3(.78,.95,.61),skin)
	_part(r,"rock" if garg else "wedge",Vector3(0,1.61,-.06),Vector3(1.15,.85,.72),detail)
	if not garg:
		for row in range(3):
			_part(r,"rock",Vector3(0,1.52-row*.17,-.33),Vector3(.64-row*.07,.22,.13),dark)
		_part(r,"rock",Vector3(0,1.06,-.27),Vector3(.75,.18,.22),dark)
		_seg(r,"bark",Vector3(0,1.01,-.33),Vector3(0,.55,-.36),.39,dark,.16)
	_part(r,"orb",Vector3(0,.92,0),Vector3(.70,.53,.60),skin)
	var h:=_node(r,"BeastHead",Vector3(0,2.11,-.07))
	_part(h,"rock" if garg else "wedge",Vector3(0,.10,-.06),Vector3(.57,.62,.57),skin)
	_part(h,"rock",Vector3(0,-.08,-.38),Vector3(.49,.26,.50) if not garg else Vector3(.33,.25,.40),detail)
	_eyes(h,.137,-.33,.17,.063,eye)
	for s in [-1,1]:
		var a:=Vector3(s*.22,.29,.03)
		var b:=Vector3(s*.62,.39,.02)
		var c:=Vector3(s*.90,.62,-.07)
		if garg:b=Vector3(s*.29,.53,.05);c=Vector3(s*.25,.75,.04)
		_seg(h,"wedge",a,b,.25,horns)
		_seg(h,"horn",b,c,.25,horns)
		if not garg:_seg(h,"horn",c-Vector3(s*.07,.06,0),c+Vector3(s*.08,.32,-.03),.12,horns)
		_seg(h,"rock",Vector3(s*.08,.22,-.29),Vector3(s*.28,.17,-.28),.15,skin)
		if garg:_seg(h,"horn",Vector3(s*.10,-.07,-.46),Vector3(s*.10,-.22,-.45),.062,horns)
		var l:=_node(r,"BeastLeg%d"%int(s>0),Vector3(s*.24,.91,0))
		_seg(l,"orb",Vector3.ZERO,Vector3(s*.08,-.45,.06),.40,skin)
		_seg(l,"tube",Vector3(s*.08,-.40,.06),Vector3(s*.13,-.83,-.09),.25,detail)
		_part(l,"rock",Vector3(s*.13,-.83,-.21),Vector3(.37,.23,.53),dark)
		for j in range(3):_seg(l,"horn",Vector3(s*.13-.10+j*.10,-.82,-.39),Vector3(s*.13-.10+j*.10,-.89,-.50),.075,horns)
		var arm:=_node(r,"BeastArm%d"%int(s>0),Vector3(s*.48,1.70,0))
		_part(arm,"rock",Vector3(s*.10,-.06,0),Vector3(.51,.50,.49),detail if garg else dark)
		_seg(arm,"orb",Vector3(s*.13,-.07,0),Vector3(s*.20,-.48,-.03),.32,skin)
		_seg(arm,"tube",Vector3(s*.20,-.45,-.03),Vector3(s*.25,-.80,-.16),.28,detail)
		_part(arm,"rock",Vector3(s*.25,-.82,-.16),Vector3(.30,.31,.26),dark)
		if garg:
			for j in range(3):_seg(arm,"horn",Vector3(s*.25-.08+j*.08,-.88,-.18),Vector3(s*.25-.08+j*.08,-1.11,-.31),.08,horns)
		if not garg and s>0:
			_seg(arm,"tube",Vector3(.27,-1.12,-.18),Vector3(.27,-.30,-.18),.10,horns)
			_part(arm,"rock",Vector3(.27,-1.10,-.18),Vector3(.47,.53,.34),dark)
			for j in range(3):_seg(arm,"horn",Vector3(.27,-1.3+j*.19,-.29),Vector3(.27,-1.3+j*.19,-.48),.12,horns)
		elif garg:
			var wing:=_node(r,"BeastWing%d"%int(s>0),Vector3(s*.33,1.66,.30))
			var membrane:=_surface(Color(.42,.47,.53),"stone")
			# Both triangles remain visible from the front and rear.
			var both:StandardMaterial3D=membrane.duplicate();both.cull_mode=BaseMaterial3D.CULL_DISABLED
			_wing(wing,s,both,detail)

static func _tint_dragon(actor, id:String)->void:
	if id!="emerald_cave_wyvern":return
	# Keep the imported skin weights, wing joints and jaw bones intact for DragonFlight.
	for n in actor.visual.find_children("*","MeshInstance3D",true,false):
		var mi:MeshInstance3D=n
		if mi.mesh==null:continue
		for surf in range(mi.mesh.get_surface_count()):
			var material:Material=mi.get_active_material(surf)
			if material is StandardMaterial3D:
				var copy:StandardMaterial3D=material.duplicate()
				var lower:=str(material.resource_name).to_lower()
				if "claw" in lower or "horn" in lower or "teeth" in lower:continue
				copy.albedo_color=Color(.075,.32,.09,material.albedo_color.a)
				copy.emission_enabled=false
				copy.metallic=.13;copy.roughness=.70
				if "eye" in lower:copy.emission_enabled=true;copy.emission=Color(.49,1,.15);copy.emission_energy_multiplier=1.4
				mi.set_surface_override_material(surf,copy)
	actor.set_meta("emerald_wyvern_visual",true)

static func apply(actor,record:Dictionary)->bool:
	var id:String=str(record.get("id",""))
	# Stage-1 authored Blender pilot models must keep their skin and actual
	# exported idle/bounce/walk/run/attack/hit/death clips, not procedural stand-ins.
	if id in ["water_slime","golden_slime","giant_king_slime"] and str(record.get("model","")).contains("pilot_") and is_instance_valid(actor.visual) and actor.has_skeleton():
		var height:float=1.87 if id=="giant_king_slime" else 1.15
		actor.set_meta("visual_height",height*actor.visual.scale.y)
		actor.set_meta("pilot_blender_model",true)
		return true
	if id in ["emerald_cave_wyvern","three_headed_ember_hydra","black_onyx_dragon"]:
		if is_instance_valid(actor.visual):_tint_dragon(actor,id)
		return true
	if not id.ends_with("_slime") and id not in ["shadow_wolf","cave_spider_queen","moss_treant","stone_gargoyle","horned_minotaur"]:return false
	var r:=_rig(actor,record)
	if id.ends_with("_slime"):_slime(r,id)
	else:
		match id:
			"shadow_wolf":_wolf(r)
			"cave_spider_queen":_spider(r)
			"moss_treant":_treant(r)
			"stone_gargoyle","horned_minotaur":_biped(r,id)
	_batch(r,r,id)
	return true

static func animate(actor,dt:float,moving:bool,attacking:bool=false)->void:
	if not actor.has_meta("beast_id"):return
	var r:Node3D=actor.get_meta("beast_root",null)
	if not is_instance_valid(r):return
	var id:String=actor.get_meta("beast_id")
	var p:float=float(actor.get_meta("beast_phase",0.0))+dt*(7.5 if moving else 2.2)
	actor.set_meta("beast_phase",p)
	r.position.y=0
	if id.ends_with("_slime"):
		var m:Node3D=r.get_node_or_null("SlimeMound")
		if m:
			var hop:float=absf(sin(p*.5))
			m.position.y=hop*(.23 if moving else .028)
			m.scale=Vector3(1.06-hop*.15,.91+hop*.23,1.06-hop*.15)
		return
	for i in range(8):
		var l:Node3D=r.get_node_or_null("BeastLeg%d"%i)
		if l==null:continue
		var step:float=sin(p+(PI if i%2 else 0)+(PI if i>=2 and id=="shadow_wolf" else 0))
		l.rotation.x=step*(.40 if moving else .024)
		if id=="cave_spider_queen":l.rotation.z=step*(.095 if moving else .025)
	for i in range(2):
		var arm:Node3D=r.get_node_or_null("BeastArm%d"%i)
		if arm:arm.rotation.x=(-.82-absf(sin(p))*.60) if attacking else sin(p+i*PI)*(.32 if moving else .045)
		var w:Node3D=r.get_node_or_null("BeastWing%d"%i)
		if w:w.rotation.z=sin(p*.78)*(.23 if moving else .08)*(1 if i==1 else -1)
	var head:Node3D=r.get_node_or_null("BeastHead")
	if head:head.rotation.x=-.16 if attacking else sin(p*.45)*.055
	var tail:Node3D=r.get_node_or_null("BeastTail")
	if tail:tail.rotation.y=sin(p*.65)*.22
