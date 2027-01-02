extends Node
# Игровая сцена: камера, сенсорное управление, интерфейс.

const T := 32

var world: World
var cam: Camera2D
var layer: CanvasLayer
var root: Control
var touch: Control
var holder: MarginContainer
var top_labels := {}
var lbl_time: Label
var lbl_pop: Label
var btn_speed: Button
var btn_menu: Button
var btn_chat: Button
var glove: TextureRect
var glove_t := 0.0
var banner_panel: PanelContainer
var banner_lbl: Label
var banner_tw: Tween
var banner_wave:=-1
var btn_hints: Button
var hint_ver_shown := -1
var pscroll: ScrollContainer
var gesture=preload("res://scripts/panel_gesture.gd").new()
const Handbook=preload("res://scripts/handbook.gd")
var help_tab:=0 # 0 — советы, 1 — справочник
var book_section:=0
var site_pad=preload("res://scripts/site_pad.gd").new()
var craft_rows:Dictionary={}
var stock_lines:Dictionary={}
var queue_line:Label
var chat_page:=0
var chat_ver_shown := -1
var chat_rich: RichTextLabel
var toast_box: VBoxContainer
var card_level := 0
var crew_label: Label
var card: PanelContainer
var card_box: VBoxContainer
var bottom_bar: PanelContainer
var build_bar: Control
var build_label: Label
var fx_ctl: Control
var ambient: Ambient

var touches := {}
var tap_info := {}
var pinch_d := 0.0
var build_type := ""
var build_rot := 0
var autosave_t := 60.0
var ui_t := 0.0
var speeds := [1.0, 2.0, 0.0]
var speed_i := 0
var panel_kind := ""
const HealthReadout:=preload("res://scripts/health_readout.gd")
var card_health:HealthReadout
var roster_rows:=[]
var detail_v: Villager = null
var detail_refs := {}
var particles: Array = []
var flash := 0.0
var over := false


var slow_time := 0.0
var warning_time := 0.0
var warmup := 5.0
var perf_note: Label
var rain_count := 0
var weather_visible := false
var rain_time:=0.0
var rescue_btn:Button
var victim:Villager
var streaks:=PackedVector2Array()
func drop_count(weather:String)->int:
	if weather=="snow": return rain_count
	return mini(rain_count,ceili(rain_count*(0.4 if weather=="storm" else 0.28)))


func _reset_monitor() -> void:
	slow_time = 0.0
	warmup = 5.0
	warning_time = 0.0
	perf_note.hide()
	rain_count = [0, 62, 100, 140][int(G.settings.motion)]
	fx_ctl.queue_redraw()


func _watch_frames(dt: float, fps: float) -> void:
	if holder.visible:
		perf_note.hide()
		warning_time=0
		slow_time=0
		return
	if warning_time > 0.0:
		warning_time -= dt
		if warning_time <= 0.0:
			perf_note.hide()
			warmup = 90.0
		return
	if warmup > 0.0:
		warmup -= dt
		return
	if world.frozen or world.speed == 0 or holder.visible:
		slow_time = 0.0
		return
	if G.settings.light + G.settings.motion + G.settings.detail + G.settings.frames == 0:
		return
	var target := float(G.FPS[int(G.settings.frames)])
	slow_time = maxf(0.0, slow_time + (dt if fps < minf(30.0,target * 0.73) else -dt * 2.0))
	if slow_time >= 6.0:
		slow_time = 0.0
		perf_note.text = "  Низкая частота кадров · %d FPS  \n  Выберите 45 или 60 FPS в меню ⋮  \n  Телефон может нагреваться  " % roundi(fps)
		perf_note.show()
		warning_time = 9.0


func _ready() -> void:
	G.new_entry()
	world = World.new()
	add_child(world)
	cam = Camera2D.new()
	world.add_child(cam)
	world.camera = cam
	cam.zoom = Vector2(2.0, 2.0)
	var ok := false
	if G.want_continue:
		ok = _load_game()
		if not ok:
			over = true
			get_tree().call_deferred("change_scene_to_file","res://scenes/menu.tscn")
			return
	if not ok:
		world.new_world(randi(),G.endless,false,G.next_difficulty,G.endless or not G.next_story)
		if G.next_story and not G.endless: world.begin_story()
		G.next_story=false
		cam.position = world.center_of(world.spawn_cell)
	cam.make_current()
	_clamp_cam()
	if not G.want_continue and get_tree().current_scene == self: save_game(true)
	world.milestone.connect(G.record_feat)
	world.message.connect(_toast)
	world.banner.connect(_banner)
	world.hint_posted.connect(func(_t): glove_t = 20.0)
	world.game_over.connect(_on_game_over,CONNECT_DEFERRED)
	_build_ui()
	_build_overlay()
	perf_note = Label.new()
	perf_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	perf_note.add_theme_font_size_override("font_size", 17)
	perf_note.add_theme_color_override("font_color",Color("ffcb59"))
	perf_note.add_theme_stylebox_override("normal",G._btn_style(Color("21161bef"),Color("ff9640")))
	root.add_child(perf_note)
	perf_note.position = Vector2(12,70)
	G.graphics_changed.connect(_reset_monitor)
	_reset_monitor()
	if not world.story.is_empty(): _setup_story()
	ambient = Ambient.new()
	ambient.world = world
	add_child(ambient)
	for i in 140:
		particles.append(Vector2(randf(), fposmod(i*0.754877666+randf()*0.006,1.0)))
	get_tree().set_auto_accept_quit(false)


# =================================================================== сохранение
var save_worker:Thread

func _join_save()->void:
	if save_worker==null: return
	var ok:bool=save_worker.wait_to_finish()
	save_worker=null
	if not ok and is_inside_tree():
		_toast("Автосохранение не удалось. Проверьте свободное место.")
		autosave_t=10.0

func _exit_tree()->void:
	if OS.has_feature("mobile"): Engine.max_fps=G.FPS[int(G.settings.frames)]
	if gate_clip!=null: G.narrating=false
	_join_save()

func save_game(quiet: bool = false, background:=false) -> bool:
	_join_save()
	G.flush_feats()
	if over or world==null or world.villagers.is_empty(): return false
	var d := world.to_dict()
	d["title"]=G.world_title
	d["cam"] = [cam.position.x, cam.position.y, cam.zoom.x]
	if quiet and background:
		save_worker=Thread.new()
		# Deep-copy live inventories and buildings before serializing off the main thread.
		if save_worker.start(G.write_snapshot.bind(G.active_slot,d.duplicate(true)))==OK:
			autosave_t=60.0
			return true
		save_worker=null
	if not G.write_slot(G.active_slot,JSON.stringify(d,"",true,true),not quiet):
		_toast("Ошибка записи. Проверьте свободное место и повторите сохранение.")
		return false
	autosave_t=60.0
	if not quiet:
		_toast("Сохранено · "+G.world_title+" · "+Time.get_time_string_from_system())
	return true

func _load_game() -> bool:
	var manual:=G.manual_slot==G.active_slot
	G.manual_slot=-1
	var d := G.read_copy(G.active_slot,".manual") if manual else G.read_slot(G.active_slot)
	if d.is_empty(): return false
	if not manual and G.restored_staging.erase(G.active_slot):
		call_deferred("_toast","Мир восстановлен после прерванной записи")
	elif not manual and G.recovered_slot==G.active_slot:
		call_deferred("_toast","Мир восстановлен из резервной копии")
	# A manual checkpoint restores progress but keeps the current world name.
	if manual:
		var current:=G.read_slot(G.active_slot)
		d["title"]=current.get("title",d.get("title","Прежний мир"))
	G.world_title=str(d.get("title","Прежний мир"))
	G.endless=bool(d.get("endless",false))
	if not world.load_dict(d):
		return false
	if d.has("cam"):
		cam.position = Vector2(float(d.cam[0]), float(d.cam[1]))
		cam.zoom = Vector2(float(d.cam[2]), float(d.cam[2]))
	else:
		cam.position = world.center_of(world.spawn_cell)
	return true


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		if not over: save_game(true)
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		_ask_exit(true)
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if panel_kind=="story":
			var film=holder.find_child("StoryVoice",true,false)
			if film!=null and film.screen.visible:
				film._ended()
				return
		if gate_clip!=null:
			gate_clip.finish()
			return
		if panel_kind != "":
			_close_panel()
		elif build_type != "":
			_end_build()
		else:
			_ask_exit(true)

var exit_frozen:=false
func _ask_exit(quit_app:bool)->void:
	if over:
		if quit_app: get_tree().quit()
		return
	if panel_kind=="exit": return
	var box:=_open_panel("Сохранить игру перед выходом?", "exit")
	exit_frozen=world.frozen
	world.frozen=true
	box.add_child(_btn("Сохранить и выйти" if quit_app else "Сохранить и выйти в меню",_confirm_exit.bind(quit_app),250,"BtnGo"))
	box.add_child(_btn("Продолжить играть",_close_panel,250))

func _confirm_exit(quit_app:bool)->void:
	if panel_kind!="exit" or not save_game(): return
	if quit_app: get_tree().quit()
	else: get_tree().change_scene_to_file("res://scenes/menu.tscn")

func _exit_to_menu() -> void:
	_ask_exit(false)


# Однократная заставка рисуется только пока виден итоговый экран.
func _crest(canvas:Control, victory:bool, progress:float)->void:
	var mid:=canvas.size*0.5
	var gold:=Color("f2c778")
	var steel:=Color("c0d3de")
	var dark:=Color("211b26")
	var accent:=Color("196760" if victory else "852d39")
	var t:=smoothstep(0.0,1.0,progress)
	for sign_x in [-1,1]:
		var side:=float(sign_x)
		var grip:=mid+Vector2(side*48,32)
		var tip:=mid+Vector2(-side*(48+28*(1-t)),-36)
		var axis:=grip.direction_to(tip)
		var cross:=axis.orthogonal()
		var hilt:=grip+axis*18
		canvas.draw_line(grip,hilt,gold,6,true)
		canvas.draw_colored_polygon(PackedVector2Array([hilt+cross*5,tip-axis*12+cross*4,tip,tip-axis*12-cross*4,hilt-cross*5]),steel)
		canvas.draw_line(hilt,tip,Color("677689"),1.6,true)
		canvas.draw_line(hilt-cross*12,hilt+cross*12,gold,4,true)
		var tail:=mid+Vector2(side*(122-16*t),7)
		var arrow:=tail-Vector2(side*56,0)
		canvas.draw_line(tail,arrow,gold,2,true)
		for dy in [-5,5]:
			canvas.draw_line(arrow,arrow+Vector2(side*9,dy),gold,2,true)
			for n in 3:
				var notch:=tail-Vector2(side*(5*n+5),0)
				canvas.draw_line(notch,notch+Vector2(6*side,dy),gold,2,true)
	canvas.draw_set_transform(mid,0,Vector2.ONE*(0.75+t*0.25))
	var shield:=PackedVector2Array([Vector2(-32,-28),Vector2(0,-37),Vector2(32,-28),Vector2(27,16),Vector2(0,37),Vector2(-27,16),Vector2(-32,-28)])
	canvas.draw_colored_polygon(shield.slice(0,6),accent)
	canvas.draw_polyline(shield,gold,3,true)
	if victory:
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(-21,-12),Vector2(-9,-2),Vector2(0,-20),Vector2(9,-2),Vector2(21,-12),Vector2(16,8),Vector2(-16,8)]),gold)
		canvas.draw_line(Vector2(-15,13),Vector2(15,13),gold,4,true)
		canvas.draw_circle(Vector2.ZERO,3,accent)
	else:
		canvas.draw_circle(Vector2(0,-4),17,Color("eadbc3"))
		canvas.draw_rect(Rect2(-10,6,20,12),Color("eadbc3"))
		for x in [-7,7]: canvas.draw_circle(Vector2(x,-4),5,dark)
		for x in [-5,0,5]: canvas.draw_line(Vector2(x,12),Vector2(x,18),dark,2)
		canvas.draw_circle(Vector2(0,5),2,dark)
	canvas.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

func _defeat()->void:
	_close_panel()
	panel_kind="Посёлок погиб"
	holder.show()
	for side in ["left","right","top","bottom"]: holder.add_theme_constant_override("margin_"+side,0)
	var shade:=ColorRect.new()
	shade.color=Color("080711bd")
	holder.add_child(shade)
	var art:=TextureRect.new()
	art.texture=load("res://assets/end800.webp")
	art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	art.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	art.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	holder.add_child(art)
	var resize_art:=func():
		var h:=minf(holder.size.y,holder.size.x*0.8)
		art.custom_minimum_size=Vector2(h*1.25,h)
	holder.resized.connect(resize_art)
	resize_art.call()
	for i in 2:
		var line:=Label.new()
		line.text="Посёлок погиб" if i==0 else "Все жители погибли  ·  Пережито дней %d"%world.day_num()
		line.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		line.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		line.add_theme_font_size_override("font_size",24 if i==0 else 19)
		line.modulate=Color("ffe6b7")
		art.add_child(line)
		line.anchor_right=1
		line.anchor_top=0.345 if i==0 else 0.46
		line.anchor_bottom=line.anchor_top+0.09
	var sparks:=Control.new()
	sparks.mouse_filter=Control.MOUSE_FILTER_IGNORE
	art.add_child(sparks)
	sparks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sparks.draw.connect(func():
		var t:=float(sparks.get_meta("time",0.0))
		for i in 24:
			var u:=fposmod(t*(1+i%3)+i*0.618,1)
			var x:=0.5+0.093*sin(i*44.0)+0.017*sin(u*5+i)
			var pos:=sparks.size*Vector2(x,0.704-u*0.15)
			sparks.draw_circle(pos,1+i%2,Color(1,0.49+0.4*u,0.15,sin(PI*u)*0.9*(1.0-t))))
	# The skull, swords and lettering are baked into the upper part of end800.
	var sweep:=Shader.new()
	sweep.code="""shader_type canvas_item;
	uniform float progress = 0.0;
	varying vec4 tint;
	void vertex(){tint=COLOR;}
	void fragment(){
		vec2 uv=UV;
		float crest=1.0-smoothstep(0.29,0.37,uv.y);
		uv.y+=crest*0.024*(1.0-smoothstep(0.0,0.36,progress));
		vec4 tex=texture(TEXTURE,uv);
		float shine=1.0-smoothstep(0.0,0.105,abs(uv.x-mix(-0.12,1.12,progress)));
		float ribbon=smoothstep(0.10,0.15,uv.y)*(1.0-smoothstep(0.24,0.29,uv.y));
		tex.rgb+=vec3(0.44,0.07,0.035)*shine*ribbon;
		COLOR=tex*tint;
	}"""
	var fx:=ShaderMaterial.new()
	fx.shader=sweep
	art.material=fx
	var flash:=art.create_tween()
	flash.tween_method(func(t:float):fx.set_shader_parameter("progress",t),0.0,1.0,1.35)
	flash.tween_callback(func():art.material=null)
	var cycle:=sparks.create_tween()
	cycle.tween_method(func(t:float):
		sparks.set_meta("time",t)
		sparks.queue_redraw()
		art.self_modulate=Color(1,1-0.06*sin(t*PI),1-0.08*sin(t*PI)),0.0,1.0,5.0)
	var leave:=_btn("В главное меню",func(): get_tree().change_scene_to_file("res://scenes/menu.tscn"))
	art.add_child(leave)
	leave.anchor_left=0.25
	leave.anchor_right=0.75
	leave.anchor_top=0.77
	leave.anchor_bottom=0.86
	leave.disabled=true
	shade.modulate.a=0
	art.modulate.a=0
	var fade:=art.create_tween().set_parallel()
	fade.tween_property(shade,"modulate:a",1,0.32)
	fade.tween_property(art,"modulate:a",1,0.42)
	fade.chain().tween_callback(func():leave.disabled=false)

func _on_game_over() -> void:
	over = true
	world.frozen=true
	for child in root.get_children():
		if child!=holder and child is CanvasItem: child.hide()
	G.flush_feats()
	_join_save()
	if not world.won: G.delete_save()
	G._fade_out=1.0
	G.game_music(G.TRACKS.size()+int(world.won))
	if not world.won:
		_defeat()
		return
	var box := _open_panel("Посёлок процветает")
	var crest:=Control.new()
	crest.mouse_filter=Control.MOUSE_FILTER_IGNORE
	crest.custom_minimum_size=Vector2(256,84)
	box.add_child(crest)
	crest.draw.connect(func():_crest(crest,world.won,float(crest.get_meta("progress",0.0))))
	crest.create_tween().tween_method(func(x:float):
		crest.set_meta("progress",x)
		crest.queue_redraw(),0.0,1.0,0.55)
	var emblem:=Label.new()
	emblem.text="ПОБЕДА" if world.won else "ПРОИГРЫШ"
	emblem.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	emblem.add_theme_font_size_override("font_size",36)
	box.add_child(emblem)
	emblem.modulate=Color("ffe08c" if world.won else "ff8979")
	var sweep:=Shader.new()
	sweep.code="""shader_type canvas_item;
	uniform float progress = -0.2;
	void fragment(){
		float x=FRAGCOORD.x*SCREEN_PIXEL_SIZE.x;
		float shine=1.0-smoothstep(0.0,0.15,abs(x-progress));
		COLOR.rgb=mix(COLOR.rgb,vec3(1.0,0.91,0.53),shine*0.85);
	}"""
	var material_fx:=ShaderMaterial.new()
	material_fx.shader=sweep
	emblem.material=material_fx
	var tween:=emblem.create_tween()
	tween.tween_method(func(x:float):material_fx.set_shader_parameter("progress",x),-0.2,1.2,1.2)
	tween.tween_callback(func():emblem.material=null)
	var l := Label.new()
	l.text = "Вы выстояли %d дней."%G.VICTORY_DAYS[world.difficulty] if world.won else "Все жители погибли. Пережито дней: %d." % world.day_num()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	box.add_child(l)
	var leave:=_btn("В главное меню", func(): get_tree().change_scene_to_file("res://scenes/menu.tscn"))
	leave.disabled=true
	box.add_child(leave)
	leave.create_tween().tween_callback(func():leave.disabled=false).set_delay(0.32)


# =================================================================== ввод
func _screen_to_world(p: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform().affine_inverse() * p


func _clamp_cam() -> void:
	var bounds:=Vector2(world.map_w,world.map_h)*T
	var half:Vector2=(get_viewport().get_visible_rect().size/(cam.zoom*2)).min(bounds*0.5)
	cam.position=cam.position.clamp(half,bounds-half)
	if world.stronghold==null:
		var cell:=world.cell_of(cam.position)
		if not world.revealed[cell.y*world.map_w+cell.x] and not world._near_revealed(cell,3):
			var nearest:=world.center_of(world.spawn_cell)
			for v in world.villagers:
				if v.pos.distance_squared_to(cam.position)<nearest.distance_squared_to(cam.position): nearest=v.pos
			var toward:=cam.position.direction_to(nearest)
			for i in 170:
				if world._near_revealed(world.cell_of(cam.position),2): break
				cam.position+=toward*T
			cam.position=cam.position.clamp(half,bounds-half)


func _pinch_dist() -> float:
	var ks := touches.keys()
	if ks.size() < 2:
		return 0.0
	return (touches[ks[0]] as Vector2).distance_to(touches[ks[1]])


func _on_touch(ev: InputEvent) -> void:
	if over or panel_kind=="atlas": return
	if ev is InputEventScreenTouch:
		if ev.pressed:
			touches[ev.index] = ev.position
			tap_info[ev.index] = {"p": ev.position, "t": Time.get_ticks_msec(), "moved": false}
			if touches.size() == 2:
				pinch_d = _pinch_dist()
		else:
			var ti = tap_info.get(ev.index)
			var was_single := touches.size() == 1
			touches.erase(ev.index)
			tap_info.erase(ev.index)
			if ti != null and not ti.moved and was_single and Time.get_ticks_msec() - int(ti.t) < 600:
				_tap(ev.position)
			pinch_d = 0.0
	elif ev is InputEventScreenDrag:
		touches[ev.index] = ev.position
		var ti2 = tap_info.get(ev.index)
		if ti2 != null and (ti2.p as Vector2).distance_to(ev.position) > 14.0:
			ti2.moved = true
		if touches.size() == 1:
			cam.position -= ev.relative / cam.zoom.x * (0.5 + float(G.settings.pan))
			_clamp_cam()
		elif touches.size() >= 2:
			var d := _pinch_dist()
			if pinch_d > 10.0 and d > 10.0:
				var z := clampf(cam.zoom.x * d / pinch_d, 0.55, 3.6)
				cam.zoom = Vector2(z, z)
				_clamp_cam()
			pinch_d = d
	elif ev is InputEventMouseButton and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP:
			cam.zoom = Vector2.ONE * clampf(cam.zoom.x * 1.1, 0.55, 3.6)
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cam.zoom = Vector2.ONE * clampf(cam.zoom.x / 1.1, 0.55, 3.6)
		_clamp_cam()


func _input(ev: InputEvent) -> void:
	if gate_clip!=null: return
	if panel_kind not in ["map","atlas"]:
		gesture.handle(ev,pscroll)


func _tap(sp: Vector2) -> void:
	var wp := _screen_to_world(sp)
	if build_type != "":
		var rs := world.rot_size(build_type, build_rot)
		var c := Vector2i(int(floor(wp.x / T - rs.x / 2.0 + 0.5)), int(floor(wp.y / T - rs.y / 2.0 + 0.5)))
		var keep_move: Variant = world.ghost.get("move", null)
		world.ghost = {"type": build_type, "cell": c, "ok": false, "rot": build_rot}
		if keep_move != null:
			world.ghost["move"] = keep_move
		site_pad.sync()
		return
	if not world.wilds.sites.is_empty() and world.wilds.hp>0:
		var site:Vector2i=world.wilds.sites[0]
		if world.revealed[site.y*world.map_w+site.x] and wp.distance_to(world.center_of(site)-Vector2(0,16))<30 and world.pick(wp).get("kind","")!="villager":
			_region_map()
			return
	var p := world.pick(wp)
	world.selected = p
	_show_card()


# =================================================================== утилиты UI
func _btn(text: String, cb: Callable, min_w: float = 0.0, variant: String = "", icon_name: String = "") -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, 46)
	if text == "X" and variant == "":
		variant = "BtnClose"
	if variant != "":
		b.theme_type_variation = variant
	if icon_name != "":
		b.icon = G.tex(icon_name)
		b.expand_icon = false
		b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.resized.connect(func(): b.pivot_offset = b.size * 0.5)
	b.button_down.connect(func():
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector2(0.93, 0.93), 0.06))
	b.button_up.connect(func():
		var tw2 := b.create_tween()
		tw2.tween_property(b, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))
	b.pressed.connect(func(): G.sfx("click"))
	b.pressed.connect(cb)
	return b


func _icon(name: String, sz: float = 24.0) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = G.tex(name)
	tr.custom_minimum_size = Vector2(sz, sz)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return tr


func _missing_text(cost: Dictionary) -> String:
	var parts: Array = []
	for k in cost:
		var lack: int = int(cost[k]) - world.get_stock(str(k))
		if lack > 0:
			parts.append("%s %d" % [str(G.RES_NAME.get(k, k)), lack])
	return ", ".join(parts)


func _cost_text(cost: Dictionary) -> String:
	var parts: Array = []
	for k in cost:
		parts.append("%s %d" % [G.RES_NAME[k], int(cost[k])])
	return ", ".join(parts)


func _toast(text: String) -> void:
	if toast_box == null:
		return
	var key:=World.repeat_key(text)
	var count:=1
	if key!="" and toast_box.get_child_count()>0:
		var old:=toast_box.get_child(-1)
		if old.get_meta("batch","")==key:
			count=int(old.get_meta("count",1))+1
			toast_box.remove_child(old)
			old.queue_free()
	var l := Label.new()
	l.set_meta("batch",key)
	l.set_meta("count",count)
	l.text = text+(" ×"+str(count) if count>1 else "")
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	l.add_theme_constant_override("outline_size", 6)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.custom_minimum_size.x = 480
	toast_box.add_child(l)
	while toast_box.get_child_count() > 5:
		toast_box.get_child(0).queue_free()
		toast_box.remove_child(toast_box.get_child(0))
	# таймер принадлежит самой надписи и исчезает вместе с ней:
	# лямбда общего таймера переживала надпись и сыпала «Lambda capture was freed»
	var life := l.create_tween()
	life.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	life.tween_interval(8.0)
	life.tween_callback(l.queue_free)


func _banner(text: String, kind: String) -> void:
	# крупное объявление сверху экрана (волна - красным, победа - зелёным)
	if banner_panel == null:
		return
	var col := Color(1.0, 0.25, 0.2)
	var bg := Color(0.22, 0.02, 0.02, 0.9)
	var edge := Color(1.0, 0.35, 0.25)
	if kind == "win":
		col = Color(0.7, 1.0, 0.55)
		bg = Color(0.03, 0.16, 0.05, 0.9)
		edge = Color(0.55, 0.95, 0.45)
	elif kind in ["watch","night"]:
		col=Color("ffd990")
		bg=Color("271829ee")
		edge=Color("dfab56")
	elif kind == "info":
		col = Color(1.0, 0.88, 0.45)
		bg = Color(0.17, 0.10, 0.02, 0.9)
		edge = Color(1.0, 0.82, 0.25)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = Color("e6b763") if world.stronghold!=null else edge
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(10)
	banner_panel.add_theme_stylebox_override("panel", sb)
	var compact:=kind in ["watch","night"]
	var half:=245 if compact else (270 if kind in ["danger","win"] else 385)
	banner_lbl.custom_minimum_size.x=half*2-32
	banner_panel.offset_left=-half
	banner_panel.offset_right=half
	banner_panel.offset_bottom=banner_panel.offset_top
	banner_lbl.add_theme_font_size_override("font_size",19 if compact else 31)
	banner_wave=world.raid_wave if kind=="danger" and text.begins_with("Волна №") else -1
	banner_lbl.text = text
	banner_lbl.add_theme_color_override("font_color", col)
	if banner_tw != null and banner_tw.is_valid():
		banner_tw.kill()
	banner_panel.visible = true
	banner_panel.modulate = Color(1, 1, 1, 0)
	banner_tw = banner_panel.create_tween()
	banner_tw.tween_property(banner_panel, "modulate:a", 1.0, 0.25)
	if kind == "danger":
		for i in 3:
			banner_tw.tween_property(banner_panel, "modulate:a", 0.5, 0.25)
			banner_tw.tween_property(banner_panel, "modulate:a", 1.0, 0.25)
	banner_tw.tween_interval(4.5 if kind=="night" else (2.6 if compact else 4.0))
	banner_tw.tween_property(banner_panel, "modulate:a", 0.0, 0.8)
	banner_tw.tween_callback(func(): banner_panel.visible = false)


func _build_overlay() -> void:
	# верхний слой интерфейса: красное объявление и белая перчатка-указатель на чат
	banner_panel = PanelContainer.new()
	banner_panel.anchor_left = 0.5
	banner_panel.anchor_right = 0.5
	banner_panel.offset_left = -400
	banner_panel.offset_right = 400
	banner_panel.offset_top = 70
	banner_panel.offset_bottom = 70
	banner_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_panel.visible = false
	root.add_child(banner_panel)
	banner_lbl = Label.new()
	banner_lbl.custom_minimum_size.x = 760
	banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	banner_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_lbl.add_theme_font_size_override("font_size", 38)
	banner_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	banner_lbl.add_theme_constant_override("outline_size", 10)
	banner_panel.add_child(banner_lbl)
	glove = TextureRect.new()
	glove.texture = G.tex("u_glove")
	glove.custom_minimum_size = Vector2(40, 45)
	glove.size = Vector2(40, 45)
	glove.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glove.stretch_mode = TextureRect.STRETCH_SCALE
	glove.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	glove.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glove.visible = false
	root.add_child(glove)


# =================================================================== построение интерфейса
var scatter_btn:Button
var grain_btn:Button
var grain_field:Dictionary={}
var card_stage:=-1
var golden:Button
var fortbar:HBoxContainer
func _build_ui() -> void:
	layer = CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	root = Control.new()
	root.theme = G.make_theme()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	touch = Control.new()
	touch.set_anchors_preset(Control.PRESET_FULL_RECT)
	touch.mouse_filter = Control.MOUSE_FILTER_STOP
	touch.gui_input.connect(_on_touch)
	root.add_child(touch)

	var clouds := preload("res://scripts/cloud_layer.gd").new()
	clouds.camera = cam
	clouds.world = world
	root.add_child(clouds)
	var rays := preload("res://scripts/sun_layer.gd").new()
	rays.camera = cam
	rays.world = world
	root.add_child(rays)
	fx_ctl = Control.new()
	fx_ctl.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx_ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx_ctl.draw.connect(_draw_weather)
	root.add_child(fx_ctl)
	rescue_btn=_btn("",_rescue,186)
	root.add_child(rescue_btn)
	rescue_btn.position=Vector2(12,96)
	rescue_btn.add_theme_stylebox_override("normal",G._btn_style(Color("80252a"),Color("ffad73")))
	rescue_btn.add_theme_font_size_override("font_size",18)
	rescue_btn.hide()

	scatter_btn=_btn("Разогнать ворон",func():
		world.province.scatter()
		scatter_btn.hide())
	scatter_btn.add_theme_font_size_override("font_size",17)
	root.add_child(scatter_btn)
	_style_scatter()
	scatter_btn.hide()
	grain_btn=_btn("Собрать зерно",func():_collect_grain(grain_field),0,"BtnGo")
	grain_btn.add_theme_font_size_override("font_size",17)
	root.add_child(grain_btn)
	grain_btn.hide()
	if world.stronghold!=null:
		fortbar=HBoxContainer.new()
		root.add_child(fortbar)
		fortbar.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		fortbar.grow_horizontal=Control.GROW_DIRECTION_BEGIN
		fortbar.offset_right=-32
		fortbar.offset_top=82
		golden=_btn("Залп",func():world.stronghold.volley(),168)
		# текст прижат вправо: стрелки слева больше не перекрывают подпись
		golden.alignment=HORIZONTAL_ALIGNMENT_RIGHT
		golden.add_theme_color_override("font_color",Color("ffd264"))
		golden.draw.connect(func():
			for i in 3:
				var phase:=clampf((0.65-world.stronghold.release_time-i*0.065)*2,0,1)
				var pt:=Vector2(10+7*i,31)
				if phase>0 and phase<1:
					var tip:=pt+Vector2(-70-i*26,-70)*phase+Vector2.UP*180*phase*(1-phase)
					golden.draw_line(tip,tip+Vector2(10,18),Color("ffdc7b"),3)
					golden.draw_circle(tip,3,Color.WHITE)
				golden.draw_line(pt,pt+Vector2(5,-17),Color.GOLD,2)
				golden.draw_line(pt,pt+Vector2(-2,-6),Color.GOLD,2)
			golden.draw_rect(Rect2(2,42,(golden.size.x-4)*world.stronghold.data.get("charge",0)/100,3),Color.GOLD))
		fortbar.add_child(golden)
		fortbar.add_child(_btn("Летопись",chronicle))
	# верхняя панель
	var top := PanelContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	root.add_child(top)
	var hb := HBoxContainer.new()
	var inset := MarginContainer.new()
	inset.add_theme_constant_override("margin_right", 34)
	top.add_child(inset)
	inset.add_child(hb)
	var resources := GridContainer.new()
	resources.columns = 8
	var resize_inventory:=func(): resources.columns=6 if root.size.x<1140 else 8
	root.resized.connect(resize_inventory)
	resize_inventory.call()
	resources.add_theme_constant_override("v_separation", 1)
	resources.add_theme_constant_override("h_separation", 4)
	resources.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(resources)
	for k in ["wood", "plank", "stone", "iron", "coal", "copper", "gold", "emerald", "food", "bread", "medicine", "pickaxe", "spear", "axe", "grain", "crystal"]:
		var item := HBoxContainer.new()
		item.add_theme_constant_override("separation", 3)
		item.add_child(_icon("i_" + k, 19))
		item.tooltip_text=G.RES_NAME.get(k,"Запасы еды")
		var tile:=StyleBoxFlat.new()
		tile.bg_color=Color("30283d") if k in ["gold","emerald","crystal"] else Color("202732")
		tile.set_corner_radius_all(4)
		item.draw.connect(func():item.draw_style_box(tile,Rect2(Vector2.ZERO,item.size)))
		var l := Label.new()
		l.text = "0"
		l.add_theme_font_size_override("font_size", 15)
		l.custom_minimum_size.x = 32
		l.clip_text = true
		item.add_child(l)
		resources.add_child(item)
		top_labels[k] = l
	# Only the status column flexes. Long counters cannot push controls off screen.
	var status := VBoxContainer.new()
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	status.add_theme_constant_override("separation", 1)
	hb.add_child(status)
	lbl_time = Label.new()
	lbl_pop = Label.new()
	for label in [lbl_time, lbl_pop]:
		label.add_theme_font_size_override("font_size", 16)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.clip_text = true
		status.add_child(label)
		label.resized.connect(_refit_status.bind(label),CONNECT_DEFERRED)
	btn_chat = _btn("Чат", _show_chat, 84, "BtnChat", "u_chat")
	btn_chat.custom_minimum_size.y = 34
	hb.add_child(btn_chat)
	btn_hints = _btn("Советы", _show_hints, 100)
	btn_hints.custom_minimum_size.y = 34
	btn_hints.add_theme_font_size_override("font_size", 17)
	hb.add_child(btn_hints)
	btn_speed = _btn("x1", _cycle_speed, 64)
	btn_speed.custom_minimum_size.y = 34
	hb.add_child(btn_speed)
	btn_menu = _btn("⋮", _show_menu, 48, "BtnMenu")
	btn_menu.custom_minimum_size = Vector2(56, 48)
	btn_menu.add_theme_font_size_override("font_size", 30)
	btn_menu.tooltip_text = "Меню и настройки"
	hb.add_child(btn_menu)

	toast_box = VBoxContainer.new()
	toast_box.position = Vector2(10, top.size.y + 6)
	top.resized.connect(func(): toast_box.position.y = top.size.y + 6)
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toast_box)

	# нижняя панель
	bottom_bar = PanelContainer.new()
	bottom_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(bottom_bar)
	var bb := HBoxContainer.new()
	bb.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom_bar.add_child(bb)
	var defs := [["СТРОЙКА", _show_build, "BtnBuild", "u_build"], ["ЖИТЕЛИ", _show_villagers, "BtnPeople", "u_people"],
		["СКЛАД", _show_inventory, "BtnStock", "u_bag"], ["КАРТА", _show_map, "BtnMap", "u_map"]]
	bb.add_theme_constant_override("separation", 6)
	for d in defs:
		var b := _btn(d[0], d[1], 0, d[2], d[3])
		b.custom_minimum_size = Vector2(0, 54)
		var accent:Color=[Color("b8da89"),Color("92bdea"),Color("f1c379"),Color("7cdcd1")][bb.get_child_count()]
		b.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_color_override("font_color",accent)
		for state in ["normal","hover","pressed"]:
			var skin:=G._btn_style(Color("19232b").lerp(accent,0.06 if state=="normal" else 0.21),accent.darkened(0.35))
			skin.set_border_width_all(1)
			skin.border_width_top=3
			skin.set_corner_radius_all(6)
			b.add_theme_stylebox_override(state,skin)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 16)
		bb.add_child(b)

	# панель размещения здания
	build_bar = site_pad
	root.add_child(site_pad)
	site_pad.setup(self)
	build_label=Label.new()
	build_label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	build_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	build_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	build_label.clip_text=true
	build_label.add_theme_font_size_override("font_size",16)
	build_label.add_theme_stylebox_override("normal",G._btn_style(Color("11151dec"),Color("bd9557")))
	site_pad.add_child(build_label)

	# карточка выбранного объекта
	card = PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	card.position = Vector2(10, 0)
	card.offset_left = 10
	card.offset_bottom = -72
	card.custom_minimum_size.x = 410
	card.visible = false
	root.add_child(card)
	card_box = VBoxContainer.new()
	var scroller:=ScrollContainer.new()
	scroller.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	card.add_child(scroller)
	card_box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroller.add_child(card_box)
	card_box.minimum_size_changed.connect(func():
		scroller.custom_minimum_size.y=minf(card_box.get_combined_minimum_size().y,root.size.y-180))

	holder = MarginContainer.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.add_theme_constant_override("margin_left", 80)
	holder.add_theme_constant_override("margin_right", 80)
	holder.add_theme_constant_override("margin_top", 56)
	holder.add_theme_constant_override("margin_bottom", 70)
	holder.visible = false
	holder.mouse_filter=Control.MOUSE_FILTER_IGNORE
	root.add_child(holder)
	root.move_child(bottom_bar,-1)


func _cycle_speed() -> void:
	speed_i = (speed_i + 1) % speeds.size()
	world.speed = float(speeds[speed_i])
	btn_speed.text = "Пауза" if world.speed == 0.0 else "x%d" % int(world.speed)


# =================================================================== панели
func _close_panel() -> void:
	if panel_kind=="exit" and not over: world.frozen=exit_frozen
	if gate_clip!=null: gate_clip.finish()
	if atlas!=null:
		if not over: world.frozen=atlas_paused
		atlas.hide()
		atlas.queue_free()
		root.remove_child(atlas)
		atlas=null
	if panel_kind=="story" and not over:
		world.frozen=story_was_frozen
		world.story.opening=false
	if over and panel_kind in ["Посёлок погиб","Посёлок процветает"]: return
	holder.visible = false
	gesture.reset()
	craft_rows.clear()
	stock_lines.clear()
	pscroll = null
	panel_kind = ""
	roster_rows.clear()
	detail_v = null
	for c in holder.get_children():
		c.queue_free()
		holder.remove_child(c)


func _open_panel(title: String, kind: String = "") -> VBoxContainer:
	_close_panel()
	if build_type!="": _end_build()
	card.hide()
	world.selected={}
	panel_kind = kind if kind != "" else title
	holder.visible = true
	var pc := PanelContainer.new()
	pc.modulate.a = 0.0
	holder.add_child(pc)
	pc.create_tween().tween_property(pc, "modulate:a", 1.0, 0.18)
	var vb := VBoxContainer.new()
	pc.add_child(vb)
	var hb := HBoxContainer.new()
	vb.add_child(hb)
	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 26)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(t)
	if not over: hb.add_child(_btn("X", _close_panel, 56))
	# Разделы переключаются нижней постоянной панелью.
	var sc := ScrollContainer.new()
	sc.follow_focus=false
	sc.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	sc.scroll_vertical=0
	sc.scroll_deadzone = 100000
	pscroll = sc
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(sc)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(content)
	return content


func _show_chat() -> void:
	if panel_kind == "chat":
		_close_panel()
		return
	_build_chat()


func _rich(bb: String, size: int = 17) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_theme_font_size_override("normal_font_size", size)
	r.add_theme_font_size_override("bold_font_size", size)
	r.text = bb
	return r


func _bb(t: String) -> String:
	return t.replace("[", "[lb]")


func _build_chat(page:=0) -> void:
	chat_page=page
	var box := _open_panel("Чат посёлка", "chat")
	world.chat_unread = 0
	var note := Label.new()
	note.text = "До 80 записей. Беседы сохраняются вместе с миром. События видны две минуты."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_font_size_override("font_size", 13)
	note.modulate = Color(0.7, 0.7, 0.72)
	box.add_child(note)
	var pages:=HBoxContainer.new()
	pages.name="ChatPages"
	pages.add_child(_btn("Раньше",func(): _build_chat(1)))
	pages.add_child(_btn("Позже",func(): _build_chat(0)))
	box.add_child(pages)
	chat_rich = RichTextLabel.new()
	chat_rich.bbcode_enabled = true
	chat_rich.fit_content = true
	chat_rich.scroll_active = false
	chat_rich.scroll_following=false
	chat_rich.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	chat_rich.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chat_rich.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chat_rich.add_theme_font_size_override("normal_font_size", 19)
	chat_rich.add_theme_font_size_override("bold_font_size", 19)
	box.add_child(chat_rich)
	_refresh_chat()
	world.chat_unread = 0


func _refresh_chat() -> void:
	if chat_rich == null or not is_instance_valid(chat_rich) or not chat_rich.is_inside_tree():
		return
	var pages=chat_rich.get_parent().get_node("ChatPages")
	pages.visible=world.chat_log.size()>40
	if not pages.visible: chat_page=0
	pages.get_child(0).disabled=chat_page==1
	pages.get_child(1).disabled=chat_page==0
	if world.chat_log.is_empty():
		chat_rich.text = "Пока тихо. Жители разговаривают, когда отдыхают рядом."
	else:
		var lines := PackedStringArray()
		# Один RichTextLabel вместо десятков отдельных элементов интерфейса.
		var end:=maxi(0,world.chat_log.size()-chat_page*40)
		for m in world.chat_log.slice(maxi(0,end-40),end):
			var h: float = float(m.h)
			var stamp := "День %d, %02d:%02d" % [int(m.d), int(h), int((h - int(h)) * 60.0)]
			var who: String = str(m.w)
			if who == "":
				lines.append("[color=#8a8f9a]%s[/color]  [color=#e6d27a]%s[/color]" % [stamp, _bb(str(m.t))])
			else:
				lines.append("[color=#8a8f9a]%s[/color]  [b][color=#9fd3ff]%s[/color][/b]: %s" % [stamp, _bb(who), _bb(str(m.t))])
		chat_rich.text = "\n\n".join(lines)
	chat_ver_shown = world.chat_ver


func _show_hints() -> void:
	if panel_kind == "hints":
		_close_panel()
		return
	_build_hints()


func _build_hints() -> void:
	var box := _open_panel("Советы" if help_tab == 0 else "Справочник", "hints")
	world.hint_unread = 0
	hint_ver_shown = world.hint_ver
	var switch := HBoxContainer.new()
	box.add_child(switch)
	for i in 2:
		var b := _btn(["Советы", "Справочник"][i], func():
			help_tab = i
			_build_hints(), 0, "BtnGo" if i == help_tab else "BtnMenu")
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		switch.add_child(b)
	if help_tab == 1:
		Handbook.build(self, box, book_section)
		return
	if world.hint_log.is_empty():
		var e := Label.new()
		e.text = "Советов пока нет."
		box.add_child(e)
	for m in world.hint_log:
		var h: float = float(m.h)
		var stamp := "День %d, %02d:%02d" % [int(m.d), int(h), int((h - int(h)) * 60.0)]
		var row:=HBoxContainer.new()
		box.add_child(row)
		var face:=TextureRect.new()
		face.texture=_hint_face(m)
		face.custom_minimum_size=Vector2(42,42)
		face.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(face)
		var speech:=PanelContainer.new()
		speech.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		speech.add_theme_stylebox_override("panel",G._btn_style(Color("1a2532"),Color("475563")))
		row.add_child(speech)
		speech.add_child(_rich("[color=#a2afbd]%s[/color]  [color=#ffd98a]%s[/color]" % [stamp, _bb(str(m.t))], 19))
		box.add_child(HSeparator.new())


# Портрет того жителя, о котором совет; у общих советов - строитель.
func _hint_face(message:Dictionary)->AtlasTexture:
	var portrait:=AtlasTexture.new()
	portrait.atlas=message.portrait if message.get("portrait")!=null else G.tex("ch_builder_0")
	portrait.region=Rect2(0,0,16,16)
	return portrait


func _show_menu() -> void:
	if panel_kind == "menu":
		_close_panel()
		return
	var box := _open_panel("Меню и настройки", "menu")
	box.add_theme_constant_override("separation",8)
	var actions:=HBoxContainer.new()
	box.add_child(actions)
	for action in [_btn("Продолжить игру",_close_panel,220,"BtnGo"),_btn("Сохранить сейчас",func(): save_game())]:
		action.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		actions.add_child(action)
	var section := Label.new()
	section.text = "ГРАФИКА, УПРАВЛЕНИЕ И ЗВУК"
	section.add_theme_font_size_override("font_size", 15)
	section.add_theme_color_override("font_color", Color(0.86, 0.72, 0.43))
	box.add_child(section)
	G.build_settings_box(box)
	var help:=Label.new()
	help.text="Вверх и вниз — прокрутка. Влево и вправо — настройка ползунка."
	help.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	help.add_theme_font_size_override("font_size",15)
	help.modulate=Color("cdbb9e")
	box.add_child(help)
	box.add_child(HSeparator.new())
	box.add_child(_btn("В главное меню", _exit_to_menu, 220, "BtnClose"))


func _toggle_auto_build() -> void:
	world.auto_build = not world.auto_build
	_show_build()


func _restore_all() -> void:
	world.restore_all()
	if not world.villagers.any(func(v): return v.alive and v.prof == "builder"):
		_toast("Нет строителя. Назначьте его во вкладке «Жители».")
	else:
		_toast("Строители получили приказ отстроить всё")
	_show_build()


func _show_build() -> void:
	var box := _open_panel("Строительство", "build")
	var hint := Label.new()
	hint.text = "Выберите здание. Стрелки сдвигают его на клетку, круговая стрелка разворачивает на 180°."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	hint.add_theme_font_size_override("font_size", 16)
	box.add_child(hint)
	var choice := HBoxContainer.new()
	choice.add_theme_constant_override("separation", 8)
	box.add_child(choice)
	var auto := _btn("Жители сами: ВКЛ" if world.auto_build else "Жители сами: ВЫКЛ", _toggle_auto_build, 0, "BtnGo" if world.auto_build else "BtnMenu")
	var waiting: int = world.restore_count()
	var all := _btn("Восстановить всё (%d)" % waiting, _restore_all, 0, "BtnBuild")
	all.disabled = waiting == 0
	for button in [auto, all]:
		button.custom_minimum_size.y = 54
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		choice.add_child(button)
	var note := Label.new()
	note.text = "Строители сами возводят, улучшают ратушу и восстанавливают разрушенное." if world.auto_build else "Вы решаете сами. «Восстановить всё» - строители вернут разрушенное и починят повреждённое."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD
	note.add_theme_font_size_override("font_size", 15)
	box.add_child(note)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	box.add_child(grid)
	for k in G.BUILD_ORDER:
		var info: Dictionary = G.BUILD[k]
		var need: int = int(info.get("lvl", 1))
		var locked: bool = need > world.hall_level() or (k == "townhall" and world.has_hall())
		var can_buy: bool = world.can_afford(k) and not locked
		var kind := "BtnGo" if can_buy else "BtnMenu"
		var card_b := Button.new()
		card_b.theme_type_variation = kind
		card_b.custom_minimum_size = Vector2(0, 118)
		card_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card_b.disabled = locked
		card_b.pressed.connect(func(): G.sfx("click"))
		card_b.pressed.connect(_start_build.bind(k))
		card_b.clip_text = true
		var hb := HBoxContainer.new()
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hb.offset_left = 8
		hb.offset_right = -8
		card_b.add_child(hb)
		var th := TextureRect.new()
		var tx0: Texture2D = G.tex(info.tex)
		var at := AtlasTexture.new()
		at.atlas = tx0
		var fw0: int = 32 if k == "campfire" else tx0.get_width()
		at.region = Rect2(0, 0, fw0, tx0.get_height())
		th.texture = world.tiers.tex(k,1) if k in world.tiers.TYPES else at
		th.custom_minimum_size = Vector2(64, 64)
		th.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		th.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		th.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(th)
		var lb := Label.new()
		lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lb.autowrap_mode = TextServer.AUTOWRAP_WORD
		lb.add_theme_font_size_override("font_size", 15)
		var miss_txt := ""
		var tt := "%s\n%s\n%d с" % [info.name, _cost_text(G.build_cost(k)), 4*int(info.time)]
		if need > world.hall_level():
			tt += " · Ратуша ур. %d" % need
		elif locked:
			tt += " · уже есть"
		elif can_buy:
			tt += " · МОЖНО СТРОИТЬ"
		else:
			miss_txt = "Не хватает: " + _missing_text(G.build_cost(k))
		lb.text = tt
		if can_buy:
			lb.add_theme_color_override("font_color", Color(0.75, 1.0, 0.7))
			th.modulate = Color(1, 1, 1)
			card_b.modulate = Color(1.0, 1.0, 1.0)
		else:
			lb.add_theme_color_override("font_color", Color(0.7, 0.66, 0.62))
			th.modulate = Color(0.55, 0.55, 0.58)
			card_b.modulate = Color(0.8, 0.78, 0.78)
		var vbx := VBoxContainer.new()
		vbx.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vbx.alignment = BoxContainer.ALIGNMENT_CENTER
		vbx.add_child(lb)
		if miss_txt != "":
			var lm := Label.new()
			lm.mouse_filter = Control.MOUSE_FILTER_IGNORE
			lm.text = miss_txt
			lm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lm.add_theme_font_size_override("font_size", 15)
			lm.add_theme_color_override("font_color", Color(1.0, 0.35, 0.3))
			lm.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
			lm.add_theme_constant_override("outline_size", 3)
			vbx.add_child(lm)
		hb.add_child(vbx)
		grid.add_child(card_b)


func _start_build(t: String) -> void:
	_close_panel()
	build_type = t
	var info: Dictionary = G.BUILD[t]
	build_rot = 0
	var c := world.cell_of(cam.position)
	world.ghost = {"type": t, "cell": c - Vector2i(int(info.size[0]) / 2, int(info.size[1]) / 2), "ok": false, "rot": 0}
	site_pad.sync()
	site_pad.arm()
	card.visible = false
	build_label.text = "  %s   ·   %s  " % [info.name, _cost_text(G.build_cost(t))]


func _start_move(b: Dictionary) -> void:
	_close_panel()
	build_type = str(b.type)
	build_rot = 0 if World.fixed_roof(build_type) else int(b.rot)
	world.ghost = {"type": build_type, "cell": Vector2i(int(b.x), int(b.y)), "ok": false, "rot": build_rot, "move": int(b.id)}
	world.selected = {}
	site_pad.sync()
	site_pad.arm()
	card.visible = false
	build_label.text = "  %s   ·   Перенос бесплатно  " % str(G.BUILD[b.type].name)


func _rotate_build() -> void:
	if world.ghost.is_empty():
		return
	var t: String = world.ghost.type
	if World.fixed_roof(t): return
	if t == "wall":
		_toast("Забор сам соединяется с соседними заборами")
		return
	_orient(build_rot ^ 2)


func _change_axis()->void:
	if world.ghost.is_empty() or World.fixed_roof(build_type): return
	var footprint:=world.rot_size(build_type,build_rot)
	if footprint.x!=footprint.y: _orient(build_rot ^ 1)


func _orient(rot:int)->void:
	build_rot=rot
	world.ghost.rot=rot
	_nudge(Vector2i.ZERO)


func _nudge(dir:Vector2i)->void:
	if world.ghost.is_empty(): return
	var limit:=Vector2i(world.map_w,world.map_h)-world.rot_size(build_type,build_rot)
	var cell:Vector2i=world.ghost.cell+dir
	world.ghost.cell=Vector2i(clampi(cell.x,0,limit.x),clampi(cell.y,0,limit.y))
	var focus:Vector2=(Vector2(world.ghost.cell)+Vector2(world.rot_size(build_type,build_rot))*0.5)*T
	var screen:=get_viewport().get_canvas_transform()*focus
	var margin:=Vector2(136,182)
	var bounded:=screen.clamp(margin,root.size-margin)
	if not screen.is_equal_approx(bounded):
		cam.position+=(screen-bounded)/cam.zoom
		_clamp_cam()
		cam.force_update_scroll()
	site_pad.sync()
	world.queue_redraw()


func _place_ghost() -> void:
	if world.ghost.is_empty():
		return
	var t: String = world.ghost.type
	if world.ghost.has("move"):
		var mb = world.get_building(int(world.ghost.move))
		if mb != null and world.move_building(mb, world.ghost.cell, build_rot):
			_toast("Перенесено: " + str(G.BUILD[t].name))
			_end_build()
		else:
			_toast("Сюда перенести нельзя (занято, вода, туман)")
		return
	if not world.can_afford(t):
		var missing:={}
		var cost:=G.build_cost(t)
		for k in cost:
			var deficit:=int(cost[k])-world.get_stock(k)
			if deficit>0: missing[k]=deficit
		_toast("Стройдвор · не хватает "+_cost_text(missing))
		return
	var b = world.place_building(t, world.ghost.cell, false, build_rot)
	if b == null:
		_toast("Здесь строить нельзя (занято, вода, туман или нет горной породы)")
	else:
		_toast("Заложено: " + str(G.BUILD[t].name) + ". Нужен строитель!")
		if t!="wall": _end_build()


func _end_build() -> void:
	build_type = ""
	world.ghost = {}
	build_bar.visible = false
	bottom_bar.visible = true


func _roster_text(v:Villager)->String:
	if not v.alive: return v.vname+" · погиб"
	var text:="%s · %s · %d л."%[v.vname,"Конный рыцарь" if v.mounted else G.PROF_NAME[v.prof],v.age]
	text+="\n%d / %d HP"%[ceili(v.hp),ceili(v.hp_limit())]
	var n:=v.loss.total(world.time_s)
	if n>0: text+="   ·   "+v.loss.format_loss(n)+" HP за 3 с"
	if G.is_fighter(v.prof): text+="   ·   Броня %d%%"%int(v.armor)+(" · Стрелы %d"%v.arrows if v.prof=="archer" else "")
	return text+"\nЕда %d · Вода %d · Энергия %d · %s"%[int(v.hunger),int(v.thirst),int(v.energy),v.status_text()]

func _show_villagers() -> void:
	var box := _open_panel("Жители (%d)" % world.villagers.size(), "villagers")
	for v in world.villagers:
		var bt := Button.new()
		bt.theme_type_variation = "BtnPeople" if not v.female else "BtnChat"
		bt.custom_minimum_size = Vector2(0, 96)
		bt.pressed.connect(func(): G.sfx("click"))
		bt.pressed.connect(_show_villager.bind(v))
		var hb := HBoxContainer.new()
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hb.offset_left = 8
		hb.offset_right = -8
		bt.add_child(hb)
		var pt := TextureRect.new()
		var at := AtlasTexture.new()
		at.atlas = G.tex("ch_%s_%d" % [G.prof_sprite(v.prof), v.hair])
		at.region = Rect2(0, 0, 16, 24)
		pt.texture = at
		pt.custom_minimum_size = Vector2(42, 62)
		pt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pt.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(pt)
		var lb := Label.new()
		lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lb.add_theme_font_size_override("font_size", 16)
		lb.text=_roster_text(v)
		roster_rows.append([v,lb,bt])
		lb.autowrap_mode = TextServer.AUTOWRAP_WORD
		hb.add_child(lb)
		box.add_child(bt)


func _show_villager(v: Villager) -> void:
	var box := _open_panel(v.vname, "villager")
	if v.mounted: box.add_child(_rich("Конь · "+_bb(v.horse_name)))
	detail_v = v
	detail_refs = {}
	var health:=HealthReadout.new()
	health.refresh(v,world.time_s)
	box.add_child(health)
	detail_refs["health"]=health
	detail_refs["hp"]=health.bar
	var info := Label.new()
	info.text = "%d лет · %s" % [v.age, G.PROF_DESC[v.prof]]
	box.add_child(info)
	var st := Label.new()
	box.add_child(st)
	detail_refs["act"] = st
	for k in [["hunger", "Голод (сытость)"], ["thirst", "Жажда (вода)"], ["energy", "Энергия"], ["warmth", "Тепло"]]:
		var row := HBoxContainer.new()
		row.add_child(_icon("i_" + {"hp": "hp", "hunger": "hunger", "thirst": "thirst", "energy": "energy", "warmth": "warm"}[k[0]], 22))
		var nm := Label.new()
		nm.text = k[1]
		nm.custom_minimum_size.x = 180
		row.add_child(nm)
		var pb := ProgressBar.new()
		pb.show_percentage = false
		pb.custom_minimum_size = Vector2(240, 20)
		pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(pb)
		detail_refs[k[0]] = pb
		box.add_child(row)
	var sk := Label.new()
	var parts: Array = []
	for p in G.PROF_ORDER:
		if p != "none" and v.sk(p) >= 1.0:
			parts.append("%s %.1f" % [G.PROF_NAME[p], v.sk(p)])
	if G.is_fighter(v.prof):
		var gear := Label.new()
		gear.text = "Прочность брони %d%%" % int(v.armor) + (" · Стрелы %d из %d" % [v.arrows, Villager.ARROW_MAX] if v.prof == "archer" else "")
		gear.text += "\nРемонт: 10 хлеба, 15 лекарств, 10 железа" + (" · стрелы: 10 дерева" if v.prof == "archer" else "")
		gear.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(gear)
		var training := Label.new()
		training.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(training)
		detail_refs["training"] = training
	sk.text = "Навыки: " + (", ".join(parts) if not parts.is_empty() else "пока нет")
	sk.autowrap_mode = TextServer.AUTOWRAP_WORD
	box.add_child(sk)
	var inv := Label.new()
	var ip: Array = []
	for k in v.carry:
		ip.append("%s %d" % [G.RES_NAME[k], int(v.carry[k])])
	for k in v.tools:
		ip.append("%s %d/%d"%[G.RES_NAME.get(k,k),v.remaining(k),v.TOOL_LIFE])
	inv.text = "Несёт: " + (", ".join(ip) if not ip.is_empty() else "ничего")
	box.add_child(inv)
	var private_items:=PackedStringArray()
	for key in v.pocket:
		if v.pocket[key]>0: private_items.append("%s ×%d"%[G.RES_NAME.get(key,key),v.pocket[key]])
	if not private_items.is_empty():
		box.add_child(_rich("Личный запас · "+", ".join(private_items)))
	var pl := Label.new()
	if world.has_station("barracks") and not v.mounted:
		var mount_tip := Label.new()
		mount_tip.text = "Копейщик сам найдёт свободного белого коня и приручит его." if world.cavalry_unlocked() else "Для конницы улучшите казарму до 3-го уровня."
		mount_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(mount_tip)
	pl.text = "Профессия закреплена" if v.job_locked else "Профессия · автоназначение"
	box.add_child(pl)
	box.add_child(_btn("Разрешить автоназначение" if v.job_locked else "Закрепить профессию", _toggle_job.bind(v)))
	var grid := GridContainer.new()
	grid.columns = 3
	box.add_child(grid)
	for p in G.PROF_ORDER:
		var b := _btn("Конный рыцарь" if p == "spearman" and v.mounted else G.PROF_NAME[p], _set_prof.bind(v, p), 200)
		if p == v.prof:
			b.disabled = true
		if not world.can_train(p):
			b.disabled = true
			b.text = "%s · казарма %d" % [G.PROF_NAME[p],G.RECRUITS.find(p)+1]
		grid.add_child(b)
	box.add_child(_btn("К списку жителей", _show_villagers))
	_refresh_detail()


func _toggle_job(v: Villager) -> void:
	v.job_locked = not v.job_locked
	v.job_wait = 0.0
	_show_villager(v)


func _set_prof(v: Villager, p: String) -> void:
	if not world.can_train(p): return
	if v.mounted and p != "spearman":
		world.release_mount(v)
	v.prof = p
	v.job_locked = p != "none"
	v.job_wait = 0.0
	v.interrupt()
	_toast("%s теперь: %s" % [v.vname, G.PROF_NAME[p]])
	_show_villager(v)


func _refresh_detail() -> void:
	if detail_v == null or panel_kind != "villager":
		return
	var v := detail_v
	(detail_refs["act"] as Label).text = "Сейчас: " + v.status_text() + " · Усталость %d%%" % int(v.fatigue)
	if detail_refs.has("training"):
		(detail_refs["training"] as Label).text = "Подготовка ур. %d · HP %d/%d\n%s" % [
			v.military_rank(), ceili(minf(v.hp, v.hp_limit())), roundi(v.hp_limit()), G.military_bonus_text(v.military_rank())]
	detail_refs.health.refresh(v,world.time_s)
	for k in ["hunger", "thirst", "energy", "warmth"]:
		var pb: ProgressBar = detail_refs[k]
		var val: float = v.get(k)
		pb.value = val
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(4)
		sb.bg_color = Color(0.3, 0.75, 0.3) if val > 50.0 else (Color(0.9, 0.7, 0.2) if val > 25.0 else Color(0.85, 0.2, 0.2))
		pb.add_theme_stylebox_override("fill", sb)


var request_button:Button

func _request_status()->String:
	if world.request_left==0: return "Собрать ресурсы"
	var state:="Осталось"
	if world.get_stock(world.request_res)>=world.stock_cap(): state="Склад полон · осталось"
	elif not world.villagers.any(func(v):return v.alive and v.prof=="miner"): state="Нет добытчика · осталось"
	return "%s %d · %s" % [state,world.request_left,G.RES_NAME[world.request_res]]

func _show_request()->void:
	var box:=_open_panel("Собрать ресурсы","request")
	var caption:=Label.new()
	caption.text="Добытчики доставят на склад от 1 до 100 единиц.\nЕсли ресурс недоступен, заказ будет ждать."
	caption.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	box.add_child(caption)
	var choice:=OptionButton.new()
	for key in World.GATHERABLE:
		choice.add_item(G.RES_NAME[key])
	choice.select(maxi(0,World.GATHERABLE.find(world.request_res)))
	choice.custom_minimum_size.y=52
	box.add_child(choice)
	var amount:=SpinBox.new()
	amount.min_value=1
	amount.max_value=100
	amount.value=world.request_left if world.request_left>0 else 15
	amount.custom_minimum_size.y=56
	amount.get_line_edit().virtual_keyboard_type=LineEdit.KEYBOARD_TYPE_NUMBER
	box.add_child(amount)
	box.add_child(_btn("Заменить заказ" if world.request_left>0 else "Отправить за ресурсами",func():
		amount.apply()
		world.request_goods(World.GATHERABLE[choice.selected],int(amount.value))
		if world.request_res=="wood":
			_close_panel()
			_toast("Золотые номера — очередь, бирюзовые — заняты" if not world.wood_plan.is_empty() else "Заказ принят. Свободных деревьев пока нет")
		else: _show_inventory()))
	if world.request_left>0:
		if not world.wood_plan.is_empty():
			box.add_child(_btn("Показать деревья на карте",func():
				if world.wood_plan.is_empty(): return
				var tree=world.objs[world.wood_plan.front()]
				cam.position=world.center_of(Vector2i(tree.x,tree.y))
				_clamp_cam()
				_close_panel()))
		box.add_child(_btn("Отменить заказ",func():
			world.request_goods("",0)
			_show_inventory()))
	box.add_child(_btn("Назад на склад",_show_inventory))

func _show_inventory(tab: int = 0) -> void:
	var box := _open_panel("Склад и крафт", "inventory")
	request_button=_btn(_request_status(),_show_request)
	box.add_child(request_button)
	var tc := TabContainer.new()
	tc.custom_minimum_size = Vector2(0, 360)
	box.add_child(tc)
	var st := VBoxContainer.new()
	st.name = "Склад"
	tc.add_child(st)
	var cap := Label.new()
	cap.text = "Вместимость каждого ресурса: %d" % world.stock_cap()
	st.add_child(cap)
	for key in G.RES_ORDER:
		var row:=HBoxContainer.new()
		row.add_child(_icon("i_"+key,26))
		var line:=Label.new()
		row.add_child(line)
		st.add_child(row)
		stock_lines[key]=line
	var cr:=VBoxContainer.new()
	cr.name="Крафт"
	tc.add_child(cr)
	queue_line=Label.new()
	queue_line.custom_minimum_size.y=44
	queue_line.clip_text=true
	queue_line.add_theme_color_override("font_color",Color("ffc277"))
	cr.add_child(queue_line)
	for recipe in G.RECIPES:
		var row:=HBoxContainer.new()
		row.custom_minimum_size.y=102
		var info:=_rich("",16)
		row.add_child(info)
		var actions:=VBoxContainer.new()
		var single:=_btn("Создать",_craft.bind(recipe.id,1),114)
		var batch:=_btn("×5",_batch.bind(recipe.id),114)
		batch.add_theme_color_override("font_color",Color("ffab53"))
		batch.add_theme_color_override("font_hover_color",Color("ffcb87"))
		batch.add_theme_stylebox_override("normal",G._btn_style(Color("33231b"),Color("bd702d")))
		actions.add_child(single)
		actions.add_child(batch)
		row.add_child(actions)
		cr.add_child(row)
		cr.add_child(HSeparator.new())
		craft_rows[recipe.id]={"info":info,"single":single,"batch":batch,"count":0}
	tc.current_tab=tab
	_refresh_inventory()


func _refresh_inventory()->void:
	if panel_kind!="inventory" or craft_rows.is_empty(): return
	request_button.text=_request_status()
	for k in stock_lines:
		var line:Label=stock_lines[k]
		line.text="%s · %d"%[G.RES_NAME[k],world.get_stock(k)]
	var queue:=world.craft_queue
	queue_line.text="Очередь пуста" if queue.is_empty() else "Сейчас · %s   %d с     В очереди · %d"%[queue[0].name,ceili(queue[0].left),queue.size()]
	for recipe in G.RECIPES:
		var entry:Dictionary=craft_rows[recipe.id]
		var total:=999999
		var needs:=PackedStringArray()
		for k in recipe["in"]:
			var price:=int(recipe["in"][k])
			var count:=world.get_stock(k)
			total=mini(total,count/price)
			needs.append(("%s %d/%d" if count>=price else "[color=#ff7761]%s %d/%d[/color]")%[G.RES_NAME[k],count,price])
		var station:=world.has_station(recipe.st)
		var available:=total if station else 0
		var caption:="[b]%s[/b]   ·   %d с    [color=#ffa94c]доступно ×%d[/color]\n%s\n%s%s"%[recipe.name,recipe.t,available,", ".join(needs),"Станция · " if station else "Нужно построить · ",G.STATION_NAME[recipe.st]]
		if caption!=entry.info.text: entry.info.text=caption
		entry.count=mini(5,available)
		entry.single.disabled=available<1
		entry.batch.disabled=available<2
		entry.batch.text="×%d"%entry.count


func _batch(rid:String)->void:
	if craft_rows.has(rid): _craft(rid,craft_rows[rid].count)


func _craft(rid:String,n:int=1)->void:
	for i in n:
		var err:=world.start_craft(rid)
		if err!="":
			_toast(err)
			break
	_refresh_inventory()


var atlas:Control
var atlas_paused:=false

func _show_map() -> void:
	if world.story.is_empty(): _region_map()
	else: _atlas_open(world.story.crossed and not world.story.done)

func _atlas_open(other:=false)->void:
	if over or world.story.is_empty(): return
	_close_panel()
	if build_type!="": _end_build()
	card.hide()
	world.selected={}
	touches.clear()
	tap_info.clear()
	atlas_paused=world.frozen
	world.frozen=true
	panel_kind="atlas"
	holder.show()
	story_button.hide()
	var view=preload("res://scripts/campaign_atlas.gd").new()
	atlas=view
	root.add_child(view)
	view.setup(self,other)

func _atlas_save()->void:
	if get_tree().current_scene==self and not save_game(true):
		_toast("Сохраните мир через меню.")

func _region_map()->void:
	if over or world.wilds.sites.size()!=8: return
	_close_panel()
	if build_type!="": _end_build()
	card.hide()
	world.selected={}
	touches.clear()
	tap_info.clear()
	atlas_paused=world.frozen
	world.frozen=true
	panel_kind="atlas"
	holder.show()
	if story_button!=null: story_button.hide()
	atlas=preload("res://scripts/region_map.gd").new()
	root.add_child(atlas)
	atlas.setup(self)

func _local_map() -> void:
	var box := _open_panel("Карта", "map")
	var img := world.make_minimap()
	var tr := TextureRect.new()
	tr.texture = ImageTexture.create_from_image(img)
	tr.custom_minimum_size = Vector2(540,307) if world.map_w==225 else Vector2(360,360)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.mouse_filter = Control.MOUSE_FILTER_STOP
	tr.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed:
			var c: Vector2 = ev.position / tr.size * Vector2(world.map_w,world.map_h)
			cam.position = Vector2(c.x * T, c.y * T)
			_clamp_cam()
			_close_panel())
	var hb := HBoxContainer.new()
	hb.add_child(tr)
	var lg := Label.new()
	lg.text = "Коснитесь карты, чтобы перейти.\nЖёлтые точки — жители.\nФиолетовые — руины и пещеры.\nЧёрное — неизведанные земли."
	if not world.wood_plan.is_empty(): lg.text+="\nБирюзовые точки — деревья по заказу."
	lg.autowrap_mode = TextServer.AUTOWRAP_WORD
	lg.custom_minimum_size.x = 300
	hb.add_child(lg)
	box.add_child(hb)


# =================================================================== карточка выбранного
var card_damage:=0
var repair_status:=""
func _repair_state(site:Dictionary)->String:
	if not site.get("fix",false) or site.get("wounds",0)<=0: return ""
	if world.raid_on: return "Ремонт после боя"
	if world.get_stock("wood")==0: return "Нужна древесина"
	if not world.villagers.any(func(v):return v.alive and v.prof=="builder"): return "Нужен строитель"
	return "В очереди на ремонт"

func _change(amount:float,ready:bool)->String:
	if not ready: return "…"
	if absf(amount)<0.005: return "без изменений"
	var value:=String.num(absf(amount),2).replace(".",",")
	return ("убыло " if amount<0 else "прибыло ")+value

func _person(v:Villager)->String:
	var gear:=PackedStringArray()
	for item in v.tools:
		gear.append("%s %d/%d"%[G.RES_NAME.get(item,item),v.remaining(item),v.TOOL_LIFE])
	if gear.is_empty(): gear.append("Молот без износа" if v.prof=="builder" else ("Базовый инструмент без износа" if v.work_kind in ["gather","build","mend","upgrade","mine"] else "Нет инструментов"))
	if G.is_fighter(v.prof): gear.append("Броня %d/100"%v.armor)
	if v.prof=="archer": gear.append("Стрелы %d"%v.arrows)
	var info:="За последнюю секунду игры" if v.stats_ready else "Измеряем изменения за секунду…"
	for row in [["Сытость",v.hunger,100,v.rates.x],["Вода",v.thirst,100,v.rates.y],["Энергия",v.energy,100,v.rates.z],["Тепло",v.warmth,100,v.rates.w]]:
		info+="\n%s %d из %d · %s"%[row[0],row[1],row[2],_change(row[3],v.stats_ready)]
	info+="\n%s\n%d л. · Навык %.1f · %s"%[v.status_text(),v.age,v.sk(v.prof),", ".join(gear)]
	if v.prof=="builder" and not v.tools.is_empty(): info+="\nМолот без износа"
	if v.mounted: info+="\nБелый конь · скорость +38%% · %s"%("привал %d с"%ceili(v.saddle_rest) if v.saddle_rest>0 else "в седле")
	return info

func _beast(a:Animal)->String:
	var st:Dictionary=Animal.STATS[a.kind]
	var text:="Показатели"
	if a.commander: text="Щит свиты · урон вдвое меньше" if a.hp>a.maxhp*0.5 and world.raiders_alive()>1 else ("Ярость · ускоренные атаки" if a.hp<=a.maxhp*0.5 else "Щит снят")
	if a.enemy!="":
		var f=world.stronghold
		text+=" · Осада\nСкорость %d · Урон %.1f"%[f.SPEED[a.enemy],f.DAMAGE[a.enemy]*(1+minf(world.raid_wave-1,30)*0.023)]
	else:
		text+=" · Мясо %d\nСкорость %d · Урон %d\n%s · %s"%[st.meat,st.speed,st.dmg,st.aggr,a.state_text()]
		if a.livestock() and not world.short_of_food(): text+="\nЗапасов достаточно. Охота пока не нужна."
	text+="\nЭнергия %d/100 (%+.1f/с)\nЕда, вода и тепло не расходуются.\nСнаряжение без износа."%[maxf(0,a.stam),a.stam_rate if a.stam>0 else 0.0]
	return text

func _repair(site:Dictionary)->void:
	if not world.buildings.has(site.id) or site.get("wounds",0)<=0: return
	site.fix=true
	_toast("Ремонт после волны" if world.raid_on else "Заявка на ремонт принята")
	_show_card()

var fire_goods:Label

func _fire_goods()->String:
	var cargo:={}
	for v in world.villagers:
		if v.prof!="miner" or not v.alive: continue
		for key in v.carry: cargo[key]=int(cargo.get(key,0))+int(v.carry[key])
	return "Запасы · %s\nВ пути · %s"%[world.materials(world.stock) if not world.stock.is_empty() else "пусто",world.materials(cargo) if not cargo.is_empty() else "нет груза"]

func _seam_info(o:Dictionary)->String:
	return "Осталось %d из %d · %s\nПосле выработки исчезнет навсегда."%[o.amt,G.OBJ[o.t].amt,G.RES_NAME[G.OBJ[o.t].res]]

func _renew(item:Dictionary)->void:
	var problem:=world.renew_site(item)
	if problem!="":
		_toast(problem)
		return
	_show_card()
	_atlas_save()

func _offer_renewal(item:Dictionary,kind:String,title:Label,body:Label)->void:
	var cost:=G.build_cost(kind)
	title.text={"well":"Старый колодец","tower":"Заброшенная башня","house":"Заброшенный дом","wall":"Руины стены","workshop":"Заброшенная кузня"}[kind]
	body.text=str(G.BUILD[kind].name)+" · "+str(G.BUILD[kind].desc)+"\nВосстановление · "+_cost_text(cost)
	if not world.can_afford(kind,cost): body.text+="\nНе хватает · "+_missing_text(cost)
	card_box.add_child(_btn("Восстановить",_renew.bind(item),180,"BtnGo"))

func _boost(b:Dictionary)->void:
	if b.has("supply"):
		_toast("Сначала дождитесь материалов")
	elif world.boost_site(b):
		_show_card()
		_atlas_save()
	else:
		_toast("Нужно 3 алмаза" if world.site_eta(b)>0 else "Работы завершены")

func _show_card() -> void:
	card_health=null
	fire_goods=null
	card_box.get_parent().scroll_vertical=0
	crew_label = null
	for c in card_box.get_children():
		c.queue_free()
		card_box.remove_child(c)
	var s: Dictionary = world.selected
	if s.is_empty():
		card.visible = false
		return
	card.visible = true
	var title := Label.new()
	title.add_theme_font_size_override("font_size", 22)
	var body := Label.new()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD
	body.add_theme_font_size_override("font_size", 17)
	var trow := HBoxContainer.new()
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	trow.add_child(title)
	trow.add_child(_btn("X", func():
		world.selected = {}
		card.visible = false, 52))
	if s.kind in ["villager","animal"]:
		var header:=VBoxContainer.new()
		header.add_child(trow)
		card_health=HealthReadout.new()
		header.add_child(card_health)
		card_health.refresh(s.ref,world.time_s)
		card_box.add_child(header)
	else: card_box.add_child(trow)
	card_box.add_child(body)
	match str(s.kind):
		"horse":
			title.text="Белый конь"
			body.text=world.horse_info()
		"villager":
			var v: Villager = s.ref
			title.text = "%s — %s" % [v.vname, ("Конный рыцарь" if v.mounted else G.PROF_NAME[v.prof])]
			body.text=_person(v)
			card_box.add_child(_btn("Подробнее / профессия", _show_villager.bind(v)))
		"animal":
			var a: Animal = s.ref
			var st: Dictionary = Animal.STATS[a.kind]
			title.text = "Крейгард" if a.commander else str(st.name)
			body.text=_beast(a)
			if a.enemy!="":
				title.text=world.stronghold.NAMES[a.enemy]
				return
			if a.kind!="shark" and ((a.livestock() and world.short_of_food()) or a.hostile() or a.kind in ["bird","bandit"]):
				card_box.add_child(_btn("Отправить лучника" if a.kind=="bird" else ("Позвать охотника" if a.livestock() else "Позвать стражу"), _order.bind("hunt")))
		"building":
			var b: Dictionary = s.ref
			var info: Dictionary = G.BUILD[b.type]
			card_level = int(b.lvl) if b.done else 0
			title.text = str(info.name) + (" · Ур. %d" % card_level if b.done else "")
			var txt: String = str(info.desc)
			if b.type=="depot" and b.done: txt+="\n"+world.supply_summary()
			if b.has("delivered") and not b.done: txt+="\nДоставлено · "+world.materials(b.delivered)
			var fort=world.stronghold
			var is_gate:bool=fort!=null and b.id==int(fort.data.gate)

			if b.done and b.type!="campfire" and not (fort!=null and b.type in ["wall","gate","tower"]):
				var cap:float=world.max_hp(b)
				txt+="\nПрочность %d / %d"%[maxi(0,ceili(cap-b.get("wounds",0))),int(cap)]
			if is_gate: title.text="Главные ворота · Ур. %d"%card_level
			if fort!=null and b.type in ["wall","gate","tower"]:
				var full:float=fort.durability(b)
				txt+="\nПрочность %d / %d"%[maxi(0,ceili(full-b.get("wounds",0))),int(full)]
				if b.type=="tower":
					title.text=("Тяжёлая" if b.x<world.spawn_cell.x else "Скорострельная")+" вышка · Ур. %d"%card_level
					txt+=" · "+("Лучник на посту" if fort.staffed(b) else "Нет лучника")
			card_damage=ceili(b.get("wounds",0))
			repair_status=_repair_state(b)
			if b.done and card_damage>0:
				var cost:=ceili(card_damage/(80.0 if fort!=null else 40.0))
				if b.get("fix",false):
					txt+="\n"+repair_status
				else:
					card_box.add_child(_btn("Восстановить · %d дер."%cost,_repair.bind(b),0,"BtnBuild"))
			if b.done and b.type == "farm":
				card_stage=int(b.stage)
				if card_stage==2:
					card_box.add_child(_btn("Собрать зерно",_collect_grain.bind(b),0,"BtnGo"))
				txt += "\n" + ["Поле пустое — нужен фермер", "Растёт: %d%%" % int(float(b.grow) / 60.0 * 100.0), "Урожай созрел!"][int(b.stage)]
			elif b.done and b.type == "house":
				var n := 0
				for v2 in world.villagers:
					if v2.home == b.id:
						n += 1
				txt += "\nЖильцов: %d/2" % n
			if b.type == "barracks" and b.done:
				var rank: int = int(b.lvl)
				txt += "\nПодготовка: " + G.military_bonus_text(rank)
				if rank < 3:
					txt += "\nСледующий уровень: " + G.military_bonus_text(rank + 1)
				txt += "\nБонус берётся от лучшей казармы, не складывается."
			if b.type == "tower" and b.done:
				var tl: int = int(b.lvl)
				txt += "\nДальность: %d клеток (красный круг на карте)\nУрон: %d · Скорость: %.1f выстрела/с\nЦели: хищники и враги" % [int(world.tower_range_px(tl) / T),
					int(world.tower_damage(tl)*(2.1 if fort!=null and fort.staffed(b) and b.x<world.spawn_cell.x else 1.0)), 1.0 / ((1.45 if b.x<world.spawn_cell.x else 0.88) if fort!=null and fort.staffed(b) else 1.5)]
			if b.type == "townhall" and b.done:
				txt += "\nНе атакует. Даёт уровни развития и открывает новые здания."
				var nl: int = int(b.lvl) + 1
				if float(b.upg) <= 0.0 and G.HALL_UP.has(nl):
					var hu: Dictionary = G.HALL_UP[nl]
					txt += "\nДо ур. %d: %s, жителей %d" % [nl, _cost_text(hu.cost), int(hu.pop)]
					card_box.add_child(_btn("Улучшить Ратушу", func():
						var r: String = world.start_hall_upgrade(b)
						_toast(r if r != "" else "Улучшение началось")
						_show_card()))
			if b.done and World.UPGRADABLE.has(b.type) and float(b.upg) <= 0.0:
				if int(b.lvl) < world.max_bld_level():
					txt += "\nУлучшение: %s (строитель сделает сам)" % _cost_text(world.upgrade_cost(b))
					card_box.add_child(_btn("Улучшить в первую очередь", func():
						b.pri = true
						_toast("Строитель займётся улучшением"), 0))
				else:
					if int(b.lvl) >= 3:
						txt += "\nДостигнут максимальный уровень"
					else:
						txt += "\nДля уровня %d нужна Ратуша ур. %d" % [int(b.lvl) + 1, int(b.lvl) + 1]
			body.text = txt
			if b.type=="campfire" and b.done:
				fire_goods=Label.new()
				fire_goods.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
				fire_goods.text=_fire_goods()
				card_box.add_child(fire_goods)
				card_box.add_child(_btn("Собрать ресурсы",_show_request))
			if not b.done or float(b.upg)>0:
				crew_label = Label.new()
				crew_label.add_theme_font_size_override("font_size", 16)
				crew_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				crew_label.text = world.site_caption(b)
				card_box.add_child(crew_label)
				card_box.add_child(_btn("Ускорить · −20 с за 3 алм. (есть %d)"%world.build_gems(),_boost.bind(b),0,"BtnGo"))
			if is_gate: return
			card_box.add_child(_btn("Перенести", _start_move.bind(b)))
			if b.done:
				card_box.add_child(_btn("Снести без возврата" if b.get("starter",false) else "Снести (вернёт половину)", _demolish.bind(b)))
			else:
				card_box.add_child(_btn("Отменить стройку (вернёт %d%%)" % int(round(world.refund_fraction(b) * 100.0)), _demolish.bind(b)))
		"old_site":
			_offer_renewal(s.ref,s.ref.type,title,body)
		"remains":
			var item: Dictionary = s.ref
			title.text = {"bush":"Собранный куст","mush":"Грибница","ruin":"Развалины","ruinwall":"Каменная кладка","cave":"Обысканная пещера"}.get(item.get("t",""),"Пень")
			body.text = "Освободить место для постройки. Здесь больше ничего не вырастет."
			if World.OLD_OBJECTS.has(item.get("t","")): _offer_renewal(item,World.OLD_OBJECTS[item.t],title,body)
			card_box.add_child(_btn("Убрать · +1 дерево" if world.salvage(item)=="wood" else "Убрать · +1 камень", _clear_remains.bind(item)))
		"obj":
			var o: Dictionary = s.ref
			var oi: Dictionary = G.OBJ[o.t]
			title.text = str(oi.name)
			if o.t == "ruin" or o.t == "cave":
				body.text = "Не исследовано" if int(o.amt) > 0 else "Уже обыскано"
				if int(o.amt) > 0:
					if o.t=="ruin": body.text="Обыщите дом, чтобы восстановить его.\n"+_cost_text(G.build_cost("house"))
					card_box.add_child(_btn("Отправить исследовать", _order.bind("loot")))
			else:
				if o.t == "apple" and int(o.amt)==0:
					card_box.add_child(_btn("Срубить яблоню · +4 дерева", _order.bind("fell")))
				body.text = "Запас: %d %s" % [floori(o.amt*2.5) if o.t=="tree" else (int(o.amt)*2 if o.t=="dead" else int(o.amt)), str(G.RES_NAME.get(oi.res, ""))]
				if o.t in ["tree","dead"]:
					var key:=int(o.y)*world.map_w+int(o.x)
					var rank:int=world.wood_plan.find(key)
					if rank>=0: body.text+=" · №%d · "%(rank+1)+("Добытчик назначен" if world.claimed.has(key) else "В очереди")
				if o.t in World.MINERALS: body.text=_seam_info(o)
				if o.t == "apple" and int(o.amt) <= 0:
					body.text = "Плодов нет. Яблоки созревают осенью."
				if int(o.amt) > 0:
					card_box.add_child(_btn("Собрать яблоки" if o.t=="apple" else "Добыть", _order.bind("gather")))


func _clear_remains(item: Dictionary) -> void:
	if world.clear_remains(item):
		_update_hud()
	else:
		_toast("Место уже изменилось")
	world.selected = {}
	card.visible = false


func _demolish(b: Dictionary) -> void:
	world.demolish(b)
	world.selected = {}
	card.visible = false


func _order(kind: String) -> void:
	var s: Dictionary = world.selected
	if s.is_empty():
		return
	var pos := Vector2.ZERO
	var prefer := ""
	var od := {}
	if kind == "hunt":
		var a: Animal = s.ref
		pos = a.pos
		prefer = "archer" if a.kind=="bird" else ("hunter" if a.livestock() else "guard")
		od = {"type": "hunt", "animal": a}
	else:
		var o: Dictionary = s.ref
		pos = world.center_of(Vector2i(o.x, o.y))
		od = {"type": kind, "cell": Vector2i(o.x, o.y)}
		if o.t=="apple":
			var key:=int(o.y)*world.map_w+int(o.x)
			if not is_same(world.obj_at(od.cell),o) or (int(o.amt)==0)!=(kind=="fell"):
				_toast("Состояние яблони изменилось")
				return
			od={"type":"gather","cell":od.cell,"fell":kind=="fell"}
			kind="gather"
			if world.claimed.has(key) or world.villagers.any(func(u):return u.order==od or u.order_q.has(od)):
				_toast("Житель уже назначен")
				return
		prefer = "explorer" if kind == "loot" else "miner"
	var best: Villager = null
	var bs := 1e9
	for v in world.villagers:
		if v.state == "sleep" or v.hp < 30.0:
			continue
		if kind=="gather" and v.prof!="miner": continue
		if prefer in ["hunter","archer"] and v.prof!=prefer: continue
		if prefer=="guard" and not G.is_fighter(v.prof): continue
		var sc: float = v.pos.distance_to(pos) - (500.0 if v.prof == prefer else 0.0)
		if sc < bs:
			bs = sc
			best = v
	if best == null:
		_toast("Свободных жителей нет")
		return
	if best.order.is_empty() and best.state != "hunt":
		best.order = od
		best.interrupt()
		_toast("%s выполнит приказ" % best.vname)
	else:
		best.order_q.append(od)
		_toast("%s: приказ в очереди (%d)" % [best.vname, best.order_q.size()])
	world.selected = {}
	card.visible = false


# =================================================================== кадр
const NIGHT_WARNING := "Срочно постройте минимум четыре вышки!"
# Раз за игровой день, днём и только когда не заслоняет другое объявление.
static func needs_towers(sites:Array)->bool:
	var count:=0
	for b in sites:
		if b.done and b.type=="tower": count+=1
		if count>=4: return false
	return true

func _night_warning() -> void:
	if banner_panel == null or banner_panel.visible or world.frozen or world.speed <= 0 or world.raid_on: return
	var hour := world.hour()
	if hour < 6.0 or hour >= 12.0: return
	var day := world.day_num()
	if int(world.province.data.get("warned_day", 0)) == day: return
	world.province.data.warned_day = day
	if not needs_towers(world.buildings.values()): return
	_banner(NIGHT_WARNING, "night")

func _style_scatter() -> void:
	var looks := {"normal": Color("8a2f23"), "hover": Color("a83b2b"), "pressed": Color("c9772f")}
	for state_name in looks:
		var box := StyleBoxFlat.new()
		box.bg_color = looks[state_name]
		box.border_color = Color("ffd27a")
		box.set_border_width_all(3)
		box.set_corner_radius_all(22)
		box.shadow_color = Color(0, 0, 0, 0.45)
		box.shadow_size = 6
		box.shadow_offset = Vector2(0, 3)
		box.content_margin_left = 18
		box.content_margin_right = 18
		box.content_margin_top = 9
		box.content_margin_bottom = 9
		scatter_btn.add_theme_stylebox_override(state_name, box)
	scatter_btn.add_theme_color_override("font_color", Color("fff3d0"))
	scatter_btn.text = "Разогнать ворон"


# Ферма с воронами, на которую сейчас смотрит камера или которую игрок выбрал. Иначе кнопки нет.
func _crow_field() -> Variant:
	if not world.province.crows_here(): return null
	var field = world.buildings.get(int(world.province.data.crows[0].field))
	if field == null: return null
	var area := Rect2(field.x*32, field.y*32, field.sx*32, field.sy*32)
	var center := cam.get_screen_center_position()
	var view := get_viewport().get_visible_rect().size / cam.zoom
	if not Rect2(center - view*0.5, view).intersects(area): return null
	var picked: bool = world.selected.get("kind","") == "building" and is_same(world.selected.get("ref"), field)
	return field if picked or area.grow(96).has_point(center) else null

func _collect_grain(field:Dictionary)->void:
	var amount:int=world.collect_grain(field)
	if amount<0:
		_toast("Освободите место на складе для всего урожая")
		return
	grain_field={}
	grain_btn.hide()
	if amount>0:
		_update_hud()
		if card.visible and is_same(world.selected.get("ref"),field): _show_card()


# Search at HUD frequency. Track the button with the camera between searches.
func _find_grain()->void:
	if grain_btn.button_pressed: return
	grain_field={}
	var center:=cam.get_screen_center_position()
	var distance:=INF
	for id in world.buildings:
		var b:Dictionary=world.buildings[id]
		if b.type!="farm" or not b.done or b.stage!=2: continue
		var area:=Rect2(b.x*32,b.y*32,b.sx*32,b.sy*32)
		if not area.grow(96).has_point(center): continue
		var d:=center.distance_squared_to(area.get_center())
		if d<distance:
			distance=d
			grain_field=b


func _place_grain()->void:
	if grain_field.is_empty():
		if grain_btn.visible: grain_btn.hide()
		return
	var b:=grain_field
	if b.stage!=2 or not is_same(world.buildings.get(b.id),b) or card.visible or scatter_btn.visible or build_type!="" or panel_kind!="":
		grain_btn.hide()
		return
	var screen:Vector2=get_viewport().get_canvas_transform()*world.province.middle(b)
	if not Rect2(Vector2.ZERO,root.size).has_point(screen):
		grain_btn.hide()
		return
	grain_btn.show()
	var extent:=grain_btn.get_combined_minimum_size()
	grain_btn.size=extent
	var low:=Vector2(10,139 if world.stronghold!=null else 85)
	var at:=screen-Vector2(extent.x*0.5,extent.y+24*cam.zoom.y)
	grain_btn.position=at.clamp(low,(root.size-extent-Vector2(10,90)).max(low))


func _place_scatter() -> void:
	if scatter_btn == null:
		return
	scatter_btn.visible = _crow_field() != null
	if not scatter_btn.visible:
		return
	var screen: Vector2 = get_viewport().get_canvas_transform() * world.province.flock_point()
	var size := scatter_btn.get_combined_minimum_size()
	scatter_btn.size = size
	var top := 139.0 if world.stronghold != null else 85.0
	var at := screen - Vector2(size.x * 0.5, size.y + 40.0 * cam.zoom.y)
	# если стая за краем экрана, кнопка остаётся у края и не теряется
	scatter_btn.position = at.clamp(Vector2(10, top), (root.size - size - Vector2(10, 90)).max(Vector2(10, top)))


func _process(delta: float) -> void:
	if save_worker!=null and not save_worker.is_alive(): _join_save()
	if over: return
	_place_scatter()
	if ui_t<=delta:
		_find_grain()
		if OS.has_feature("mobile"):
			var target:int=G.FPS[int(G.settings.frames)]
			if world.frozen or world.speed<=0: target=mini(30,target)
			elif world.relief: target=mini(60,target)
			if target!=Engine.max_fps: Engine.max_fps=target
	_place_grain()
	if golden!=null and world.stronghold.release_time>0: golden.queue_redraw()
	if build_type!="":
		if world.ghost.has("move") and not world.buildings.has(world.ghost.move): _end_build()
		else: site_pad.sync()
	_watch_frames(minf(delta,0.25), Engine.get_frames_per_second())
	ui_t -= delta
	if ui_t <= 0.0:
		ui_t = 0.25
		if story_button!=null: _story_status()
		for row in roster_rows:
			row[1].text=_roster_text(row[0])
			row[2].disabled=not row[0].alive
		if card.visible and card_health!=null and world.selected.get("kind") in ["villager","animal"]:
			card_health.refresh(world.selected.ref,world.time_s)
		if card.visible and world.selected.get("kind")=="obj" and world.selected.ref.t in World.MINERALS:
			card_box.get_child(1).text=_seam_info(world.selected.ref)
		_update_hud()
		_night_warning()
		_refresh_inventory()
		_refresh_detail()
		if card.visible and world.selected.get("kind")=="villager":
			card_box.get_child(1).text=_person(world.selected.ref)
		if card.visible and world.selected.get("kind")=="animal":
			card_box.get_child(1).text=_beast(world.selected.ref)
		if card.visible and world.selected.get("kind")=="horse":
			if world.horse_pos==Vector2.ZERO:
				world.selected={}
				card.hide()
			else: card_box.get_child(1).text=world.horse_info()
		if card.visible and world.selected.get("kind") == "building":
			if is_instance_valid(fire_goods): fire_goods.text=_fire_goods()
			var site: Dictionary = world.selected.ref
			if not world.buildings.has(site.id):
				world.selected={}
				card.visible=false
			elif site.type=="farm" and site.done and int(site.stage)!=card_stage:
				_show_card()
			elif card_damage!=ceili(site.get("wounds",0)) or repair_status!=_repair_state(site) or (not site.done or float(site.upg)>0) != (crew_label != null):
				_show_card()
			elif crew_label != null:
				crew_label.text = world.site_caption(site)
	if panel_kind == "chat" and chat_ver_shown != world.chat_ver:
		_refresh_chat()
	if panel_kind == "hints" and help_tab == 0 and hint_ver_shown != world.hint_ver and gesture.down==null:
		var offset:=pscroll.scroll_vertical
		_build_hints()
		pscroll.set_deferred("scroll_vertical",offset)
	glove_t = maxf(0.0, glove_t - delta)
	if glove != null:
		var show_g: bool = world.hint_unread > 0 and glove_t > 0.0 and panel_kind != "hints"
		glove.visible = show_g
		if show_g:
			var bob := sin(float(Time.get_ticks_msec()) * 0.008) * 7.0
			var gr := btn_hints.get_global_rect()
			glove.position = Vector2(gr.position.x + gr.size.x * 0.5 - 20.0, gr.end.y + 2.0 + bob)
	if not world.frozen and world.speed>0: autosave_t -= delta
	if autosave_t <= 0.0:
		autosave_t = 60.0
		save_game(true,true)
	if world.selected.has("kind") and card.visible:
		var sk: String = world.selected.kind
		if sk in ["obj","remains"]:
			var item: Dictionary = world.selected.ref
			var cell := Vector2i(item.x,item.y)
			var debris = world.remains_at(cell)
			if sk=="obj" and is_same(debris,item):
				world.selected = {"kind":"remains","ref":item}
				_show_card()
			elif (sk=="remains" and not is_same(debris,item)) or (sk=="obj" and not is_same(world.obj_at(cell),item)):
				world.selected = {}
				card.visible = false
		elif sk == "building" and world.selected.ref.done and int(world.selected.ref.lvl) != card_level:
			_show_card()
		elif sk == "animal" and not world.selected.ref.alive:
			world.selected = {}
			card.visible = false
		elif sk == "villager" and not world.selected.ref.alive:
			world.selected = {}
			card.visible = false
	# мягкий отсвет вместо белой вспышки; на «Низкой» его нет
	if world.province.lightning>0.17 and G.settings.motion>0 and G.texture_slot()>0 and not world.frozen and world.speed>0:
		flash = 0.1
	flash = maxf(0.0, flash - delta * 1.5)
	var sky:bool=world.wilds.sky_visible(world)
	aurora_timer-=delta
	if sky!=aurora_on or (sky and aurora_timer<=0):
		aurora_on=sky
		aurora_timer=0.05
		fx_ctl.queue_redraw()
	if world.weather in ["rain", "storm", "snow"] and rain_count > 0:
		weather_visible = true
		rain_time+=delta
		if rain_time>=(1.0/20 if world.relief else 1.0/30) or flash>0:
			_advance_weather(rain_time,world.weather)
			rain_time=0
			fx_ctl.queue_redraw()
	elif flash > 0.0 or weather_visible:
		weather_visible = flash > 0.0
		fx_ctl.queue_redraw()


# Container layout can shrink after the counter and pause button text change.
func _refit_status(label:Label)->void:
	if not label.has_meta("status_variants") or label.size.x<=0: return
	var variants:Array=label.get_meta("status_variants")
	label.text=variants[0]
	_apply_status(label,variants[1],variants[2])

func _fit_status(label:Label,compact:String,shortest:String)->void:
	label.set_meta("status_variants",[label.text,compact,shortest])
	_apply_status(label,compact,shortest)

func _apply_status(label:Label,compact:String,shortest:String)->void:
	var font:=label.get_theme_font("font")
	var width:=maxf(label.size.x-6,1)
	var px:=16
	if font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width: label.text=compact
	while px>11 and font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width: px-=1
	if font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width:
		label.text=shortest
	if label.get_theme_font_size("font_size")!=px: label.add_theme_font_size_override("font_size",px)

func _rescue()->void:
	if over: return
	if victim!=null and victim.drowning and victim.alive:
		if victim.rescue():
			_toast(victim.vname+" на берегу")
		else: _toast("Свободного берега нет")
	_rescue_alert()

func _rescue_alert()->void:
	victim=null
	var count:=0
	for v in world.villagers:
		if not v.alive or not v.drowning: continue
		count+=1
		if victim==null or v.hp<victim.hp: victim=v
	rescue_btn.visible=count>0
	if victim!=null:
		rescue_btn.text="! Спасти · %s · %d HP"%[victim.vname,ceili(victim.hp)]+(" (+%d)"%(count-1) if count>1 else "")

func _update_hud() -> void:
	if over: return
	_rescue_alert()
	fx_ctl.queue_redraw()
	G.game_music(G.playlist(world))
	var active:=world.raiders_alive() if world.raid_on or golden!=null else 0
	if banner_panel.visible and banner_wave>=0:
		if world.raid_on and world.raid_wave==banner_wave:
			banner_lbl.text=world.wave_title(active)
		else:
			banner_panel.hide()
	if golden!=null:
		var charge:=int(world.stronghold.data.get("charge",0))
		golden.text="Залп!  " if not world.stronghold.rain.is_empty() else "Залп %d%%  "%charge
		golden.disabled=charge<100 or active==0
		golden.queue_redraw()
	for k in top_labels:
		var n := 0
		if k == "food":
			n = world.food_total()
		else:
			n = world.get_stock(k)
		(top_labels[k] as Label).text = str(n) if n < 1000 else "%dк" % int(n / 1000)
	var h := world.hour()
	var phase := "Ночь"
	if h >= 5.0 and h < 11.0:
		phase = "Утро"
	elif h >= 11.0 and h < 17.0:
		phase = "День"
	elif h >= 17.0 and h < 22.0:
		phase = "Вечер"
	lbl_time.text = "День %d · %02d:%02d %s · %s · %d°C · %s" % [world.day_num(), int(h), int((h - int(h)) * 60.0), phase,
		World.SEASON_NAME[world.season()], int(round(world.ambient_temp())), World.WEATHER_NAME[world.weather]]
	var fps_text:=" · %d FPS"%Engine.get_frames_per_second()
	var font:=lbl_time.get_theme_font("font")
	if font.get_string_size(lbl_time.text+fps_text,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x>lbl_time.size.x:
		lbl_time.text="День %d · %02d:%02d · %s · %d°C"%[world.day_num(),int(h),int(fmod(h,1.0)*60),World.SEASON_NAME[world.season()],roundi(world.ambient_temp())]
	lbl_time.text+=fps_text
	lbl_pop.text = "Жителей: %d" % world.villagers.size()
	if world.stronghold!=null:
		var seconds:=ceili(world.raid_cd)
		lbl_pop.text+=" · Волна №%d · "%(world.raid_wave if world.raid_on else world.raid_wave+1)
		lbl_pop.text+=("Врагов: %d"%active if world.raid_on else "%02d:%02d"%[seconds/60,seconds%60])
	elif world.raid_on:
		lbl_pop.text += " · "+world.wave_title(active)
	btn_hints.text = "Советы (%d)" % mini(world.hint_unread, 99) if world.hint_unread > 0 else "Советы"
	btn_chat.text = "Чат (%d)" % mini(world.chat_unread, 99) if world.chat_unread > 0 else "Чат"
	_fit_status(lbl_time,"Д%d %02d:%02d %s %d° %d FPS"%[world.day_num(),int(h),int(fmod(h,1)*60),World.SEASON_NAME[world.season()],roundi(world.ambient_temp()),Engine.get_frames_per_second()],"%02d:%02d  %d FPS"%[int(h),int(fmod(h,1)*60),Engine.get_frames_per_second()])
	_fit_status(lbl_pop,lbl_pop.text.replace("Жителей: ","Жит. ").replace("Волна №","№").replace("Врагов: ","Вр. "),"№%d · Врагов: %d"%[world.raid_wave,active] if world.raid_on else "Жителей: %d"%world.villagers.size())
	if build_type != "" and not world.ghost.is_empty():
		var ok: bool = bool(world.ghost.get("ok", false))
		build_label.modulate = Color(1, 1, 1) if ok else Color(1, 0.75, 0.7)


func _advance_weather(delta:float,weather:String) -> void:
	# Keep the overshoot even on a slow frame. Each particle has its own velocity.
	var snow := weather=="snow"
	var fall := 0.14 if snow else (1.68 if weather=="storm" else 1.2)
	for i in drop_count(weather):
		var p:Vector2=particles[i]
		var speed := 0.76 + 0.48*fmod(i*0.61803399,1.0)
		var y := p.y+delta*fall*speed
		# A wrapped particle keeps its excess travel and re-enters slightly above
		# the frame, at an individual depth rather than a shared reset line.
		if y>=1.0: y=fposmod(y,1.0)-0.06*fmod(i*0.41421356,1.0)
		var wind := sin(y*9.0+i)*0.04 if snow else -0.12*speed
		p.x = fposmod(p.x+delta*wind+(0.38197 if y<p.y else 0.0),1.0)
		p.y = y
		particles[i]=p

static func visible_flake(seen:PackedByteArray,p:Vector2,radius:float)->bool:
	var span:=225 if seen.size()==28800 else 120
	var x:=floori((p.x-radius)/T)
	var y:=floori((p.y-radius)/T)
	var right:=floori((p.x+radius)/T)
	var bottom:=floori((p.y+radius)/T)
	if x<0 or y<0 or right>=span or bottom>=(seen.size()/span): return false
	if seen[y*span+x]==0: return false
	if right==x and bottom==y: return true
	for row in range(y,bottom+1):
		for col in range(x,right+1):
			if seen[row*span+col]==0: return false
	return true

var aurora_timer:=0.0
var aurora_on:=false
func _draw_weather() -> void:
	var s := fx_ctl.size
	if world.revealed.size()!=world.map_w*world.map_h: return
	var to_map:=world.get_global_transform_with_canvas().affine_inverse()*fx_ctl.get_global_transform_with_canvas()
	world.wilds.aurora(world,fx_ctl,s,to_map)
	var scale_px:=maxf(to_map.x.length(),to_map.y.length())
	if world.weather == "rain" or world.weather == "storm":
		var count:=drop_count(world.weather)
		if count>0:
			streaks.resize(2*count)
			var used:=0
			for i in count:
				var tip:Vector2=particles[i]*s
				var tail:=tip+Vector2(2.5,-9-i%5)
				if not visible_flake(world.revealed,to_map*((tip+tail)*0.5),(tip.distance_to(tail)*0.5+1)*scale_px): continue
				streaks[used]=tip
				streaks[used+1]=tail
				used+=2
			streaks.resize(used)
			if used>0: fx_ctl.draw_multiline(streaks,Color(0.74,0.86,1.0,0.52),1.1)
	elif world.weather == "snow":
		# круглые хлопья разного размера
		var dot:=Foliage.dot_texture()
		for i in rain_count:
			var center: Vector2 = particles[i]*s
			var r := 1.5+float(i%7)*0.45
			if not visible_flake(world.revealed,to_map*center,(r+0.5)*scale_px): continue
			fx_ctl.draw_texture_rect(dot,Rect2(center-Vector2(r,r),Vector2(r,r)*2.0),false,Color(0.93,0.97,1,0.5+0.07*(i%5)))
	if flash > 0.0:
		fx_ctl.draw_rect(Rect2(Vector2.ZERO, s), Color(1, 1, 1, flash * 0.5))

func chronicle()->void:
	var f=world.stronghold
	var d:Dictionary=f.data
	var page:=_open_panel("Летопись крепости","chronicle")
	var reward:=HBoxContainer.new()
	var badge:=TextureRect.new()
	badge.texture=world.diamond()
	badge.custom_minimum_size=Vector2(38,38)
	badge.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	reward.add_child(badge)
	reward.add_child(_rich("Каждые два отражённых штурма дают ещё один алмаз.",18))
	page.add_child(reward)
	page.add_child(_rich("Волна %d    Отбито %d    Врагов побеждено %d    Гномов %d\nЖителей %d    Погибло %d    Ворота удержаны %d раз"%[world.raid_wave,d.get("wins",0),d.get("kills",0),d.get("giants",0),world.villagers.size(),world.dead_count,d.get("held",0)]))
	var gems:=int(d.get("gems",0))
	page.add_child(_rich("[color=#89daed][b]Магазин  ·  Алмазов %d[/b][/color]    Покупки действуют в этом мире"%gems,21))
	var needs:=""
	if gems<10: needs="Не хватает %d алм."%(10-gems)
	elif not world.has_station("barracks"): needs="Нужна казарма"
	elif world.free_beds()<1: needs="Нет свободной кровати"
	_offer(page,"Спартанец",10,needs,func():
		if f.recruit(): chronicle()
		else: _toast("Проверьте путь к казарме и свободные кровати"))
	var labels:={"health":"+10 к запасу здоровья","armor":"−5% урона от ударов","potion":"Зелье всем · до +65 здоровья","quiver":"Перезарядка залпа −10 с"}
	for key in labels:
		var price:int=f.PRICES[key]
		var caption:String=labels[key]
		needs=""
		if key!="potion":
			caption+="  ·  %d/3"%d.get(key,0)
			if d.get(key,0)>=3: needs="Максимум"
		elif not world.villagers.any(func(v):return v.hp<v.hp_limit()): needs="Все здоровы"
		if needs=="" and price>gems: needs="Не хватает %d алм."%(price-gems)
		_offer(page,caption,price,needs,buy_upgrade.bind(key))
	page.add_child(HSeparator.new())
	page.add_child(_rich("[color=#ffcf75][b]Достижения  ·  Как заработать алмазы[/b][/color]",21))
	page.add_child(_rich("За каждую цель автоматически начисляется 1 алмаз один раз."))
	var counters:Array=f.progress()
	for i in f.TITLES.size():
		var done:bool=f.TITLES[i] in d.get("earned",[])
		var status:String="[color=#90dfaa]Награда получена[/color]" if done else "%d / %d"%[mini(counters[i],f.GOALS[i]),f.GOALS[i]]
		page.add_child(_rich("[b]%s[/b]  ·  %s  ·  %s%s"%[f.TITLES[i],f.TERMS[i],status,"  ·  Ещё 20 дерева и 20 камня" if i==0 else ""]))

func _offer(page:VBoxContainer,caption:String,price:int,reason:String,action:Callable)->void:
	var row:=HBoxContainer.new()
	page.add_child(row)
	var info:=_rich("%s   ·   [color=#89daed]%d алм.[/color]"%[caption,price],18)
	info.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	row.add_child(info)
	var buy:=_btn("Купить" if reason=="" else "Купить · "+reason,action,330,"BtnGo")
	buy.add_theme_font_size_override("font_size",17)
	buy.disabled=reason!=""
	buy.add_theme_color_override("font_disabled_color",Color("eddab6"))
	row.add_child(buy)

func buy_upgrade(key:String)->void:
	if world.stronghold.buy(key): chronicle()

const StoryPath=preload("res://scripts/story_path.gd")
var story_button:Button
var story_was_frozen:=false
var story_last:=[]
var updating_chapter:=false
var story_pan:Tween

var gate_clip = null

func _gate_ready()->bool:
	return not over and not world.story.is_empty() and int(world.story.chapter)==1 and world.story.note and not world.story.opening and not world.story.done

func _chapter_tap()->void:
	if _gate_ready(): _gate_play()
	else: _story_page()

func _gate_play()->void:
	if gate_clip!=null or not _gate_ready(): return
	var box:=_open_panel("Спящие врата","story")
	story_was_frozen=world.frozen
	world.frozen=true
	story_button.hide()
	_story_line(box,"Кто звал Эйдена голосом Рейнара?",Color("ffcf83"))
	_story_line(box,"Первый огонь вспыхнул, когда меня позвали. Второй — когда я ответил. Что случится, если загорится третий?")
	box.add_child(_btn("Вернуться к костру",_gate_continue))
	box.add_child(_btn("Посмотреть ещё раз",_gate_play))
	gate_clip=preload("res://scripts/gate_movie.gd").new()
	root.add_child(gate_clip)
	gate_clip.closed.connect(_gate_closed,CONNECT_ONE_SHOT)
	_gate_duck.call_deferred()
	gate_clip.start(float(G.settings.voice),float(G.settings.music))

func _gate_duck()->void:
	if gate_clip!=null: G.narrating=true

func _gate_closed()->void:
	gate_clip=null
	G.narrating=false

func _gate_continue()->void:
	if gate_clip!=null or not _gate_ready(): return
	if not world.campaign_step(): return
	_close_panel()
	updating_chapter=true
	_story_status()
	updating_chapter=false
	_toast("Глава II   ·   "+story_button.text.get_slice("·",1).strip_edges())
	if get_tree().current_scene==self and not save_game(true): _toast("Сохраните мир через меню.")


func _setup_story()->void:
	story_button=_btn("Глава I",_chapter_tap,206)
	story_button.name="Chapter"
	story_button.add_theme_font_size_override("font_size",18)
	story_button.add_theme_stylebox_override("normal",G._btn_style(Color("251b2bf5"),Color("dcad62")))
	story_button.add_theme_color_override("font_color",Color("ffda93"))
	root.add_child(story_button)
	story_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	story_button.grow_horizontal=Control.GROW_DIRECTION_BEGIN
	story_button.offset_left=-242
	story_button.offset_right=-12
	story_button.offset_top=85
	story_button.offset_bottom=133
	_story_status()
	if world.story.opening: _story_page()

func _story_status()->void:
	story_button.visible=not holder.visible and build_type=="" and not over
	var d:=world.story
	var ch:=int(d.chapter)
	var count:=int(d.note)+int(d.house)+int(d.bread)+int(world.story_dawn())
	var ready:bool=world.has_watch() if ch==7 else (ch==9 and d.flight>=0 and world.time_s-d.flight>=9)
	var progress:=[ch,d.found,d.lit,count,d.victory,d.done,ready,d.gate_key,d.crossed,d.trail,d.opening,d.battle,ch==8 and world.raid_on,ch==9 and d.flight>=0]
	if progress==story_last: return
	if not story_last.is_empty() and not holder.visible and not updating_chapter:
		_toast(StoryPath.task(world))
		if get_tree().current_scene==self: save_game(true,true)
	story_last=progress
	var goal:="Дневник"
	if _gate_ready():
		story_button.text="Дальше  ·  22 сек"
		return
	if d.opening: goal="Осмотреть"
	elif world.campaign_target(): goal="Разведка"
	elif ch==2 and not world.story_ready():
		goal="Дом" if not d.house else ("Хлеб" if not d.bread else "До 06:00")
	elif ch==10: goal=("Печать" if d.trail==4 else "Путь") if d.crossed else ("Врата" if d.gate_key else "Ключ")
	elif ch==3: goal="Камни %d/5"%d.found
	elif ch==6: goal="Огни %d/5"%d.lit
	elif ch==7 and not ready: goal="Дозор"
	elif ch==8 and world.raid_on: goal="Оборона"
	elif ch==9 and d.flight>=0 and not ready: goal="Игнар"
	else: goal="Дальше"
	story_button.text="Эпилог" if d.done else "Глава %d / 10  ·  "%ch+goal

func _story_line(box:VBoxContainer,line:String,tone:Color=Color("f2e6d3"),size_px:int=20)->void:
	var label:=Label.new()
	label.text=line
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size",size_px)
	label.add_theme_color_override("font_color",tone)
	box.add_child(label)

func _trace_site(id:int)->void:
	_region_map()
	if atlas!=null and atlas.has_method("choose"): atlas.choose(id)

func _story_page()->void:
	if over or world.story.is_empty(): return
	var d:=world.story
	var ch:=int(d.chapter)
	var box:=_open_panel("%d / 10    ·    "%ch+World.CHAPTERS[ch-1],"story")
	story_was_frozen=world.frozen
	world.frozen=true
	story_button.hide()
	box.add_theme_constant_override("separation",10)
	var gold:=Color("ffcf83")
	var mint:=Color("91d8b6")
	_story_line(box,"Эйден   ·   "+StoryPath.entry(d))
	_story_line(box,"Сейчас   ·   "+StoryPath.task(world),mint,21)
	if not d.done and ch==10:
		var purse:=HBoxContainer.new()
		box.add_child(purse)
		var gem:=TextureRect.new()
		gem.texture=world.diamond()
		gem.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		gem.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		gem.custom_minimum_size=Vector2(28,28)
		purse.add_child(gem)
		var wallet:=Label.new()
		wallet.add_theme_color_override("font_color",Color("96e3fa"))
		wallet.add_theme_font_size_override("font_size",18)
		wallet.text="Ключ Безмолвия у Эйдена" if d.gate_key else "Алмазы глав   ·   %d / %d"%[world.story_gems(),World.KEY_COST]
		purse.add_child(wallet)
	var voice:=preload("res://scripts/story_voice.gd").new()
	box.add_child(voice)
	var records:=World.RECORDS.duplicate()
	records.append("За спиной Эйдена смолкают шаги. В кольце ворот ещё виден дом. В замке осталось одно пустое гнездо.")
	records.append("У последней печати Эйден ставит пятый камень на место. Разлом смыкается.\nКаждый вечер Рейнар зажигает на стене фонарь. Однажды ему отвечают три огонька.")
	var current:=11 if d.done else (10 if d.crossed else ch-1)
	voice.setup(current,records[current])
	var scene_id:int=[0,1,2,4,5,6,8,9,10,11][ch-1]
	if d.done: scene_id=12+world.final_route()
	elif ch==3 and d.found>=2: scene_id=3
	elif ch==6 and d.lit>=3: scene_id=7
	if d.done and world.final_route()!=0:
		voice.hide()
	box.add_child(_btn("Разговор   ·   "+voice.echo.TITLES[scene_id],voice.conversation.bind(scene_id),0,"BtnGo"))
	if not d.done and ch>=3 and not d.crossed and world.wilds.sites.size()==8:
		var clues:=VBoxContainer.new()
		var solved:=int(world.wilds.hp<=0)+int(world.wilds.dunes.hp<=0)
		box.add_child(_btn("Пропавшие у колодца   ·   %d / 2   ·   Влияет на финал"%solved,func(): clues.visible=not clues.visible))
		box.add_child(clues)
		clues.hide()
		_story_line(clues,"Двое жителей не вернулись за водой. На ведре осталась паутина, а на ручке вырезан знак ведьмы. Обе улики помогут найти людей за вратами.",mint,18)
		for site in [0,2]:
			var cleared:bool=world.wilds.hp<=0 if site==0 else world.wilds.dunes.hp<=0
			var label:String="Ведьмина топь" if site==0 else "Янтарные пески"
			if cleared:
				_story_line(clues,"В хижине найден знак обратной дороги." if site==0 else "В сумке у королевы найдены имена пропавших.",gold)
			else:
				clues.add_child(_btn("Отправить отряд   ·   "+label,_trace_site.bind(site)))
			var n:=3 if site==0 else 4
			clues.add_child(_btn("Сцена   ·   "+voice.echo.TITLES[n],voice.conversation.bind(n)))
	if ch==6 and not d.done:
		var other:=6 if scene_id==7 else 7
		box.add_child(_btn("Разговор   ·   "+voice.echo.TITLES[other],voice.conversation.bind(other)))
	if current>0 and not (d.done and world.final_route()!=0):
		var archive:=OptionButton.new()
		archive.custom_minimum_size.y=45
		archive.fit_to_longest_item=false
		box.add_child(archive)
		for j in range(current,-1,-1):
			var title:String=World.CHAPTERS[j] if j<10 else ("Безмолвие" if j==10 else "Эпилог")
			archive.add_item(("Сейчас    ·    " if j==current else "Архив    ·    ")+title,j)
		archive.item_selected.connect(func(n:int):
			var chosen:=archive.get_item_id(n)
			voice.select_record(chosen,records[chosen]))
	if d.crossed and not d.done:
		_other_side(box)
		return
	if d.done:
		_story_line(box,"ЭПИЛОГ   ·   "+voice.echo.TITLES[scene_id].to_upper(),gold)
		box.add_child(_btn("Вернуться в поселение",_close_panel))
	else:
		if d.opening:
			box.add_child(_btn("Осмотреть окрестности",_story_start))
			return
		if world.campaign_target():
			var place:String={1:"Спящие врата",5:"Подземный ход",10:"Храм пяти хранителей"}.get(ch,World.REGIONS[mini(4,d.found)])
			_story_line(box,"Цель   ·   "+place+". Выберите метку и нажмите «Отправить исследовать».",gold)
			box.add_child(_btn("Показать на карте   ·   "+place,_story_ruin))
		else:
			match ch:
				1:
					box.add_child(_btn("Дальше  ·  22 сек",_gate_play))
				2:
					if world.story_ready():
						_story_line(box,"Если Рейнар останется, он запомнит дорогу через Рощу огней. Если уйдёт, вам останутся припасы.",gold)
						box.add_child(_btn("Принять Рейнара в разведку",_story_finish.bind("signal")))
						box.add_child(_btn("Забрать снаряжение  ·  18 дерева и 2 лекарства",_story_finish.bind("silence")))
					else:
						if not d.house: box.add_child(_btn("Построить дом",_show_build))
						if not d.bread: box.add_child(_btn("Испечь хлеб  ·  3 зерна",_story_bake))
						if not world.story_dawn(): _story_line(box,"Дождитесь 06:00 второго дня.",gold)
						box.add_child(_btn("Продолжить игру",_close_panel))
				3,4,5:
					if d.found>0: _story_line(box,d.reader+"   ·   "+World.FIELD_NOTES[d.found-1],mint)
					box.add_child(_btn("Следующая экспедиция   ·   "+World.REGIONS[d.found] if ch==3 and d.found<4 else "Продолжить путь",_advance_story))
				6:
					_story_line(box,"Зажгите пять светильников в порядке из надписи. Горит %d / 5."%d.lit,gold)
					if d.lit==5: box.add_child(_btn("Открыть храм",_advance_story))
					else:
						_story_line(box,"«Сначала корни, потом годы. Волна остудит огонь. Последним вернётся равновесие».",mint,18)
						var row:=HFlowContainer.new()
						box.add_child(row)
						for i in [3,0,4,2,1]:
							var lamp:=_btn(StoryPath.SIGNS[i] if i==4 else StoryPath.SIGNS[i]+" · "+World.RELICS[i],_light.bind(i),176)
							lamp.disabled=i<d.lit
							row.add_child(lamp)
				7:
					if world.has_watch(): box.add_child(_btn("Выставить дозор",_advance_story))
					else: box.add_child(_btn("Построить башню или казарму",_show_build))
				8:
					if d.battle and world.raid_on: box.add_child(_btn("К обороне поселения",_close_panel))
					else: box.add_child(_btn("Выйти к разлому" if d.victory else "Начать оборону",_advance_story))
				9:
					if d.flight<0: box.add_child(_btn("Позвать Игнара",_advance_story))
					elif world.time_s-d.flight<9: box.add_child(_btn("Вернуться к Игнару",_close_panel))
					else:
						_story_line(box,"Игнар исчез в пламени. Разлом закрылся лишь на время.",mint)
						box.add_child(_btn("Найти Эйдена",_advance_story))
				10:
					if not world.gate_ready():
						_story_line(box,"Печать закрыта. Выполните задания всех глав.",gold)
					elif d.gate_key:
						_story_line(box,"Эйден вставляет ключ в замок. По ту сторону слышен звон колокола.",mint)
						box.add_child(_btn("Открыть врата и войти в Безмолвие",_cross_gate,0,"BtnGo"))
					else:
						_story_line(box,"Все 10 глав пройдены. Пять кристаллов зажглись. У врат вас ждёт хранитель ключей.",mint)
						box.add_child(_btn("Купить ключ Безмолвия  ·  %d алмазов"%World.KEY_COST,_buy_gate_key,0,"BtnGo"))
	if ch<10:
		_story_line(box,"Алмазы глав   ·   %d / %d    ·    +3 за главу для ключа Безмолвия"%[world.story_gems(),World.KEY_COST],Color("96e3fa"),17)
	if ch>=3 and not d.done:
		_story_line(box,"Камни   ·   %d / 5      Полевые записи   ·   %d / 6"%[mini(d.found,5),d.found],gold,17)
		if d.outcome!="": _story_line(box,d.outcome,mint,16)
		box.add_child(_btn("Открыть карту мира",_atlas_open.bind(false),0,"BtnGo"))
	if d.found>0:
		var notes:=VBoxContainer.new()
		box.add_child(_btn("Полевые записи   ·   %d"%d.found,func(): notes.visible=not notes.visible))
		box.add_child(notes)
		notes.hide()
		for k in d.found: _story_line(notes,World.FIELD_NOTES[k],mint,17)

func _light(index:int)->void:
	if not world.ignite(index): _toast("Огни погасли. Начните с корней.")
	_refresh_campaign()

func _advance_story()->void:
	if not world.campaign_step():
		_toast("Пока нет пути к поселению. Попробуйте снова.")
		return
	_refresh_campaign()

func _refresh_campaign()->void:
	_close_panel()
	updating_chapter=true
	_story_status()
	updating_chapter=false
	var d:=world.story
	if not (d.battle and world.raid_on or d.chapter==9 and d.flight>=0 and world.time_s-d.flight<9): _story_page()
	if get_tree().current_scene==self and not save_game(true): _toast("Сохраните мир через меню.")

func _story_start()->void:
	world.story.opening=false
	_close_panel()
	_story_page()
	if get_tree().current_scene==self: save_game(true,true)

func _story_bake()->void:
	_close_panel()
	if world.craft_queue.any(func(q):return q.id=="bread"):
		_toast("Хлеб уже в очереди")
		return
	var error:=world.start_craft("bread")
	_toast("Хлеб отправлен на выпечку" if error.is_empty() else error)

func _story_ruin()->void:
	_close_panel()
	var c:=Vector2i(world.story.x,world.story.y)
	var o=world.obj_at(c)
	if o==null or o.t!="ruin" or o.amt<1: return
	if story_pan!=null and story_pan.is_valid(): story_pan.kill()
	story_pan=cam.create_tween()
	story_pan.tween_property(cam,"position",world.center_of(c),0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	story_pan.tween_callback(_clamp_cam)
	world.selected={"kind":"obj","ref":o}
	_show_card()

func _story_finish(option:String)->void:
	if not world.story_decide(option):
		_toast("Нужно место на складе или свободная клетка у поселения.")
		return
	_refresh_campaign()

func _buy_gate_key()->void:
	if world.buy_gate_key(): _refresh_campaign()

func _cross_gate()->void:
	if world.enter_silence():
		_atlas_save()
		_atlas_open(true)

func _other_side(box:VBoxContainer)->void:
	_story_line(box,"БЕЗМОЛВИЕ    ·    ПО ТУ СТОРОНУ ВРАТ",Color("ffc684"),19)
	var view:=TextureRect.new()
	view.texture=load("res://assets/silence.webp")
	view.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.custom_minimum_size.y=clampf(get_viewport().get_visible_rect().size.y*0.36,154,340)
	view.mouse_filter=Control.MOUSE_FILTER_IGNORE
	box.add_child(view)
	if world.story.trail==4:
		box.add_child(_btn("Вставить кристалл равновесия и запечатать разлом",_advance_story,0,"BtnGo"))
	else:
		box.add_child(_btn("Карта Безмолвия   ·   Продолжить путь",_atlas_open.bind(true),0,"BtnGo"))
