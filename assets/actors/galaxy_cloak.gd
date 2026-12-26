extends RefCounted
const SHADER=preload("res://assets/actors/galaxy_cloak.gdshader")
const ARMOR_SHADER=preload("res://assets/actors/galaxy_armor.gdshader")
const NEBULA=preload("res://assets/actors/hero_star_metal.png")

static func apply(model:Node, tint:Color=Color(0.25,0.08,0.47))->int:
	if not is_instance_valid(model):return 0
	var count:=0
	var full_body:=model.find_child("DemonHornCrown",true,false)!=null and model.find_child("HeroTemperedCuirass",true,false)!=null
	var shared_armor:Dictionary={}
	var stack:Array[Node]=[model]
	while not stack.is_empty():
		var n:Node=stack.pop_back()
		if n is MeshInstance3D and str(n.name).contains("GalaxyMantle"):
			var material:=ShaderMaterial.new()
			material.shader=SHADER
			material.set_shader_parameter("violet",tint)
			(n as MeshInstance3D).material_override=material
			count+=1
		if full_body and n is MeshInstance3D and (str(n.name).begins_with("HeroTempered") or str(n.name).begins_with("Demon") or str(n.name) in ["King_Feet","King_Legs","King_Body","WolfBeastHelmet","IronProsthetic"]):
			var m:=n as MeshInstance3D
			for i in range(m.mesh.get_surface_count()):
				var base:=m.mesh.surface_get_material(i) as StandardMaterial3D
				if not is_instance_valid(base) or not is_instance_valid(base.albedo_texture):continue
				# Keep visor eyes/runes vivid red and leave the physical weapon unchanged.
				if base.resource_name.to_lower().contains("eclipse") or base.resource_name.to_lower().contains("rune") or base.resource_name.to_lower().contains("matte visor"):continue
				if not shared_armor.has(base):
					var mat:=ShaderMaterial.new()
					mat.shader=ARMOR_SHADER
					mat.set_shader_parameter("base_texture",base.albedo_texture)
					mat.set_shader_parameter("nebula_texture",NEBULA)
					shared_armor[base]=mat
				m.set_surface_override_material(i,shared_armor[base])
		for child in n.get_children():stack.append(child)
	return count
