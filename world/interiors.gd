extends Node3D
## Four enterable original pocket interiors, separate from the existing realm.
## No outdoor geometry or collision is changed. Local floors top at y=0.30m.
## Room visuals are batched by material; only nearby rooms are visible.
const FLOOR_Y:float=0.30
const ROOM_DEFS:Dictionary={
	"tavern":{"center":Vector3(8000,0,0),"size":Vector2(14,16),"title":"THE EMBERED FLAGON","exit_z":-5.5,"side":-1.0},
	"alchemist":{"center":Vector3(8045,0,0),"size":Vector2(12,14),"title":"THORNWICK ALCHEMIST","exit_z":-13.0,"side":1.0},
	"blacksmith":{"center":Vector3(8090,0,0),"size":Vector2(13,14),"title":"IRONBLOOD FORGE","exit_z":-24.0,"side":-1.0},
	"shrine":{"center":Vector3(8135,0,0),"size":Vector2(12,13),"title":"WATCHER'S REST","exit_z":-34.0,"side":1.0},
}
var rooms:Dictionary={}
var interaction_points:Dictionary={}
var materials:Dictionary={}
var mesh_cache:Dictionary={}
var current_kind:String=""
var flicker_lights:Array[OmniLight3D]=[]
var batches:Dictionary={}
var active_root:Node3D
var wall_body:StaticBody3D
var floor_body:StaticBody3D
var local_clock:float=0.0
var pin_id:int=0

func build() -> void:
	if not rooms.is_empty():return
	_init_materials()
	for kind in ["tavern","alchemist","blacksmith","shrine"]:
		_begin_room(kind)
		var dim:Vector2=ROOM_DEFS[kind].size
		if kind=="shrine":
			_make_shrine(dim)
		else:
			_room_shell(dim,kind)
			match kind:
				"tavern":_make_tavern(dim)
				"alchemist":_make_alchemist(dim)
				"blacksmith":_make_blacksmith(dim)
		_seal_room()
	set_active("")

func enter(kind:String) -> Vector3:
	if not ROOM_DEFS.has(kind):return Vector3.ZERO
	var d:Dictionary=ROOM_DEFS[kind]
	return d.center+Vector3(0,FLOOR_Y,d.size.y*0.5-2.2)

func exit_spawn(kind:String) -> Vector3:
	if not ROOM_DEFS.has(kind):return Vector3.ZERO
	var d:Dictionary=ROOM_DEFS[kind]
	var z:float=d.exit_z
	# Align the interaction pins to the widened plaza frontage, not its center.
	var plaza:float=(1.0-smoothstep(2.0,9.0,z))*(1.0-smoothstep(29.0,38.0,-z))
	return Vector3(sin(z*0.065)*1.6+d.side*(2.2+5.4*plaza),FLOOR_Y+sin(z*0.06)*0.28,z)

func exit_trigger(kind:String,p:Vector3) -> bool:
	if not ROOM_DEFS.has(kind):return false
	var d:Dictionary=ROOM_DEFS[kind]
	var q:Vector3=p-d.center
	return absf(q.x)<1.06 and q.z>d.size.y*0.5-0.95 and q.z<d.size.y*0.5+0.5

func room_at(p:Vector3)->String:
	for kind in ROOM_DEFS:
		var d:Dictionary=ROOM_DEFS[kind]
		var q:Vector3=p-d.center
		if absf(q.x)<=d.size.x*0.5+0.5 and absf(q.z)<=d.size.y*0.5+0.7:return kind
	return ""

func legal_position(p:Vector3) -> bool:
	var kind:=room_at(p)
	if kind.is_empty():return false
	if not current_kind.is_empty() and current_kind!=kind:return false
	var d:Dictionary=ROOM_DEFS[kind]
	var q:Vector3=p-d.center
	# Walls and furniture share physical mask 1; bounds keep a small exterior buffer
	# around the open doorway, while real collision prevents walking through walls.
	return absf(q.x)<d.size.x*0.5-0.10 and q.z>-d.size.y*0.5+0.10 and q.z<d.size.y*0.5+0.45

func floor_height(_p:Vector3)->float:
	return FLOOR_Y

func set_active(kind:String)->void:
	current_kind=kind if rooms.has(kind) else ""
	for key in rooms:
		var n:Node3D=rooms[key]
		n.visible=(key==current_kind)
		for body in n.find_children("*","StaticBody3D",true,false):
			var layer:int=body.get_meta("original_layer",body.collision_layer)
			body.set_meta("original_layer",layer)
			body.collision_layer=layer if key==current_kind else 0
	for l in flicker_lights:
		if is_instance_valid(l):l.visible=(l.get_meta("kind","")==current_kind)
	set_process(not current_kind.is_empty())

func interaction_pins(kind:String)->Array:
	if not interaction_points.has(kind):return []
	return interaction_points[kind].duplicate(true)

func outdoor_doors()->Array:
	var result:Array=[]
	for kind in ROOM_DEFS:
		result.append({"kind":kind,"position":exit_spawn(kind),"title":ROOM_DEFS[kind].title})
	return result

func _process(delta:float)->void:
	local_clock+=delta
	for l in flicker_lights:
		if l.visible:
			var base:float=l.get_meta("energy",1.1)
			var phase:float=l.get_meta("phase",0.0)
			l.light_energy=base*(0.94+0.035*sin(local_clock*7.4+phase)+0.025*sin(local_clock*13.3-phase))

func _material(name:String,tex:String,color:Color,rough:float=0.9,metal:float=0.0)->StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.resource_name="Interior "+name
	m.albedo_color=color
	m.roughness=rough
	m.metallic=metal
	m.metallic_specular=0.28
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if not tex.is_empty() and ResourceLoader.exists(tex):
		m.albedo_texture=load(tex)
	materials[name]=m
	return m

func _emissive(name:String,color:Color,energy:float)->StandardMaterial3D:
	var m:=_material(name,"",color,0.6)
	m.emission_enabled=true
	m.emission=color
	m.emission_energy_multiplier=energy
	return m

func _apply_pbr(name:String,texture_root:String,tint:Color,normal_strength:float)->void:
	var m:StandardMaterial3D=materials[name]
	m.albedo_texture=load("res://assets/pbr/"+texture_root+"_diff.jpg")
	m.albedo_color=tint
	m.normal_enabled=true
	m.normal_texture=load("res://assets/pbr/"+texture_root+"_nor_gl.jpg")
	m.normal_scale=normal_strength
	m.roughness_texture=load("res://assets/pbr/"+texture_root+"_rough.jpg")
	m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.roughness=0.95

func _init_materials()->void:
	_material("stone","res://assets/world/cathedral_AshMasonry.png",Color(0.83,0.75,0.63),0.9)
	_material("carved","res://assets/world/gatehouse_CutLimestone.png",Color(0.90,0.73,0.51),0.91)
	_material("plaster","res://assets/world/house_Plaster.png",Color(0.80,0.73,0.55),0.94)
	_material("floor","res://assets/world/bridge_Cobble.png",Color(0.76,0.71,0.64),0.81)
	_material("oak","res://assets/world/house_Oak.png",Color(0.91,0.77,0.58),0.92)
	_material("darkwood","res://assets/world/house_Oak.png",Color(0.49,0.39,0.31),0.96)
	_material("iron","res://assets/world/house_Iron.png",Color(0.54,0.57,0.64),0.56,0.52)
	_material("copper","res://assets/world/potion_shop_Copper.png",Color(0.92,0.63,0.29),0.66,0.38)
	_material("soot","res://assets/world/cliff_CliffRock.png",Color(0.24,0.21,0.18),0.98)
	_material("leather","",Color(0.29,0.12,0.073),0.96)
	_material("cloth","res://assets/world/tower_Cloth.png",Color(0.63,0.38,0.32),0.98)
	_material("rugred","",Color(0.36,0.075,0.073),0.99)
	_material("rugborder","",Color(0.61,0.35,0.13),0.96)
	var woven:=_material("woven_runner","res://assets/world/tavern_woven_runner_v109.jpg",Color(.84,.82,.79),.99)
	woven.metallic_specular=.09;woven.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_material("parchment","",Color(0.75,0.62,0.34),0.91)
	_material("bookgreen","",Color(0.15,0.34,0.18),0.96)
	_material("bookviolet","",Color(0.32,0.14,0.40),0.96)
	_material("herb","",Color(0.29,0.43,0.16),0.98)
	_material("wax","",Color(0.86,0.66,0.37),0.88)
	_material("silver","",Color(0.49,0.56,0.62),0.39,0.64)
	_material("gold","",Color(0.53,0.34,0.12),0.66,0.35)
	_emissive("amber",Color(1.0,0.48,0.11),1.6)
	_emissive("ember",Color(0.85,0.10,0.025),1.9)
	_emissive("green",Color(0.08,0.70,0.35),1.1)
	_emissive("violet",Color(0.47,0.13,0.90),0.7)
	_emissive("azure",Color(0.13,0.44,0.92),0.65)
	_emissive("rose",Color(0.76,0.09,0.23),0.75)
	_emissive("aqua",Color(0.12,0.71,0.78),0.65)
	# Shelf potions retain their six colors, but now have separately
	# visible liquid and clear handblown glass. Original magical lights
	# and cauldron materials are deliberately not changed.
	var liquid_colors:Dictionary={
		"green":Color(.052,.20,.075),"violet":Color(.125,.053,.24),
		"azure":Color(.035,.137,.265),"rose":Color(.26,.031,.021),
		"aqua":Color(.045,.24,.20),"amber":Color(.26,.115,.025)}
	for key in liquid_colors:
		var liquid:=_material("potion_liquid_"+str(key),"",liquid_colors[key],.24)
		liquid.metallic_specular=.42;liquid.emission_enabled=true
		liquid.emission=liquid_colors[key];liquid.emission_energy_multiplier=.045
	var bottle_glass:=_material("potion_clear_glass","",Color(.49,.60,.64,.30),.14)
	bottle_glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	bottle_glass.cull_mode=BaseMaterial3D.CULL_BACK
	bottle_glass.metallic_specular=.60
	# Actual weathered CC0 texture maps with local tangent-space bumps, not flat
	# painted cartoon grids. Keep the original material groups / collision.
	_apply_pbr("stone","castle_brick_01",Color(.79,.75,.69),.82)
	_apply_pbr("carved","castle_brick_01",Color(.83,.76,.65),.62)
	_apply_pbr("floor","cobblestone_floor_04",Color(.82,.76,.66),.76)
	_apply_pbr("oak","wood_planks_dirt",Color(.80,.66,.50),.62)
	_apply_pbr("darkwood","wood_planks_dirt",Color(.49,.39,.32),.46)
	var glass:=_material("leadedglass","res://assets/world/gothic_leaded_glass_v22.png",Color(.78,.63,.43),.39)
	glass.emission_enabled=true
	glass.emission_texture=glass.albedo_texture
	glass.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
	glass.emission=Color(.95,.58,.25)
	glass.emission_energy_multiplier=.42
	_material("darkale","",Color(.13,.055,.016),.34)
	_emissive("candlecore",Color(1.0,.62,.21),1.35)
	# Animated tongues of flame, designed for compatibility renderer. No screen sampling.
	var flame_shader:=Shader.new()
	flame_shader.code="""shader_type spatial;
render_mode unshaded,cull_disabled;
void vertex(){
 float v=VERTEX.y;
 VERTEX.x+=sin(TIME*5.5+VERTEX.z*8.0+v*4.0)*v*0.12;
 VERTEX.z+=cos(TIME*4.7+VERTEX.x*7.0+v*5.0)*v*0.10;
}
void fragment(){
 float r=0.66+0.34*sin(TIME*7.0+UV.y*11.0+UV.x*8.7);
 vec3 col=mix(vec3(1.0,0.25,0.015),vec3(1.0,0.81,0.24),smoothstep(0.25,0.88,UV.y));
 ALBEDO=col*r;
 EMISSION=col*1.6;
}
"""
	var flame_material:=ShaderMaterial.new()
	flame_material.shader=flame_shader
	materials["fire"]=flame_material

func _boxmesh(dim:Vector3)->ArrayMesh:
	var key:=str(dim)
	if mesh_cache.has(key):return mesh_cache[key]
	var bx:=BoxMesh.new()
	bx.size=dim
	var arrays:=bx.surface_get_arrays(0)
	# Metre-scaled baked UVs; rectangular stones and timbers don't stretch.
	var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var norms:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
	var uvs:=PackedVector2Array()
	uvs.resize(verts.size())
	for i in range(verts.size()):
		var v:Vector3=verts[i]
		var n:Vector3=norms[i]
		if absf(n.x)>0.5:uvs[i]=Vector2(v.z,v.y)*0.56
		elif absf(n.y)>0.5:uvs[i]=Vector2(v.x,v.z)*0.56
		else:uvs[i]=Vector2(v.x,v.y)*0.56
	arrays[Mesh.ARRAY_TEX_UV]=uvs
	var result:=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh_cache[key]=result
	return result

func _visual(mesh:Mesh,p:Vector3,mat:String,rotation:Vector3=Vector3.ZERO,scale:Vector3=Vector3.ONE)->void:
	if not batches.has(mat):
		var tool:=SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		batches[mat]=tool
	var transform:=Transform3D(Basis.from_euler(rotation).scaled(scale),p)
	var bat:SurfaceTool=batches[mat]
	for s in range(mesh.get_surface_count()):
		bat.append_from(mesh,s,transform)

func _collision_box(p:Vector3,dim:Vector3,on_floor:bool=false,rotation:Vector3=Vector3.ZERO)->void:
	var c:=CollisionShape3D.new()
	var bs:=BoxShape3D.new()
	bs.size=dim
	c.shape=bs
	var body:=floor_body if on_floor else wall_body
	body.add_child(c)
	c.position=p
	c.rotation=rotation

func _box(p:Vector3,dim:Vector3,mat:String,collide:bool=false,rotation:Vector3=Vector3.ZERO)->void:
	_visual(_boxmesh(dim),p,mat,rotation)
	if collide:_collision_box(p,dim,false,rotation)

func _cylinder(p:Vector3,top:float,bottom:float,height:float,mat:String,rotation:Vector3=Vector3.ZERO,segments:int=10)->void:
	var key:="cylinder:"+str(Vector4(top,bottom,height,float(segments)))
	var mesh:CylinderMesh
	if mesh_cache.has(key):mesh=mesh_cache[key]
	else:
		mesh=CylinderMesh.new()
		mesh.top_radius=top
		mesh.bottom_radius=bottom
		mesh.height=height
		mesh.radial_segments=segments
		mesh.rings=1
		mesh_cache[key]=mesh
	_visual(mesh,p,mat,rotation)

func _sphere(p:Vector3,radius:float,mat:String,scale:Vector3=Vector3.ONE)->void:
	var key:="sphere:"+str(radius)
	var mesh:SphereMesh
	if mesh_cache.has(key):mesh=mesh_cache[key]
	else:
		mesh=SphereMesh.new()
		mesh.radius=radius
		mesh.height=radius*2
		mesh.radial_segments=10
		mesh.rings=5
		mesh_cache[key]=mesh
	_visual(mesh,p,mat,Vector3.ZERO,scale)

func _beam(a:Vector3,b:Vector3,width:float,mat:String,depth:float=-1.0,collide:bool=false)->void:
	var d:=b-a
	var mesh:=_boxmesh(Vector3(width,d.length(),width if depth<0.0 else depth))
	var direction:=d.normalized()
	# Local Y is on the beam's length; pivot at segment midpoint.
	var x_axis:=Vector3.RIGHT
	if absf(direction.dot(x_axis))>0.96:x_axis=Vector3.FORWARD
	var z_axis:=x_axis.cross(direction).normalized()
	x_axis=direction.cross(z_axis).normalized()
	var basis:=Basis(x_axis,direction,z_axis)
	var bat:SurfaceTool
	if not batches.has(mat):
		bat=SurfaceTool.new();bat.begin(Mesh.PRIMITIVE_TRIANGLES);batches[mat]=bat
	else:bat=batches[mat]
	bat.append_from(mesh,0,Transform3D(basis,(a+b)*0.5))
	if collide:
		var c:=CollisionShape3D.new()
		var bs:=BoxShape3D.new()
		bs.size=Vector3(width,d.length(),width if depth<0 else depth)
		c.shape=bs
		wall_body.add_child(c)
		c.transform=Transform3D(basis,(a+b)*0.5)

func _lathe(p:Vector3,profile:Array,mat:String,segments:int=12)->void:
	# sculpted silhouettes for cauldrons and casks; smooth normals, UV wrap.
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(profile.size()-1):
		var a:Vector2=profile[i]
		var b:Vector2=profile[i+1]
		for j in range(segments):
			var u:float=float(j)/float(segments)
			var v:float=float(j+1)/float(segments)
			var vs:Array[Vector3]=[
				Vector3(cos(u*TAU)*a.x,a.y,sin(u*TAU)*a.x),
				Vector3(cos(v*TAU)*a.x,a.y,sin(v*TAU)*a.x),
				Vector3(cos(v*TAU)*b.x,b.y,sin(v*TAU)*b.x),
				Vector3(cos(u*TAU)*b.x,b.y,sin(u*TAU)*b.x)]
			var uv:Array[Vector2]=[Vector2(u,a.y),Vector2(v,a.y),Vector2(v,b.y),Vector2(u,b.y)]
			for k in [0,2,1,0,3,2]:
				st.set_uv(uv[k])
				st.add_vertex(vs[k])
	st.set_smooth_group(0)
	st.generate_normals()
	st.index()
	_visual(st.commit(),p,mat)

func _room_light(p:Vector3,color:Color,energy:float,reach:float,flicker:bool=false)->void:
	var l:=OmniLight3D.new()
	l.light_color=color
	l.light_energy=energy
	l.omni_range=reach
	l.omni_attenuation=1.2
	l.shadow_enabled=false
	active_root.add_child(l)
	l.position=p
	if flicker:
		l.set_meta("energy",energy)
		l.set_meta("kind",active_root.get_meta("kind",""))
		l.set_meta("phase",p.x*2.8+p.z)
		flicker_lights.append(l)

func _text(p:Vector3,text:String,size:float=0.0040,yaw:float=0.0)->void:
	var label:=Label3D.new()
	label.text=text
	label.font_size=36
	label.pixel_size=size
	label.outline_size=7
	label.modulate=Color(1.0,0.79,0.40)
	label.outline_modulate=Color(0.06,0.02,0.01)
	active_root.add_child(label)
	label.position=p
	label.rotation.y=yaw

func _pin(id:String,title:String,p:Vector3,radius:float=1.7)->void:
	var kind:String=active_root.get_meta("kind","")
	interaction_points[kind].append({"id":id,"title":title,"position":active_root.position+p,"radius":radius,"kind":kind})

func _begin_room(kind:String)->void:
	active_root=Node3D.new()
	active_root.name="Pocket_"+kind
	active_root.set_meta("kind",kind)
	add_child(active_root)
	active_root.position=ROOM_DEFS[kind].center
	rooms[kind]=active_root
	interaction_points[kind]=[]
	batches={}
	wall_body=StaticBody3D.new()
	wall_body.name="RoomWallsAndFurniture"
	wall_body.collision_layer=3
	wall_body.collision_mask=0
	active_root.add_child(wall_body)
	floor_body=StaticBody3D.new()
	floor_body.name="RoomFloor"
	floor_body.collision_layer=7
	floor_body.collision_mask=0
	active_root.add_child(floor_body)

func _seal_room()->void:
	for k in batches:
		var st:SurfaceTool=batches[k]
		var inst:=MeshInstance3D.new()
		inst.name="Batched_"+k
		if materials[k] is StandardMaterial3D and materials[k].normal_enabled:st.generate_tangents()
		inst.mesh=st.commit()
		inst.material_override=materials[k]
		inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		active_root.add_child(inst)
	batches.clear()
	active_root=null

func _floor(dim:Vector2,mat:String="floor")->void:
	var pos:=Vector3(0,FLOOR_Y-0.15,0)
	var size:=Vector3(dim.x+0.15,0.3,dim.y+0.15)
	_box(pos,size,mat)
	_collision_box(pos,size,true)

func _room_shell(dim:Vector2,kind:String)->void:
	_floor(dim)
	var half_x:float=dim.x*0.5
	var half_z:float=dim.y*0.5
	var hi:float=4.70
	var room_h:float=hi-FLOOR_Y
	var wall_mat:String="stone" if kind=="blacksmith" else "plaster"
	# Actual solid side/back walls, front wall split around an open 2.4m doorway.
	for side in [-1.0,1.0]:
		_box(Vector3(side*half_x,FLOOR_Y+room_h*0.5,0),Vector3(0.38,room_h,dim.y+0.4),wall_mat,true)
		_box(Vector3(side*half_x,FLOOR_Y+0.64,0),Vector3(0.42,1.28,dim.y+0.35),"stone")
		_box(Vector3(side*half_x,FLOOR_Y+1.35,0),Vector3(0.49,0.14,dim.y+0.3),"oak")
		var front_width:float=half_x-1.2
		var front_x:float=side*(1.2+front_width/2.0)
		_box(Vector3(front_x,FLOOR_Y+room_h*0.5,half_z),Vector3(front_width,room_h,0.38),wall_mat,true)
		_box(Vector3(front_x,FLOOR_Y+0.63,half_z),Vector3(front_width,1.26,0.44),"stone")
	_box(Vector3(0,FLOOR_Y+room_h*0.5,-half_z),Vector3(dim.x,room_h,0.38),wall_mat,true)
	_box(Vector3(0,FLOOR_Y+0.64,-half_z+0.015),Vector3(dim.x-0.3,1.28,0.43),"stone")
	_box(Vector3(0,FLOOR_Y+1.35,-half_z+0.04),Vector3(dim.x-0.3,0.14,0.47),"oak")
	# Door lintel and carved ribs, no actual solid geometry closing the entrance.
	_box(Vector3(0,3.99,half_z),Vector3(2.4,1.42,0.38),"stone",true)
	for side in [-1.0,1.0]:
		_box(Vector3(side*1.32,1.84,half_z-0.04),Vector3(0.27,3.10,0.48),"carved")
		_box(Vector3(side*1.32,0.51,half_z-0.08),Vector3(0.42,0.42,0.59),"carved")
		_beam(Vector3(side*1.32,2.9,half_z-0.24),Vector3(0,3.56,half_z-0.24),0.18,"carved",0.22)
	_text(Vector3(0,3.78,half_z-0.24),"EXIT TO THORNWICK",0.0032,PI)
	# Warm timber ceiling and rafters, physically closed for camera collisions.
	_box(Vector3(0,4.88,0),Vector3(dim.x+0.55,0.36,dim.y+0.55),"darkwood",true)
	for i in range(6):
		var z:float=-half_z+0.85+float(i)*(dim.y-1.7)/5.0
		_box(Vector3(0,4.58,z),Vector3(dim.x-0.12,0.28,0.33),"oak")
		for side in [-1.0,1.0]:
			_box(Vector3(side*(half_x-0.26),2.92,z),Vector3(0.27,3.25,0.29),"oak")
			_beam(Vector3(side*(half_x-0.28),3.22,z),Vector3(side*(half_x-1.4),4.47,z),0.22,"oak")
	# Interior-facing roof sconces and coloured glass insets.
	for side in [-1.0,1.0]:
		for z in [-half_z+3.0,half_z-3.0]:
			_box(Vector3(side*(half_x-0.27),2.79,z),Vector3(0.12,1.56,1.10),"carved")
			var pane:=BoxMesh.new();pane.size=Vector3(0.88,1.33,.08)
			_visual(pane,Vector3(side*(half_x-0.34),2.84,z),"leadedglass",Vector3(0,PI*.5,0))
			# Recessed stone sill and mullions physically inside the leaded arch.
			_box(Vector3(side*(half_x-.41),2.12,z),Vector3(.27,.13,1.05),"carved")
			_box(Vector3(side*(half_x-0.41),2.84,z),Vector3(0.045,1.37,0.06),"iron")
			_box(Vector3(side*(half_x-0.41),2.84,z),Vector3(0.045,0.06,0.90),"iron")
			_candle_sconce(Vector3(side*(half_x-0.50),2.35,z+1.1))
	_room_light(Vector3(0,3.7,1.0),Color(1.0,0.62,0.25),1.32,maxf(dim.x,dim.y)*0.72)
	_room_light(Vector3(0,4.0,-half_z+1.8),Color(0.56,0.34,0.18),0.48,6.2)
	_label_sign(Vector3(-3.6 if kind=="blacksmith" else 0.0,3.75,-half_z+0.25),ROOM_DEFS[active_root.get_meta("kind","")].title)

func _label_sign(p:Vector3,title:String)->void:
	_box(p,Vector3(3.7,0.46,0.15),"darkwood")
	_box(p+Vector3(0,0.25,0.02),Vector3(3.86,0.05,0.16),"gold")
	_box(p-Vector3(0,0.25,-0.02),Vector3(3.86,0.05,0.16),"gold")
	_text(p+Vector3(0,0,0.10),title,0.0060)

func _candle_sconce(p:Vector3)->void:
	_box(p-Vector3(0,0.08,0),Vector3(0.29,0.12,0.29),"iron")
	_lathe(p,[Vector2(.082,-.01),Vector2(.081,.17),Vector2(.075,.201),Vector2(.052,.194),Vector2(.018,.18)],"wax",18)
	for k in range(3):
		var theta:=float(k)*2.13
		_sphere(p+Vector3(cos(theta)*.068,.10+.024*k,sin(theta)*.068),.018,"wax",Vector3(.8,2.2,.8))
	_cylinder(p+Vector3(0,.205,0),.008,.009,.038,"soot",Vector3.ZERO,8)
	_sphere(p+Vector3(.007,.253,0),.041,"candlecore",Vector3(.55,1.7,.55))
	# Only explicit pooled lamps, no point lights per candle.

func _lantern(p:Vector3)->void:
	_cylinder(p,0.14,0.15,0.38,"amber")
	_cylinder(p+Vector3(0,0.25,0),0.07,0.22,0.14,"iron")
	_cylinder(p-Vector3(0,0.24,0),0.21,0.14,0.12,"iron")
	for xx in [-0.12,0.12]:
		for zz in [-0.12,0.12]:_box(p+Vector3(xx,0,zz),Vector3(0.025,0.44,0.025),"iron")
	_beam(p+Vector3(0,0.31,0),p+Vector3(0,0.67,0),0.035,"iron")

func _rug(p:Vector3,dim:Vector2)->void:
	# Real low-profile UV-mapped woven textile, not shiny raised border
	# blocks. Preserve the exact walkable floor and previous runner bounds;
	# maximum visible relief is only 22mm, no collision added.
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx:int=4;var nz:int=16
	for iz in range(nz):
		for ix in range(nx):
			var ax:float=float(ix)/nx;var bx:float=float(ix+1)/nx
			var az:float=float(iz)/nz;var bz:float=float(iz+1)/nz
			for uv in [Vector2(ax,az),Vector2(bx,az),Vector2(bx,bz),Vector2(ax,az),Vector2(bx,bz),Vector2(ax,bz)]:
				var edge:float=maxf(absf(uv.x-.5)*2.,absf(uv.y-.5)*2.)
				var waviness:float=sin(uv.y*101.4)*.0035*pow(edge,6.)
				var h:float=.014+.003*sin(uv.x*7.1+uv.y*11.2)+.002*cos(uv.y*31.8)
				st.set_uv(uv);st.add_vertex(Vector3((uv.x-.5)*dim.x+waviness,FLOOR_Y+h,(uv.y-.5)*dim.y))
	st.generate_normals();st.index()
	_visual(st.commit(),Vector3(p.x,0.,p.z),"woven_runner")

func _bench(p:Vector3,length:float)->void:
	_box(p+Vector3(0,0.55,0),Vector3(length,0.12,0.46),"oak",true)
	for side in [-1.0,1.0]:
		_box(p+Vector3(side*(length*0.38),0.275,0),Vector3(0.15,0.55,0.37),"darkwood")
	_box(p+Vector3(0,0.25,0),Vector3(length*0.78,0.09,0.11),"oak")

func _stool(p:Vector3)->void:
	_cylinder(p+Vector3(0,0.59,0),0.31,0.33,0.14,"oak",Vector3.ZERO,12)
	for i in range(3):
		var a:float=float(i)*TAU/3.0
		_beam(p+Vector3(cos(a)*0.19,0.02,sin(a)*0.19),p+Vector3(cos(a)*0.15,0.57,sin(a)*0.15),0.085,"darkwood")
	_collision_box(p+Vector3(0,0.31,0),Vector3(0.47,0.62,0.47))

func _table(p:Vector3,large:bool=false)->void:
	var dim:=Vector2(2.06,1.23) if large else Vector2(1.55,1.12)
	_box(p+Vector3(0,0.98,0),Vector3(dim.x,0.15,dim.y),"oak",true)
	for side in [-1.0,1.0]:
		for front in [-1.0,1.0]:
			_box(p+Vector3(side*(dim.x/2-0.21),0.49,front*(dim.y/2-0.18)),Vector3(0.14,0.94,0.14),"darkwood")
	for side in [-1.0,1.0]:
		_box(p+Vector3(0,0.82,side*(dim.y/2-0.045)),Vector3(dim.x-0.18,0.16,0.11),"oak")
	_collision_box(p+Vector3(0,0.50,0),Vector3(dim.x-0.1,1.0,dim.y-0.12))
	_candle_sconce(p+Vector3(-0.25,1.1,0.1))

func _cask(p:Vector3,r:float=0.42,h:float=1.0,collide:bool=false)->void:
	_lathe(p,[Vector2(r*0.82,0),Vector2(r*0.91,h*0.11),Vector2(r,h*0.44),Vector2(r*0.98,h*0.63),Vector2(r*0.82,h)],"oak",12)
	_cylinder(p+Vector3(0,h-0.035,0),r*0.81,r*0.81,0.09,"darkwood",Vector3.ZERO,12)
	for q in [0.15,0.48,0.86]:
		var radius:float=r*(0.93 if q!=0.48 else 1.018)
		_lathe(p,[Vector2(radius,h*q),Vector2(radius,h*q+0.046)],"iron",12)
	if collide:_collision_box(p+Vector3(0,h*0.5,0),Vector3(r*1.65,h,r*1.65))

func _bottle(p:Vector3,mat:String,scale:float=1.0)->void:
	if materials.has("potion_liquid_"+mat):
		# Same height, footprint and original cork; rounded glass heel,
		# shoulder and neck lip preserve the compact mobile bottle.
		var s:float=scale
		_lathe(p,[Vector2(.085*s,0),Vector2(.107*s,.025*s),Vector2(.12*s,.085*s),Vector2(.119*s,.20*s),Vector2(.105*s,.255*s),Vector2(.047*s,.33*s),Vector2(.047*s,.405*s),Vector2(.054*s,.43*s)],"potion_clear_glass",10)
		var fill:float=(.215+.014*sin(p.x*8.1+p.z*3.7))*s
		_lathe(p,[Vector2(.077*s,.025*s),Vector2(.10*s,.075*s),Vector2(.104*s,.15*s),Vector2(.100*s,fill-.008*s),Vector2(.097*s,fill),Vector2(.001*s,fill)],"potion_liquid_"+mat,10)
	else:
		_lathe(p,[Vector2(0.085*scale,0),Vector2(0.12*scale,0.07*scale),Vector2(0.12*scale,0.23*scale),Vector2(0.047*scale,0.33*scale),Vector2(0.047*scale,0.43*scale)],mat,9)
	_cylinder(p+Vector3(0,0.455*scale,0),0.055*scale,0.054*scale,0.08*scale,"oak",Vector3.ZERO,8)

func _mug(p:Vector3,variant:int=0)->void:
	# Hollow turned tankard: real rolled lip, inner wall, liquid plane and
	# continuous metal handle instead of a solid cylinder and three cubes.
	var r:float=.096+float(variant%3)*.009
	var h:float=.205+float(variant%4)*.014
	_lathe(p,[Vector2(.0,.0),Vector2(r*.88,0),Vector2(r,.016),Vector2(r*1.04,.035),Vector2(r*1.08,h*.80),Vector2(r*1.12,h-.015),Vector2(r*1.13,h),Vector2(r*.94,h),Vector2(r*.92,h-.05),Vector2(r*.84,.033),Vector2(.0,.033)],"copper" if variant%3!=2 else "darkwood",18)
	_lathe(p,[Vector2(r*1.14,h-.018),Vector2(r*1.145,h+.002),Vector2(r*.94,h+.002)],"iron",18)
	_lathe(p,[Vector2(r*1.02,.019),Vector2(r*1.04,.039)],"iron",18)
	_cylinder(p+Vector3(0,h-.056,0),r*.89,r*.89,.004,"darkale",Vector3.ZERO,18)
	# Bent round bar handle with fixed local placement; batched as before.
	var ring:=TorusMesh.new();ring.inner_radius=.061;ring.outer_radius=.083;ring.rings=16;ring.ring_segments=8
	_visual(ring,p+Vector3(r*1.12,h*.53,0),"copper",Vector3(PI*.5,0,0),Vector3(.78,1.,1.05))

func _book(p:Vector3,mat:String="bookviolet")->void:
	_box(p,Vector3(0.29,0.12,0.36),mat)
	_box(p+Vector3(0,0.016,0.017),Vector3(0.265,0.068,0.328),"parchment")
	_box(p+Vector3(-0.13,0,0.015),Vector3(0.035,0.125,0.355),mat)

func _shelf(p:Vector3,width:float,height:float,goods:String)->void:
	var depth:float=0.48
	_box(p+Vector3(0,height*0.5,-0.18),Vector3(width, height,0.13),"darkwood",true)
	for side in [-1.0,1.0]:
		_box(p+Vector3(side*width/2,height*0.5,0),Vector3(0.13,height,depth),"oak")
	var potions:=["green","aqua","rose","violet","amber","azure"]
	for row in range(4):
		var yy:float=0.19+float(row)*(height-0.38)/3.0
		_box(p+Vector3(0,yy,0),Vector3(width,0.10,depth),"oak")
		if row<3:
			for j in range(int(width/0.34)):
				var x:float=-width*0.5+0.24+float(j)*0.34
				if goods=="potions":
					_bottle(p+Vector3(x,yy+0.07,0.06),potions[(j+row)%potions.size()],0.74+0.08*sin(float(j+row)*1.93))
				elif goods=="books":
					_book(p+Vector3(x,yy+0.13,0.04),"bookgreen" if j%2==0 else "bookviolet")
				elif goods=="ale":
					if (j+row*5)%7==0:
						_bottle(p+Vector3(x,yy+.055,.04),"copper",.78)
					elif (j+row*2)%9!=0:
						_mug(p+Vector3(x,yy+.055,.05),j+row*3)
				else:
					_box(p+Vector3(x,yy+0.11,0.04),Vector3(0.27,0.11,0.24),"silver")

func _hearth(p:Vector3,forge:bool=false)->void:
	var w:float=2.65 if forge else 2.20
	var depth:float=0.96 if forge else 0.72
	_box(p+Vector3(0,0.23,0),Vector3(w,0.45,depth+0.35),"carved",true)
	_box(p+Vector3(0,1.12,-depth*0.40),Vector3(w*0.79,1.82,0.24),"soot")
	for side in [-1.0,1.0]:
		_box(p+Vector3(side*(w*0.43),1.17,0),Vector3(w*0.20,1.9,depth),"carved",true)
		_box(p+Vector3(side*w*0.43,0.54,0),Vector3(w*0.23,0.38,depth+0.08),"carved")
	_box(p+Vector3(0,2.14,0),Vector3(w,0.42,depth),"stone",true)
	_box(p+Vector3(0,2.41,0),Vector3(w*1.10,0.14,depth+0.20),"carved")
	_box(p+Vector3(0,3.28,-0.14),Vector3(w*0.64,1.64,depth*0.73),"stone")
	for i in range(7):
		var a:float=float(i)*PI/6.0
		var b:float=float(i+1)*PI/6.0
		_beam(p+Vector3(cos(a)*w*0.34,1.48+sin(a)*0.5,depth*0.49),p+Vector3(cos(b)*w*0.34,1.48+sin(b)*0.5,depth*0.49),0.19,"carved",0.18)
	for i in range(4):
		_cylinder(p+Vector3((float(i)-1.5)*0.25,0.50,0.06),0.075,0.09,0.67,"darkwood",Vector3(PI/2,0.2*float(i),0))
		_sphere(p+Vector3((float(i)-1.5)*0.22,0.52,0.14),0.12,"ember",Vector3.ONE)
	_fire(p+Vector3(0,0.53,0.12),0.80 if forge else 0.68)
	_room_light(p+Vector3(0,1.27,0.54),Color(1.0,0.24,0.055),2.55 if forge else 2.0,5.7,true)

func _fire(p:Vector3,size:float)->void:
	# Tiny stylized copper-orange flame clusters, no GPU particles.
	for i in range(5):
		var a:float=float(i)*TAU/5.0
		var q:=p+Vector3(cos(a)*size*0.22,0,sin(a)*size*0.22)
		var h:float=size*(0.72+0.34*sin(float(i)*2.47))
		# render unshaded animated geometry in its own material batch.
		_lathe(q,[Vector2(size*0.13,0),Vector2(size*0.15,h*0.28),Vector2(size*0.10,h*0.63),Vector2(0.012,h)],"fire",8)

func _cauldron(p:Vector3)->void:
	_lathe(p,[Vector2(0.42,0),Vector2(0.61,0.16),Vector2(0.69,0.43),Vector2(0.60,0.76),Vector2(0.56,0.87)],"iron",16)
	_lathe(p,[Vector2(0.62,0.80),Vector2(0.69,0.87),Vector2(0.62,0.94)],"copper",16)
	_cylinder(p+Vector3(0,0.86,0),0.54,0.54,0.045,"green",Vector3.ZERO,18)
	for i in range(3):
		var a:float=float(i)*TAU/3.0
		_beam(p+Vector3(cos(a)*0.48,-0.03,sin(a)*0.48),p+Vector3(cos(a)*0.30,0.23,sin(a)*0.30),0.14,"iron")
	for i in range(8):
		var a:float=float(i)*TAU/8.0
		_sphere(p+Vector3(cos(a)*0.33,0.91+0.065*sin(a*3),sin(a)*0.33),0.055,"aqua")
	_collision_box(p+Vector3(0,0.45,0),Vector3(1.22,0.90,1.22))
	_room_light(p+Vector3(0,1.12,0),Color(0.07,0.95,0.33),2.15,4.5)

func _hanging_herbs(p:Vector3)->void:
	_beam(p,p+Vector3(0,-0.32,0),0.032,"oak")
	for i in range(5):
		var a:float=float(i)*TAU/5.0
		_beam(p+Vector3(0,-0.28,0),p+Vector3(cos(a)*0.15,-0.67,sin(a)*0.15),0.026,"herb")
		_sphere(p+Vector3(cos(a)*0.13,-0.54,sin(a)*0.13),0.092,"herb",Vector3(0.75,1.55,0.55))


func _banner(p:Vector3,width:float=0.82,height:float=1.5)->void:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a:=Vector3(-width/2,0,0)
	var b:=Vector3(width/2,0,0)
	var c:=Vector3(width/2,-height*0.76,0.03)
	var d:=Vector3(-width/2,-height*0.76,-0.02)
	var e:=Vector3(0,-height,0)
	var vs:=[a,b,c,d,e]
	var uv:=[Vector2(0,0),Vector2(1,0),Vector2(1,0.76),Vector2(0,0.76),Vector2(0.5,1)]
	for i in [0,2,1,0,3,2,3,4,2,0,1,2,0,2,3,3,2,4]:
		st.set_uv(uv[i])
		st.add_vertex(vs[i])
	st.generate_normals()
	st.index()
	_visual(st.commit(),p,"cloth")
	_beam(p+Vector3(-width*0.61,0.05,0.02),p+Vector3(width*0.61,0.05,0.02),0.07,"gold")
	for side in [-1.0,1.0]:
		_beam(p+Vector3(side*width/2,0.0,0.04),p+Vector3(side*width/2,-height*0.76,0.04),0.035,"gold")
		_beam(p+Vector3(side*width/2,-height*0.76,0.04),p+Vector3(0,-height,0.04),0.035,"gold")
	var crest:=p+Vector3(0,-height*0.42,0.062)
	_box(crest,Vector3(width*0.35,width*0.35,0.025),"gold",false,Vector3(0,0,PI/4))
	_box(crest+Vector3(0,0,0.023),Vector3(width*0.19,width*0.19,0.025),"rugred",false,Vector3(0,0,PI/4))

func _shrine_arch(p:Vector3)->void:
	for side in [-1.0,1.0]:
		_box(p+Vector3(side*1.49,0.24,0),Vector3(0.70,0.48,0.70),"carved")
		_cylinder(p+Vector3(side*1.49,1.67,0),0.29,0.34,2.54,"carved",Vector3.ZERO,10)
		_box(p+Vector3(side*1.49,2.99,0),Vector3(0.61,0.27,0.62),"gold")
		var start:=p+Vector3(side*1.50,3.1,0)
		for i in range(5):
			var f:float=float(i+1)/5.0
			var end:=p+Vector3(side*1.50*(1.0-f),3.1+1.70*sin(f*PI/2),0)
			_beam(start,end,0.30,"carved",0.55)
			start=end
		_cylinder(p+Vector3(side*1.49,3.55,0.0),0.04,0.32,0.91,"stone",Vector3.ZERO,9)
		_collision_box(p+Vector3(side*1.49,1.55,0),Vector3(0.65,3.10,0.65))

func _make_tavern(dim:Vector2)->void:
	var back:float=-dim.y*0.5
	_rug(Vector3(0,0,1.0),Vector2(2.0,8.8))
	# Long bar, ale shelves and small access lane. Hero's central aisle stays clear.
	_box(Vector3(-3.65,0.85,back+2.42),Vector3(4.65,1.06,0.75),"darkwood",true)
	_box(Vector3(-3.65,1.47,back+2.42),Vector3(4.94,0.18,0.98),"oak",true)
	# Small edge moulding and recessed board seams add contact depth. Visual only.
	_box(Vector3(-3.65,1.38,back+2.92),Vector3(4.91,.07,.07),"darkwood")
	_box(Vector3(-3.65,.44,back+2.84),Vector3(4.55,.09,.07),"oak")
	for n in range(4):
		_box(Vector3(-3.65,1.563,back+2.08+float(n)*.22),Vector3(4.81,.005,.013),"darkwood")
	for i in range(5):
		_box(Vector3(-5.68+float(i)*0.99,0.86,back+2.83),Vector3(0.12,0.89,0.08),"oak")
	_mug(Vector3(-3.6,1.59,back+2.62))
	_mug(Vector3(-4.3,1.59,back+2.58))
	_shelf(Vector3(-3.72,FLOOR_Y,back+0.51),4.75,3.0,"ale")
	for i in range(3):
		_stool(Vector3(-5.11+float(i)*1.47,FLOOR_Y,back+3.55))
	_cask(Vector3(-6.31,FLOOR_Y,back+2.1),0.43,1.03,true)
	_cask(Vector3(-6.25,FLOOR_Y,back+1.15),0.37,0.92,true)
	_text(Vector3(-3.62,3.43,back+0.35),"ALE · WARMTH · REST",0.0030)
	_hearth(Vector3(4.4,FLOOR_Y,back+0.75))
	_banner(Vector3(1.60,4.28,back+0.22),0.79,1.44)
	_banner(Vector3(-0.72,4.28,back+0.22),0.79,1.44)
	# Three separate dining islands and benches along the walls.
	for p in [Vector3(3.95,FLOOR_Y,-2.65),Vector3(3.95,FLOOR_Y,3.8),Vector3(-4.1,FLOOR_Y,2.9)]:
		_table(p,true)
		_mug(p+Vector3(0.41,1.09,0.24))
		_mug(p+Vector3(-0.50,1.09,-0.17))
		_bottle(p+Vector3(0.12,1.09,-0.29),"amber",0.78)
		_bench(p+Vector3(0,0,-1.02),1.92)
		_bench(p+Vector3(0,0,1.02),1.92)
	_lantern(Vector3(-3.6,3.95,0.0))
	_lantern(Vector3(3.65,3.95,0.0))
	_room_light(Vector3(-3.6,3.6,0),Color(1.0,0.53,0.16),1.15,6,true)
	_room_light(Vector3(3.65,3.6,0),Color(1.0,0.53,0.16),1.15,6,true)
	_room_light(Vector3(0.0,2.8,3.65),Color(1.0,0.57,0.24),0.92,5.5,true)
	_pin("tavernkeep","Barkeeper · supplies & rumors",Vector3(-3.55,FLOOR_Y,back+3.62),2.0)
	_pin("riel","RIEL · speak",Vector3(2.3,FLOOR_Y,0.85),1.8)
	_pin("tavern_hearth","Rest by the hearth",Vector3(4.4,FLOOR_Y,back+2.30),1.8)

func _make_alchemist(dim:Vector2)->void:
	var back:float=-dim.y*0.5
	_rug(Vector3(0,0,1.0),Vector2(2.0,6.1))
	# Arcane dispensary: shelf wall, counter, brew kettle, writing desk, herbs.
	_shelf(Vector3(-2.75,FLOOR_Y,back+0.5),4.6,3.15,"potions")
	_shelf(Vector3(2.60,FLOOR_Y,back+0.5),3.55,3.1,"books")
	_box(Vector3(0,0.86,back+2.56),Vector3(3.75,1.12,0.72),"darkwood",true)
	_box(Vector3(0,1.48,back+2.56),Vector3(4.0,0.16,1.01),"oak",true)
	for i in range(6):_bottle(Vector3(-1.57+float(i)*0.58,1.58,back+2.62),["green","violet","aqua","rose","azure"][i%5],0.95+sin(float(i))*0.16)
	_book(Vector3(-0.35,1.66,back+2.25),"bookgreen")
	_cauldron(Vector3(-3.80,FLOOR_Y,-0.50))
	_table(Vector3(3.5,FLOOR_Y,-0.65),true)
	for idx in range(3):
		_book(Vector3(3.0+float(idx)*0.39,1.45,-0.62),"bookviolet" if idx==1 else "bookgreen")
	_bottle(Vector3(4.0,1.42,-0.41),"aqua",1.06)
	_stool(Vector3(3.64,FLOOR_Y,0.71))
	for idx in range(6):
		_hanging_herbs(Vector3(-4.9+float(idx)*0.65,4.15,1.80))
	_box(Vector3(-4.7,1.02,3.4),Vector3(1.54,1.44,0.49),"oak",true)
	_box(Vector3(-4.7,1.78,3.4),Vector3(1.65,0.13,0.60),"oak")
	for i in range(4):_bottle(Vector3(-5.12+float(i)*0.28,1.87,3.45),"green" if i%2==0 else "rose",0.69)
	_lantern(Vector3(0,3.92,0.40))
	_room_light(Vector3(0,3.15,back+1.6),Color(0.44,0.97,0.42),1.23,5.7)
	_room_light(Vector3(3.5,2.75,-0.3),Color(0.78,0.45,1),1.12,4.6)
	_pin("alchemy_vendor","Alchemist · brew & buy potions",Vector3(0,FLOOR_Y,back+3.40),1.9)
	_pin("cauldron","Moonwell cauldron",Vector3(-2.82,FLOOR_Y,-0.5),1.7)
	_pin("alchemy_lore","Herbal codex",Vector3(3.5,FLOOR_Y,0.44),1.5)

func _anvil(p:Vector3)->void:
	# Hammered iron anvil on a stump: base, waist, working face, shaped horn and heel.
	_cylinder(p+Vector3(0,0.38,0),0.41,0.48,0.76,"darkwood",Vector3.ZERO,12)
	_box(p+Vector3(0,0.83,0),Vector3(0.64,0.17,0.47),"iron")
	_box(p+Vector3(-0.04,1.03,0),Vector3(0.43,0.26,0.38),"iron")
	_box(p+Vector3(0.02,1.24,0),Vector3(0.89,0.20,0.53),"silver")
	_cylinder(p+Vector3(0.66,1.21,0),0.018,0.24,0.51,"iron",Vector3(0,0,-PI/2),10)
	_box(p+Vector3(-0.58,1.20,0),Vector3(0.32,0.14,0.31),"iron")
	_collision_box(p+Vector3(0,0.69,0),Vector3(1.35,1.38,0.86))
	# hammer left on the anvil
	_beam(p+Vector3(-0.31,1.39,-0.18),p+Vector3(0.15,1.39,0.05),0.065,"oak")
	_box(p+Vector3(-0.34,1.43,-0.19),Vector3(0.17,0.14,0.24),"iron")

func _weapon_rack(p:Vector3)->void:
	for x in [-1.25,1.25]:
		_box(p+Vector3(x,1.18,0),Vector3(0.16,2.36,0.16),"oak")
	_box(p+Vector3(0,1.98,0),Vector3(2.60,0.19,0.24),"oak")
	_box(p+Vector3(0,0.44,0),Vector3(2.60,0.18,0.39),"oak")
	for i in range(5):
		var x:float=-0.95+float(i)*0.48
		_beam(p+Vector3(x,0.42,0.12),p+Vector3(x+0.09,1.72,0.10),0.10,"silver",0.045)
		_beam(p+Vector3(x-0.17,1.73,0.11),p+Vector3(x+0.25,1.73,0.11),0.07,"iron")
		_beam(p+Vector3(x+0.055,1.76,0.1),p+Vector3(x+0.06,2.12,0.1),0.07,"darkwood")
	_collision_box(p+Vector3(0,1.2,0),Vector3(2.60,2.4,0.45))

func _make_blacksmith(dim:Vector2)->void:
	var back:float=-dim.y*0.5
	_hearth(Vector3(0,FLOOR_Y,back+0.80),true)
	_anvil(Vector3(-2.75,FLOOR_Y,-2.75))
	_table(Vector3(3.65,FLOOR_Y,-2.45),true)
	for i in range(5):
		_box(Vector3(3.1+float(i%3)*0.42,1.42+float(i/3)*0.06,-2.52+float(i%2)*0.29),Vector3(0.28,0.10,0.29),"silver")
	for side in [-1.0,1.0]:
		var x:float=side*4.65
		_cask(Vector3(x,FLOOR_Y,back+1.45),0.43,1.06,true)
		_box(Vector3(x+side*0.36,0.62,back+2.28),Vector3(0.75,0.64,0.65),"oak",true)
	_shelf(Vector3(-3.95,FLOOR_Y,back+0.48),2.85,2.86,"ingots")
	_shelf(Vector3(3.95,FLOOR_Y,back+0.48),2.85,2.86,"ingots")
	_weapon_rack(Vector3(-3.88,FLOOR_Y,3.27))
	_weapon_rack(Vector3(3.88,FLOOR_Y,3.27))
	# Firewood and charcoal lumps at one side of forge.
	for i in range(6):
		var x:float=-1.75+0.18*float(i%3)
		_cylinder(Vector3(x,FLOOR_Y+0.08+float(i/3)*0.22,back+1.10),0.09,0.10,0.72,"darkwood",Vector3(PI/2,0,0))
	_lantern(Vector3(-2.75,3.94,1.8))
	_lantern(Vector3(2.75,3.94,1.8))
	_room_light(Vector3(-2.6,3.1,-2.1),Color(1.0,0.47,0.16),1.52,5.6,true)
	_pin("upgrade_forge","Blacksmith · upgrade weapon & armor",Vector3(-1.5,FLOOR_Y,-2.70),1.9)
	_pin("forge_hearth","Ember forge",Vector3(0,FLOOR_Y,back+2.0),1.6)
	_pin("weapon_rack","Equipment rack",Vector3(3.88,FLOOR_Y,2.35),1.5)

func _make_shrine(dim:Vector2)->void:
	_floor(dim)
	var hx:float=dim.x/2
	var hz:float=dim.y/2
	# Open courtyard with low masonry parapets and four slender ruined pillars.
	for side in [-1.0,1.0]:
		_box(Vector3(side*hx,1.3,0),Vector3(0.45,2.0,dim.y), "stone",true)
		_box(Vector3(side*hx,2.34,0),Vector3(0.61,0.14,dim.y),"carved")
		_box(Vector3(side*(hx+1.1)/2,1.3,hz),Vector3(hx-1.1,2.0,0.46),"stone",true)
		for zz in [-hz+0.5,hz-0.5]:
			var p:=Vector3(side*(hx-0.30),FLOOR_Y,zz)
			_box(p+Vector3(0,0.2,0),Vector3(0.82,0.42,0.82),"carved")
			_cylinder(p+Vector3(0,1.90,0),0.29,0.36,3.14,"carved",Vector3.ZERO,10)
			_box(p+Vector3(0,3.52,0),Vector3(0.76,0.31,0.76),"carved")
			_collision_box(p+Vector3(0,1.70,0),Vector3(0.65,3.40,0.65))
	_box(Vector3(0,1.30,-hz),Vector3(dim.x,2.0,0.45),"stone",true)
	_box(Vector3(0,2.34,-hz),Vector3(dim.x,0.15,0.60),"carved")
	# Central shrine fire, rune altar and stone seats; paths remain open either side.
	var pit:=Vector3(0,FLOOR_Y,-1.0)
	_cylinder(pit+Vector3(0,0.11,0),1.08,1.18,0.22,"carved",Vector3.ZERO,18)
	_cylinder(pit+Vector3(0,0.22,0),0.82,0.82,0.08,"soot",Vector3.ZERO,16)
	for i in range(10):
		var a:float=float(i)*TAU/10.0
		_box(pit+Vector3(cos(a)*0.96,0.30,sin(a)*0.96),Vector3(0.38,0.24,0.39),"carved",false,Vector3(0,a,0))
	for i in range(5):
		_cylinder(pit+Vector3(0,0.33,0),0.105,0.14,1.27,"darkwood",Vector3(PI/2,0,float(i)*TAU/5))
	_fire(pit+Vector3(0,0.42,0),1.1)
	_collision_box(pit+Vector3(0,0.31,0),Vector3(1.73,0.62,1.73))
	_room_light(pit+Vector3(0,1.53,0),Color(1.0,0.29,0.06),3.2,8.0,true)
	_box(Vector3(0,FLOOR_Y+0.68,-hz+1.3),Vector3(2.0,1.36,0.86),"stone",true)
	_box(Vector3(0,FLOOR_Y+1.42,-hz+1.3),Vector3(2.22,0.20,1.07),"carved")
	_cylinder(Vector3(0,FLOOR_Y+1.60,-hz+1.3),0.24,0.30,0.24,"gold")
	_sphere(Vector3(0,FLOOR_Y+1.87,-hz+1.3),0.20,"aqua",Vector3(0.81,1.32,0.81))
	_room_light(Vector3(0,2.52,-hz+1.4),Color(0.15,0.75,0.80),1.1,4.8)
	for side in [-1.0,1.0]:
		_bench(Vector3(side*3.6,FLOOR_Y,-1.0),2.0)
		for z in [-3.5,2.5]:
			_candle_sconce(Vector3(side*4.9,FLOOR_Y+0.48,z))
			_room_light(Vector3(side*4.9,FLOOR_Y+0.9,z),Color(1.0,0.49,0.20),0.88,3.9,true)
	_shrine_arch(Vector3(0,FLOOR_Y,-hz+0.60))
	_text(Vector3(0,3.02,-hz+0.77),"THE WATCHER'S FLAME",0.0044)
	_text(Vector3(0,2.34,hz-0.29),"RETURN TO THE ROAD",0.0035,PI)
	_pin("bonfire_rest","Bonfire · rest and restore",Vector3(0,FLOOR_Y,0.75),2.1)
	_pin("shrine_sigil","Watcher sigil · shrine lore",Vector3(0,FLOOR_Y,-hz+2.35),1.5)
