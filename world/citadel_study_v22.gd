extends Node3D
## Original furnished sky-citadel study. Coordinates match the actual
## cathedral deck (y=.10), front arch +Z, original rear plane z=-13.6.
## All furniture stays out of the center aisle and flight/entry lanes.
## Static local mesh template is shared by all three castles.
const TRAVERSAL=preload("res://world/traversal_surfaces_v19.gd")
const BOTTLES=preload("res://core/potion_drink_v19.gd")
static var shared_meshes:Dictionary={}
static var shared_colliders:Array[Dictionary]=[]
var builders:Dictionary={}
var materials:Dictionary={}
var bottle_parts:Dictionary={}
var visual_root:Node3D
var solids:StaticBody3D
var lamps:Array[OmniLight3D]=[]
var detail_visible:=true
var resident_prop_count:=0

func build()->void:
 name="CitadelStudyInterior"
 if shared_meshes.is_empty():_create_template()
 visual_root=Node3D.new();visual_root.name="BatchedStudyVisuals";add_child(visual_root);visual_root.hide()
 solids=StaticBody3D.new();solids.name="StudyFurnitureAndRearWallSolids";add_child(solids)
 TRAVERSAL.tag(solids,"citadel_study_furniture")
 for key in shared_meshes:
  var record:Dictionary=shared_meshes[key]
  var m:=MeshInstance3D.new();m.name=str(key)
  m.mesh=record.mesh
  m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  (self if record.structural else visual_root).add_child(m)
 for spec in shared_colliders:
  var shape:=CollisionShape3D.new()
  shape.shape=spec.shape;shape.transform=spec.transform
  solids.add_child(shape)
 # Lights come from actual study sconces and the ritual altar. No shadow
 # maps or particles, and only the nearest lights update/render.
 for data in [
  {"p":Vector3(-4.9,2.3,-1.8),"color":Color(1,.60,.26),"energy":1.8},
  {"p":Vector3(4.9,2.3,-1.8),"color":Color(1,.57,.24),"energy":1.8},
  {"p":Vector3(0,3.4,-10.0),"color":Color(.45,.66,1.0),"energy":1.35}
 ]:
  var l:=OmniLight3D.new()
  l.position=data.p;l.light_color=data.color;l.light_energy=data.energy
  l.omni_range=11.5;l.omni_attenuation=1.16;l.shadow_enabled=false
  l.visible=false
  add_child(l);lamps.append(l)
 resident_prop_count=18
 set_meta("rear_wall_closed",true)
 set_meta("study_prop_count",resident_prop_count)
 set_meta("batched_material_draws",shared_meshes.size())

func update_view(viewer:Vector3,quality:String="medium",pressure:bool=false)->void:
 var distance:float=global_position.distance_to(viewer)
 var range_:float=95.0 if quality=="high" else (52.0 if quality=="low" else 67.0)
 if pressure:range_=52.0
 # Keep the completed rear wall/window always visible with castle root.
 # Only the enclosed smaller furniture and floor decoration are culled.
 var local_viewer:Vector3=to_local(viewer)
 detail_visible=distance<range_ and local_viewer.y> -10.0 and local_viewer.y<38.0
 if visual_root.visible!=detail_visible:visual_root.visible=detail_visible
 var near:Array[Dictionary]=[]
 for l in lamps:
  var d:float=l.global_position.distance_squared_to(viewer)
  if detail_visible and d<23.0*23.0:near.append({"light":l,"dist":d})
 near.sort_custom(func(a,b):return a.dist<b.dist)
 var max_lights:int=3 if quality=="high" else (1 if quality=="low" or pressure else 2)
 var selected:Array[OmniLight3D]=[]
 for i in range(mini(max_lights,near.size())):selected.append(near[i].light)
 for l in lamps:
  var on:bool=l in selected
  if l.visible!=on:l.visible=on

func _mat(key:String,color:Color,texture:String="",rough:float=.8,metal:float=0.0)->StandardMaterial3D:
 var m:=StandardMaterial3D.new()
 m.resource_name="Study_"+key
 m.albedo_color=color;m.roughness=rough;m.metallic=metal;m.metallic_specular=.30
 if not texture.is_empty():m.albedo_texture=load(texture)
 m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
 materials[key]=m
 return m

func _create_template()->void:
 var mortar:=_mat("rear_masonry",Color(.80,.78,.75),"res://assets/pbr/castle_brick_01_diff.jpg")
 mortar.uv1_triplanar=true;mortar.uv1_world_triplanar=true;mortar.uv1_scale=Vector3.ONE*.48
 var trim:=_mat("carved_trim",Color(.62,.60,.57),"res://assets/world/cathedral_CutLimestone.png")
 var stone:=_mat("dark_stone",Color(.44,.45,.46),"res://assets/pbr/castle_brick_01_diff.jpg")
 stone.uv1_triplanar=true;stone.uv1_world_triplanar=true;stone.uv1_scale=Vector3.ONE*.55
 var floor:=_mat("flagstone",Color(.43,.45,.49),"res://assets/pbr/cobblestone_floor_04_diff.jpg",.88)
 floor.uv1_scale=Vector3(6,8,1)
 var carpet:=_mat("midnight_weave",Color(.15,.20,.31),"res://assets/world/tower_Cloth.png",.99)
 carpet.uv1_scale=Vector3(2,5,1)
 var gold:=_mat("gold",Color(.52,.38,.16),"",.52,.48)
 gold.cull_mode=BaseMaterial3D.CULL_DISABLED
 _mat("wood",Color(.64,.48,.32),"res://assets/pbr/wood_planks_dirt_diff.jpg",.87)
 _mat("wood_shadow",Color(.28,.19,.13),"res://assets/pbr/wood_planks_dirt_diff.jpg",.91)
 _mat("book_blue",Color(.11,.17,.26),"",.82)
 _mat("book_burgundy",Color(.28,.08,.10),"",.82)
 _mat("book_green",Color(.10,.22,.16),"",.82)
 _mat("paper",Color(.73,.65,.48),"",.93)
 _mat("ink",Color(.055,.045,.032),"",.9)
 var candle:=_mat("candle",Color(.80,.67,.44),"",.76)
 var flame:=_mat("wick_flame",Color(.98,.63,.16),"",.45)
 flame.emission_enabled=true;flame.emission=Color(1,.44,.07);flame.emission_energy_multiplier=.8
 var gem:=_mat("altar_crystal",Color(.12,.35,.60),"",.32,.08)
 gem.emission_enabled=true;gem.emission=Color(.08,.35,.62);gem.emission_energy_multiplier=.65
 var window:=_mat("rear_leaded_glass",Color(.85,.71,.47),"res://assets/world/gothic_leaded_glass_v22.png",.38)
 window.cull_mode=BaseMaterial3D.CULL_DISABLED
 window.emission_enabled=true;window.emission_texture=window.albedo_texture;window.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
 window.emission=Color(1,.63,.30);window.emission_energy_multiplier=.65
 # Original cathedral model's rear lower rectangular wall was absent:
 # actual measured side masonry x +/-8.45, rear z=-13.6 and spring y=6.43.
 # Refill precisely this missing rectangle and existing pointed aperture.
 # Front entrance arch remains open and all terrace/side access is preserved.
 _box(Vector3(0,3.275,-13.52),Vector3(16.82,6.35,.34),"rear_masonry",true,true)
 _box(Vector3(0,6.29,-13.31),Vector3(16.75,.24,.18),"carved_trim",false,true)
 var arch:=_window_mesh()
 _add(arch,Transform3D.IDENTITY,"rear_leaded_glass",true)
 var shape:=arch.create_trimesh_shape()
 shape.backface_collision=true
 shared_colliders.append({"shape":shape,"transform":Transform3D.IDENTITY})
 # Beveled visual frame follows the authored rear lancet. It overlaps the
 # existing cut-stone frame, not the opening or anyone's floor path.
 _box(Vector3(0,6.44,-13.20),Vector3(5.30,.24,.27),"carved_trim",false,true)
 _box(Vector3(0,10.15,-13.23),Vector3(.11,7.2,.12),"gold",false,true)
 # Solid low back wall uses an inset carved-panel arrangement behind altar.
 _box(Vector3(0,2.88,-13.27),Vector3(5.0,5.2,.20),"dark_stone",false,true)
 for side in [-1.0,1.0]:
  _box(Vector3(side*2.58,2.64,-13.11),Vector3(.35,5.1,.38),"carved_trim",false,true)
  _box(Vector3(side*5.76,1.9,-13.30),Vector3(.40,3.6,.28),"carved_trim",false,true)
  _box(Vector3(side*5.76,3.56,-13.12),Vector3(3.1,.17,.24),"carved_trim",false,true)
 _box(Vector3(0,5.35,-13.13),Vector3(5.5,.20,.24),"carved_trim",false,true)
 # Seal the narrow rear wall/roof seam inside the existing roof profile.
 _box(Vector3(0,19.34,-13.49),Vector3(16.75,.34,.24),"carved_trim",false,true)
 # Thin inlays lie over existing continuous solid slate deck. They have no
 # additional collision steps, because their thickness is only decorative.
 _plane(Vector3(0,.116,-2.15),Vector2(15.0,20.1),"flagstone")
 _plane(Vector3(0,.137,.7),Vector2(3.7,13.4),"midnight_weave")
 for side in [-1.0,1.0]:
  _box(Vector3(side*1.83,.143,.7),Vector3(.06,.008,13.4),"gold")
 for z in [-6.0,7.4]:_box(Vector3(0,.143,z),Vector3(3.7,.008,.065),"gold")
 _inlaid_sigil(Vector3(0,.151,-5.0),1.30)
 # Two side study bays plus wall shelves; center x +/-2.6 is completely
 # empty. The side resident lanes x +/-2.8 and central altar route remain clear.
 for side in [-1.0,1.0]:
  _study_desk(side)
  _bookshelf(side)
  _wall_pier(side,3.15)
  _wall_pier(side,-9.6)
  _box(Vector3(side*7.79,4.15,0.0),Vector3(.08,2.8,1.75),"book_blue")
  _box(Vector3(side*7.70,5.55,0.0),Vector3(.12,.09,1.93),"gold")
  # Original stitched eclipse crest on the banner's inward face.
  _add(_ring_mesh(.43,.038),Transform3D(Basis(Vector3.FORWARD,PI*.5),Vector3(side*7.735,4.35,0.0)),"gold")
  _box(Vector3(side*7.73,4.35,0.0),Vector3(.012,.65,.035),"gold")
  _box(Vector3(side*7.73,4.35,0.0),Vector3(.012,.035,.52),"gold")
 _nave_stone_architecture()
 # Ritual display is behind the existing raised altar, not on the center
 # walking lane. Its top remains clear at approach, with a tiny crystal.
 _box(Vector3(0,.81,-10.20),Vector3(1.45,.29,1.05),"dark_stone",true)
 _box(Vector3(0,1.05,-10.20),Vector3(1.36,.20,.94),"carved_trim",true)
 _open_book(Vector3(0,1.18,-10.05),.94)
 var crystal:=SphereMesh.new();crystal.radius=.18;crystal.height=.45;crystal.radial_segments=7;crystal.rings=2
 _add(crystal,Transform3D(Basis(Vector3.UP,.35),Vector3(0,1.42,-10.62)),"altar_crystal")
 for key in builders:
  var b:Dictionary=builders[key]
  var st:SurfaceTool=b.tool
  st.set_material(b.material)
  var mesh:=st.commit()
  if mesh:shared_meshes[key]={"mesh":mesh,"structural":b.structural}
 builders.clear();materials.clear();bottle_parts.clear()

func _window_mesh()->ArrayMesh:
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var radius:float=2.46
 var base_y:float=6.38
 var spring:float=10.55
 var top:float=13.68
 for i in range(28):
  var a:float=lerpf(-radius,radius,float(i)/28)
  var b:float=lerpf(-radius,radius,float(i+1)/28)
  var ay:float=spring+(top-spring)*sqrt(maxf(0.0,1.0-pow(absf(a)/radius,1.75)))
  var by:float=spring+(top-spring)*sqrt(maxf(0.0,1.0-pow(absf(b)/radius,1.75)))
  for p in [Vector3(a,base_y,-13.47),Vector3(b,by,-13.47),Vector3(b,base_y,-13.47),Vector3(a,base_y,-13.47),Vector3(a,ay,-13.47),Vector3(b,by,-13.47)]:
   st.set_uv(Vector2((p.x+radius)/(radius*2.0),(p.y-base_y)/(top-base_y)))
   st.add_vertex(p)
 st.generate_normals();return st.commit()

func _add(mesh:Mesh,tr:Transform3D,material_key:String,structural:bool=false)->void:
 var mat:Material=materials[material_key]
 var arrays:Array=mesh.surface_get_arrays(0)
 var signature:=0
 for i in range(arrays.size()):
  if arrays[i]!=null and not arrays[i].is_empty():signature|=1<<i
 var key:=material_key+"_"+str(signature)+("_wall" if structural else "_detail")
 if not builders.has(key):
  var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_material(mat)
  builders[key]={"tool":st,"material":mat,"structural":structural}
 builders[key].tool.append_from(mesh,0,tr)

func _box(at:Vector3,size:Vector3,mat:String,collide:bool=false,structural:bool=false,yaw:float=0.0)->void:
 var box:=BoxMesh.new();box.size=size
 var tr:=Transform3D(Basis(Vector3.UP,yaw),at)
 _add(box,tr,mat,structural)
 if collide:
  var shape:=BoxShape3D.new();shape.size=size
  shared_colliders.append({"shape":shape,"transform":tr})

func _plane(at:Vector3,size:Vector2,mat:String)->void:
 var plane:=PlaneMesh.new();plane.size=size
 _add(plane,Transform3D(Basis.IDENTITY,at),mat)

func _cyl(at:Vector3,r:float,h:float,mat:String,top:float=-1.0)->void:
 var c:=CylinderMesh.new()
 c.top_radius=r if top<0.0 else top;c.bottom_radius=r;c.height=h;c.radial_segments=8;c.rings=0
 _add(c,Transform3D(Basis.IDENTITY,at),mat)

func _nave_stone_architecture()->void:
 # Relief on the interior wall, plus three genuine segmented Gothic ribs.
 # Existing bookshelf bays, NPC lanes, main door and deck remain open.
 var physical_faces:=PackedVector3Array()
 for side in [-1.,1.]:
  _box(Vector3(side*8.12,.29,-2.4),Vector3(.22,.38,21.4),"carved_trim",true,true)
  _box(Vector3(side*8.18,3.04,-2.4),Vector3(.17,.16,21.4),"carved_trim",false,true)
  _box(Vector3(side*8.18,6.10,-2.4),Vector3(.18,.21,21.4),"carved_trim",false,true)
  _box(Vector3(side*8.08,8.03,-2.4),Vector3(.28,.22,21.4),"carved_trim",false,true)
  for center in [-9.7,-4.6,.7,6.0]:
   # Dark inset panels behind real rail trim. Low-profile vertical
   # elements are solid; the upper relief is included in the rib collider.
   _box(Vector3(side*8.25,1.75,center),Vector3(.12,2.9,3.2),"dark_stone",false,true)
   for edge in [-1.,1.]:
    _box(Vector3(side*8.12,1.65,center+edge*1.62),Vector3(.22,3.2,.16),"carved_trim",true,true)
    _box(Vector3(side*8.10,.42,center+edge*1.62),Vector3(.28,.22,.26),"carved_trim",true,true)
   var points:Array[Vector3]=[]
   for j in range(21):
    var u:float=-1.+2.*float(j)/20.
    var y:float=3.12+2.64*pow(maxf(0.,1.-absf(u)),.72)
    points.append(Vector3(side*8.12,y,center+u*1.62))
   _nave_rib(points,true,.18,.16,physical_faces)
   # Narrow central lancet seam and modest aged brass stud in each bay.
   _box(Vector3(side*8.08,2.09,center),Vector3(.025,1.58,.025),"gold",false,true)
   _box(Vector3(side*8.065,2.08,center),Vector3(.026,.20,.20),"gold",false,true)
 # The rib arches span above head height only; their entire actual
 # generated surfaces share one collision shape with the wall relief.
 for z in [-6.7,.4,7.5]:
  var points:Array[Vector3]=[]
  for j in range(33):
   var u:float=-1.+2.*float(j)/32.
   var y:float=6.12+7.0*pow(maxf(0.,1.-absf(u)),.64)
   points.append(Vector3(u*8.04,y,z))
  _nave_rib(points,false,.31,.23,physical_faces)
 if not physical_faces.is_empty():
  var shape:=ConcavePolygonShape3D.new();shape.backface_collision=true;shape.set_faces(physical_faces)
  shared_colliders.append({"shape":shape,"transform":Transform3D.IDENTITY})

func _nave_rib(points:Array[Vector3],side_wall:bool,depth:float,width:float,faces:PackedVector3Array)->void:
 # Individually fitted arch sections batch by existing carved limestone
 # material, a narrow dark inner ridge adds depth without another light.
 for i in range(points.size()-1):
  var a:Vector3=points[i];var b:Vector3=points[i+1];var delta:=b-a
  var angle:float=atan2(delta.z,delta.y) if side_wall else atan2(-delta.x,delta.y)
  var basis:=Basis(Vector3.RIGHT if side_wall else Vector3.BACK,angle)
  var box:=BoxMesh.new();box.size=Vector3(depth,delta.length()+.036,width) if side_wall else Vector3(width,delta.length()+.045,depth)
  var tr:=Transform3D(basis,(a+b)*.5)
  _add(box,tr,"carved_trim",true)
  for v in box.get_faces():faces.append(tr*v)
  var ridge:=BoxMesh.new();ridge.size=Vector3(depth*.38,delta.length()+.027,width*.62) if side_wall else Vector3(width*.60,delta.length()+.032,depth*.38)
  var raised:=Vector3(-signf(a.x)*depth*.52,0.,0.) if side_wall else Vector3(0.,0.,-.15)
  _add(ridge,Transform3D(basis,tr.origin+raised),"dark_stone",true)

func _study_desk(side:float)->void:
 var center:=Vector3(side*5.1,1.13,-1.8)
 _box(center,Vector3(2.55,.19,1.48),"wood",true)
 _box(center+Vector3.UP*.112,Vector3(2.39,.038,1.36),"wood_shadow")
 for x in [-1.06,1.06]:
  for z in [-.56,.56]:
   _box(center+Vector3(x,-.57,z),Vector3(.21,.89,.21),"wood",true)
   _box(center+Vector3(x,-.95,z),Vector3(.27,.15,.26),"gold")
 _box(center+Vector3(0,-.13,.70),Vector3(2.38,.20,.12),"wood_shadow")
 _open_book(center+Vector3(.46,.155,.06),1.05)
 _closed_book(center+Vector3(-.62,.18,-.18),"book_burgundy")
 _closed_book(center+Vector3(-.65,.26,-.20),"book_blue")
 for j in range(3):
  _bottle(["health_potion","ale","mead"][j],center+Vector3(-.86+.37*j,.29,.32),1.12)
 _cyl(center+Vector3(.92,.25,-.42),.068,.19,"candle")
 _cyl(center+Vector3(.92,.407,-.42),.035,.125,"wick_flame",.008)
 # A small wooden chair in the side bay, never across the central aisle.
 var seat:=Vector3(side*5.8,.65,.15)
 _box(seat,Vector3(.83,.14,.74),"wood",true)
 for x in [-.32,.32]:
  for z in [-.27,.27]:_box(seat+Vector3(x,-.32,z),Vector3(.12,.55,.12),"wood",true)
 _box(seat+Vector3(0,.58,.30),Vector3(.82,1.08,.14),"wood_shadow",true)
 _box(seat+Vector3(0,1.12,.30),Vector3(.86,.12,.19),"gold")

func _closed_book(p:Vector3,cover:String)->void:
 _box(p,Vector3(.48,.087,.34),cover)
 _box(p+Vector3(0,.004,.012),Vector3(.45,.055,.302),"paper")
 _box(p+Vector3(0,.045,0),Vector3(.48,.026,.34),cover)
 _box(p+Vector3(-.217,.059,0),Vector3(.024,.009,.30),"gold")

func _open_book(p:Vector3,s:float)->void:
 for side in [-1.0,1.0]:
  var cover:=BoxMesh.new();cover.size=Vector3(.33,.035,.39)*s
  var page:=BoxMesh.new();page.size=Vector3(.296,.021,.355)*s
  var basis:=Basis(Vector3.FORWARD,-side*.16)
  var base:=p+Vector3(side*.166*s,0,0)
  _add(cover,Transform3D(basis,base),"book_blue")
  _add(page,Transform3D(basis,base+basis*Vector3(0,.026*s,0)),"paper")
  for line in range(4):
   var ink:=BoxMesh.new();ink.size=Vector3((.19-.02*float(line%2))*s,.004*s,.010*s)
   _add(ink,Transform3D(basis,base+basis*Vector3(0,.04*s,(-.105+.06*line)*s)),"ink")

func _bookshelf(side:float)->void:
 var x:float=side*7.35
 var z:float=-5.8
 _box(Vector3(x+side*.31,1.69,z),Vector3(.14,3.15,3.60),"wood_shadow",true)
 for end in [-1.0,1.0]:
  _box(Vector3(x,1.68,z+end*1.73),Vector3(.72,3.15,.14),"wood",true)
 for row in range(4):
  var y:float=.22+float(row)*.85
  _box(Vector3(x,y,z),Vector3(.73,.13,3.50),"wood",true)
  for j in range(9):
   var pos:float=z-1.45+float(j)*.32
   var h:float=.34+.073*float((j+row)%4)
   var cover:String=["book_blue","book_burgundy","book_green"][(j+row+int(side+1.0))%3]
   _box(Vector3(x-side*.045,y+.07+h*.5,pos),Vector3(.40,h,.235),cover)
   _box(Vector3(x-side*.235,y+.09+h*.72,pos),Vector3(.016,.032,.20),"gold")
   if j%3==0:_box(Vector3(x-side*.235,y+.09+h*.29,pos),Vector3(.016,.029,.20),"gold")
 _box(Vector3(x,3.31,z),Vector3(.85,.20,3.72),"wood")
 _box(Vector3(x-side*.42,3.36,z),Vector3(.045,.045,3.61),"gold")

func _wall_pier(side:float,z:float)->void:
 var x:=side*7.43
 _box(Vector3(x,.33,z),Vector3(.88,.46,1.0),"dark_stone",true)
 _box(Vector3(x,2.52,z),Vector3(.51,4.04,.62),"carved_trim",true)
 _box(Vector3(x,4.64,z),Vector3(.82,.34,.91),"dark_stone")
 _box(Vector3(x,4.86,z),Vector3(.88,.13,1.0),"carved_trim")

func _ring_mesh(radius:float,width:float)->ArrayMesh:
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for i in range(40):
  var a:float=TAU*float(i)/40.0;var b:float=TAU*float(i+1)/40.0
  var p:=Vector3(cos(a),0,sin(a));var q:=Vector3(cos(b),0,sin(b))
  for v in [p*radius,q*(radius-width),q*radius,p*radius,p*(radius-width),q*(radius-width)]:
   st.set_uv(Vector2(v.x,v.z));st.add_vertex(v)
 st.generate_normals()
 return st.commit()

func _inlaid_sigil(at:Vector3,radius:float)->void:
 _add(_ring_mesh(radius,.05),Transform3D(Basis.IDENTITY,at),"gold")
 for i in range(6):
  var a:float=TAU*float(i)/6.0
  _box(at+Vector3(cos(a)*radius*.57,0,sin(a)*radius*.57),Vector3(.035,.008,radius*.9),"gold",false,false,-a+PI*.5)

func _bottle(id:String,p:Vector3,s:float)->void:
 if not bottle_parts.has(id):
  var model:Node3D=BOTTLES.make_bottle(id)
  var records:Array[Dictionary]=[]
  for m in model.find_children("*","MeshInstance3D",true,false):
   var material:StandardMaterial3D=m.material_override
   if not material:continue
   var key:="bottle_"+str(material.albedo_color.to_html())+"_"+str(roundi(material.metallic*100))
   if not materials.has(key):
    var copy:=material.duplicate() as StandardMaterial3D
    copy.emission_energy_multiplier=minf(copy.emission_energy_multiplier,.12)
    materials[key]=copy
   records.append({"mesh":m.mesh,"tr":m.transform,"material":key})
  bottle_parts[id]=records
  model.free()
 var transform:=Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*s),p)
 for rec in bottle_parts[id]:_add(rec.mesh,transform*rec.tr,rec.material)
