extends Node3D
## Short-lived, in-engine VFX. No collision or changes to authored world terrain.
var age:=0.0
var duration:=1.3
var mode:=""
var spin_axis:Node3D
var pulse:MeshInstance3D
var bursts:Array[Dictionary]=[]
func _mat(col:Color)->StandardMaterial3D:
 var m:=StandardMaterial3D.new();m.albedo_color=col;m.emission_enabled=true;m.emission=col;m.emission_energy_multiplier=1.8;m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;m.cull_mode=BaseMaterial3D.CULL_DISABLED
 return m
func _mesh(parent:Node3D,geometry:Mesh,p:Vector3,col:Color)->MeshInstance3D:
 var n:=MeshInstance3D.new();n.mesh=geometry;n.material_override=_mat(col);n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;parent.add_child(n);n.position=p;return n
func _box(parent:Node3D,sz:Vector3,p:Vector3,col:Color)->MeshInstance3D:
 var g:=BoxMesh.new();g.size=sz;return _mesh(parent,g,p,col)
func _ring(parent:Node3D,r:float,p:Vector3,col:Color)->MeshInstance3D:
 var g:=TorusMesh.new();g.inner_radius=r*.975;g.outer_radius=r;g.rings=32;g.ring_segments=8;return _mesh(parent,g,p,col)
func _line(parent:Node3D,a:Vector3,b:Vector3,width:float,col:Color)->MeshInstance3D:
 var g:=BoxMesh.new();g.size=Vector3(width,width,a.distance_to(b));var n:=_mesh(parent,g,(a+b)*.5,col);n.look_at(parent.to_global(b),Vector3.UP if absf((b-a).normalized().dot(Vector3.UP))<.95 else Vector3.FORWARD);return n
func configure(kind:String,origin:Vector3,facing:Vector3,realm=null)->void:
 mode=kind;global_position=origin
 if kind=="swordsman":
  duration=1.25;rotation.y=atan2(-facing.x,-facing.z)
  spin_axis=Node3D.new();add_child(spin_axis);spin_axis.position=Vector3(0,1.1,-1.0);spin_axis.rotation.z=-1.2;spin_axis.rotation.x=-.8
  var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
  var a:=Vector3(-.54,0,0);var b:=Vector3(.54,0,0);var c:=Vector3(-.44,6.0,0);var d:=Vector3(.44,6.0,0);var tip:=Vector3(0,7.3,0);var ridge:=Vector3(0,3.1,.24)
  for v in [a,b,ridge,b,d,ridge,d,tip,ridge,tip,c,ridge,c,a,ridge]:st.add_vertex(v)
  st.generate_normals();_mesh(spin_axis,st.commit(),Vector3.ZERO,Color(1,.76,.13))
  _box(spin_axis,Vector3(.09,6.3,.12),Vector3(0,3.15,.25),Color(1,.98,.70));_box(spin_axis,Vector3(2.05,.22,.36),Vector3.ZERO,Color(.91,.38,.08));_box(spin_axis,Vector3(.35,1.35,.36),Vector3(0,-.75,0),Color(.24,.09,.34))
  _ring(self,2.3,Vector3(0,.1,0),Color(1,.66,.16))
 elif kind=="dwarf":
  duration=1.8
  for i in range(12):
   var angle:=TAU*float(i)/12.0;var dir:=Vector3(cos(angle),0,sin(angle));var side:=Vector3(-dir.z,0,dir.x)
   var last:=dir*.4
   for j in range(1,5):
    var p:=dir*float(j)*1.35+side*(.48*sin(float(i*17+j*11)))
    if realm!=null:
     p.y=realm.height_at(origin.x+p.x,origin.z+p.z)-origin.y+.09
     if j==1:last.y=realm.height_at(origin.x+last.x,origin.z+last.z)-origin.y+.09
    _line(self,last,p,.18,Color(.035,.012,.012))
    _line(self,last+Vector3.UP*.035,p+Vector3.UP*.035,.055,Color(1,.44,.06));last=p
   var rock:=SphereMesh.new();rock.radius=.35+float(i%3)*.08;rock.height=.53;rock.radial_segments=5;rock.rings=3;var stone:=_mesh(self,rock,dir*(1.4+float(i%5)*.8)+Vector3.UP*.18,Color(.28,.15,.11));stone.rotation=Vector3(.3*float(i),angle,.22);bursts.append({"node":stone,"base":stone.position,"dir":dir})
  spin_axis=_ring(self,1.6,Vector3.UP*.12,Color(1,.65,.1))
 else:
  duration=1.35;var col:=Color(.82,.23,1) if kind=="mage" else (Color(.22,1,.57) if kind=="elf" else Color(.34,.59,1))
  spin_axis=_ring(self,1.8,Vector3.UP*.1,col)
  if kind in ["mage","monster"]:
   var sphere:=SphereMesh.new();sphere.radius=1.0;sphere.height=2.0;sphere.radial_segments=16;sphere.rings=8
   pulse=_mesh(self,sphere,Vector3.UP*.95,col);var pm:StandardMaterial3D=pulse.material_override;pm.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;pm.albedo_color=Color(col,.23);pm.emission_energy_multiplier=.5
  for i in range(24):
   var a:=TAU*float(i)/24.0;var dir:=Vector3(cos(a),0,sin(a));var prism:=CylinderMesh.new();prism.top_radius=.005;prism.bottom_radius=.035+float(i%3)*.009;prism.height=.34+float(i%5)*.055;prism.radial_segments=5
   var shard:=_mesh(self,prism,dir*(.8+float(i%4)*.22)+Vector3.UP*(.2+float(i%3)*.18),col.lerp(Color(1,.9,.6),float(i%4)*.13));shard.rotation.z=a
   bursts.append({"node":shard,"base":shard.position,"dir":dir})
func _process(dt:float)->void:
 age+=dt;var t:=clampf(age/duration,0,1)
 if is_instance_valid(spin_axis):
  if mode=="swordsman":
   spin_axis.rotation.x=lerpf(-1.2,1.38,smoothstep(.12,.78,t));spin_axis.rotation.z=lerpf(-1.15,.85,smoothstep(.08,.8,t));spin_axis.scale=Vector3.ONE*clampf(sin(t*PI)*1.4,.12,1.0)
  else:spin_axis.scale=Vector3.ONE*(1.0+3.6*t);spin_axis.visible=t<.88
 if is_instance_valid(pulse):
  pulse.scale=Vector3.ONE*(.4+5.5*smoothstep(0.0,.8,t));var pm:StandardMaterial3D=pulse.material_override;pm.albedo_color.a=.22*(1.0-t);pulse.visible=t<.9
 for d in bursts:
  var n:Node3D=d.node;n.position=d.base+d.dir*t*2.8+Vector3.UP*sin(PI*t)*(1.3 if mode=="dwarf" else 3.6);n.rotation.y+=dt*3.0;n.scale=Vector3.ONE*(1.0-t*.70)
 if age>=duration:queue_free()
