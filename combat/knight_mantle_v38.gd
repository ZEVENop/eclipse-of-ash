extends RefCounted
## Skinned authored blendshapes on one local player mesh. No per-frame mesh
## rebuild, no particle system, no skeletal animation or collider changes.
var cape:MeshInstance3D
var trail_index:=-1
var left_index:=-1
var right_index:=-1
var phase:=0.0
var trail:=0.0
var sway:=0.0
func bind(visual:Node3D)->bool:
 cape=visual.find_child("ThickTatteredCloak",true,false) as MeshInstance3D
 if not is_instance_valid(cape) or not cape.mesh:return false
 trail_index=cape.find_blend_shape_by_name(&"WindTrail")
 left_index=cape.find_blend_shape_by_name(&"WindLeft")
 right_index=cape.find_blend_shape_by_name(&"WindRight")
 return trail_index>=0 and left_index>=0 and right_index>=0
func tick(dt:float,ground_speed:float,mounted:bool,resting:bool=false)->void:
 if not is_instance_valid(cape):return
 var speed:=clampf(ground_speed,0.,13.)
 var alpha:=1.-exp(-dt*5.)
 phase=fmod(phase+dt*(1.6+speed*.36),TAU)
 var target:=clampf(.07+speed*.075+(.27 if mounted else 0.),.0,.78)
 if resting:target=0.
 trail=lerpf(trail,target,alpha)
 var sway_target:=sin(phase)*(.08+minf(speed*.025,.12))
 if resting:sway_target=0.
 sway=lerpf(sway,sway_target,alpha)
 cape.set_blend_shape_value(trail_index,trail)
 cape.set_blend_shape_value(left_index,maxf(-sway,0.))
 cape.set_blend_shape_value(right_index,maxf(sway,0.))
