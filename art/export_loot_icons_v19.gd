extends SceneTree
const Models=preload("res://world/loot_models.gd")
const Drink=preload("res://core/potion_drink_v19.gd")
const Economy=preload("res://world/loot_economy.gd")
func _initialize(): call_deferred("run")
func run():
	var scene:=Node3D.new()
	root.add_child(scene)
	var keys=Economy.ITEMS.keys()
	var sides:=int(ceil(sqrt(float(keys.size()))))
	var source:=Models.new()
	for i in keys.size():
		var id:String=keys[i]
		var holder:=Node3D.new();holder.name=id;scene.add_child(holder)
		var node:Node3D=Drink.make_bottle(id) if id in Drink.DRINK_IDS else source.create(id)
		holder.add_child(node)
		# Most drops rest flat on the ground; show their front silhouette.
		node.rotation=Vector3(0.68,0.22,-0.18)
		if id.ends_with("sword") or id=="rusty_dagger" or id.ends_with("armor") or id=="bone":node.rotation.x=1.16
		elif id in Drink.DRINK_IDS:node.rotation=Vector3(.05,-.22,-.12)
		var all_bounds:=AABB()
		var found:=false
		var meshes:=node.find_children("*","MeshInstance3D",true,false)
		if node is MeshInstance3D:meshes.append(node)
		for mesh in meshes:
			if mesh.mesh==null:continue
			var box:AABB=mesh.global_transform*mesh.get_aabb()
			all_bounds=box if not found else all_bounds.merge(box)
			found=true
		if not found:print("MISSING ",id);continue
		var factor:=.79/maxf(.001,maxf(all_bounds.size.x,all_bounds.size.y))
		holder.scale=Vector3.ONE*factor
		var cell:=Vector3((i%sides)-(sides-1)*.5,(sides-1)*.5-int(float(i)/sides),0)
		holder.position=cell-all_bounds.get_center()*factor
	var dest:String=OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size()>0 else "/tmp/loot_sheet.glb"
	var doc:=GLTFDocument.new();var state:=GLTFState.new()
	var err:=doc.append_from_scene(scene,state)
	if err==OK:err=doc.write_to_filesystem(state,dest)
	print("ICON_SHEET_RESULT ",err," count=",keys.size()," sides=",sides)
	var manifest:=FileAccess.open(dest.trim_suffix(".glb")+".json",FileAccess.WRITE)
	manifest.store_string(JSON.stringify({"keys":keys,"sides":sides}))
	quit(err)
