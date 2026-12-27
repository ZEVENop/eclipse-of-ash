extends RefCounted
## Shared actual guided Knight material finish for player and menu.
static func apply(visual:Node3D)->int:
	# Preserve the original imported skin, skeleton, cape morphs, meshes and
	# texture maps. Only the alternate guided Knight's active materials are
	# duplicated/regraded; legacy Cobalt and all other models stay exact.
	# Values from linear material factors converted as glTF import does.
	var palette:Dictionary={
		"Knight steel":[Color(.60,.63,.67),.74,.93,.36],
		"Knight edge":[Color(.77,.79,.82),.76,.86,.44],
		"Knight trim":[Color(.70,.59,.43),.70,.92,.4],
		"Knight mail":[Color(.69,.69,.72),.63,.88,.34],
		"Knight cloth":[Color.WHITE,0.,.98,.20],
		"Knight Forged Longsword Bevel":[Color(.79,.81,.84),.84,.83,.45],
		"Knight Recessed Steel Fuller":[Color(.65,.67,.70),.79,.92,.38],
		"Fallen Knight · CC0 plate armor":[Color(.58,.62,.66),.82,.93,.34],
		"Fallen Knight · tempered scanned steel":[Color(.67,.70,.75),.89,.88,.38],
		"Fallen Knight · worn brass gilding":[Color(.55,.36,.16),.83,.64,.40],
		"Fallen Knight · muted oxblood wool":[Color(.19,.055,.044),0.,.94,.23]
	}
	var cloth:Texture2D=load("res://assets/actors/player_v22/fallen_ash_wool.png")
	var replacements:Dictionary={}
	for raw in visual.find_children("*","MeshInstance3D",true,false):
		var mesh:=raw as MeshInstance3D
		if not is_instance_valid(mesh.mesh):continue
		for i in range(mesh.mesh.get_surface_count()):
			var source:=mesh.get_active_material(i) as StandardMaterial3D
			if not is_instance_valid(source) or not palette.has(source.resource_name):continue
			var key:String=source.resource_name
			if not replacements.has(key):
				var m:=source.duplicate() as StandardMaterial3D
				var v:Array=palette[key]
				m.albedo_color=(v[0] as Color).linear_to_srgb();m.metallic=float(v[1]);m.roughness=float(v[2]);m.metallic_specular=float(v[3])
				if key=="Knight cloth":
					m.albedo_texture=cloth;m.metallic_texture=null;m.roughness_texture=null
				m.set_meta("fallen_ash_finish",true)
				replacements[key]=m
			mesh.set_surface_override_material(i,replacements[key])
	return replacements.size()

