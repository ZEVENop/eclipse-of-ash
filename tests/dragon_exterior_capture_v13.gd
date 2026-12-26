extends SceneTree
func _initialize():call_deferred("run")
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 g.start_game(false,false);g.set_physics_process(false);g.ui.hide()
 g.realm.set_quality("medium");g.realm.day_night.set_cycle_enabled(false);g.realm.set_time_of_day(15.5)
 g.battle.creator_allowed=false;g.battle.invulnerability=99999
 var boss:Node3D
 for a in g.battle.enemies:
  if a.kind=="dragon":boss=a;break
 var flight:RefCounted=boss.get_meta("flight")
 var p:Vector3=flight.entrance+flight.outward*124.0;p.y=g.realm.height_at(p.x,p.z)
 g._teleport(p)
 var camera:=Camera3D.new();root.add_child(camera);camera.fov=65;camera.far=600;camera.make_current()
 var side:Vector3=flight.outward.cross(Vector3.UP)
 for i in range(250):
  g.battle.update(.10)
  if flight.state=="patrol" and boss.position.y-g.realm.height_at(boss.position.x,boss.position.z)>9.0 and flight.front_distance(boss.position)>42.0:break
 var focus:Vector3=boss.position+Vector3.UP*6
 camera.position=focus+side*40+flight.outward*30+Vector3.UP*13
 camera.look_at(focus-flight.outward*8)
 g.realm.ensure_world_at(boss.position)
 g.realm.update_realm(.3,camera.position)
 g.lairs.update_visibility(camera.position)
 var layer:=CanvasLayer.new();root.add_child(layer);layer.layer=100
 var label:=Label.new();layer.add_child(label);label.position=Vector2(14,14)
 label.text="EMBER HYDRA · REAL EXTERIOR PATROL"
 label.add_theme_font_size_override("font_size",18)
 label.add_theme_constant_override("outline_size",7)
 for i in range(4):await process_frame
 await RenderingServer.frame_post_draw
 var filename:="res://QA/v13/dragon-actual-exterior.png"
 root.get_texture().get_image().save_png(filename)
 print("CAPTURE ",filename," state=",flight.state," clearance=",boss.position.y-g.realm.height_at(boss.position.x,boss.position.z)," entrance_distance=",flight.front_distance(boss.position))
 quit()
