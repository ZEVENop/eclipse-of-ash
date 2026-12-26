extends Node3D
const Presentation=preload("res://world/npc_presentation_v22.gd")
const Actor=preload("res://combat/actor.gd")
var game:Node3D
var shops:Array[Dictionary]=[]
var guards:Array[Dictionary]=[]

func build(owner:Node3D)->void:
 game=owner
 if not is_instance_valid(game.villages):return
 if game.villages.has_method("merchant_points"):
  for info in game.villages.merchant_points():
   var p:Vector3=info.position
   var role:String=str(info.type)
   var visual_role:String=Presentation.role_for(role)
   var actor:=Actor.new();add_child(actor)
   actor.configure(Presentation.model(visual_role),"npc",100,p)
   Presentation.configure(actor,visual_role)
   actor.rotation.y=0
   shops.append({"info":info,"actor":actor})
   Presentation.make_label(actor,str(info.name),float(actor.get_meta("npc_portrait_height",1.8)))
 if game.villages.has_method("guard_routes"):
  for data in game.villages.guard_routes():
   var route:Array=data.points
   if route.size()<2:continue
   var actor:=Actor.new();add_child(actor)
   var types:=["royal_sentinel","royal_archer","royal_pikeman","royal_captain"]
   var models:=["Kingdom Swordsman","Kingdom Archer","Kingdom Spearman","Watch Captain"]
   var idx:=guards.size()%types.size()
   actor.configure("res://assets/actors/"+types[idx]+".glb","guard",100,route[0])
   actor.set_meta("npc_portrait_height",1.9)
   Presentation.make_label(actor,models[idx],1.9,Color(.72,.86,.91))
   guards.append({"actor":actor,"path":route,"index":1,"dir":1,"cool":0.0,"role":("bow" if idx==1 else "blade"),"name":str(data.name)})

func nearest_merchant(p:Vector3,limit:float=3.3)->Dictionary:
 var best:Dictionary={};var d:=limit
 for item in shops:
  var pos:Vector3=item.info.position
  var dist:=p.distance_to(pos)
  if dist<d:best=item.info;d=dist
 for guard in guards:
  var pos:Vector3=guard.actor.position;var dist:=p.distance_to(pos)
  if dist<d:best={"type":"guard","name":str(guard.name),"position":pos};d=dist
 return best

func update_life(dt:float)->void:
 if not is_instance_valid(game):return
 var context:Dictionary=nearest_merchant(game.hero.position,4.6) if game.interior_kind.is_empty() and not game.ui.overlay_open() else {}
 for item in shops:
  var a:Node3D=item.actor
  a.visible=game.hero.position.distance_squared_to(a.position)<58.0*58.0
  if a.rig and is_instance_valid(a.rig.player):a.rig.player.active=a.visible
  if a.visible:Presentation.idle(a,dt)
  Presentation.label_update(a,game.hero.position,not context.is_empty() and str(context.get("name",""))==str(item.info.name) and context.get("position",Vector3.INF).distance_to(a.position)<.2)
 for item in guards:
  var a:Node3D=item.actor
  a.visible=game.hero.position.distance_squared_to(a.position)<70.0*70.0
  if a.rig and is_instance_valid(a.rig.player):a.rig.player.active=a.visible
  Presentation.label_update(a,game.hero.position,not context.is_empty() and str(context.get("type",""))=="guard" and context.get("position",Vector3.INF).distance_to(a.position)<.2)
  if not a.visible:continue
  var route:Array=item.path
  var q:Vector3=route[int(item.index)]
  var d:=q-a.position;d.y=0
  var walking:=false
  if d.length()<.24:
   if int(item.index)==route.size()-1:item.dir=-1
   elif int(item.index)==0:item.dir=1
   item.index=int(item.index)+int(item.dir)
  else:
   d=d.normalized()
   var dest:Vector3=a.position+d*dt*1.25
   dest.y=game.realm.height_at(dest.x,dest.z)
   if absf(dest.y-a.position.y)<.45:
    var ray:=PhysicsRayQueryParameters3D.create(a.position+Vector3.UP*.7,dest+Vector3.UP*.7,1)
    if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
     a.position=dest
     a.rotation.y=lerp_angle(a.rotation.y,atan2(-d.x,-d.z),1-exp(-dt*7))
     walking=true
  item.cool=maxf(0.0,float(item.cool)-dt)
  if not game.campaign.chill and item.cool<=0:
   for e in game.battle.enemies:
    var ranged:bool=item.role=="bow"
    if e.dead or not e.visible or e.position.distance_to(a.position)>(10.0 if ranged else 3.3):continue
    if ranged:
     a.trigger_anim("ranged")
     var origin:=a.position+Vector3.UP*1.2
     game.battle.launch(origin,e.position+Vector3.UP*.8-origin,true,12.0,"arrow")
    else:
     a.trigger_anim("attack");game.battle.damage_enemy(e,16)
    item.cool=2.4;break
  a.anim(dt,walking,1.0,false,1.25 if walking else 0.0)
