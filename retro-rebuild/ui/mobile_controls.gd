extends RefCounted
## Pointer-indexed controls: unlike emulated mouse buttons, these accept simultaneous
## joystick, look and attack fingers. Positions are viewport logical pixels.

class Thumbstick extends Control:
	var axis:=Vector2.ZERO
	var locked:=false
	var active_pointer:=-1
	var knob:=Vector2.ZERO
	var center:=Vector2.ZERO
	var radius:=52.0
	var gold:=Color("#caa570")
	var lock_enabled:=true
	func _ready() -> void:
		mouse_filter=Control.MOUSE_FILTER_STOP
		size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		set_process_input(true)
	func _notification(what:int) -> void:
		if what==NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():reset()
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
		if active_pointer!=-1 or not Rect2(Vector2.ZERO,size).has_point(p):return false
		# New press intentionally cancels a previous sprint lock.
		locked=false
		center=size*0.5+Vector2(0,10)
		active_pointer=index
		update_stick(p)
		return true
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
			if event.pressed:
				if start(local_point(event.position),event.index):get_viewport().set_input_as_handled()
			elif active_pointer==event.index:
				release()
				get_viewport().set_input_as_handled()
		elif event is InputEventScreenDrag and active_pointer==event.index:
			update_stick(local_point(event.position))
			get_viewport().set_input_as_handled()
		elif not OS.has_feature("mobile") and event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed and start(local_point(event.position),-2):
				get_viewport().set_input_as_handled()
			elif not event.pressed and active_pointer==-2:
				release()
				get_viewport().set_input_as_handled()
		elif not OS.has_feature("mobile") and event is InputEventMouseMotion and active_pointer==-2:
			update_stick(local_point(event.position))
			get_viewport().set_input_as_handled()
	func _draw() -> void:
		if center==Vector2.ZERO:center=size*0.5+Vector2(0,10)
		var base_alpha:float=0.48 if active_pointer!=-1 or locked else 0.30
		draw_circle(center,radius+10,Color(0.015,0.012,0.035,base_alpha))
		draw_arc(center,radius+9,0,TAU,72,Color(gold,0.72),1.7,true)
		draw_arc(center,radius-4,0,TAU,56,Color(gold,0.32),1.0,true)
		for a in [0.0,PI/2,PI,PI*1.5]:
			var unit:=Vector2.from_angle(a)
			draw_line(center+unit*(radius+1),center+unit*(radius+8),Color(gold,0.8),1.2,true)
		draw_line(center+Vector2(-8,-radius-20),center+Vector2(0,-radius-29),Color(gold,0.85),2,true)
		draw_line(center+Vector2(0,-radius-29),center+Vector2(8,-radius-20),Color(gold,0.85),2,true)
		var thumb:=center+knob*0.68
		draw_circle(thumb,26,Color(0.07,0.055,0.12,0.82))
		draw_arc(thumb,25,0,TAU,40,Color("#e3c58b") if sprinting() else Color(gold,0.9),2,true)
		draw_circle(thumb,7,Color(gold,0.35))
		var f:=ThemeDB.fallback_font
		var marker:="SPRINT LOCKED" if locked else "DRAG ↑ SPRINT"
		draw_string(f,Vector2(0,center.y+radius+28),marker,HORIZONTAL_ALIGNMENT_CENTER,int(size.x),11,Color("#ffdb91") if locked else Color(gold,0.92))

class RoundAction extends Control:
	signal activated
	signal held_changed(held:bool)
	var key_name:=""
	var caption:=""
	var secondary:=""
	var held:=false
	var pointer:=-1
	var cooldown:=0.0
	var selected:=false
	var utility:=false
	var contextual:=false
	var font_size:=11
	var gold:=Color("#c7a36d")
	func _ready() -> void:
		mouse_filter=Control.MOUSE_FILTER_STOP
		set_process_input(true)
	func _has_point(point:Vector2) -> bool:
		return point.distance_to(size*0.5)<=minf(size.x,size.y)*0.50
	func local_hit(p:Vector2) -> bool:
		var local:Vector2=get_global_transform_with_canvas().affine_inverse()*p
		return _has_point(local)
	func _notification(what:int) -> void:
		if what==NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
			release()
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
			if event.pressed and pointer==-1 and local_hit(event.position):
				press(event.index)
				get_viewport().set_input_as_handled()
			elif not event.pressed and pointer==event.index:
				release()
				get_viewport().set_input_as_handled()
		elif event is InputEventScreenDrag and pointer==event.index:
			get_viewport().set_input_as_handled()
		elif not OS.has_feature("mobile") and event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed and pointer==-1 and local_hit(event.position):
				press(-2)
				get_viewport().set_input_as_handled()
			elif not event.pressed and pointer==-2:
				release()
				get_viewport().set_input_as_handled()
	func _draw() -> void:
		var c:=size*0.5
		var r:float=minf(size.x,size.y)*0.5-2
		if r<3:return
		var border:=Color("#f5db98") if selected or held or contextual else gold
		var bg:=Color(0.15,0.10,0.09,0.78) if selected or held else Color(0.018,0.016,0.035,0.40 if utility else (0.70 if contextual else 0.58))
		draw_circle(c,r,bg)
		draw_arc(c,r,0,TAU,64,Color(border,0.88 if utility else 0.95),1.1 if utility else 1.6,true)
		if not utility:draw_arc(c,r-4,0,TAU,48,Color(border,0.28),1,true)
		# A dark radial wedge drains clockwise; background stays transparent.
		if cooldown>0.002:
			var wedge:=PackedVector2Array([c])
			var count:int=maxi(2,ceili(48*cooldown))
			for i in range(count+1):
				var a:float=-PI/2+TAU*cooldown*i/count
				wedge.append(c+Vector2.from_angle(a)*(r-3))
			draw_colored_polygon(wedge,Color(0.015,0.012,0.03,0.76))
			draw_arc(c,r-2,-PI/2,-PI/2+TAU*cooldown,count,Color("#ffe0a4"),2.8,true)
		var font:=ThemeDB.fallback_font
		var line_height:float=font.get_height(font_size)
		var baseline:float=c.y-line_height/2+font.get_ascent(font_size)
		if not secondary.is_empty():baseline-=6
		draw_string(font,Vector2(1,baseline),caption,HORIZONTAL_ALIGNMENT_CENTER,int(size.x)-2,font_size,Color("#f3e3c2"))
		if not secondary.is_empty():
			draw_string(font,Vector2(1,baseline+13),secondary,HORIZONTAL_ALIGNMENT_CENTER,int(size.x)-2,9,Color(gold,0.95))
