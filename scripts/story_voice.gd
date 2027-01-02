extends VBoxContainer

const HOOKS := [
	"Кто позвал меня из леса?",
	"Почему Рейнар побледнел?",
	"Откуда Морвен знал, что их пять?",
	"Чей голос услышал Морвен?",
	"Что скрыто под нашим поселением?",
	"Как зажечь огни храма?",
	"Зачем вернулся Игнар?",
	"Кто идёт за Крейгардом?",
	"Что Игнар попросил у Эйдена?",
	"Кого мы ждали всё это время?",
	"Что осталось по ту сторону врат?",
	"Кто ответил на свет фонаря?"
]
var director=preload("res://scripts/chronicle.gd").new()
var screen:=Control.new()
var subtitle:=Label.new()
var pause_button:=Button.new()
var layer:=CanvasLayer.new()

func _cinema()->void:
	layer.layer=48
	add_child(layer)
	layer.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter=Control.MOUSE_FILTER_STOP
	screen.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	screen.hide()
	screen.draw.connect(_render)
	var strip:=PanelContainer.new()
	screen.add_child(strip)
	strip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	strip.offset_left=28
	strip.offset_right=-28
	strip.offset_bottom=-12
	strip.offset_top=-96
	var bg:=StyleBoxFlat.new()
	bg.bg_color=Color("090e1bf0")
	bg.set_corner_radius_all(10)
	strip.add_theme_stylebox_override("panel",bg)
	strip.add_child(subtitle)
	subtitle.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	subtitle.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	subtitle.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size",23)
	subtitle.add_theme_color_override("font_color",Color("fff1cb"))
	var controls:=HBoxContainer.new()
	screen.add_child(controls)
	controls.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	controls.offset_left=-345
	controls.offset_top=12
	controls.offset_right=-12
	controls.offset_bottom=64
	var close:=Button.new()
	close.text="К главе"
	for b in [pause_button,close]:
		controls.add_child(b)
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size",18)
	pause_button.pressed.connect(_press)
	close.pressed.connect(_ended)

var echo:=preload("res://scripts/echo_stage.gd").new()
var echo_id:=-1
var main_stream:AudioStream

func conversation(id:int)->void:
	if id<0 or id>=echo.LINES_RU.size(): return
	_stop()
	var stream=load("res://assets/voice/echo%02d.ogg"%id)
	if stream==null: return
	main_stream=player.stream
	echo_id=id
	echo.mouth_levels=echo.LEVELS[id].hex_decode()
	player.stream=stream
	meter.max_value=stream.get_length()
	length=ceili(meter.max_value)
	_press()

func _render()->void:
	var t:=meter.value
	if echo_id>=0:
		var speaker:=int(t>=6)
		echo.show_echo(screen,echo_id,6.0*speaker+2.55 if G.still_art() else t,screen.size)
		subtitle.text=("Эйден   ·   " if speaker==0 else "Рейнар   ·   ")+echo.LINES_RU[echo_id][speaker]
		return
	var cut:=director.cue(index,t)
	director.scene(screen,index,director.CUES[index][cut][0]+0.72 if G.still_art() else t,screen.size)
	subtitle.text=director.CUES[index][director.cue(index,t)][1]

var player := AudioStreamPlayer.new()
var action := Button.new()
var words := Label.new()
var toggle := Button.new()
var hook := Label.new()
var meter := ProgressBar.new()
var finished := false
var index := 0
var length := 0
var elapsed := -1

func setup(id:int, paragraph:String) -> void:
	name="StoryVoice"
	add_theme_constant_override("separation",6)
	add_child(player)
	_cinema()
	player.finished.connect(_ended)
	hook.add_theme_font_size_override("font_size",23)
	hook.add_theme_color_override("font_color",Color("ffd789"))
	hook.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	add_child(hook)
	var row:=HBoxContainer.new()
	add_child(row)
	action.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	action.custom_minimum_size.y=58
	action.add_theme_font_size_override("font_size",21)
	for state in ["normal","hover","pressed"]:
		var bg:=StyleBoxFlat.new()
		bg.bg_color=Color("432754") if state=="normal" else Color("664076")
		bg.set_corner_radius_all(12)
		bg.set_border_width_all(2)
		bg.border_color=Color("e5b870")
		action.add_theme_stylebox_override(state,bg)
	action.draw.connect(_symbol)
	action.pressed.connect(_press)
	row.add_child(action)
	toggle.custom_minimum_size.x=125
	toggle.pressed.connect(func():
		words.visible=not words.visible
		toggle.text="Скрыть" if words.visible else "Текст")
	row.add_child(toggle)
	meter.show_percentage=false
	meter.custom_minimum_size.y=6
	for key in ["background","fill"]:
		var bar:=StyleBoxFlat.new()
		bar.bg_color=Color("ffca72") if key=="fill" else Color("392e44")
		bar.set_corner_radius_all(3)
		meter.add_theme_stylebox_override(key,bar)
	add_child(meter)
	words.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	words.add_theme_font_size_override("font_size",20)
	add_child(words)
	select_record(id,paragraph)

func select_record(id:int,paragraph:String)->void:
	_stop()
	index=id
	finished=false
	hook.text=HOOKS[id]
	words.text=paragraph
	toggle.text="Текст"
	var path:="res://assets/voice/%02d.ogg"%(id+1)
	player.stream=load(path) if ResourceLoader.exists(path) else null
	words.visible=player.stream==null
	action.visible=not words.visible
	meter.visible=action.visible
	toggle.visible=action.visible
	if player.stream:
		meter.max_value=player.stream.get_length()
		length=ceili(meter.max_value)
		meter.value=0
		_update_label(0)

func _symbol()->void:
	if action.size.x<345: return
	var c:=Vector2(32,action.size.y*0.5)
	var ink:=Color("422445")
	action.draw_circle(c,17,Color("ffd790"))
	if player.playing and not player.stream_paused:
		for x in [-7,2]:
			action.draw_rect(Rect2(c+Vector2(x,-7),Vector2(5,14)),ink)
	else:
		action.draw_colored_polygon(PackedVector2Array([c+Vector2(-5,-9),c+Vector2(9,0),c+Vector2(-5,9)]),ink)

func _press()->void:
	if not player.stream: return
	if player.playing and not player.stream_paused:
		_pause()
		return
	player.volume_db=linear_to_db(maxf(0.00001,G.settings.voice))
	screen.show()
	screen.queue_redraw()
	if player.stream_paused:
		player.stream_paused=false
	else:
		finished=false
		meter.value=0
		player.play()
	G.narrating=G.settings.voice>0
	set_process(true)
	_update_label(int(meter.value))

func _pause()->void:
	player.stream_paused=true
	G.narrating=false
	set_process(false)
	_update_label(int(meter.value))

func _notification(what:int)->void:
	if what==NOTIFICATION_APPLICATION_PAUSED and player.playing: _pause()

func _update_label(t:int)->void:
	elapsed=t
	pause_button.text="Продолжить" if player.stream_paused else "Пауза"
	var caption:="Смотреть сцену"
	if finished: caption="Ещё раз"
	elif player.stream_paused: caption="Продолжить"
	elif player.playing: caption="Пауза"
	action.queue_redraw()
	action.text=caption+"    ·    0:%02d"%maxi(0,length-t)

func _process(_delta:float)->void:
	var before:=int(meter.value>=6) if echo_id>=0 else director.cue(index,meter.value)
	meter.value=player.get_playback_position()+AudioServer.get_time_since_last_mix()
	var now:=int(meter.value>=6) if echo_id>=0 else director.cue(index,meter.value)
	if not G.still_art() or before!=now: screen.queue_redraw()
	if int(meter.value)!=elapsed: _update_label(int(meter.value))

func _ended()->void:
	if echo_id>=0:
		_stop()
		finished=false
		meter.value=0
		_update_label(0)
		return
	_stop()
	finished=true
	meter.value=meter.max_value
	_update_label(0)

func _stop()->void:
	screen.hide()
	player.stop()
	player.stream_paused=false
	if echo_id>=0:
		echo_id=-1
		player.stream=main_stream
		main_stream=null
		if player.stream:
			meter.max_value=player.stream.get_length()
			length=ceili(meter.max_value)
	set_process(false)
	G.narrating=false

func _exit_tree()->void:
	_stop()
