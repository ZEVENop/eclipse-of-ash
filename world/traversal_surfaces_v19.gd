extends RefCounted
## Physical support queries shared by ordinary walking and Creator flight.
## Layer 1 stops capsules, 2 stops cameras, 4 receives ground probes.
const SOLID_GROUND:=7
const NORMAL_MIN:=.62

static func tag(body:CollisionObject3D,kind:String)->void:
	body.set_meta("traversal_surface",kind)
	body.collision_layer=SOLID_GROUND
	body.collision_mask=0

static func _tagged(collider:Object)->bool:
	return is_instance_valid(collider) and (collider.has_meta("traversal_surface") or bool(collider.get_meta("creator_walkable",false)))

# Return only real layer-4 structural hit (never invent a height from a map).
# An overhead roof more than above metres away is not a floor.
static func floor_near(game:Node3D,p:Vector3,above:float=1.5,below:float=2.5)->Dictionary:
	if not p.is_finite() or not is_instance_valid(game) or not is_instance_valid(game.player_body):return {}
	var q:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*maxf(.05,above),p-Vector3.UP*maxf(.05,below),4)
	q.exclude=[game.player_body.get_rid()]
	q.collide_with_areas=false
	var hit:=game.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or not _tagged(hit.collider) or float(hit.normal.y)<NORMAL_MIN:return {}
	return hit

static func structural_support(game:Node3D,p:Vector3,max_below:float=2.0)->bool:
	# Feet may be in a small jump/fall but must physically remain above the platform.
	return not floor_near(game,p,.2,max_below).is_empty()

static func landing_position(game:Node3D,target:Vector3,max_drop:float=6.0)->Vector3:
	if not target.is_finite() or not is_instance_valid(game.player_body):return Vector3.INF
	var capsule:=CapsuleShape3D.new()
	capsule.radius=.32;capsule.height=1.65
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=capsule;query.collision_mask=1
	query.exclude=[game.player_body.get_rid()]
	# A short, same-height search allows landing beside (not inside) a sloped shoulder.
	for radius in [0.0,.45,.9,1.5,2.4]:
		for j in range(1 if radius==0.0 else 12):
			var a:=TAU*float(j)/12.0
			var p:=target+Vector3(cos(a)*radius,0,sin(a)*radius)
			var hit:=floor_near(game,p,.30,max_drop)
			if hit.is_empty():continue
			var foot:Vector3=hit.position
			query.transform=Transform3D(Basis.IDENTITY,foot+Vector3.UP*.88)
			if game.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
				return foot
	return Vector3.INF

# Concave frozen mesh snapshots use actual posed skin vertices, not root
# AABBs or an invisible solid box. Render geometry and collision coincide.
static func append_mesh_faces(out:PackedVector3Array,body:Node3D,mi:MeshInstance3D,posed:bool=false)->void:
	if not is_instance_valid(mi) or not is_instance_valid(mi.mesh):return
	var sk:Skeleton3D=mi.get_node_or_null(mi.skeleton) as Skeleton3D if posed and mi.skin!=null else null
	var skin:Skin=mi.skin if is_instance_valid(sk) else null
	if is_instance_valid(sk):sk.force_update_all_bone_transforms()
	var joint_poses:Array[Transform3D]=[]
	if skin:
		for idx in range(skin.get_bind_count()):
			var bone:=skin.get_bind_bone(idx)
			if bone<0:bone=sk.find_bone(str(skin.get_bind_name(idx)))
			joint_poses.append(sk.get_bone_global_pose(bone)*skin.get_bind_pose(idx) if bone>=0 else Transform3D.IDENTITY)
	var body_inv:=body.global_transform.affine_inverse()
	for surface in range(mi.mesh.get_surface_count()):
		var ar:Array=mi.mesh.surface_get_arrays(surface)
		if ar.is_empty() or ar[Mesh.ARRAY_VERTEX]==null:continue
		var verts:PackedVector3Array=ar[Mesh.ARRAY_VERTEX]
		if verts.is_empty():continue
		var indices:PackedInt32Array=ar[Mesh.ARRAY_INDEX] if ar[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
		var bones:PackedInt32Array=ar[Mesh.ARRAY_BONES] if ar[Mesh.ARRAY_BONES]!=null else PackedInt32Array()
		var weights:PackedFloat32Array=ar[Mesh.ARRAY_WEIGHTS] if ar[Mesh.ARRAY_WEIGHTS]!=null else PackedFloat32Array()
		var stride:int=bones.size()/verts.size()
		var positions:=PackedVector3Array()
		positions.resize(verts.size())
		for vi in range(verts.size()):
			var v:Vector3=verts[vi]
			if skin and stride>0 and weights.size()==bones.size():
				var acc:=Vector3.ZERO
				var weight:=0.0
				for bi in range(stride):
					var ix:=vi*stride+bi;var bind:=bones[ix];var w:=weights[ix]
					if w<=.000001 or bind<0 or bind>=joint_poses.size():continue
					acc+=(joint_poses[bind]*v)*w;weight+=w
				positions[vi]=body_inv*(sk.global_transform*(acc/weight)) if weight>.000001 else body_inv*(mi.global_transform*v)
			else:positions[vi]=body_inv*(mi.global_transform*v)
		var count:int=indices.size() if not indices.is_empty() else positions.size()
		for tri in range(0,count-2,3):
			var i0:=indices[tri] if not indices.is_empty() else tri
			var i1:=indices[tri+1] if not indices.is_empty() else tri+1
			var i2:=indices[tri+2] if not indices.is_empty() else tri+2
			if i0<0 or i1<0 or i2<0 or maxi(i0,maxi(i1,i2))>=positions.size():continue
			var a:=positions[i0];var b:=positions[i1];var c:=positions[i2]
			if not a.is_finite() or not b.is_finite() or not c.is_finite() or (b-a).cross(c-a).length_squared()<.000000001:continue
			out.append(a);out.append(b);out.append(c)

static func set_faces_shape(body:StaticBody3D,faces:PackedVector3Array,kind:String)->CollisionShape3D:
	if faces.is_empty():return null
	tag(body,kind)
	var shape:=ConcavePolygonShape3D.new()
	shape.backface_collision=true
	shape.set_faces(faces)
	var cs:=CollisionShape3D.new()
	cs.shape=shape
	body.add_child(cs)
	return cs
