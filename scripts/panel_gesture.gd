extends RefCounted

# Delay the initial press until the gesture has a direction. A scroll never
# changes a button's pressed/disabled state, nor the value under the finger.
var down:InputEventMouseButton
var slider:HSlider
var start_y:=0
var direction:=0
var forwarding:=false

func reset()->void:
	if direction==2 and is_instance_valid(slider):
		slider.drag_ended.emit(true)
	slider=null
	direction=0
	down=null

func handle(ev:InputEvent,sc:ScrollContainer)->void:
	if forwarding or not is_instance_valid(sc) or not sc.is_visible_in_tree(): return
	var vp:=sc.get_viewport()
	if ev is InputEventMouseButton and ev.button_index==MOUSE_BUTTON_LEFT:
		if ev.pressed:
			reset()
			if not sc.get_global_rect().has_point(ev.position): return
			if sc.get_v_scroll_bar().is_visible_in_tree() and sc.get_v_scroll_bar().get_global_rect().has_point(ev.position): return
			down=ev.duplicate()
			start_y=sc.scroll_vertical
			for item in sc.find_children("*","HSlider",true,false):
				if item.is_visible_in_tree() and item.get_global_rect().has_point(ev.position):
					slider=item
					break
			vp.set_input_as_handled()
		elif down!=null:
			vp.set_input_as_handled()
			var tap:bool=direction==0 and down.position.distance_to(ev.position)<12 and not ev.canceled
			var press:=down
			reset()
			if tap:
				# Deliver one complete click to the original target, after input dispatch.
				_forward.call_deferred(sc,press,ev.duplicate())
	elif ev is InputEventMouseMotion and down!=null:
		vp.set_input_as_handled()
		var delta:Vector2=ev.position-down.position
		if direction==0 and delta.length()>=12:
			if is_instance_valid(slider) and absf(delta.x)>absf(delta.y)*1.25:
				direction=2
				slider.drag_started.emit()
			else: direction=1
		if direction==1:
			sc.scroll_vertical=start_y-roundi(delta.y)
		elif direction==2 and is_instance_valid(slider):
			var r:=slider.get_global_rect()
			var pad:=slider.get_theme_icon("grabber").get_width()*0.5
			slider.ratio=clampf((ev.position.x-r.position.x-pad)/maxf(1,r.size.x-2*pad),0,1)

func _forward(sc:ScrollContainer,press:InputEventMouseButton,release:InputEventMouseButton)->void:
	if not is_instance_valid(sc) or not sc.is_visible_in_tree(): return
	var vp:=sc.get_viewport()
	forwarding=true
	release.position=press.position
	vp.push_input(press,true)
	vp.push_input(release,true)
	forwarding=false
