extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,s:String):
 print(("EXPANSE_PASS " if ok else "EXPANSE_FAIL ")+s)
 if not ok:failures+=1
func frames(n:int):
 for i in range(n):await physics_frame
func key(code:int,down:bool):
 var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=down
 Input.parse_input_event(e)
func run():
 var game=load("res://main.tscn").instantiate()
 root.add_child(game);await frames(4)
 game.start_game(true,false);await frames(4)
 check(game.realm.world_extent()>=4000,"Large actual world extent")
 var names:Dictionary=game.realm.world_road_lengths()
 print("ROAD LENGTHS ",names)
 check(names.size()>=12,"Real network of radial, ring and crossing roads")
 var all_long:=true
 for k in ["Northern Embermere Road","Eastern Moonwillow Road","Southern Gloamreach Road","Western Ironhollow Road"]:
  var length:float=names.get(k,0.0)
  var total:=length+400.0
  print(k," km=",total/1000.0," walk min=",total/1.85/60," horse cruise min=",total/8.8/60)
  all_long=all_long and total>=2400.0 and total<4300.0
 check(all_long,"Actual travel lengths match long horseback journey, not adjacent villages")
 var path:PackedVector2Array=game.realm.expanse.paths[0]
 var start:=Vector3(path[0].x,game.realm.height_at(path[0].x,path[0].y),path[0].y)
 game._teleport(start)
 await frames(6)
 game.action("mount")
 await frames(6)
 check(game.riding,"Real warhorse mount at radial route")
 var old:Vector3=game.player_body.position
 var max_step:=0.0
 var traveled:=0.0
 var max_tiles:=0
 var success:=true
 key(KEY_W,true);key(KEY_CTRL,true)
 # Actively ride along the entire winding physical road. No repositioning or teleport.
 for i in range(1,path.size()):
  var target:=path[i];var reached:=false
  for tick in range(130):
   var p:Vector3=game.player_body.position
   var d:=Vector2(target.x-p.x,target.y-p.z)
   if d.length()<1.0:reached=true;break
   game.camera_yaw=atan2(-d.x,-d.y);game.smooth_yaw=game.camera_yaw
   await physics_frame
   var next:Vector3=game.player_body.position
   traveled+=Vector2(next.x-old.x,next.z-old.z).length()
   max_step=maxf(max_step,next.distance_to(old))
   old=next
   if not game.riding or game.fall_death_timer>0:
    success=false;break
  if not reached:
   print("ROAD STALL ",i," target ",target," position ",game.player_body.position)
   success=false;break
  if i%40==0:
   var stats:Dictionary=game.realm.world_stream_stats()
   max_tiles=maxi(max_tiles,int(stats.get("active",0)))
   print("RIDE_PROGRESS ",i,"/",path.size()," ",game.player_body.position," active_tiles ",stats)
 key(KEY_W,false);key(KEY_CTRL,false)
 var final_p:Vector2=path[-1]
 check(success and Vector2(game.player_body.position.x,game.player_body.position.z).distance_to(final_p)<2.0,"Continuous multi-kilometre actual mounted player ride")
 check(max_step<.65 and traveled>2400.0,"No teleport/dropping, physical travelled "+str(traveled)+"m, max step "+str(max_step))
 check(max_tiles<=121,"Bounded streamed tile count: "+str(max_tiles))
 check(game.realm.wilderness_camps().size()>=16,"Multiple actual wilderness camp anchors along travel routes")
 print("EXPANSE RESULT "+("PASS" if failures==0 else "FAIL"))
 game.queue_free();await process_frame
 quit(failures)
