extends RefCounted
## Shared actual guided Knight material finish for player and menu.
static func apply(visual:Node3D)->int:
	# Preserve the original imported skin, skeleton, cape morphs, meshes and
	# texture maps. Only the alternate guided Knight's active materials are
	# duplicated/regraded; legacy Cobalt and all other models stay exact.
	# Values from linear material factors converted as glTF import does.
	var palette:Dictionary={
		"Knight steel":[Color(.40,.43,.48),.74,.94,.28],
		"Knight edge":[Color(.61,.65,.70),.76,.91,.36],
		"Knight trim":[Color(.51,.43,.30),.70,.93,.31],
		"Knight mail":[Color(.69,.69,.72),.63,.88,.34],
		"Knight cloth":[Color.WHITE,0.,.98,.20],
		"Knight Forged Longsword Bevel":[Color(.79,.81,.84),.84,.83,.45],
		"Knight Recessed Steel Fuller":[Color(.65,.67,.70),.79,.92,.38],
		"Fallen Knight · CC0 plate armor":[Color(.31,.35,.40),.82*.78,.98,.22],
		"Fallen Knight · tempered scanned steel":[Color(.38,.42,.47),.89*.78,.98,.25],
		"Fallen Knight · worn brass gilding":[Color(.39,.25,.095),.83,.82,.30],
		"Fallen Knight · muted oxblood wool":[Color.WHITE,0.,.99,.17]
	}
	var cloth:Texture2D=load("res://assets/actors/player_v22/fallen_ash_wool.png")
	# The glTF roughness scalar is multiplied by its texture. Keep the
	# original normal and metallic map, but use remapped single-channel
	# roughness so the actual plate is worn rather than polished chrome.
	# The same original material variants are shared by all mesh instances.
	var root:String="res://assets/actors/player_v22/"
	var roughness_maps:Dictionary={
		"Knight steel":"fallen_forged_steel_rough.png",
		"Knight edge":"fallen_forged_edge_rough.png",
		"Knight trim":"fallen_forged_trim_rough.png",
		"Fallen Knight · CC0 plate armor":"fallen_forged_plate_rough.png",
		"Fallen Knight · tempered scanned steel":"fallen_forged_tempered_rough.png"
	}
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
				if roughness_maps.has(key):
					m.roughness_texture=load(root+roughness_maps[key])
					m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
				if key=="Fallen Knight · muted oxblood wool":
					m.albedo_texture=load(root+"fallen_forged_oxblood.png")
					m.metallic_texture=null;m.roughness_texture=null
				if key=="Knight cloth":
					m.albedo_texture=cloth;m.metallic_texture=null;m.roughness_texture=null
				m.set_meta("fallen_ash_finish",true)
				replacements[key]=m
			mesh.set_surface_override_material(i,replacements[key])
	return replacements.size()

