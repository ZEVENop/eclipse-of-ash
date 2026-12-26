extends SceneTree
const FPS:=15
var g:Node3D
var drone:Camera3D
var caption:Label
var short:=false
func _initialize():call_deferred("run")
func frame():await process_frame
func tick(view:Vector3):
 g.realm.update_realm(1.0/FPS,view)
 g.battle.update(1.0/FPS)
 await frame()
func relocate(p:Vector3):
 g._teleport(p);g.realm.ensure_world_at(p)
 for i in range(12):g.realm.stream_world_at(p)
func run():
 short="--short" in OS.get_cmdline_user_args()
 g=load("res://main.tscn").instantiate();root.add_child(g);await frame();g.start_game(false,false);g.set_physics_process(false)
 g.realm.set_quality("medium");root.scaling_3d_scale=.80;g.realm.day_night.set_cycle_enabled(false);g.realm.set_time_of_day(23.0);g.realm.moon_light.shadow_enabled=false
 g.battle.creator_allowed=false;g.battle.invulnerability=999;g.ui.hide()
 drone=Camera3D.new();root.add_child(drone);drone.fov=66;drone.far=1400;drone.make_current()
 var layer:=CanvasLayer.new();root.add_child(layer);layer.layer=101;caption=Label.new();layer.add_child(caption);caption.position=Vector2(15,11);caption.add_theme_font_size_override("font_size",20);caption.add_theme_color_override("font_outline_color",Color(.02,.01,.03));caption.add_theme_constant_override("outline_size",7)
 var w=g.battle.faction_war;var center:Vector3=w.flyby_center
 relocate(Vector3(center.x,g.realm.height_at(center.x,center.z),center.z))
 drone.global_position=center+Vector3(10,6,10);drone.look_at(center)
 for i in range(5):await tick(drone.global_position)
 caption.text="SEATED WITCHES / Actual animated broom patrol"
 var count:=roundi((2.0 if short else 10.0)*FPS)
 for i in range(count):
  var a:Node3D=w.flybys[1 if i<count/2 else 2].actor
  var focus:Vector3=a.global_position+Vector3.UP*1.50
  var side:=a.global_transform.basis.x;var front:Vector3=-a.global_transform.basis.z
  drone.global_position=focus+side*5.2+front*2.7+Vector3.UP*1.0
  drone.look_at(focus)
  await tick(drone.global_position)
 caption.text="FLYING DRAGON / Continuous mouth fire"
 count=roundi((2.0 if short else 10.0)*FPS)
 var fires:=0
 for i in range(count):
  var a:Node3D=w.flybys[3].actor
  var focus:Vector3=a.global_position+Vector3.UP*4.7
  var side:=a.global_transform.basis.x;var front:Vector3=a.global_transform.basis.z
  drone.global_position=focus+side*45+front*22+Vector3.UP*12
  drone.look_at(focus+front*8.0)
  await tick(drone.global_position)
  if is_instance_valid(w.flyby_breath):fires+=1
 print("FLIGHT REVIEW sky breath frames=",fires)
 for kind in ["dragon","dragon_frost","dragon_onyx"]:
  var boss:Node3D=null
  for a in g.battle.enemies:
   if a.kind==kind:boss=a;break
  if not is_instance_valid(boss):print("FLIGHT REVIEW FAIL missing ",kind);quit(1);return
  var index:int={"dragon":0,"dragon_frost":2,"dragon_onyx":3}[kind]
  var gate:Vector3=g.lairs.entrances[index];var dir:Vector3=gate-boss.position;dir.y=0;dir=dir.normalized()
  var target:Vector3=boss.position+dir*18;target.y=g.realm.height_at(target.x,target.z)
  relocate(target);g.realm.set_time_of_day(23.0);g.battle.invulnerability=999.0
  boss.cooldown=.12;boss.set_meta("windup",-1.0)
  caption.text={"dragon":"EMBER HYDRA / Three fire-breathing heads","dragon_frost":"IVORY DRAGON / Icy flame breath","dragon_onyx":"BLACK ONYX DRAGON / Fire breath"}[kind]
  count=roundi((3.0 if short else 10.0)*FPS);fires=0
  var side:=Vector3(-dir.z,0,dir.x)
  for i in range(count):
   var focus:Vector3=boss.global_position+Vector3.UP*6+dir*4
   drone.global_position=boss.global_position+dir*28+side*14+Vector3.UP*9
   drone.look_at(focus)
   await tick(drone.global_position)
   if not g.battle.dragon_breaths.is_empty():fires+=1
  print("FLIGHT REVIEW ",kind," breath frames=",fires)
 print("FLIGHT REVIEW COMPLETE");quit(0)
