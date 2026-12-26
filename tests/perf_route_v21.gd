extends SceneTree
## Reproducible real-world route headless CPU frame cadence; no GPU measurements.
func _initialize():call_deferred("run")
func frames(n):
 for i in n:await process_frame
func snap(g,label,p):
 g._teleport(p)
 await frames(30)
 var old:=Time.get_ticks_usec()
 var dts:Array[float]=[]
 var start:int=g.frames
 for i in 180:
  await process_frame
  var now:=Time.get_ticks_usec()
  dts.append((now-old)/1000.)
  old=now
 dts.sort()
 print("PERF21 ",label," p50=",dts[90]," p95=",dts[171]," p99=",dts[178]," ticks=",g.frames-start)
func run():
 var g:Node3D=load("res://main.tscn").instantiate()
 root.add_child(g);await frames(5)
 g.start_game(false,false);await frames(5)
 var r=g.realm;r.quality="medium";r.mobile_scene=true;r._apply_mobile_render_target()
 Engine.max_fps=0
 g.battle.creator_allowed=true;g.battle.invulnerability=999
 await snap(g,"THORNWICK",Vector3(r.path_x(0),r.road_y(0),0))
 await snap(g,"SKY_PATROL",Vector3(r.path_x(-185),r.road_y(-185),-185))
 var p:=Vector3(-154,6.5,-95)
 await snap(g,"GRAVELAND",p)
 await snap(g,"FAR_REALM",Vector3(-3354,r.height_at(-3354,-1321),-1321))
 quit()
