extends SceneTree
func _initialize() -> void:
	var holder := Node3D.new(); root.add_child(holder)
	var built := HeroModels.build("knight", holder, {})
	await process_frame; await process_frame
	var a := built.find_child("PaladinSwordAttach", true, false) as Node3D
	print("attach global=", a.global_transform if a else "null")
	var skel := built.find_child("Skeleton3D", true, false) as Skeleton3D
	print("skel global scale=", skel.global_transform.basis.get_scale())
	quit(0)
