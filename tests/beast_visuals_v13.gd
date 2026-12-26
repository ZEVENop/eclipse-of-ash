extends SceneTree
const Actor=preload("res://combat/actor.gd")
const Beast=preload("res://world/monster_beast_visual_v13.gd")
const Roster=preload("res://world/monster_roster_v13.gd")

func _initialize()->void:
	call_deferred("_run")

func _run()->void:
	var ids: Array[String]=["water_slime","forest_slime","poison_slime","fire_slime","golden_slime","giant_king_slime","shadow_wolf","cave_spider_queen","moss_treant","stone_gargoyle","horned_minotaur","emerald_cave_wyvern","three_headed_ember_hydra","black_onyx_dragon"]
	for id in ids:
		var rec:Dictionary=Roster.get_record(id)
		assert(not rec.is_empty(),id)
		var a:Node3D=Actor.new();root.add_child(a)
		a.configure(rec.model,rec.legacy_kind,rec.hp,Vector3.ZERO,rec.scale)
		assert(Beast.apply(a,rec),id)
		assert(a.visual!=null,id)
		if str(rec.model)=="":
			assert(a.visual.find_children("*","MeshInstance3D",true,false).size()>=2,id)
			assert(is_equal_approx(a.visual.scale.x,rec.scale),id)
			for i in range(10):
				a.anim(.1,true)
				Beast.animate(a,.1,true,i>5)
		else:assert(a.has_skeleton(),id)
		a.queue_free()
		await process_frame
		print("BEAST PASS: ",id)
	print("All 14 beasts passed")
	quit()
