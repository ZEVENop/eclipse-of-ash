extends SceneTree
const Ground=preload("res://world/original_terrain.gd")
func _initialize():call_deferred("run")
func run()->void:
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 g.set_physics_process(false)
 var existing:Node3D=g.realm.terrain_fill
 var ground:Node3D=Ground.new();g.realm.add_child(ground);ground.realm=g.realm;ground.terrain_material=existing.terrain_material;ground.use_baked_terrain_grid=false
 ground._build_square_ground()
 var src:MeshInstance3D=ground.terrain_mesh
 var r:=Resource.new()
 r.set_meta("schema","eclipse_exact_terrain_grid_v166_c113")
 r.set_meta("rows",ground.grid_rows)
 r.set_meta("cols",ground.grid_columns)
 r.set_meta("x",ground.grid_x_values)
 r.set_meta("heights",ground.grid_height_values)
 r.set_meta("source_mesh",src.mesh)
 r.set_meta("source_shadow",int(src.cast_shadow));r.set_meta("source_layers",src.layers);r.set_meta("source_gi",int(src.gi_mode))
 var sectors:Array[Dictionary]=[]
 for n:MeshInstance3D in ground.terrain_render_sectors.get_children():
  sectors.append({"name":str(n.name),"mesh":n.mesh,"rect":n.get_meta("source_grid_rect"),"shadow":int(n.cast_shadow),"layers":n.layers,"gi":int(n.gi_mode)})
 r.set_meta("sectors",sectors)
 r.set_meta("triangles",ground.terrain_render_sectors.get_meta("exact_source_triangles"))
 var path:String=OS.get_environment("TERRAIN_CACHE_OUT")
 if path.is_empty():push_error("TERRAIN_CACHE_OUT is required");quit(2);return
 var result:int=ResourceSaver.save(r,path,ResourceSaver.FLAG_COMPRESS)
 print("GRID166_SAVED ",result," grid ",ground.grid_rows.size(),"x",ground.grid_columns.size()," cells ",ground.grid_x_values.size()," sectors ",sectors.size()," triangles ",r.get_meta("triangles"))
 var again:Resource=ResourceLoader.load(path,"",ResourceLoader.CACHE_MODE_IGNORE)
 var same:bool=again!=null and again.get_meta("rows")==ground.grid_rows and again.get_meta("cols")==ground.grid_columns and again.get_meta("x")==ground.grid_x_values and again.get_meta("heights")==ground.grid_height_values
 if same:
  var mesh:Mesh=again.get_meta("source_mesh")
  same=mesh.surface_get_arrays(0)==src.mesh.surface_get_arrays(0)
  var saved:Array=again.get_meta("sectors")
  if saved.size()!=sectors.size():same=false
  else:
   for i in saved.size():
    if saved[i].mesh.surface_get_arrays(0)!=sectors[i].mesh.surface_get_arrays(0) or saved[i].rect!=sectors[i].rect:same=false
 print("GRID166_ROUNDTRIP ",same)
 g.queue_free();await process_frame;quit(0 if result==OK and same else 1)
