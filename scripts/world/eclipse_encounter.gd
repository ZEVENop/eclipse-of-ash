extends Node3D
# Shared sculpted relief for the village sun and the roaming eclipse.
var sun: MeshInstance3D
var fiend: MeshInstance3D
var ball: MeshInstance3D
var timer := 1.5
var time := 0.0
var velocity := Vector3.ZERO
var reflected := false
var hp := 3
var target := Vector3.ZERO
const HOME := Vector3(0,5,67)

func _ready() -> void:
	sun = _mask(false)
	_corona(sun)
	sun.position = Vector3(4,30,86)
	sun.scale = Vector3.ONE*10
	fiend = _mask(true)
	fiend.position = HOME
	ball = MeshInstance3D.new()
	var orb := SphereMesh.new()
	orb.radius = 0.36
	orb.height = 0.72
	ball.mesh = orb
	ball.material_override = PixelMaterials.named("rock",Vector3.ONE,Color.ORANGE_RED,3.2)
	add_child(ball)
	ball.hide()

func _mask(hybrid: bool) -> MeshInstance3D:
	var face := MeshInstance3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 32:
		for col in 48:
			for q in [Vector2(0,0),Vector2(0,1),Vector2(1,0),Vector2(1,0),Vector2(0,1),Vector2(1,1)]:
				var uv: Vector2 = (Vector2(col,row)+q)/Vector2(48,32)
				var a := (uv.x-0.5)*TAU
				var b := (uv.y-0.5)*PI
				var p := Vector3(sin(a)*cos(b),-sin(b),cos(a)*cos(b))
				var x := absf(p.x)
				if p.z>0:
					p.z += 0.19*exp(-35*x*x-12*p.y*p.y)-0.13*exp(-32*pow(x-0.34,2)-70*pow(p.y-0.18,2))
					p.z += 0.12*exp(-80*pow(p.y-0.28-0.31*x,2))
				st.set_uv(uv)
				st.set_normal(p.normalized())
				st.add_vertex(p)
	st.generate_tangents()
	face.mesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D stone : source_color,repeat_enable;
uniform sampler2D grain : hint_normal,repeat_enable;
uniform bool hybrid;
varying vec3 local;
void vertex(){local=VERTEX;}
void fragment(){
 vec2 p=local.xy;
 float x=abs(p.x);
 float blink=smoothstep(0.0,0.14,abs(sin(TIME*0.89)));
 float glow=texture(stone,UV*3.0).r;
 NORMAL_MAP=texture(grain,UV*3.0).rgb;
 vec3 tint=hybrid && p.x>0.0 ? vec3(0.09,0.23,0.52) : vec3(0.87,0.075,0.009);
 ALBEDO=tint*(0.22+glow);
 ROUGHNESS=0.82;
 EMISSION=tint*(0.23+glow*1.6+0.12*sin(TIME*2.0));
 if(local.z>0.0){
 float eye=length(vec2((x-0.34)*5.2,(p.y-0.18-0.24*(x-0.34))/(0.006+blink*0.088)));
 if(eye<1.0){EMISSION=abs(x-0.34)<0.02?vec3(0.0):vec3(2.1,0.94,0.09); ALBEDO=vec3(0.0);}
 float jaw=abs(p.y+0.35-0.64*x*x);
 float gap=(0.08+0.035*sin(2.0*TIME))*(1.0-smoothstep(0.2,0.61,x));
 if(jaw<gap){EMISSION=vec3(0.0); ALBEDO=vec3(0.012);
 if(hybrid && jaw>gap*(0.35+0.6*abs(fract(x*13.0)-0.5))){ALBEDO=vec3(0.75);METALLIC=0.8;EMISSION=vec3(0.17);}}
 }
}"""
	for key in ["stone","grain"]:
		var suffix := "diffuse" if key=="stone" else "nor_gl"
		mat.set_shader_parameter(key,load("res://assets/textures/pbr/rock_face_03/rock_face_03_"+suffix+"_1k.jpg"))
	mat.set_shader_parameter("hybrid",hybrid)
	face.material_override = mat
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(face)
	return face

func _physics_process(dt: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player==null or not GameState.session_started: return
	time += dt
	sun.get_node("Corona").rotation.z = time*0.09
	sun.position.y = 30+sin(time*0.4)
	sun.visible = player.global_position.distance_to(sun.position)<125
	fiend.visible = not GameState.get_flag("eclipse_fiend") and hp>0 and player.global_position.distance_to(HOME)<70
	if not fiend.visible or GameState.is_chill() or GameState.controls_locked:
		ball.hide()
		return
	fiend.position = HOME+Vector3(sin(time)*2,sin(time*1.7),0)
	var chest := player.global_position+Vector3.UP
	fiend.look_at(chest,Vector3.UP,true)
	if not ball.visible:
		if chest.distance_to(HOME)>24: return
		timer -= dt
		if timer>0: return
		timer = 2.3
		reflected = false
		ball.position = fiend.position
		target = player.global_position+Vector3.UP*0.12
		velocity = ball.position.direction_to(target)*8
		ball.show()
		AudioManager.play_sfx_3d("fireball_cast",ball.position)
	var combat: Node = player.get("combat")
	if not reflected and ball.position.distance_to(chest)<3.1 and combat.is_swinging() and combat.swing_progress()>0.16 and combat.swing_progress()<0.86:
		reflected = true
		AudioManager.play_sfx_3d("block_clang",chest)
		CombatVFX.hit_stop(self,0.045)
	if reflected:
		target = fiend.position
		velocity = ball.position.direction_to(target)*18
	ball.position = ball.position.move_toward(target,velocity.length()*dt)
	if ball.position.distance_to(target)<0.32:
		ball.hide()
		CombatVFX.burst(self,ball.position,Color.ORANGE_RED,30,6)
		AudioManager.play_sfx_3d("fireball_hit",ball.position)
		if reflected:
			hp -= 1
			if hp == 0:
				GameState.set_flag("eclipse_fiend",true)
				LootDrop.spawn(self,HOME-Vector3.UP*4,"item",1,"gold_bar","Gold Bar")
			for enemy in get_tree().get_nodes_in_group("enemies"):
				if enemy.has_method("take_damage") and enemy.global_position.distance_to(target)<7:
					enemy.take_damage(60)
		elif chest.distance_to(target)<2.8:
			combat.take_damage(14)

func _corona(parent: Node3D) -> void:
	var rays := MeshInstance3D.new()
	rays.name = "Corona"
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 43:
		var a := TAU*i/43.0
		for v in [Vector2(0.93,-0.085),Vector2(1.14+0.2*sin(i*14.0),0.09),Vector2(0.93,0.085)]:
			var q: Vector2 = v.rotated(a)
			st.add_vertex(Vector3(q.x,q.y,-0.08))
	rays.mesh = st.commit()
	var fire := ShaderMaterial.new()
	fire.shader = Shader.new()
	fire.shader.code = """
shader_type spatial;
render_mode cull_disabled,unshaded;
void vertex(){VERTEX.xy*=1.0+0.07*sin(TIME*3.0+VERTEX.y*14.0+VERTEX.x*9.0);}
void fragment(){ALBEDO=vec3(1.0,0.15,0.025);}
"""
	rays.material_override = fire
	rays.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(rays)
