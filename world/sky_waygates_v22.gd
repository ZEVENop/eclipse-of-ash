extends Node3D
## Optional authored fast-travel pairs for ordinary Player, not Creator.
## Each safely reachable ground gate connects only to its own citadel.
## Rune pads are visual markings on real existing terrain/deck, not
## automatic triggers. All destination checks use physics and a capsule.
const CONTACT_RADIUS:=2.05
const RETURN_LOCAL:=Vector3(3.6,.10,10.95)
const LABEL_RANGE:=20.0
const CROWN_NAMES:=["Western Citadel","Storm Citadel","Moonward Citadel"]
var game:Node3D
var gates:Array[Dictionary]=[]
var active_index:= -1
var busy:=false
var cooldown_until:int=0
var transaction:int=0
var sites_ready:=false
var stone:StandardMaterial3D
var glow:StandardMaterial3D

func build(owner:Node3D)->void:
 game=owner
 name="SkywardWaygates"
 if not is_instance_valid(game.realm.retro_world):return
 stone=StandardMaterial3D.new()
 stone.albedo_color=Color(.23,.25,.30);stone.roughness=.82
 stone.albedo_texture=load("res://assets/pbr/castle_brick_01_diff.jpg")
 glow=StandardMaterial3D.new()
 glow.albedo_color=Color(.22,.53,.76)
 glow.emission_enabled=true;glow.emission=Color(.10,.32,.62);glow.emission_energy_multiplier=.70
 glow.roughness=.44;glow.cull_mode=BaseMaterial3D.CULL_DISABLED
 # Terrain legality alone does not include every imported house/prop
 # collider. Wait for the first physical world step, then choose truly
 # capsule-clear pad footprints and a clear walk-in approach.
 set_process(false)
 call_deferred("_place_after_physics")

func _place_after_physics()->void:
 await get_tree().physics_frame
 if not is_instance_valid(game):return
 var floaters:Array=game.realm.retro_world.floaters
 for i in range(mini(floaters.size(),3)):
  var ground:=_find_ground(float([20.0,34.0,49.0][i]))
  if not ground.is_finite():continue
  var castle:Node3D=floaters[i].node
  var ground_pad:=_make_pad(self,ground,"Skyward · "+CROWN_NAMES[i])
  var return_pad:=_make_pad(castle,RETURN_LOCAL,"Return · Thornwick")
  gates.append({"index":i,"ground":ground,"castle":castle,"ground_pad":ground_pad,"return_pad":return_pad,"name":CROWN_NAMES[i]})
  game.realm.map_pins.append({"name":"Skyward · "+CROWN_NAMES[i],"x":ground.x,"z":ground.z,"poi":"shrine"})
 sites_ready=true
 print("SKYWARD22 placed ",gates.size()," safe paired waygates")
 set_process(true)

func is_visiting()->bool:
 return active_index>=0

func return_point()->Vector3:
 if active_index<0 or active_index>=gates.size():return Vector3.INF
 return gates[active_index].castle.to_global(RETURN_LOCAL)

func clear_visit()->void:
 transaction+=1
 if active_index>=0 and active_index<gates.size():
  var castle:Node3D=gates[active_index].castle
  if is_instance_valid(castle):castle.set_meta("skyward_locked",false)
 active_index=-1
 busy=false
 cooldown_until=0
 # Cancel a pending ascent as well (new game, death, loaded save).
 for entry in gates:
  if is_instance_valid(entry.castle):entry.castle.set_meta("skyward_locked",false)

func _available()->bool:
 if not sites_ready or not is_instance_valid(game) or game.mode!="play" or game.fall_death_timer>0 or game.battle.health<=0:return false
 if game._in_demon_realm() or not game.interior_kind.is_empty():return false
 if is_instance_valid(game.survival) and game.survival.active:return false
 if is_instance_valid(game.creator_editor) and game.creator_editor.flying:return false
 return not game.resting and not game.swimming

func context()->String:
 var contact:=_contact()
 if contact<0:return ""
 if game.riding:return "TALK · DISMOUNT TO USE SKYWARD GATE"
 if active_index>=0:return "TALK · RETURN TO THORNWICK"
 return "TALK · ASCEND TO "+str(gates[contact].name).to_upper()

func _contact()->int:
 if not _available():return -1
 var p:Vector3=game.player_body.global_position
 if active_index>=0:
  if active_index<gates.size() and _close(p,return_point()):return active_index
  return -1
 for i in range(gates.size()):
  if _close(p,gates[i].ground):return i
 return -1

func _close(p:Vector3,to:Vector3)->bool:
 return to.is_finite() and absf(p.y-to.y)<1.3 and Vector2(p.x-to.x,p.z-to.z).length_squared()<CONTACT_RADIUS*CONTACT_RADIUS

func try_interact()->bool:
 var i:=_contact()
 if i<0:return false
 if busy or Time.get_ticks_msec()<cooldown_until:return true
 if game.riding:
  _message("Dismount before using the Skyward Waygate.")
  return true
 if not game.grounded or game.player_body.velocity.y>1.0:
  _message("Stand on the ground to use the waygate.")
  return true
 busy=true
 transaction+=1
 var token:=transaction
 var ascend:=active_index<0
 if ascend:gates[i].castle.set_meta("skyward_locked",true)
 _cross(i,ascend,token)
 return true

func _cross(i:int,ascend:bool,token:int)->void:
 # The current bob transform is frozen before waiting one physics frame.
 # Collision queries then use the real settled world, never coordinates
 # inferred from a terrain height underneath the flying castle.
 await get_tree().physics_frame
 if not busy or token!=transaction:return
 if game.ui.overlay_open() or not _available() or game.riding or not game.grounded or _contact()!=i:
  if ascend:gates[i].castle.set_meta("skyward_locked",false)
  busy=false
  return
 var entry:Dictionary=gates[i]
 var to:Vector3=entry.castle.to_global(RETURN_LOCAL) if ascend else entry.ground
 var landing:=_land_on_actual_surface(to,ascend,.40 if ascend else 2.35)
 if not ascend and not landing.is_finite():
  # The player stood on clear footing when ascending. Dynamic caravans
  # or NPCs may occupy the marking while away; search same safe area.
  var origin:Vector3=entry.get("return_anchor",entry.ground)
  landing=_land_on_actual_surface(origin,false,3.5)
 if not landing.is_finite():
  if ascend:entry.castle.set_meta("skyward_locked",false)
  busy=false
  _message("The waygate cannot find a safe landing. Try again.")
  return
 if ascend:
  entry["return_anchor"]=game.player_body.global_position
  active_index=i
 game.lock_target=null;game.aiming=false;game.touch_look_id=-1
 if game.ui.has_method("set_locked"):game.ui.set_locked(false)
 game._teleport(landing,true)
 var ahead:Vector3=entry.castle.to_global(Vector3(0,.10,9.0)) if ascend else Vector3(game.realm.path_x(landing.z-3.0),landing.y,landing.z-3.0)
 var direction:=ahead-landing
 if Vector2(direction.x,direction.z).length()>.1:
  var yaw:=atan2(-direction.x,-direction.z)
  game.hero.rotation.y=yaw;game.camera_yaw=yaw;game.smooth_yaw=yaw
 game.pitch=.10;game.smooth_pitch=.10
 # The player remains mortal: tiny transit protection, no health/quest
 # reward, and no checkpoint mutation or replacement of saved ground.
 game.battle.invulnerability=maxf(game.battle.invulnerability,1.5)
 if not ascend:
  active_index=-1
  entry.castle.set_meta("skyward_locked",false)
 busy=false;cooldown_until=Time.get_ticks_msec()+850
 _message(("Ascended · "+str(entry.name)) if ascend else "Returned to the same Thornwick waygate.")
 if is_instance_valid(game.sound):game.sound.cue("bell",landing,-10)

func _message(text:String)->void:
 game.message=text;game.message_timer=2.7

func _land_on_actual_surface(expected:Vector3,sky:bool,radius:float=.40)->Vector3:
 if not expected.is_finite():return Vector3.INF
 var ds:=game.get_world_3d().direct_space_state
 var cap:=CapsuleShape3D.new();cap.height=1.65;cap.radius=.32
 var exclude:Array[RID]=[game.player_body.get_rid()]
 var offsets:Array[Vector3]=[Vector3.ZERO]
 for ring in [.34,.72,1.15,1.72,2.30,3.10,3.50]:
  if ring>radius:break
  for j in range(8):
   var a:float=TAU*float(j)/8.0
   offsets.append(Vector3(cos(a)*ring,0,sin(a)*ring))
 for offset in offsets:
  var q:Vector3=expected+offset
  if not sky:q.y=game.realm.height_at(q.x,q.z)
  var ray:=PhysicsRayQueryParameters3D.create(q+Vector3.UP*.60,q-Vector3.UP*.85,4,exclude)
  ray.collide_with_areas=false
  var hit:=ds.intersect_ray(ray)
  if hit.is_empty() or float(hit.normal.y)<.70:continue
  var foot:Vector3=hit.position
  if absf(foot.y-q.y)>.48:continue
  if sky and str(hit.collider.get_meta("traversal_surface",""))!="airborne_citadel":continue
  if not sky and (not game.realm.legal_position(foot) or not game.battle._safe(foot) or is_finite(game.realm.water_surface_at(foot.x,foot.z))):continue
  var body:=PhysicsShapeQueryParameters3D.new()
  body.shape=cap;body.collision_mask=1;body.exclude=exclude
  body.collide_with_areas=false;body.transform=Transform3D(Basis.IDENTITY,foot+Vector3.UP*.875)
  if ds.intersect_shape(body,1).is_empty():return foot
 return Vector3.INF

func _find_ground(center_z:float)->Vector3:
 # All portals deliberately remain in the same existing safe ordinary
 # settlement. They cannot be used to skip the storm road or story fights.
 for dz in [0.,-2.,2.,-4.,4.,-6.,6.]:
  var z:float=center_z+dz
  for ofs in [7.5,-7.5,9.5,-9.5,5.8,-5.8,11.8,-11.8]:
   var x:float=game.realm.path_x(z)+ofs
   var p:=Vector3(x,game.realm.height_at(x,z),z)
   if not game.realm.legal_position(p) or not game.battle._safe(p) or is_finite(game.realm.water_surface_at(x,z)):continue
   if absf(ofs)<game.realm.pavement_half(z)+1.25:continue
   var clear:=true
   for sample in [Vector2(1.0,0),Vector2(-1.0,0),Vector2(0,1.0),Vector2(0,-1.0),Vector2(.7,.7),Vector2(-.7,-.7)]:
    var q:=Vector3(x+sample.x,game.realm.height_at(x+sample.x,z+sample.y),z+sample.y)
    if not game.realm.legal_position(q) or absf(q.y-p.y)>.26:clear=false;break
   if not clear:continue
   for fire in game.bonfires:
    if p.distance_to(fire.position)<5.3:clear=false;break
   for door in game.interiors.outdoor_doors():
    if p.distance_to(door.position)<4.8:clear=false;break
   if is_instance_valid(game.settlement_life):
    for shop in game.settlement_life.shops:
     if p.distance_to(shop.info.position)<5.2:clear=false;break
   for gate in gates:
    if p.distance_to(gate.ground)<7.5:clear=false;break
   if not clear:continue
   # Require the full disc and an approach toward the path to have
   # actual collision clearance, not just a procedural terrain sample.
   var center:=_land_on_actual_surface(p,false,0.0)
   if not center.is_finite():continue
   for sample in [Vector2(1.10,0),Vector2(-1.10,0),Vector2(0,1.10),Vector2(0,-1.10),Vector2(-signf(ofs)*1.9,0),Vector2(-signf(ofs)*2.6,0)]:
    var q:=p+Vector3(sample.x,0,sample.y)
    q.y=game.realm.height_at(q.x,q.z)
    if not _land_on_actual_surface(q,false,0.0).is_finite():clear=false;break
   if clear:return center
 return Vector3.INF

func _make_pad(parent:Node3D,at:Vector3,title:String)->Node3D:
 var node:=Node3D.new()
 node.name="SkywardRunePad";node.position=at
 parent.add_child(node)
 # Flat visual marker, not an invisible barrier or floating collision pad.
 var disc:=CylinderMesh.new()
 disc.top_radius=1.13;disc.bottom_radius=1.13;disc.height=.035;disc.radial_segments=24;disc.rings=0
 var base:=MeshInstance3D.new();base.mesh=disc;base.material_override=stone;base.position.y=.050
 base.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;node.add_child(base)
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for j in range(32):
  var a:float=TAU*float(j)/32.0;var b:float=TAU*float(j+1)/32.0
  var p:=Vector3(cos(a),.079,sin(a));var q:=Vector3(cos(b),.079,sin(b))
  for v in [p,q*Vector3(.92,1,.92),q,p,p*Vector3(.92,1,.92),q*Vector3(.92,1,.92)]:st.add_vertex(v)
 for j in range(8):
  var angle:float=TAU*float(j)/8.0
  var f:=Vector3(cos(angle),0,sin(angle));var side:=Vector3(-f.z,0,f.x)
  var a:=f*.22+Vector3.UP*.081;var b:=f*.82+Vector3.UP*.081
  for v in [a-side*.033,b+side*.033,b-side*.033,a-side*.033,a+side*.033,b+side*.033]:st.add_vertex(v)
 st.generate_normals()
 var lines:=MeshInstance3D.new();lines.mesh=st.commit();lines.material_override=glow
 lines.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;node.add_child(lines)
 var label:=Label3D.new();label.name="WaygateTitle";label.text=title;label.position.y=1.40
 label.font_size=26;label.pixel_size=.0035;label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
 label.modulate=Color(.82,.89,1.0);label.outline_size=8;label.no_depth_test=false;label.hide()
 node.add_child(label)
 return node

func _process(_dt:float)->void:
 if not is_instance_valid(game):return
 if active_index>=0:
  if game.mode!="play" or (is_instance_valid(game.survival) and game.survival.active):clear_visit()
  elif game.grounded and game.fall_death_timer<=0 and active_index<gates.size():
   var castle:Node3D=gates[active_index].castle
   # An optional jump/fall in chill mode can land below instead of dying.
   # Clear visit and release castle lock only after actual grounded arrival.
   if game.player_body.global_position.y<castle.global_position.y-22.0:clear_visit()
 var enabled:bool=game.mode=="play" and not game._in_demon_realm() and game.interior_kind.is_empty() and (not is_instance_valid(game.survival) or not game.survival.active)
 var p:Vector3=game.hero.global_position
 for gate in gates:
  for pad in [gate.ground_pad,gate.return_pad]:
   if not is_instance_valid(pad):continue
   var show:bool=enabled and pad.global_position.distance_squared_to(p)<75.0*75.0
   if pad.visible!=show:pad.visible=show
   var label:Label3D=pad.get_node("WaygateTitle")
   var distance:float=pad.global_position.distance_squared_to(p)
   label.visible=show and distance<LABEL_RANGE*LABEL_RANGE and distance>8.0
