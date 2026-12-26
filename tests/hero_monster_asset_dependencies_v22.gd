extends SceneTree
const Roster=preload("res://world/monster_roster_v13.gd")
var failures:=0
func _initialize():call_deferred("run")
func run():
 var models:Array[String]=[
 "res://assets/actors/player_v22/mage.glb",
 "res://assets/actors/player_v22/elf.glb",
 "res://assets/actors/player_v22/previews/mage.glb",
 "res://assets/actors/player_v22/previews/elf.glb",
 "res://assets/actors/survival_crypt_zombie.glb"]
 for r in Roster.all_records():
  if int(r.number) not in [29,30,31,48]:models.append(str(r.authored_model))
 for model in models:
  if not ResourceLoader.exists(model):
   print("DEPENDENCY_FAIL ",model);failures+=1;continue
  var deps:=ResourceLoader.get_dependencies(model)
  for raw in deps:
   var path:String=raw.get_slice("::::",raw.get_slice_count("::::")-1)
   if not ResourceLoader.exists(path):
    print("DEPENDENCY_FAIL ",model," -> ",path);failures+=1
  print("DEPENDENCY_PASS ",model," textures/resources=",deps.size())
 print("DEPENDENCY_RESULT models=",models.size()," failures=",failures)
 quit(failures)
