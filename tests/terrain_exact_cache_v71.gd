extends SceneTree
## Exact analytical query parity using the original native generated grid and
## real bypass route; cached-vs-original fallback uses identical arithmetic.
var fail:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("CACHE71_PASS " if ok else "CACHE71_FAIL ")+msg)
 if not ok:fail+=1
func baseline_bypass(r:Node3D,x:float,z:float)->Vector2:
 if z > -198.0 or z < -308.0 or x < -89.0 or x > 56.0:return Vector2(INF,NAN)
 var at:=Vector2(x,z);var closest:=INF;var h:=NAN
 var points:Array=r.bypass_route_points
 for i in range(points.size()-1):
  var a:Vector3=points[i];var b:Vector3=points[i+1]
  if absf(a.x-x)>12.0 or absf(a.z-z)>12.0:continue
  var origin:=Vector2(a.x,a.z);var delta:=Vector2(b.x-a.x,b.z-a.z)
  var u:=clampf((at-origin).dot(delta)/maxf(.001,delta.length_squared()),0.,1.)
  var dist:=at.distance_to(origin+delta*u)
  if dist<closest:closest=dist;h=lerpf(a.y,b.y,u)
 return Vector2(closest,h)
func frames(n:int):
 for i in range(n):await physics_frame
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(8)
 g.start_game(true,false);await frames(12);g.set_physics_process(false)
 var r:Node3D=g.realm;var t:Node3D=r.terrain_fill
 var cache:PackedFloat64Array=t.grid_x_values
 check(cache.size()==t.grid_rows.size()*t.grid_columns.size(),"native full immutable double coordinate table")
 var rng:=RandomNumberGenerator.new();rng.seed=715021
 var points:Array[Vector2]=[]
 for i in range(18000):
  if i%3==0:points.append(Vector2(rng.randf_range(-37.,37.),rng.randf_range(-210.,90.)))
  else:points.append(Vector2(rng.randf_range(-400.,400.),rng.randf_range(-400.,400.)))
 for q in [Vector2(-400.,-400.),Vector2(400.,400.),Vector2(0.,-202.),Vector2(0.,-48.),Vector2(-400.,400.),Vector2(400.,-400.)]:points.append(q)
 var got:=PackedFloat64Array();var exact_got:=PackedFloat64Array()
 var start:=Time.get_ticks_usec()
 for q in points:got.append(t.mesh_height(q.x,q.y));exact_got.append(t._exact_ribbon_height(q.x,q.y))
 var cached_us:=Time.get_ticks_usec()-start
 t.grid_x_values=PackedFloat64Array()
 var old:=PackedFloat64Array();var exact_old:=PackedFloat64Array()
 start=Time.get_ticks_usec()
 for q in points:old.append(t.mesh_height(q.x,q.y));exact_old.append(t._exact_ribbon_height(q.x,q.y))
 var old_us:=Time.get_ticks_usec()-start
 t.grid_x_values=cache
 check(got==old and exact_got==exact_old,"36k native height/ribbon queries bit-identical to old analytic calculation")
 print("CACHE71_METRIC samples=",points.size()*2," cached_ms=",cached_us/1000.," old_ms=",old_us/1000.," gain=",float(old_us)/maxf(1.,cached_us))
 var bad:=0
 var samples:Array[Vector2]=[]
 for i in range(13000):samples.append(Vector2(rng.randf_range(-100.,65.),rng.randf_range(-320.,-188.)))
 for v in r.bypass_route_points:
  for offset in [-12.,-6.,0.,6.,12.]:samples.append(Vector2(v.x+offset,v.z))
 var indexed:=PackedVector2Array();start=Time.get_ticks_usec()
 for q in samples:indexed.append(r._bypass_sample(q.x,q.y))
 var fast_us:=Time.get_ticks_usec()-start
 start=Time.get_ticks_usec()
 for i in range(samples.size()):
  var q:=samples[i];var e:=baseline_bypass(r,q.x,q.y);var a:=indexed[i]
  if a.x!=e.x or (not is_nan(a.y) and a.y!=e.y) or is_nan(a.y)!=is_nan(e.y):bad+=1
 var brute_us:=Time.get_ticks_usec()-start
 check(bad==0,"actual castle bypass index preserves old ordered anchor and nearest-map projection exactly")
 print("CACHE71_METRIC bypass_samples=",samples.size()," indexed_ms=",fast_us/1000.," old_ms=",brute_us/1000.," gain=",float(brute_us)/maxf(1.,fast_us))
 # Geographic and day appearance unchanged; only far night palette changes.
 var s:Node3D=r.expanse
 r.set_time_of_day(12.0);s._update_wilderness_palette()
 check(s.wilderness_daylight==1. and s.material.get_shader_parameter("wilderness_daylight")==1. and s.leaf.albedo_color.is_equal_approx(Color(.66,.79,.56)),"original daylight material colors exact")
 r.set_time_of_day(22.7);s._update_wilderness_palette()
 check(s.wilderness_daylight==0. and s.leaf.albedo_color.is_equal_approx(Color(.43,.59,.56)),"native midnight far-woodland palette only")
 print("CACHE71_RESULT ",fail)
 g.queue_free();await process_frame;quit(fail)
