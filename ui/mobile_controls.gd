extends RefCounted
const POTION_ICON=preload("res://assets/loot_icons/health_potion.png")
## Pointer-indexed controls: unlike emulated mouse buttons, these accept simultaneous
## joystick, look and attack fingers. Positions are viewport logical pixels.

class Thumbstick extends Control:
	var axis:=Vector2.ZERO
	var locked:=false
	var active_pointer:=-1
	var knob:=Vector2.ZERO
	var center:=Vector2.ZERO
	var radius:=52.0
	var visual_scale:=1.0
	var gold:=Color("#d0bd9f")
	var lock_enabled:=true
	var hit_allowed:Callable
	func _ready() -> void:
		mouse_filter=Control.MOUSE_FILTER_STOP
		size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		set_process_input(true)
	func _notification(what:int) -> void:
		if what==NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():reset()
		if what==NOTIFICATION_RESIZED:
			center=size*0.5+Vector2(0,10)
			queue_redraw()
	func set_size_scale(value:float)->void:
		visual_scale=clampf(value,0.80,1.35)
		radius=52.0*visual_scale
		center=size*0.5+Vector2(0,10)
		reset()
	func local_hit(p:Vector2)->bool:
		return local_point(p).distance_to(center)<=radius+12.0*visual_scale
	func reset() -> void:
		active_pointer=-1
		locked=false
		axis=Vector2.ZERO
		knob=Vector2.ZERO
		queue_redraw()
	func sprinting() -> bool:
		return locked or (active_pointer!=-1 and axis.y<-0.80 and absf(axis.x)<0.35)
	func local_point(p:Vector2) -> Vector2:
		return get_global_transform_with_canvas().affine_inverse()*p
	func update_stick(p:Vector2) -> void:
		var delta:Vector2=p-center
		var magnitude:float=delta.length()/radius
		var direction:=delta.normalized()
		# Deadzone removes drift without a hard transition to full movement.
		var eased:float=clampf((magnitude-0.08)/0.92,0.0,1.0)
		axis=direction*eased
		knob=delta.limit_length(radius)
		if lock_enabled and delta.y<-radius*1.4 and absf(delta.x)<radius*0.72:
			locked=true
		elif delta.y>-radius*0.6 or absf(delta.x)>radius*0.95:
			locked=false
		queue_redraw()
	func start(p:Vector2,index:int) -> bool:
		if active_pointer!=-1 or p.distance_to(center)>radius+12.0*visual_scale:return false
		# New press intentionally cancels a previous sprint lock.
		locked=false
		center=size*0.5+Vector2(0,10)
		active_pointer=index
		update_stick(p)
		return true
	func toggle_lock()->void:
		locked=not locked
		if locked:
			axis=Vector2(0,-1)
			knob=Vector2(0,-radius)
		elif active_pointer==-1:
			axis=Vector2.ZERO
			knob=Vector2.ZERO
		queue_redraw()
	func release() -> void:
		active_pointer=-1
		if locked:
			axis=Vector2(0,-1)
			knob=Vector2(0,-radius)
		else:
			axis=Vector2.ZERO
			knob=Vector2.ZERO
		queue_redraw()
	func _input(event:InputEvent) -> void:
		if not is_visible_in_tree():return
		if event is InputEventScreenTouch:
			if event.canceled:
				if active_pointer==event.index:reset();get_viewport().set_input_as_handled()
				return
			if event.pressed:
				if (not hit_allowed.is_valid() or hit_allowed.call(event.position)) and start(local_point(event.position),event.index):get_viewport().set_input_as_handled()
			elif active_pointer==event.index:
				release()
				get_viewport().set_input_as_handled()
		elif event is InputEventScreenDrag and active_pointer==event.index:
			update_stick(local_point(event.position))
			get_viewport().set_input_as_handled()
		elif not OS.has_feature("mobile") and event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed and (not hit_allowed.is_valid() or hit_allowed.call(event.position)) and start(local_point(event.position),-2):
				get_viewport().set_input_as_handled()
			elif not event.pressed and active_pointer==-2:
				release()
				get_viewport().set_input_as_handled()
		elif not OS.has_feature("mobile") and event is InputEventMouseMotion and active_pointer==-2:
			update_stick(local_point(event.position))
			get_viewport().set_input_as_handled()
	func _draw() -> void:
		if center==Vector2.ZERO:center=size*0.5+Vector2(0,10)
		var base_alpha:float=0.28 if active_pointer!=-1 or locked else 0.13
		draw_circle(center,radius+7*visual_scale,Color(.014,.014,.014,base_alpha))
		draw_arc(center,radius+7*visual_scale,0,TAU,72,Color(0,0,0,.48),2.7,true)
		draw_arc(center,radius+7*visual_scale,0,TAU,72,Color(gold,.59),1,true)
		
		var thumb:=center+knob*0.68
		draw_circle(thumb,20*visual_scale,Color(.045,.042,.039,.52))
		draw_arc(thumb,20*visual_scale,0,TAU,40,Color("#e3c58b") if sprinting() else Color(gold,.78),1.5,true)
		draw_circle(thumb,4*visual_scale,Color(gold,.54))
		var f:=ThemeDB.fallback_font
		var marker:="SPRINT LOCKED" if locked else ""
		draw_string(f,Vector2(0,center.y+radius+28),marker,HORIZONTAL_ALIGNMENT_CENTER,int(size.x),11,Color("#ffdb91") if locked else Color(gold,0.92))

class RoundAction extends Control:
	signal activated
	signal held_changed(held:bool)
	signal cancelled
	var key_name:=""
	var caption:=""
	var secondary:=""
	var held:=false
	var pointer:=-1
	var cooldown:=0.0
	var selected:=false
	var utility:=false
	var contextual:=false
	var hit_allowed:Callable
	var font_size:=11
	var gold:=Color("#c7a36d")
	func _ready() -> void:
		mouse_filter=Control.MOUSE_FILTER_STOP
		set_process_input(true)
	func _has_point(point:Vector2) -> bool:
		if key_name=="talk":return Rect2(Vector2.ZERO,size).has_point(point)
		return point.distance_to(size*0.5)<=minf(size.x,size.y)*0.50
	func local_hit(p:Vector2) -> bool:
		var local:Vector2=get_global_transform_with_canvas().affine_inverse()*p
		return _has_point(local)
	func _notification(what:int) -> void:
		if what==NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
			cancel()
	# A cancellation (OS switch, hidden control, canceled pointer) is
	# deliberately not a normal release: never fire a charged arrow/spell.
	func cancel()->void:
		if not held and pointer==-1:return
		held=false;pointer=-1
		cancelled.emit();queue_redraw()
	func release() -> void:
		if held:
			held=false
			held_changed.emit(false)
		pointer=-1
		queue_redraw()
	func press(index:int) -> void:
		pointer=index
		held=true
		held_changed.emit(true)
		# No visual cooldown blocks an action by itself; the gameplay system owns
		# validity and cooldowns. This permits accurate placeholder hooks.
		activated.emit()
		queue_redraw()
	func set_cooldown(value:float) -> void:
		var v:float=clampf(value,0.0,1.0)
		if absf(v-cooldown)>0.002:
			cooldown=v
			queue_redraw()
	func set_selected(value:bool) -> void:
		if selected!=value:
			selected=value
			queue_redraw()
	func _input(event:InputEvent) -> void:
		if not is_visible_in_tree():return
		if event is InputEventScreenTouch:
			if event.canceled:
				if pointer==event.index:cancel();get_viewport().set_input_as_handled()
				return
			if event.pressed and pointer==-1 and local_hit(event.position) and (not hit_allowed.is_valid() or hit_allowed.call(event.position)):
				press(event.index)
				get_viewport().set_input_as_handled()
			elif not event.pressed and pointer==event.index:
				release()
				get_viewport().set_input_as_handled()
		elif event is InputEventScreenDrag and pointer==event.index:
			get_viewport().set_input_as_handled()
		elif not OS.has_feature("mobile") and event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed and pointer==-1 and local_hit(event.position) and (not hit_allowed.is_valid() or hit_allowed.call(event.position)):
				press(-2)
				get_viewport().set_input_as_handled()
			elif not event.pressed and pointer==-2:
				release()
				get_viewport().set_input_as_handled()
	func _draw() -> void:
		if key_name=="talk":
			_draw_talk_button()
			return
		var c:=size*.5
		var r:=minf(size.x,size.y)*.5-2.0
		if r<3:return
		var active:=held or selected or contextual
		var border:=Color("#ead3a9") if active else Color("#c1b49d")
		# The button's full invisible hit area is unchanged. Subtle dark field
		# and a thin, double-contrast edge remain visible on sunlit terrain.
		draw_circle(c,r,Color(.018,.016,.014,.68 if active else (.35 if utility else .23)))
		draw_arc(c,r,0,TAU,56,Color(0,0,0,.62),3,true)
		draw_arc(c,r,0,TAU,56,Color(border,.9 if active else .64),1.15,true)
		if held:draw_arc(c,r-4,0,TAU,56,Color(border,.46),.9,true)
		if cooldown>.002:
			var wedge:=PackedVector2Array([c])
			var count:=maxi(2,ceili(48*cooldown))
			for i in range(count+1):
				var a:float=-PI/2+TAU*cooldown*i/count
				wedge.append(c+Vector2.from_angle(a)*(r-3))
			draw_colored_polygon(wedge,Color(.015,.013,.011,.68))
			draw_arc(c,r-2,-PI/2,-PI/2+TAU*cooldown,count,Color("#e1c394"),1.9,true)
		var icon_scale:=clampf(r/18.5,.65,1.6)
		var icon_center:=c-Vector2(0,r*.18)
		if key_name=="flask":
			var icon_side:=r*1.40
			draw_texture_rect(POTION_ICON,Rect2(icon_center-Vector2.ONE*icon_side*.5,Vector2.ONE*icon_side),false)
		else:
			draw_set_transform(icon_center,0,Vector2.ONE*icon_scale)
			_draw_symbol(Vector2.ZERO,Color("#e8dcc6") if active else Color("#d3c8b5"))
			draw_set_transform(Vector2.ZERO)
		# Short labels are secondary to the icon. They aid discoverability
		# without a dense cluster of large text and duplicate captions.
		var f:=ThemeDB.fallback_font
		var fs:=clampi(font_size-1,8,10)
		var baseline:=c.y+r*.67
		draw_string_outline(f,Vector2(1,baseline),caption,HORIZONTAL_ALIGNMENT_CENTER,int(size.x)-2,fs,2,Color(0,0,0,.8))
		draw_string(f,Vector2(1,baseline),caption,HORIZONTAL_ALIGNMENT_CENTER,int(size.x)-2,fs,Color("#d7c9b3"))
		if (key_name=="flask" and not secondary.is_empty()) or (key_name=="sprint_lock" and selected):
			var badge:=secondary if key_name=="flask" else "ON"
			var badge_c:=c+Vector2(r*.60,-r*.61)
			draw_circle(badge_c,10,Color(.025,.023,.02,.87))
			draw_arc(badge_c,10,0,TAU,24,Color(border,.77),1,true)
			draw_string(f,badge_c+Vector2(-10,3),badge,HORIZONTAL_ALIGNMENT_CENTER,20,8,Color("#f5e2bb"))

	func _draw_talk_button()->void:
		# Readable high-contrast only for this contextual action; other controls unchanged.
		var face:=StyleBoxFlat.new()
		face.bg_color=Color("#54432c") if held else Color(.055,.045,.032,.94)
		face.border_color=Color("#fff1c7") if held else Color("#eed29a")
		face.set_border_width_all(2)
		face.set_corner_radius_all(11)
		face.shadow_color=Color(0,0,0,.65)
		face.shadow_size=3
		draw_style_box(face,Rect2(Vector2(2,2),size-Vector2(4,4)))
		var ink:=Color("#fff2d4")
		_draw_symbol(Vector2(26,size.y*.48),ink)
		draw_string_outline(ThemeDB.fallback_font,Vector2(43,size.y*.5+6),"TALK",HORIZONTAL_ALIGNMENT_CENTER,int(size.x)-49,16,2,Color(0,0,0,.85))
		draw_string(ThemeDB.fallback_font,Vector2(43,size.y*.5+6),"TALK",HORIZONTAL_ALIGNMENT_CENTER,int(size.x)-49,16,ink)

	func _line(points:Array,color:Color,w:float=1.6)->void:
		var p:=PackedVector2Array(points)
		draw_polyline(p,Color(0,0,0,.65),w+1.5,true)
		draw_polyline(p,color,w,true)

	func _draw_symbol(c:Vector2,color:Color)->void:
		var w:=1.6
		match key_name:
			"strike":
				if caption=="AIM":
					# Fine four-way reticle with an inner aperture.
					draw_arc(c,7,0,TAU,32,color,w,true)
					for a in [0.0,PI/2,PI,PI*1.5]:
						var v:=Vector2.from_angle(a)
						_line([c+v*9,c+v*13],color,w)
					draw_circle(c,1.2,color)
				else:
					# Tapered blade, fuller, crossguard and pommel.
					_line([c+Vector2(-6,3),c+Vector2(8,-11),c+Vector2(11,-12),c+Vector2(10,-8),c+Vector2(-3,6)],color,w)
					_line([c+Vector2(-9,0),c+Vector2(0,9)],color,w)
					_line([c+Vector2(-5,4),c+Vector2(-12,11)],color,w)
			"guard":
				_line([c+Vector2(0,-11),c+Vector2(10,-7),c+Vector2(9,2),c+Vector2(5,7),c+Vector2(0,11),c+Vector2(-5,7),c+Vector2(-9,2),c+Vector2(-10,-7),c+Vector2(0,-11)],color,w)
				_line([c+Vector2(0,-6),c+Vector2(0,7)],color,1.2)
			"roll":
				for x in [-7,2]:_line([c+Vector2(x-3,-6),c+Vector2(x+4,0),c+Vector2(x-3,6)],color,w)
			"jump":
				_line([c+Vector2(-7,-1),c+Vector2(0,-10),c+Vector2(7,-1)],color,w)
				_line([c+Vector2(0,-10),c+Vector2(0,8)],color,w)
			"arm_menu":
				if selected:
					_line([c+Vector2(-6,-6),c+Vector2(6,6)],color,w)
					_line([c+Vector2(6,-6),c+Vector2(-6,6)],color,w)
				else:
					for x in [-7,0,7]:draw_circle(c+Vector2(x,0),1.6,color)
			"talk":
				_line([c+Vector2(-10,-7),c+Vector2(10,-7),c+Vector2(10,4),c+Vector2(-1,4),c+Vector2(-7,9),c+Vector2(-7,4),c+Vector2(-10,4),c+Vector2(-10,-7)],color,w)
				for x in [-5,0,5]:draw_circle(c+Vector2(x,-1),1.1,color)
			"view":
				_line([c+Vector2(-11,-6),c+Vector2(-3,-6),c+Vector2(-1,-9),c+Vector2(5,-9),c+Vector2(7,-6),c+Vector2(11,-6),c+Vector2(11,8),c+Vector2(-11,8),c+Vector2(-11,-6)],color,w)
				draw_arc(c+Vector2(1,1),4,0,TAU,24,color,w,true)
			"mount":
				# Horse profile: pointed ear, mane, muzzle, neck.
				_line([c+Vector2(-7,10),c+Vector2(-3,2),c+Vector2(-7,-4),c+Vector2(-4,-11),c+Vector2(0,-8),c+Vector2(4,-11),c+Vector2(5,-5),c+Vector2(11,0),c+Vector2(8,4),c+Vector2(2,3),c+Vector2(-1,10),c+Vector2(-7,10)],color,w)
				draw_circle(c+Vector2(3,-3),1,color)
			"sprint_lock":
				for y in [-6,2]:_line([c+Vector2(-7,y+4),c+Vector2(0,y-3),c+Vector2(7,y+4)],color,w)
			"crew":
				for x in [-5,5]:
					draw_arc(c+Vector2(x,-4),3,0,TAU,20,color,w,true)
					_line([c+Vector2(x-5,7),c+Vector2(x-4,3),c+Vector2(x,1),c+Vector2(x+4,3),c+Vector2(x+5,7)],color,w)
			"lock":
				draw_arc(c,8,0,TAU,32,color,w,true)
				draw_circle(c,2,color)
				for a in [0.0,PI/2,PI,PI*1.5]:
					var v:=Vector2.from_angle(a);_line([c+v*8,c+v*11],color,w)
			"sheathe":
				_line([c+Vector2(-8,10),c+Vector2(7,-5),c+Vector2(10,-2),c+Vector2(-5,13),c+Vector2(-8,10)],color,w)
				_line([c+Vector2(4,-8),c+Vector2(10,-2)],color,w)
				_line([c+Vector2(7,-5),c+Vector2(11,-10)],color,w)
			"heavy":
				_line([c+Vector2(-9,11),c+Vector2(2,0)],color,w+1)
				_line([c+Vector2(-4,-6),c+Vector2(3,-12),c+Vector2(12,-3),c+Vector2(5,4),c+Vector2(-4,-6)],color,w)
			"bolt":
				_line([c+Vector2(2,-11),c+Vector2(-7,2),c+Vector2(0,1),c+Vector2(-2,11),c+Vector2(9,-3),c+Vector2(2,-2),c+Vector2(2,-11)],color,w)
			"cannon","ultimate":
				for i in 8:
					var dir:=Vector2.from_angle(TAU*i/8.0)
					_line([c+dir*5,c+dir*(11 if i%2==0 else 8)],color,w)
				draw_arc(c,4,0,TAU,24,color,w,true)
			"skill3":
				for i in 3:
					var d:=Vector2.from_angle(TAU*i/3.0-PI/2)
					var t:=d.orthogonal()
					_line([c+d*12,c+d*6+t*3,c+d*3,c+d*6-t*3,c+d*12],color,w)
			"skill1":
				_line([c+Vector2(-9,9),c+Vector2(9,-9)],color,w+1)
				draw_arc(c,10,-2.6,.7,30,color,w,true)
			"skill2":
				for y in [-5,2,8]:_line([c+Vector2(-10,y),c+Vector2(3,y),c+Vector2(9,y-3)],color,w)
			"power_menu":
				draw_polyline(PackedVector2Array([c+Vector2(0,-10),c+Vector2(8,0),c+Vector2(0,10),c+Vector2(-8,0),c+Vector2(0,-10)]),color,w,true)
				draw_circle(c,2.4,color)
			_:
				draw_circle(c,3,color)
