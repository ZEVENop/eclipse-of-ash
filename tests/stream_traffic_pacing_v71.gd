extends SceneTree
var fail:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("PACE71_PASS " if ok else "PACE71_FAIL ")+msg)
 if not ok:fail+=1
func frames(n:int):
 for i in range(n):await physics_frame
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(8)
 g.start_game(true,false);await frames(10);g.set_physics_process(false)
 var travelers:Node3D=g.travelers
 travelers.set_physics_process(false)
 # Real generated caravans; a test observer far away isolates the original
 # offscreen scheduling from actual near-player 60Hz physics.
 var observer:=Node3D.new();g.add_child(observer);observer.global_position=Vector3(4700.,100.,4700.)
 travelers.set_player(observer);g.camera.global_position=observer.global_position
 var max_updates:=0
 var used:Array[float]=[]
 for c in travelers.carts:
  c.far_dt=0.;c.far_wait=c.far_phase;c.was_near=false;used.append(0.)
 for step in range(180):
  var old:Array=[]
  for c in travelers.carts:old.append(float(c.far_dt))
  travelers._physics_process(1./60.)
  var count:=0
  for j in range(travelers.carts.size()):
   var c:Dictionary=travelers.carts[j]
   if float(c.far_dt)<.000001:count+=1;used[j]+=float(old[j])+1./60.
  max_updates=maxi(max_updates,count)
 for j in range(travelers.carts.size()):
  var c:Dictionary=travelers.carts[j]
  check(absf(used[j]+float(c.far_dt)-3.)<.00001 and float(c.far_dt)<=.250001,"cart %d no simulation time gained/lost, <=.25s deferred"%j)
 check(max_updates<=2 and travelers.carts.size()>=7,"far caravan bursts distributed, max %d of %d carts per native tick"%[max_updates,travelers.carts.size()])
 # Actual player proximity immediately resumes full-rate movement.
 var c:Dictionary=travelers.carts[0];observer.global_position=c.horse.global_position
 travelers._physics_process(1./60.)
 check(float(c.far_dt)==0. and bool(c.was_near),"nearby physical traffic resumes native full-rate updates immediately")
 var stream:Node3D=g.realm.expanse
 var point:=Vector3(-3354.,g.realm.height_at(-3354.,-1321.),-1321.)
 stream.ensure_at(point);var key:Vector2i=stream._key(point)
 var saw_mesh_stage:=false;var saw_cache_stage:=false;var ticks:=0
 for i in range(900):
  stream.tick(point);ticks+=1
  if stream.stream_job.has("finished_mesh"):
   saw_mesh_stage=true
   if not stream.pending.is_empty():
    var e:Dictionary=stream.pending[0]
    if stream.tile_geometry_cache.has(Vector3i(e.key.x,e.key.y,1 if e.near else 0)):saw_cache_stage=true
  if stream.pending.is_empty():break
 check(saw_mesh_stage and saw_cache_stage,"native mesh sampling, mesh completion, cache and activation separated across ticks")
 check(stream.pending.is_empty() and stream.tiles.has(key) and bool(stream.tiles[key].near) and stream.stream_job.is_empty(),"current physical cell intact and all native stream jobs drain")
 print("PACE71_METRIC stream_ticks=",ticks," max_far_updates=",max_updates," carts=",travelers.carts.size())
 print("PACE71_RESULT ",fail)
 g.queue_free();await process_frame;quit(fail)
