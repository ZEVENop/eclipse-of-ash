extends SceneTree
var realm:Node3D
var drone:Camera3D
func _initialize():call_deferred("run")
func capture(label:String,at:Vector3,target:Vector3,hour:float):
 drone.position=at;drone.look_at(target)
 realm.day_night.set_hour(hour);realm.update_realm(.016,at)
 realm.retro_world.moon_lake._process(.2)
 RenderingServer.render_loop_enabled=true
 for i in range(3):
  await process_frame
  await RenderingServer.frame_post_draw
 var im:=root.get_texture().get_image()
 im.save_png(ProjectSettings.globalize_path("res://QA/v12/"+label+".png"))
 print("LAKE_CAPTURE ",label," ",im.get_size())
 RenderingServer.render_loop_enabled=false
func run():
 root.size=Vector2i(960,540)
 RenderingServer.render_loop_enabled=false
 realm=preload("res://world/realm.gd").new();root.add_child(realm);realm.build()
 realm.set_quality("medium");realm.day_night.set_cycle_enabled(false)
 drone=Camera3D.new();root.add_child(drone);drone.fov=68;drone.far=300;drone.make_current()
 var y:float=realm.height_at(-18,137)
 print("LAKE_AREA ",realm.retro_world.moon_lake.wet_area," REST ",y," slabs ",realm.terrain_fill.ascent_tile_count)
 await capture("moon-lake-day-v13",Vector3(-40,y+28,112),Vector3(-75,0,146),13.)
 await capture("moon-lake-dusk-v13",Vector3(-23,y+6,131),Vector3(-75,0,142),18.6)
 var z:float=-185.;var p:=Vector3(realm.path_x(z),realm.road_y(z),z)
 await capture("obsidian-galaxy-road-v13",p+Vector3(2.0,3.4,3.0),Vector3(realm.path_x(z-16.),realm.road_y(z-16.)+.6,z-16.),15.)
 quit()
