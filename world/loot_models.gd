extends RefCounted
## Shared low-poly physical drop models. Each distinct shape is recognizable
## from the third-person camera; materials are cached and no lights or particles.
var materials:Dictionary={}
const PILOT_ASSETS := {
 "dragon_heart":"res://assets/loot/pilot_dragon_heart.glb",
 "dragon_scales":"res://assets/loot/pilot_obsidian_scale.glb",
 "water_core":"res://assets/loot/pilot_slime_core.glb",
 "poison_core":"res://assets/loot/pilot_slime_core.glb",
 "fire_core":"res://assets/loot/pilot_slime_core.glb",
 "rusty_dagger":"res://assets/loot/pilot_goblin_dagger.glb",
 "coin_pouch":"res://assets/loot/pilot_coin_pouch.glb"
}
const ROSTER_ASSETS := {
 "ruby_soul_gem":"res://assets/loot/roster_ruby_soul_gem.glb",
 "sapphire_soul_gem":"res://assets/loot/roster_sapphire_soul_gem.glb",
 "mana_crystal":"res://assets/loot/roster_mana_crystal.glb",
 "dragon_fang":"res://assets/loot/roster_dragon_fang.glb",
 "skull":"res://assets/loot/roster_skull_bones.glb",
 "health_potion":"res://assets/loot/roster_crimson_health_potion.glb",
 "void_orb":"res://assets/loot/roster_shadow_essence_orb.glb",
 "rune_stone":"res://assets/loot/roster_rune_stone_tablet.glb",
 "dragon_claw":"res://assets/loot/roster_dark_iron_claw.glb",
 "demon_core":"res://assets/loot/roster_demon_core.glb",
 "abyssal_shard":"res://assets/loot/roster_abyssal_shard.glb",
 "eclipse_crown":"res://assets/loot/roster_eclipse_crown.glb",
 "demon_king_crown":"res://assets/loot/roster_eclipse_crown.glb"
}
var pilot_scenes:Dictionary={}
func _pilot_model(id:String)->Node3D:
 if not PILOT_ASSETS.has(id) and not ROSTER_ASSETS.has(id):return null
 var path:String=str(PILOT_ASSETS.get(id,ROSTER_ASSETS.get(id,"")))
 if not pilot_scenes.has(path):
  if ResourceLoader.exists(path):pilot_scenes[path]=load(path)
  elif FileAccess.file_exists(path):
   # Source checkout run before editor import: use the same native glTF parser.
   # Normal exported/mobile builds use pre-imported PackedScene above.
   var doc:=GLTFDocument.new()
   var state:=GLTFState.new()
   if doc.append_from_file(path,state)!=OK:return null
   var authored:Node=doc.generate_scene(state)
   var scene:=PackedScene.new()
   if scene.pack(authored)!=OK:authored.free();return null
   authored.free();pilot_scenes[path]=scene
  else:return null
 var packed:PackedScene=pilot_scenes[path]
 var art:Node3D=packed.instantiate()
 art.name=id;art.set_meta("authored_asset",path)
 if PILOT_ASSETS.has(id):art.set_meta("pilot_asset",path)
 else:art.set_meta("roster_asset",path)
 for node in art.find_children("*","MeshInstance3D",true,false):
  var mesh:=node as MeshInstance3D
  mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  if id in ["water_core","fire_core","poison_core"]:
   var tint:=Color("#38b4ff") if id=="water_core" else (Color("#ff7634") if id=="fire_core" else Color("#8cef31"))
   for i in range(mesh.mesh.get_surface_count()):
    var base:=mesh.get_active_material(i) as BaseMaterial3D
    if not is_instance_valid(base):continue
    var m:=base.duplicate() as BaseMaterial3D
    var original_alpha:=m.albedo_color.a
    m.albedo_color=tint.darkened(.2);m.albedo_color.a=original_alpha
    if m.emission_enabled:m.emission=tint
    mesh.set_surface_override_material(i,m)
 return art
var meshes:Dictionary={}
var weathering:Texture2D
var normal_weathering:Texture2D
func _weather()->void:
 if is_instance_valid(weathering):return
 var grain:=FastNoiseLite.new();grain.seed=1832;grain.frequency=.16;grain.fractal_octaves=3
 var base:=Image.create(96,96,false,Image.FORMAT_RGB8)
 var normal:=Image.create(96,96,false,Image.FORMAT_RGB8)
 for y in range(96):
  for x in range(96):
   var sample:=grain.get_noise_2d(x,y)
   var v:=clampf(.76+sample*.5,.34,1.)
   base.set_pixel(x,y,Color(v,v,v))
   var normal_vec:=Vector3((sample-grain.get_noise_2d(x+1,y))*.75,(sample-grain.get_noise_2d(x,y+1))*.75,1.).normalized()
   normal.set_pixel(x,y,Color(normal_vec.x*.5+.5,normal_vec.y*.5+.5,normal_vec.z*.5+.5))
 weathering=ImageTexture.create_from_image(base)
 normal_weathering=ImageTexture.create_from_image(normal)
func _m(id:String,col:Color,metal:float=0.0,rough:float=.45)->StandardMaterial3D:
 if materials.has(id):return materials[id]
 var m:=StandardMaterial3D.new();m.albedo_color=col;m.metallic=metal;m.roughness=rough
 if rough>.46:
  _weather();m.albedo_texture=weathering;m.normal_enabled=true;m.normal_texture=normal_weathering;m.normal_scale=.72
 materials[id]=m;return m
func _part(parent:Node3D,mesh:Mesh,mat:Material,pos:Vector3,scale_:Vector3=Vector3.ONE,rot:Vector3=Vector3.ZERO)->MeshInstance3D:
 var n:=MeshInstance3D.new();n.mesh=mesh;n.material_override=mat;n.position=pos;n.scale=scale_;n.rotation=rot
 n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;parent.add_child(n);return n
func _sphere()->Mesh:
 if not meshes.has("sphere"):
  var m:=SphereMesh.new();m.radius=.5;m.height=1.;m.radial_segments=16;m.rings=9;meshes["sphere"]=m
 return meshes.sphere
func _box()->Mesh:
 if not meshes.has("box"):
  var m:=BoxMesh.new();m.size=Vector3.ONE;meshes["box"]=m
 return meshes.box
func _cylinder()->Mesh:
 if not meshes.has("cylinder"):
  var m:=CylinderMesh.new();m.height=1.;m.top_radius=.5;m.bottom_radius=.5;m.radial_segments=12;meshes["cylinder"]=m
 return meshes.cylinder
func _cone()->Mesh:
 if not meshes.has("cone"):
  var m:=CylinderMesh.new();m.height=1.;m.top_radius=.01;m.bottom_radius=.5;m.radial_segments=9;meshes["cone"]=m
 return meshes.cone
func _crystal()->Mesh:
 if meshes.has("crystal"):return meshes.crystal
 var s:=SurfaceTool.new();s.begin(Mesh.PRIMITIVE_TRIANGLES);s.set_smooth_group(-1)
 var rings:Array=[]
 for ring in [[.0,-.35],[.34,-.08],[.39,.12],[.23,.34]]:
  var points:Array=[]
  for i in range(6):
   var a:float=float(i)*TAU/6.
   points.append(Vector3(cos(a)*float(ring[0]),float(ring[1]),sin(a)*float(ring[0])))
  rings.append(points)
 for k in range(3):
  for i in range(6):
   var j:int=(i+1)%6
   for p in [rings[k][i],rings[k+1][i],rings[k+1][j],rings[k][i],rings[k+1][j],rings[k][j]]:s.add_vertex(p)
 for i in range(6):
  for p in [Vector3(0,.34,0),rings[3][(i+1)%6],rings[3][i]]:s.add_vertex(p)
 s.generate_normals();meshes["crystal"]=s.commit()
 return meshes.crystal
func _claw()->Mesh:
 if meshes.has("claw"):return meshes.claw
 # Eight rings follow a curled organic taper: broad broken base, narrow tip.
 var s:=SurfaceTool.new();s.begin(Mesh.PRIMITIVE_TRIANGLES)
 var rings:Array=[]
 for j in range(9):
  var t:=float(j)/8.0;var angle:=t*1.7
  var p:=Vector3(sin(angle)*.43,0.0,(1.0-cos(angle))*.56)
  var right:=Vector3(-sin(angle),0.,cos(angle));var r:float=.14*pow(1.0-t,.8)+.004
  var ring:Array=[]
  for i in range(8):
   var a:float=i*TAU/8.
   ring.append(p+right*cos(a)*r+Vector3.UP*sin(a)*r)
  rings.append(ring)
 for k in range(8):
  for i in range(8):
   var j:int=(i+1)%8
   for p in [rings[k][i],rings[k+1][i],rings[k+1][j],rings[k][i],rings[k+1][j],rings[k][j]]:s.add_vertex(p)
 s.generate_normals();meshes["claw"]=s.commit();return meshes.claw
func _glow(id:String,color:Color,metal:float=.25)->StandardMaterial3D:
 var m:=_m(id,color,metal,.26)
 m.emission_enabled=true;m.emission=color;m.emission_energy_multiplier=.36
 return m
func _cluster(n:Node3D,mat:Material)->void:
 for i in range(4):
  var a:=float(i)*2.4
  var k:=1.2 if i==0 else .65
  _part(n,_crystal(),mat,Vector3(cos(a)*.14,.27*k,sin(a)*.14),Vector3(.52*k,.92*k,.52*k),Vector3(.23*sin(a),a,.26*cos(a)))
func _blade()->Mesh:
 if meshes.has("blade"):return meshes.blade
 var s:=SurfaceTool.new();s.begin(Mesh.PRIMITIVE_TRIANGLES);s.set_smooth_group(-1)
 var pts:Array[Vector3]=[Vector3(0,0,-.47),Vector3(-.095,0,-.28),Vector3(-.067,0,-.10),Vector3(-.11,0,.04),Vector3(-.077,0,.12),Vector3(.083,0,.12),Vector3(.10,0,-.03),Vector3(.065,0,-.27)]
 for i in range(pts.size()):
  var j:=(i+1)%pts.size()
  for q in [pts[j],pts[i],Vector3(0,.045,-.13),pts[i],pts[j],Vector3(0,-.025,-.13)]:s.add_vertex(q)
 s.generate_normals();meshes["blade"]=s.commit();return meshes.blade
func _coin_stack(n:Node3D,mat:Material,p:Vector3,count:int)->void:
 var stamp:=_m("coin_stamp",Color("#8f5926"),.68,.45)
 for i in range(count):
  _part(n,_cylinder(),mat,p+Vector3.UP*(.022+.037*i),Vector3(.22,.037,.22))
 _part(n,_cylinder(),stamp,p+Vector3.UP*(.044+.037*(count-1)),Vector3(.15,.006,.15))
 _part(n,_cylinder(),mat,p+Vector3.UP*(.049+.037*(count-1)),Vector3(.08,.006,.08))
func _batch(n:Node3D)->void:
 # Repeated coin, crystal, scale and tooth meshes share one MultiMesh draw.
 var groups:Dictionary={}
 for c in n.get_children():
  if c is MeshInstance3D:
   var key:=str(c.mesh.get_instance_id())+":"+str(c.material_override.get_instance_id())
   if not groups.has(key):groups[key]=[]
   groups[key].append(c)
 for key in groups:
  var parts:Array=groups[key]
  if parts.size()<3:continue
  var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D
  mm.mesh=parts[0].mesh;mm.instance_count=parts.size()
  var inst:=MultiMeshInstance3D.new();inst.multimesh=mm;inst.material_override=parts[0].material_override
  inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  n.add_child(inst)
  for i in range(parts.size()):
   mm.set_instance_transform(i,parts[i].transform)
   parts[i].free()
func create(id:String)->Node3D:
 var pilot:=_pilot_model(id)
 if is_instance_valid(pilot):return pilot
 var n:=Node3D.new();n.name=id
 var iron:=_m("iron",Color("#555761"),.72,.53)
 var steel:=_m("steel",Color("#c7d3d7"),.85,.24)
 var gold:=_m("gold",Color("#d6a13e"),.8,.30)
 match id:
  "coin","gold_hoard":
   for i in range(4 if id=="coin" else 7):
    var a:=float(i)*2.39
    _coin_stack(n,gold,Vector3(cos(a)*.24,0,sin(a)*.24),1+i%2 if id=="coin" else 2+i%4)
  "coin_pouch":
   var leather:=_m("pouch",Color("#69412a"),.02,.87)
   _part(n,_sphere(),leather,Vector3(0,.19,0),Vector3(.44,.40,.34))
   _part(n,_cylinder(),leather,Vector3(0,.42,0),Vector3(.22,.17,.22))
   var cord:=_m("cord",Color("#b28d63"),.0,.8)
   _part(n,_cylinder(),cord,Vector3(0,.36,0),Vector3(.25,.033,.25))
   _part(n,_sphere(),cord,Vector3(.105,.35,.06),Vector3(.07,.08,.06))
   _coin_stack(n,gold,Vector3(.29,0,.14),2)
  "rusty_dagger":
   var rust:=_m("rusted_iron",Color("#997763"),.60,.72)
   _part(n,_blade(),rust,Vector3(0,.09,0))
   _part(n,_box(),iron,Vector3(0,.09,.13),Vector3(.34,.07,.065))
   var leather:=_m("dagger_grip",Color("#493429"),.0,.84)
   _part(n,_cylinder(),leather,Vector3(0,.09,.25),Vector3(.10,.25,.10),Vector3(PI/2,0,0))
   for i in range(5):_part(n,_cylinder(),gold if i==0 else leather,Vector3(0,.09,.15+.035*i),Vector3(.113,.016,.113),Vector3(PI/2,0,0))
   _part(n,_sphere(),rust,Vector3(0,.09,.41),Vector3(.14,.12,.13))
  "skull":
   var bone:=_m("skull_ivory",Color("#b1a18b"),.0,.7)
   var shadow:=_m("socket",Color("#171412"),.0,.95)
   _part(n,_sphere(),bone,Vector3(0,.25,0),Vector3(.42,.44,.35))
   _part(n,_sphere(),bone,Vector3(0,.105,.11),Vector3(.28,.18,.25))
   for i in [-1,1]:_part(n,_sphere(),shadow,Vector3(i*.105,.24,.154),Vector3(.135,.13,.055))
   _part(n,_cone(),shadow,Vector3(0,.15,.19),Vector3(.06,.10,.045))
   for i in range(6):_part(n,_box(),bone,Vector3((i-2.5)*.038,.09,.23),Vector3(.029,.068,.05))
   for a in [-.85,.85]:
    var b:=Node3D.new();n.add_child(b);b.rotation.y=a
    _part(b,_cylinder(),bone,Vector3(0,.075,0),Vector3(.06,.63,.06),Vector3(PI/2,0,0))
    for z in [-.30,.30]:_part(b,_sphere(),bone,Vector3(0,.075,z),Vector3(.12,.12,.12))
  "health_potion","venom_sac","slime_gel":
   var col:=Color("#a8293b") if id=="health_potion" else (Color("#63b83b") if id=="venom_sac" else Color("#4c84ac"))
   var liquid:=_glow(id+"_liquid",col,.05)
   var glass:=_m(id+"_glass",col.lightened(.25),.16,.14)
   glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;glass.albedo_color.a=.58
   _part(n,_sphere(),liquid,Vector3(0,.19,0),Vector3(.31,.32,.31))
   _part(n,_sphere(),glass,Vector3(0,.21,0),Vector3(.37,.4,.37))
   if id=="health_potion":
    _part(n,_cylinder(),glass,Vector3(0,.42,0),Vector3(.13,.16,.13))
    _part(n,_cylinder(),_m("cork",Color("#bd8d58"),.0,.88),Vector3(0,.51,0),Vector3(.15,.07,.15))
  "rune_stone","gargoyle_stone","legendary_relic":
   var rock:=_m("rune_rock",Color("#454d59"),.18,.72)
   _part(n,_box(),rock,Vector3(0,.115,0),Vector3(.37,.20,.51),Vector3(.12,.22,.06))
   var cyan:=_glow("rune_inlay",Color("#49d3fc") if id!="legendary_relic" else Color("#ffbc43"))
   for i in range(3):
    var z:=(i-1)*.14
    _part(n,_box(),cyan,Vector3(0,.224,z),Vector3(.027,.014,.09),Vector3(0,.22,0))
    _part(n,_box(),cyan,Vector3(.037,.226,z),Vector3(.12,.014,.018),Vector3(0,.72,0))
  "mana_crystal","water_core","poison_core","fire_core","golden_gem","ruby_soul_gem","sapphire_soul_gem","hellfire_core","treant_core","obsidian_shard":
   var colors={"mana_crystal":"#42df8c","water_core":"#3ec6ff","poison_core":"#99cc38","fire_core":"#ff7935","golden_gem":"#f5c34a","ruby_soul_gem":"#e93c57","sapphire_soul_gem":"#526df5","hellfire_core":"#ff4e26","treant_core":"#8e9b44","obsidian_shard":"#3e395b"}
   _cluster(n,_glow(id,Color(colors[id])))
  "void_orb","demon_essence":
   var col:=Color("#883bce") if id=="void_orb" else Color("#f14445")
   var orb:=_glow(id,col)
   _part(n,_sphere(),orb,Vector3(0,.24,0),Vector3(.36,.36,.36))
   var band:=TorusMesh.new();band.inner_radius=.16;band.outer_radius=.23;band.rings=12;band.ring_segments=8
   for i in range(3):_part(n,band,_m(id+"_rings",col.lightened(.15),.65,.35),Vector3(0,.24,0),Vector3.ONE,Vector3(i*.7,i*.5,i*.8))
  "dragon_scales":
   for row in range(3):
    for col in range(3):
     var shade:=Color("#393647").lightened((row+col)%3*.09)
     _part(n,_crystal(),_m("onyx_scale_%d"%((row+col)%3),shade,.75,.28),Vector3((col-1)*.16,.08+row*.037,(row-1)*.15),Vector3(.27,.15,.32),Vector3(.9,0,.12))
  "dragon_fang","beast_fang","minotaur_horn":
   _part(n,_claw(),_m("ivory_fang",Color("#ddc7a0"),.1,.48),Vector3(-.22,.16,-.24))
   if id=="dragon_fang":
    _part(n,_cylinder(),gold,Vector3(-.21,.16,-.24),Vector3(.28,.085,.28),Vector3(PI/2,0,0))
  "slime_crown","demon_king_crown":
   _part(n,_cylinder(),gold,Vector3(0,.10,0),Vector3(.48,.18,.48))
   for i in range(6):
    var a:=i*TAU/6
    _part(n,_cone(),gold,Vector3(cos(a)*.19,.28,sin(a)*.19),Vector3(.12,.22,.12))
   _part(n,_crystal(),_glow("crown_gem",Color("#e83d42") if id=="demon_king_crown" else Color("#3f97f0")),Vector3(0,.22,.22),Vector3(.25,.32,.17))
  "dragon_heart":
   var red:=_m("heart",Color("#821d29"),.05,.29)
   var dark:=_glow("heart_dark",Color("#9e2420"),.05)
   _part(n,_sphere(),red,Vector3(0,.25,0),Vector3(.44,.52,.35),Vector3(.18,0,-.3))
   _part(n,_sphere(),red,Vector3(.19,.30,.02),Vector3(.33,.36,.32),Vector3(.1,0,.25))
   _part(n,_sphere(),dark,Vector3(-.06,.12,.06),Vector3(.22,.24,.22))
   var ember:=_glow("heart_ember",Color("#f94c1a"),.05)
   for i in range(4):
    _part(n,_cylinder(),ember,Vector3(-.12+i*.07,.22+absf(i-1)*.03,.16),Vector3(.018,.22,.018),Vector3(.12,0,(i-1)*.28))
   for i in range(3):
    _part(n,_cylinder(),dark,Vector3(-.12+float(i)*.12,.46,.02),Vector3(.095,.20,.095),Vector3(.25,0,(i-1)*.4))
    _part(n,_cylinder(),red,Vector3(-.13+float(i)*.13,.55,.055),Vector3(.118,.045,.118))
  "dragon_claw":
   var keratin:=_m("talon_keratin",Color("#3a3434"),.22,.47)
   var scutes:=_m("talon_scales",Color("#45404b"),.52,.52)
   _part(n,_sphere(),scutes,Vector3(-.14,.14,-.09),Vector3(.34,.24,.31))
   for i in range(3):
    var z:float=(i-1)*.17
    _part(n,_claw(),keratin,Vector3(-.06,.105,z-.1),Vector3(.6,.67,.72),Vector3(0,(i-1)*.32,0))
    for j in range(3):
     _part(n,_crystal(),scutes,Vector3(-.20+.09*j,.205,z*.75),Vector3(.15,.085,.16),Vector3(.6,0,0))
  "dragon_gem":
   var crystal:=_m("gem",Color("#2eacc0"),.48,.16)
   crystal.emission_enabled=true;crystal.emission=Color("#1f7585");crystal.emission_energy_multiplier=.16
   _part(n,_crystal(),crystal,Vector3(0,.26,0),Vector3(.76,.76,.76),Vector3(.23,.3,.20))
  "dragon_sword","survivor_sword","iron_sword","crystal_sword":
   if id=="crystal_sword":steel=_glow("crystal_weapon",Color("#58c2e6"),.31)
   # Full blade, crossguard, leather grip, ring and raised central fuller.
   _part(n,_box(),steel,Vector3(0,.075,-.13),Vector3(.16,.055,.83))
   _part(n,_cone(),steel,Vector3(0,.075,-.60),Vector3(.16,.22,.055),Vector3(-PI/2,0,0))
   _part(n,_box(),iron,Vector3(0,.111,-.12),Vector3(.035,.02,.68))
   _part(n,_box(),gold,Vector3(0,.105,.33),Vector3(.45,.115,.075))
   _part(n,_cylinder(),_m("leather",Color("#352b27"),.1,.77),Vector3(0,.09,.50),Vector3(.085,.28,.085),Vector3(PI/2,0,0))
   _part(n,_sphere(),gold,Vector3(0,.09,.66),Vector3(.13,.13,.13))
  "dragon_armor","field_armor","bone_armor","silver_armor","gold_armor","crystal_armor":
   var scale_mat:=_m("scale_"+id,Color("#d3dde8") if id=="silver_armor" else (Color("#d6ad4b") if id=="gold_armor" else (Color("#72cfee") if id=="crystal_armor" else Color("#5a3743"))),.72,.35)
   _part(n,_sphere(),iron,Vector3(0,.17,0),Vector3(.78,.28,.64))
   _part(n,_sphere(),scale_mat,Vector3(-.40,.15,-.12),Vector3(.29,.26,.35))
   _part(n,_sphere(),scale_mat,Vector3(.40,.15,-.12),Vector3(.29,.26,.35))
   for row in range(3):
    for col in range(3):
     _part(n,_sphere(),scale_mat,Vector3((col-1)*.19,.30-absf(col-1)*.04,(row-1)*.16),Vector3(.24,.07,.24))
   _part(n,_box(),gold,Vector3(0,.27,.30),Vector3(.63,.05,.06))
  "goblin_scrap","scrap_metal":
   for i in range(3):
    _part(n,_box(),iron,Vector3((i-1)*.15,.065,i%2*.12),Vector3(.18,.11,.32),Vector3(.11*i,.75*i,.18*i))
  "goblin_ear":
   var green:=_m("ear",Color("#647646"),.02,.73)
   _part(n,_sphere(),green,Vector3(0,.09,0),Vector3(.29,.13,.45),Vector3(0,.45,.2))
   _part(n,_cone(),green,Vector3(.09,.11,-.18),Vector3(.24,.27,.10),Vector3(-PI/2,0,-.35))
   _part(n,_sphere(),_m("ear_inner",Color("#825346"),.0,.65),Vector3(0,.15,-.03),Vector3(.13,.032,.22))
  "bone":
   var bone:=_m("bone",Color("#d0c8a9"),.05,.62)
   _part(n,_cylinder(),bone,Vector3(0,.105,0),Vector3(.10,.58,.10),Vector3(PI/2,0,0))
   for side in [-1,1]:
    _part(n,_sphere(),bone,Vector3(0,.10,side*.28),Vector3(.18,.18,.19))
  "bandage":
   _part(n,_cylinder(),_m("cloth",Color("#d7d0ae"),0.,.92),Vector3(0,.12,0),Vector3(.26,.30,.26),Vector3(PI/2,0,0))
  _:
   _part(n,_cylinder(),_m("bottle",Color("#856743"),.05,.4),Vector3(0,.21,0),Vector3(.20,.42,.20))
 if DisplayServer.get_name()!="headless":_batch(n)
 return n
