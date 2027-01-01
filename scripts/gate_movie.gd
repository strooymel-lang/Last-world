extends ColorRect

signal closed
const DURATION:=22.0
const VOICE:="res://assets/story/gate_lines.ogg"
const NIGHT:="res://assets/story/gate_night.ogg"
var stage=preload("res://scripts/gate_stage.gd").new()
var skip:=Button.new()
var lines:=AudioStreamPlayer.new()
var night:=AudioStreamPlayer.new()
var caption:=Label.new()
var speaker:=Label.new()
var bar:=PanelContainer.new()
var elapsed:=0.0
var ended:=false
var suspended:=false
var current:=-2

func _sound(player:AudioStreamPlayer,path:String,gain:float)->void:
	add_child(player)
	if gain<=0 or not ResourceLoader.exists(path): return
	player.stream=load(path)
	if player.stream!=null:
		player.volume_db=linear_to_db(clampf(gain,0,1))
		player.play()

func start(volume:float,music:float=1.0)->void:
	color=Color.BLACK
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter=Control.MOUSE_FILTER_STOP
	add_child(bar)
	var style:=StyleBoxFlat.new()
	style.bg_color=Color("091020eb")
	style.set_corner_radius_all(12)
	bar.add_theme_stylebox_override("panel",style)
	var stack:=VBoxContainer.new()
	stack.alignment=BoxContainer.ALIGNMENT_CENTER
	bar.add_child(stack)
	for label in [speaker,caption]:
		stack.add_child(label)
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size",18 if label==speaker else 26)
		label.add_theme_color_override("font_color",Color("fff5dc"))
	add_child(skip)
	skip.text="Пропустить"
	skip.add_theme_font_size_override("font_size",19)
	skip.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	skip.offset_left=-200
	skip.offset_right=-24
	skip.offset_top=17
	skip.offset_bottom=71
	skip.pressed.connect(finish)
	resized.connect(_layout)
	_layout()
	_sound(lines,VOICE,volume)
	_sound(night,NIGHT,music)
	_update_line()

func _layout()->void:
	var h:=minf(size.y,size.x*9/16)
	bar.size=Vector2(minf(size.x*0.91,760.0),84)
	bar.position=Vector2((size.x-bar.size.x)/2,(size.y+h)/2-98)

func _draw()->void:
	if not ended:
		var frame_time:=elapsed
		if G.still_art(): frame_time=2.9 if elapsed<5.4 else (7.5 if elapsed<9.8 else (15.5 if elapsed<20 else 21.3))
		stage.paint(self,frame_time,size)

func _update_line()->void:
	var idx:int=stage.line(elapsed)
	if current==idx: return
	current=idx
	bar.visible=idx>=0
	if idx>=0:
		speaker.text=stage.LINES[idx][2]
		speaker.add_theme_color_override("font_color",Color("87eeff") if idx in [0,2,8] else Color("ffc469"))
		caption.text=stage.LINES[idx][3]

func _process(delta:float)->void:
	if suspended or ended: return
	var before:=elapsed
	elapsed+=delta
	var master:=lines if lines.playing else night
	if master.playing:
		var audio_time:=master.get_playback_position()+AudioServer.get_time_since_last_mix()-AudioServer.get_output_latency()
		if audio_time>0 and absf(audio_time-elapsed)<0.45:
			elapsed+=clampf(audio_time-elapsed,-delta*0.2,delta*0.2)
	if elapsed>=DURATION:
		finish()
		return
	_update_line()
	if not G.still_art():
		queue_redraw()
	else:
		for cut in [5.4,9.8,20.0]:
			if before<cut and elapsed>=cut: queue_redraw()

func _notification(what:int)->void:
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_RESUMED]:
		suspended=what==NOTIFICATION_APPLICATION_PAUSED
		lines.stream_paused=suspended
		night.stream_paused=suspended

func finish()->void:
	if ended: return
	ended=true
	lines.stop()
	night.stop()
	hide()
	queue_free()
	closed.emit()
