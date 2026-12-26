extends SceneTree
## Restored regression for the existing spatial storm restriction. Earlier
## full release suite referenced this name but the file was missing.
var errors:=0
func _initialize():call_deferred("run")
func frames(n:int)->void:
 for i in n:await physics_frame
func check(ok:bool,label:String)->void:
 print(("STORM25_PASS " if ok else "STORM25_FAIL ")+label)
 if not ok:errors+=1
func run()->void:
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(5);g.start_game(false,false);await frames(6)
 var z:float=-160.
 var near:=Vector3(g.realm.path_x(z),g.realm.road_y(z),z)
 var remote:=Vector3(-3354.,g.realm.height_at(-3354.,z),z)
 check(g._near_storm_ascent(near,true) and g._near_storm_ascent(near,false),"Real Storm Ascent road and weather corridor are recognized")
 check(not g._near_storm_ascent(remote,false) and not g._near_storm_ascent(remote,true),"Same Z thousands of metres away cannot falsely trigger storm or riding story")
 check(not g._near_storm_ascent(near+Vector3.UP*40.,false),"Airborne distance outside storm corridor cannot trigger weather")
 check(not g._near_storm_ascent(Vector3(g.realm.path_x(-130.),g.realm.road_y(-130.),-130.),false),"Outside the ascent story segment no storm")
 g._teleport(near,true);await frames(12)
 check(g.rain.emitting,"Normal live Player on ascent actually emits rain")
 g.campaign.rode_storm=false;g.action("mount");await frames(12)
 check(g.riding and g.campaign.rode_storm,"Actual mounted noble ride triggers existing storm story at correct location")
 g.campaign.rode_storm=false
 g._teleport(remote,true);await frames(12)
 check(not g.rain.emitting and not g.campaign.rode_storm,"Actual distant Player does not inherit storm or unlock wrong story")
 # Entrance to tavern must not accidentally receive outside storm because
 # a matching Z can occur in a separate interior pocket.
 g._enter_interior("tavern");await frames(8)
 check(not g._near_storm_ascent(near,false) and not g.rain.emitting,"Indoor mode explicitly excludes storm weather")
 print("STORM25_RESULT ",errors);quit(errors)
