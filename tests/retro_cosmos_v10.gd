extends SceneTree
func _initialize()->void:call_deferred("run")
func run()->void:
	var world:=Node3D.new();root.add_child(world)
	var env:=WorldEnvironment.new();world.add_child(env)
	var e:=Environment.new()
	env.environment=e
	var light:=DirectionalLight3D.new();world.add_child(light)
	light.rotation_degrees=Vector3(-32,-29,0)
	light.light_color=Color(.75,.82,1.0);light.light_energy=.96
	var fill:=DirectionalLight3D.new();world.add_child(fill);fill.rotation_degrees=Vector3(4,110,0)
	fill.light_color=Color(.42,.31,.94);fill.light_energy=.42
	var dn=load("res://world/day_night.gd").new();world.add_child(dn);dn.build(e,light,fill)
	dn.set_cycle_enabled(false);dn.set_hour(23.)
	var sky=load("res://world/moon_constellation.gd").new();world.add_child(sky);sky.build()
	var moon:Node3D=load("res://assets/cosmic/moon.glb").instantiate();world.add_child(moon)
	moon.scale=Vector3.ONE*26
	var cam:=Camera3D.new();root.add_child(cam);cam.current=true;cam.fov=67;cam.far=720
	var p:=Vector3.ZERO;cam.position=p
	for i in range(5):
		dn.update_cycle(.01,p,null,moon);sky.update_moons(.01,p,23.,dn.solar_elevation)
		await process_frame
	var out="res://QA/v10/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var names=["full","crescent","hybrid","black","spiral","blackhole","clock"]
	var dirs:Array[Vector3]=[]
	dirs.append(moon.global_position.normalized())
	for m in sky.moons:dirs.append(m.root.global_position.normalized())
	for name in ["GrandSpiralGalaxy","InfernalBlackHole","LivingChronos"]:
		var entry:Node3D=sky.phenomena.get_node(name)
		dirs.append(entry.global_position.normalized())
	for i in range(dirs.size()):
		cam.look_at(p+dirs[i])
		for j in range(3):await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out+"cosmos-"+names[i]+".png")
		print("CAPTURE ",names[i]," ",dirs[i])
	var angle:float=sky.phenomena.phenomena[0].pivot.rotation.z
	var clockangle:float=sky.phenomena.phenomena[4].hands.rotation.z
	sky.update_moons(2.1,p,23.,dn.solar_elevation)
	var moved:bool=not is_equal_approx(angle,sky.phenomena.phenomena[0].pivot.rotation.z)
	var handmoved:bool=not is_equal_approx(clockangle,sky.phenomena.phenomena[4].hands.rotation.z)
	cam.look_at(p+dirs[4])
	for i in range(3):await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out+"cosmos-spiral-later.png")
	var before:float=sky.moons[0].pivots.EyeLeft.node.scale.y
	var after:float=before
	for i in range(80):
		sky.update_moons(.09,p,23.,dn.solar_elevation)
		after=minf(after,sky.moons[0].pivots.EyeLeft.node.scale.y)
	var blink:bool=after<before*.6
	dn.set_hour(12.);dn.update_cycle(.01,p,null,moon);sky.update_moons(.01,p,12.,dn.solar_elevation)
	var hidden:bool=not sky.phenomena.visible and not moon.visible
	for m in sky.moons:hidden=hidden and not m.root.visible
	print("MOON COUNT=",sky.moons.size()," PHENOMENA=",sky.phenomena.phenomena.size()," BLINK=",blink," GALAXY MOTION=",moved," CLOCK HAND MOTION=",handmoved," DAY HIDDEN=",hidden)
	quit(0 if sky.moons.size()==3 and sky.phenomena.phenomena.size()==7 and blink and moved and handmoved and hidden else 1)
