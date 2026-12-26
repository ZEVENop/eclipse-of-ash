extends SceneTree
func _initialize()->void:call_deferred("run")
func frames(n:int)->void:
	for i in range(n):await process_frame
func run()->void:
	var ui=load("res://ui/hud.gd").new()
	root.add_child(ui);await frames(3)
	ui.request_start(false,true);await frames(3)
	var size_tag:="%dx%d"%[root.size.x,root.size.y]
	for key in ["swordsman","mage","elf","dwarf","monster"]:
		ui.preview_selected_class(key)
		await frames(12)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://QA/v10/hero-selector-"+key+"-"+size_tag+".png")
		print("CAPTURE ",key," ",size_tag," rect=",ui.class_preview.get_global_rect())
	quit(0)
