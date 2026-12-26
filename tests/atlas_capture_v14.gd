extends SceneTree
func _initialize()->void:call_deferred("run")
func run()->void:
 root.size=Vector2i(1280,720)
 var g:Node3D=load("res://main.tscn").instantiate()
 root.add_child(g)
 for i in range(4):await physics_frame
 g.start_game(false,false)
 for i in range(20):await physics_frame
 g.ui.open_overlay("map")
 g.ui.full_map._switch_page(0)
 for pin in g.realm.get_map_pins():
  if pin.get("roster_id","")=="ember_dragon_fire_dragon":
   g.ui.full_map.select_pin(pin)
   break
 for i in range(5):await process_frame
 await RenderingServer.frame_post_draw
 var img:=root.get_texture().get_image()
 print("ATLAS_CAPTURE ",img.save_png("res://QA/v14/atlas-roster-native.png"))
 g.queue_free();await process_frame;quit()
