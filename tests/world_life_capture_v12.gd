extends SceneTree
var g:Node3D
var drone:Camera3D
var out:=""
func _initialize():call_deferred("run")
func frames(n:int):
	for i in range(n):await physics_frame
func capture(label:String,at:Vector3,target:Vector3):
	drone.global_position=at
	drone.look_at(target)
	g.realm.update_realm(.016,at)
	RenderingServer.render_loop_enabled=true
	for i in range(4):
		await process_frame
		await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	image.save_png(out+"/"+label+".png")
	print("LIFE_CAPTURE ",label," ",image.get_size())
	RenderingServer.render_loop_enabled=false
func run():
	out=ProjectSettings.globalize_path("res://QA/v12")
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled=false
	g=load("res://main.tscn").instantiate();root.add_child(g)
	await frames(5)
	g.start_game(true,false);g.realm.set_quality("medium");g.realm.day_night.set_cycle_enabled(false);g.realm.set_time_of_day(15.5);g.ui.hide()
	await frames(8)
	drone=Camera3D.new();root.add_child(drone);drone.fov=58;drone.far=180;drone.make_current()
	var formation_only:bool="--formation-only" in OS.get_cmdline_user_args()
	if not "--palace-only" in OS.get_cmdline_user_args() and not formation_only:
		var fire:Node3D=g.bonfires[1]
		var z:float=fire.position.z
		g._teleport(Vector3(g.realm.path_x(z),g.realm.road_y(z),z));await frames(12)
		g.companions.summon(4);await frames(16)
		g._teleport(fire.seats[0]+Vector3(0,0,.1));await frames(6)
		g.action("talk");await frames(480)
		var p:Vector3=fire.position
		await capture("campfire-crew",p+Vector3(6.4,3.5,5.9),p+Vector3.UP*.7)
		await capture("campfire-crew-close",p+Vector3(-4.2,2.9,-4.9),p+Vector3.UP*.65)
		g.action("talk");g.companions.dismiss();await frames(6)
	g.realm.set_time_of_day(14.25)
	var palace:Node3D=g.palace;var yard:Vector3=palace.grounded(-20,29)
	g._teleport(yard)
	# Active drone camera still follows the actual palace for lazy construction.
	drone.global_position=yard+Vector3.UP*5.0;drone.look_at(yard+Vector3(0,0,2))
	if formation_only:
		await frames(35)
		await capture("royal-formation",palace.grounded(-14,17.5)+Vector3.UP*3.6,palace.grounded(-11.0,11.6)+Vector3.UP*.9)
		print("LIFE_CAPTURE_FINISHED")
		quit();return
	await frames(330)
	var infantry:Vector3=palace.grounded(-23,29)
	await capture("royal-infantry",palace.grounded(-10,29)+Vector3.UP*3.7,infantry+Vector3.UP*.7)
	var cavalry:Vector3=palace.grounded(23,29)
	await capture("royal-cavalry",palace.grounded(10,29)+Vector3.UP*3.7,cavalry+Vector3.UP*1.0)
	await capture("royal-formation",palace.grounded(-14,17.5)+Vector3.UP*3.6,palace.grounded(-11.0,11.6)+Vector3.UP*.9)
	print("LIFE_CAPTURE_FINISHED")
	quit()
