extends SceneTree
const FPS:=15
var g:Node3D
var text:Label
var short:=false
func _initialize():call_deferred("run")
func frames(n:float):
 for i in range(roundi(n*FPS)):await process_frame
func button(key:String):
 var b=g.ui.action_buttons[key];b.press(-8);b.release()
func run():
 short="--short" in OS.get_cmdline_user_args()
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(.25)
 g.start_game(false,false);await frames(.25)
 g.realm.set_quality("medium");root.scaling_3d_scale=.82
 g.realm.moon_light.shadow_enabled=false;g.realm.day_night.set_cycle_enabled(false);g.realm.set_time_of_day(23.0)
 var loc:=Vector3(g.realm.path_x(-88),0,-88);loc.y=g.realm.road_y(-88)
 g._teleport(loc)
 g.battle.creator_allowed=false;g.battle.invulnerability=200.0
 var layer:=CanvasLayer.new();root.add_child(layer);layer.layer=101;text=Label.new();layer.add_child(text);text.position=Vector2(345,43);text.add_theme_font_size_override("font_size",14);text.add_theme_color_override("font_outline_color",Color(.03,.02,.04));text.add_theme_constant_override("outline_size",5)
 await frames(.4)
 text.text="HEAL & RECOVERY / actual controls"
 g.battle.health=22.0;g.battle.stamina=5.0;g.battle.mana=3.0;g.battle.flasks=2;g.battle.recovery_delay=2.6
 await frames(1.5 if not short else .3)
 button("flask")
 await frames(5.0 if not short else .3)
 text.text="NORMAL ATTACKS / No STA or MP cost"
 g.battle.stamina=0;g.battle.mana=0;g.battle.cool=0
 for i in range(4 if not short else 1):
  button("strike");await frames(.7)
 for cls in ["swordsman","mage","elf","dwarf","monster"]:
  g._teleport(loc);g._select_class(cls);g.realm.set_time_of_day(23.0)
  g.camera_yaw=0;g.smooth_yaw=0;g.hero.rotation.y=0
  g.battle.mana=g.battle.max_mana;g.battle.ultimate_cd=0;g.battle.cool=0;g.battle.skills_unlocked=false;g.battle.invulnerability=200
  var p:Vector3=g.hero.position+Vector3(0,0,-4.0);p.y=g.realm.height_at(p.x,p.z)
  g.battle.spawn_at("warrior",p,900.0,1.20);var target:Node3D=g.battle.enemies[-1]
  g.lock_target=target
  text.text={"swordsman":"KNIGHT / Giant Golden Slash","mage":"MAGE / Arcane Explosion","elf":"ELF / Arrow Rain","dwarf":"DWARF / Jump and Earth Slam","monster":"MONSTER / Galaxy Burst"}[cls]
  await frames(2.0 if not short else .5)
  button("ultimate")
  print("CAPTURE POWER ",cls," cooldown=",g.battle.ultimate_cd," hp=",target.health)
  await frames(4.0 if not short else 1.2)
  print("CAPTURE POWER END ",cls," hp=",target.health," grounded=",g.grounded)
  target.dead=true;target.hide();g.lock_target=null
 print("CAPTURE V11 COMPLETE");quit(0)
