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
	if G.settings.voice<=0:
		action.text="Голос выключен"
		return
	player.volume_db=linear_to_db(G.settings.voice)
	if player.stream_paused:
		player.stream_paused=false
	else:
		finished=false
		meter.value=0
		player.play()
	G.narrating=true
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
	var caption:="Слушать рассказ"
	if finished: caption="Ещё раз"
	elif player.stream_paused: caption="Продолжить"
	elif player.playing: caption="Пауза"
	action.queue_redraw()
	action.text=caption+"    ·    0:%02d"%maxi(0,length-t)

func _process(_delta:float)->void:
	meter.value=player.get_playback_position()
	if int(meter.value)!=elapsed: _update_label(int(meter.value))

func _ended()->void:
	_stop()
	finished=true
	meter.value=meter.max_value
	_update_label(0)

func _stop()->void:
	player.stop()
	player.stream_paused=false
	set_process(false)
	G.narrating=false

func _exit_tree()->void:
	_stop()
