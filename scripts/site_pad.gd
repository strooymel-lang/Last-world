extends Control

# Controls live in viewport space, keeping finger targets constant at all zooms.
const SIDE=54
const DIRS=[Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]
var keys:Array[Button]=[]
var game
var confirm_timer:=Timer.new()
const STEP=SIDE+8

func setup(owner_game)->void:
	game=owner_game
	confirm_timer.one_shot=true
	confirm_timer.process_mode=Node.PROCESS_MODE_ALWAYS
	add_child(confirm_timer)
	confirm_timer.timeout.connect(_allow_confirm)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var titles:=["Влево","Вправо","Вверх","Вниз","Развернуть на 180°","Сменить ориентацию","Отменить","Подтвердить"]
	for i in titles.size():
		var b:=Button.new()
		b.focus_mode=Control.FOCUS_NONE
		b.tooltip_text=titles[i]
		b.size=Vector2.ONE*SIDE
		var color:=Color("153043") if i<4 else Color("51351c")
		if i==6: color=Color("762f32")
		if i==7: color=Color("246141")
		for state in ["normal","hover","pressed","disabled"]:
			var fill:=color
			if state=="hover": fill=color.lightened(0.1)
			if state=="pressed": fill=color.darkened(0.26)
			if state=="disabled": fill=Color("303038")
			var style:=StyleBoxFlat.new()
			style.bg_color=Color(fill,0.97)
			style.border_color=Color("d8af6d") if state!="disabled" else Color("686870")
			style.set_border_width_all(2)
			style.set_corner_radius_all(8)
			style.shadow_size=3
			style.shadow_color=Color(0,0,0,0.5)
			b.add_theme_stylebox_override(state,style)
		add_child(b)
		keys.append(b)
		b.draw.connect(icon.bind(b,i))
		b.pressed.connect(activate.bind(i))
	hide()

func icon(b:Button,i:int)->void:
	var c:=b.size/2
	var ink:=Color("fff2cd") if not b.disabled else Color("98989f")
	var line:=func(a:Vector2,z:Vector2):b.draw_line(c+a,c+z,ink,3.5,true)
	if i<4:
		var d:=Vector2(DIRS[i])
		line.call(-11*d,11*d)
		for s in [-1,1]: line.call(11*d,2*d+d.orthogonal()*9*s)
	elif i==4:
		b.draw_arc(c,11,0.1,PI*1.83,26,ink,3.3,true)
		line.call(Vector2(10,-5),Vector2(1,-6))
		line.call(Vector2(10,-5),Vector2(10,-14))
	elif i==5:
		b.draw_rect(Rect2(c+Vector2(-12,-7),Vector2(24,14)),ink,false,2.5)
		b.draw_rect(Rect2(c+Vector2(-7,-12),Vector2(14,24)),ink,false,2.5)
	elif i==6:
		for s in [-1,1]: line.call(Vector2(-9,-9*s),Vector2(9,9*s))
	else:
		line.call(Vector2(-12,0),Vector2(-4,8))
		line.call(Vector2(-4,8),Vector2(12,-10))

func activate(i:int)->void:
	if game.world.ghost.is_empty(): return
	G.sfx("click")
	match i:
		4,5: return
		6: game._end_build()
		7: game._place_ghost()
		_: game._nudge(DIRS[i])
	sync()

# Только что открытая рамка не принимает касание по ✓: второй тап по карточке не должен строить.
func arm()->void:
	keys[7].mouse_filter=Control.MOUSE_FILTER_IGNORE
	if is_inside_tree(): confirm_timer.start(0.4)

func _allow_confirm()->void:
	keys[7].mouse_filter=Control.MOUSE_FILTER_STOP

func sync()->void:
	var g:Dictionary=game.world.ghost
	visible=not g.is_empty() and not game.holder.visible
	if not visible: return
	var footprint:Vector2i=game.world.rot_size(g.type,g.rot)
	var center:Vector2=(Vector2(g.cell)+Vector2(footprint)*0.5)*World.T
	var point:=get_viewport().get_canvas_transform()*center
	var half:Vector2=Vector2(footprint)*World.T*game.cam.zoom/2
	var width:=6*STEP-8
	var floor_y:=size.y-85-SIDE
	var sy:float=point.y+half.y+53
	if sy>floor_y: sy=point.y-half.y-SIDE-34
	var start:=Vector2(clampf(point.x-width/2,10,maxf(10,size.x-width-10)),clampf(sy,144,maxf(144,floor_y))).round()
	keys[4].hide()
	keys[5].hide()
	for i in [0,1,2,3,6,7]:
		keys[i].position=start+Vector2((i if i<4 else i-2)*STEP,0)
	var label:Label=game.build_label
	label.size=Vector2(width,40)
	label.position=start-Vector2(0,label.size.y+5)
	var permitted:bool=game.world.placement_ok()
	g.ok=permitted
	keys[7].disabled=not permitted
