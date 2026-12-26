extends RefCounted
## Mobile 512px CC0 surface upgrade. Only material resources are touched.
## Geometry, physics, scene graph, sky, cathedral and original source GLBs are unchanged.
const BASE := "res://assets/pbr/"
const COBBLE := "cobblestone_floor_04"
const FOREST := "forest_ground_04"
const BRICK := "castle_brick_01"
const WOOD := "wood_planks_dirt"

static func _texture(id:String, channel:String)->Texture2D:
	return load(BASE+id+"_"+channel+".jpg") as Texture2D

static func _finish(mat:StandardMaterial3D,id:String,world_projection:bool,quality:String)->bool:
	if mat.has_meta("poly_haven_cc0"):return false
	mat.set_meta("poly_haven_cc0",id)
	mat.albedo_texture=_texture(id,"diff")
	mat.normal_texture=_texture(id,"nor_gl")
	mat.roughness_texture=_texture(id,"rough")
	mat.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
	mat.normal_enabled=quality!="low"
	mat.normal_scale=0.68 if id==COBBLE else 0.42
	mat.roughness=0.92
	mat.metallic=0.0
	mat.metallic_specular=0.3 if id==COBBLE else 0.24
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if world_projection:
		mat.uv1_triplanar=true
		mat.uv1_world_triplanar=true
		var repeat_per_meter:float=0.54 if id==COBBLE else 0.44
		mat.uv1_scale=Vector3.ONE*repeat_per_meter
		mat.uv1_triplanar_sharpness=5.0
	return true

static func _remember(realm:Node3D,mat:StandardMaterial3D)->void:
	# Existing low-quality switch controls these maps as well.
	if "surface_amendments" in realm:
		realm.surface_amendments["cc0_"+str(mat.get_instance_id())]=mat

static func _asset_id(node:MeshInstance3D,material:StandardMaterial3D)->String:
	var n:String=node.name.to_lower()
	var tex:String=material.albedo_texture.resource_path.to_lower() if material.albedo_texture else ""
	if n.begins_with("cobble__cobble") or tex.ends_with("/cobble_cobble.png"):
		return COBBLE
	if n.begins_with("house__masonry") or tex.ends_with("/house_masonry.png"):
		return BRICK
	if n.begins_with("house__oak") or n.begins_with("potion_shop__oak") or tex.ends_with("/house_oak.png") or tex.ends_with("/potion_shop_oak.png"):
		return WOOD
	if n.begins_with("potion_shop__cobble") or tex.ends_with("/potion_shop_cobble.png"):
		return COBBLE
	# Explicit terrain paths only; never retexture sky, faces, castle or bridge.
	if n in ["forestdirttrail","branchpath"] or n.contains("dirttrail"):
		return FOREST
	return ""

static func apply(realm:Node3D)->Dictionary:
	var counts:Dictionary={COBBLE:0,FOREST:0,BRICK:0,WOOD:0}
	var quality:String=str(realm.quality) if "quality" in realm else "medium"
	# Upgrade procedural paths shared across all LOD copies, preserving each tint / alpha.
	var terrain:Node3D=realm.terrain_fill if "terrain_fill" in realm else null
	if is_instance_valid(terrain):
		for property in ["stone_path","earth_path","bark_material"]:
			if not property in terrain:continue
			var m=terrain.get(property)
			if not m is StandardMaterial3D:continue
			if property=="bark_material":
				_remember(realm,m)
				continue
			var id:String=COBBLE if property=="stone_path" else (FOREST if property=="earth_path" else WOOD)
			if _finish(m,id,property!="bark_material",quality):counts[id]+=1
			_remember(realm,m)
		if "terrain_material" in terrain and terrain.terrain_material is ShaderMaterial:
			terrain.terrain_material.set_shader_parameter("ground_tex",_texture(FOREST,"diff"))
	# Imported meshes use authored UVs for timber/brick; road repeats world-wide.
	for n in realm.find_children("*","MeshInstance3D",true,false):
		var mi:=n as MeshInstance3D
		if not mi.mesh:continue
		if mi.material_override is StandardMaterial3D:
			var m:=mi.material_override as StandardMaterial3D
			var id:String=_asset_id(mi,m)
			if id!="" and _finish(m,id,id!=WOOD and id!=BRICK,quality):counts[id]+=1;_remember(realm,m)
		else:
			for s in range(mi.mesh.get_surface_count()):
				var m=mi.get_active_material(s)
				if not m is StandardMaterial3D:continue
				var id:String=_asset_id(mi,m)
				if id=="":
					continue
				if _finish(m,id,id==COBBLE,quality):counts[id]+=1;_remember(realm,m)
				# Shared base scene material used by subsequently spawned copies.
				var base=mi.mesh.surface_get_material(s)
				if base is StandardMaterial3D and _asset_id(mi,base)==id:
					if _finish(base,id,id==COBBLE,quality):counts[id]+=1;_remember(realm,base)
	print("CC0 PBR applied: ",counts)
	if realm.has_method("batch_road_visuals"):realm.batch_road_visuals()
	return counts
