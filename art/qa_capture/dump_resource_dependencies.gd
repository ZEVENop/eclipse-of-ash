extends SceneTree
## Private dependency census after final editor import, used only for safe
## generated texture cleanup. Record every exact dependency path, not
## inferred texture names; resolve UID-only dependencies too.
var references:Dictionary={}
var files:=0
func _initialize()->void:call_deferred("run")
func visit(path:String)->void:
 var d:=DirAccess.open(path)
 if d==null:return
 for name in d.get_files():
  if not name.get_extension().to_lower() in ["glb","gltf","tscn","tres","res","scn"]:continue
  var file:=path.path_join(name)
  files+=1
  for raw in ResourceLoader.get_dependencies(file):
   var dep:=str(raw)
   for part in dep.split("::"):
    if part.begins_with("res://"):references[part.trim_prefix("res://")]=true
    elif part.begins_with("uid://"):
     var id:=ResourceUID.text_to_id(part)
     if ResourceUID.has_id(id):
      var resolved:=ResourceUID.get_id_path(id)
      if resolved.begins_with("res://"):references[resolved.trim_prefix("res://")]=true
 for folder in d.get_directories():
  if folder.begins_with(".") or folder in ["art","QA","tests","ci"]:continue
  visit(path.path_join(folder))
func run()->void:
 visit("res://")
 var out:=FileAccess.open(OS.get_environment("DEPS_OUT"),FileAccess.WRITE)
 if out==null:push_error("DEPS_OUT unavailable");quit(1);return
 out.store_string(JSON.stringify(references.keys()))
 print("ASSET_DEPENDENCY_CENSUS files=",files," referenced=",references.size())
 quit()
