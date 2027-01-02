extends Control
# Главное меню.

var t := 1.0
var film = null
var _simple := false
var render_in := 0.0
var box: VBoxContainer
var settings_panel: PanelContainer
var settings_scroll:=ScrollContainer.new()
var gesture=preload("res://scripts/panel_gesture.gd").new()
var archives = preload("res://scripts/archives.gd").new()
var picker := preload("res://scripts/mode_picker.gd").new()
var from_archive := false
var journal := preload("res://scripts/journal.gd").new()
var shortcuts := HBoxContainer.new()
var btn_new: Button
var btn_endless: Button


const DISPLAY := preload("res://assets/type/CormorantBold.ttf")


func _style_action(button: Button, main: bool) -> void:
	button.custom_minimum_size.y = 60
	button.add_theme_font_override("font",DISPLAY)
	button.add_theme_font_size_override("font_size",32)
	button.add_theme_color_override("font_color",Color("ffe6ae") if main else Color("f0dfbd"))
	button.add_theme_color_override("font_hover_color",Color("fff2d2"))
	button.add_theme_color_override("font_disabled_color",Color("a69a87"))
	button.add_theme_color_override("font_outline_color",Color("100b09"))
	button.add_theme_constant_override("outline_size",3)
	for key in ["normal","hover","pressed","disabled","focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("49231eeb") if main else Color("111923ef")
		style.border_color = Color("d1a263") if main else Color("8e724a")
		match key:
			"hover":
				style.bg_color = Color("543228fa")
				style.border_color = Color("ffdc91")
			"pressed":
				style.bg_color = Color("271912")
				style.border_color = Color("f4c16e")
			"disabled":
				style.border_color = Color("554c41")
				style.bg_color = Color("141418ca")
			"focus":
				style.draw_center = false
				style.border_color = Color("fad391")
		style.set_border_width_all(1)
		style.corner_radius_top_left = 14
		style.corner_radius_bottom_right = 14
		style.corner_radius_top_right = 3
		style.corner_radius_bottom_left = 3
		style.set_content_margin_all(5)
		if key!="focus":
			style.shadow_size = 4
			style.shadow_color = Color("05060aa8")
		button.add_theme_stylebox_override(key,style)
	button.draw.connect(_ornament.bind(button,main))


func _ornament(button: Button, main: bool) -> void:
	var color := Color("e9be78") if main or button.is_hovered() else Color("b19667")
	if button.disabled:
		color = Color("756959")
	var middle := button.size.y/2
	var span:=21 if button.size.x<320 else 55
	for side in [-1,1]:
		var inward := Vector2(-side,0)
		var p := Vector2(29 if side<0 else button.size.x-29,middle)
		button.draw_line(p+inward*11,p+inward*span,Color(color,0.48),1.0)
		button.draw_line(p-inward*10,p-inward*21,color,1.0)
		button.draw_polyline(PackedVector2Array([p+Vector2.UP*12,p+inward*7,p+Vector2.DOWN*12,p-inward*7,p+Vector2.UP*12]),color,1.3,true)
		button.draw_colored_polygon(PackedVector2Array([p+Vector2.UP*6,p+inward*3,p+Vector2.DOWN*6,p-inward*3]),color)
		for dy in [-1,1]:
			var edge := p+Vector2(0,dy*(middle-5))
			button.draw_line(edge,edge+inward*80,Color(color,0.44),1)
			button.draw_line(edge,edge-inward*12-Vector2(0,dy*7),color,1)


func _fade_in() -> void:
	if not G.from_intro: return
	G.from_intro = false
	var veil := ColorRect.new()
	veil.name = "Veil"
	veil.color = Color.BLACK
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.z_index = 100
	add_child(veil)
	var tween := veil.create_tween()
	tween.tween_property(veil, "color:a", 0.0, 0.55)
	tween.tween_callback(veil.queue_free)




func _sync_film() -> void:
	_simple = G.StartProfile.simple_menu(G.compact_device, int(G.settings.detail))
	if _simple:
		film = null
	elif film == null:
		var script = load("res://scripts/menu_film.gd")
		if script != null:
			film = script.new()
	queue_redraw()

func _quiet_sky() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("10192b"))
	var moon := size * Vector2(0.78, 0.29)
	for i in range(5, 0, -1):
		draw_circle(moon, 44.0 + i * 12.0, Color(1, 0.8, 0.5, 0.035))
	draw_circle(moon, 44.0, Color("f6dcaa"))
	for layer in 3:
		var ridge := PackedVector2Array([Vector2(0, size.y)])
		for i in 41:
			var h := 0.57 + layer * 0.13 + sin(i * 0.42 + layer) * 0.07 + sin(i * 1.7) * 0.025
			ridge.append(Vector2(size.x * i / 40.0, size.y * h))
		ridge.append(size)
		draw_colored_polygon(ridge, [Color("354562"), Color("23334b"), Color("101723")][layer])

func _ready() -> void:
	G.graphics_changed.connect(_sync_film)
	_sync_film()
	G.menu_music()
	_fade_in.call_deferred()
	theme = G.make_theme()
	get_tree().set_auto_accept_quit(true)
	box = VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_TOP_LEFT)
	box.position = Vector2(56, 42)
	box.custom_minimum_size = Vector2(506, 0)
	box.add_theme_constant_override("separation",9)
	add_child(box)
	var title := Label.new()
	title.text = "ПОСЛЕДНИЙ МИР"
	title.add_theme_font_override("font", DISPLAY)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 53)
	title.add_theme_color_override("font_shadow_color",Color("37150c"))
	title.add_theme_constant_override("shadow_offset_y",4)
	title.add_theme_color_override("font_color", Color(0.95, 0.78, 0.45))
	title.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.02))
	title.add_theme_constant_override("outline_size", 10)
	box.add_child(title)
	var sub := Label.new()
	sub.text = "Выживание · Строительство · Исследование"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color",Color("cbb58c"))
	sub.add_theme_font_size_override("font_size", 18)
	box.add_child(sub)
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 19)
	sp.draw.connect(func():
		var mid := sp.size/2
		for side in [-1,1]:
			sp.draw_line(mid+Vector2(14*side,0),mid+Vector2(181*side,0),Color("9e804e"),1)
			sp.draw_circle(mid+Vector2(15*side,0),2,Color("ffd08a"))
		sp.draw_colored_polygon(PackedVector2Array([mid+Vector2(0,-9),mid+Vector2(5,0),mid+Vector2(0,9),mid-Vector2(5,0)]),Color("ffcb76")))
	box.add_child(sp)
	var b1 := Button.new()
	b1.text = "Выживание"
	b1.disabled = false
	b1.custom_minimum_size = Vector2(0, 54)
	b1.pressed.connect(func():
		G.sfx("click")
		box.hide()
		archives.show_mode("standard"))
	box.add_child(b1)
	btn_new = Button.new()
	btn_new.text = "Новая игра"
	btn_new.custom_minimum_size = Vector2(0, 54)
	btn_new.pressed.connect(_on_new)
	var starts:=HBoxContainer.new()
	box.add_child(starts)
	btn_new.size_flags_horizontal=SIZE_EXPAND_FILL
	starts.add_child(btn_new)
	var campaign:=Button.new()
	campaign.name="Story"
	campaign.text="Сюжет"
	campaign.size_flags_horizontal=SIZE_EXPAND_FILL
	starts.add_child(campaign)
	starts.move_child(campaign,0)
	_style_action(campaign,true)
	campaign.pressed.connect(func():
		G.sfx("click")
		box.hide()
		archives.show_mode("story"))
	btn_endless = Button.new()
	btn_endless.text = "Бесконечные миры"
	btn_endless.pressed.connect(_play_endless)
	box.add_child(btn_endless)
	var b3 := Button.new()
	b3.text = "Настройки"
	b3.custom_minimum_size = Vector2(0, 54)
	b3.pressed.connect(func():
		G.sfx("click")
		settings_panel.visible = true
		box.visible = false)
	box.add_child(b3)
	var b4 := Button.new()
	b4.text = "Выход"
	b4.custom_minimum_size = Vector2(0, 54)
	b4.pressed.connect(func(): get_tree().quit())
	box.add_child(b4)
	for button in [b1,btn_new,btn_endless,b3,b4]:
		_style_action(button,button == (btn_new if b1.disabled else b1))

	settings_panel = PanelContainer.new()
	settings_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	settings_panel.custom_minimum_size = Vector2(620, 0)
	settings_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	settings_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	settings_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	settings_panel.visible = false
	add_child(settings_panel)
	var sv := VBoxContainer.new()
	settings_panel.add_child(sv)
	settings_scroll.scroll_deadzone=100000
	settings_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	settings_scroll.custom_minimum_size.y=clampf(size.y-124,175,368)
	sv.add_child(settings_scroll)
	var content:=VBoxContainer.new()
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	settings_scroll.add_child(content)
	G.build_settings_box(content)
	settings_panel.visibility_changed.connect(func():
		gesture.reset()
		settings_scroll.scroll_vertical=0)
	var back := Button.new()
	back.text = "Назад"
	back.add_theme_font_size_override("font_size", 18)
	back.custom_minimum_size = Vector2(0, 48)
	back.pressed.connect(func():
		settings_panel.visible = false
		box.visible = true)
	sv.add_child(back)


	archives.hide()
	add_child(archives)
	archives.hidden.connect(func(): box.visible=true)
	G.load_feats(archives.cache)
	shortcuts.set_anchors_preset(PRESET_TOP_RIGHT)
	shortcuts.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	shortcuts.offset_left = -426
	shortcuts.offset_right = -28
	shortcuts.offset_top = 26
	shortcuts.offset_bottom = 82
	shortcuts.add_theme_constant_override("separation",12)
	add_child(shortcuts)
	for caption in ["!  Персонажи","Достижения"]:
		var action := Button.new()
		action.text = caption
		action.size_flags_horizontal = SIZE_EXPAND_FILL
		_style_action(action,false)
		action.add_theme_font_size_override("font_size",23)
		action.pressed.connect(_open_journal.bind(caption=="Достижения"))
		shortcuts.add_child(action)
	box.visibility_changed.connect(func(): shortcuts.visible=box.visible)
	journal.hide()
	add_child(journal)
	journal.closed.connect(func(): box.show())
	archives.request_new.connect(_on_new)
	picker.hide()
	add_child(picker)
	picker.back.connect(func():
		G.sfx("click")
		picker.hide()
		box.visible = not from_archive
		archives.visible = from_archive)
	picker.campaign_chosen.connect(func(title:String):
		G.sfx("click")
		picker.hide()
		archives.show_mode("story")
		archives.start_new(false,title if not title.is_empty() else "Пять хранителей",true))
	picker.chosen.connect(func(endless:bool, title:String):
		G.sfx("click")
		picker.hide()
		archives.show()
		archives.filter = "endless" if endless else "standard"
		archives.start_new(endless, title))


func _open_journal(stats:bool) -> void:
	G.sfx("click")
	box.hide()
	journal.open(stats,archives.cache)

func _play_endless() -> void:
	G.sfx("click")
	box.hide()
	archives.show_mode("endless")


func _on_new() -> void:
	G.sfx("click")
	if archives.visible and archives.filter=="story":
		G.next_difficulty=1
		archives.start_new(false,"Пять хранителей",true)
		return
	from_archive = archives.visible
	archives.hide()
	box.hide()
	if G.free_slot() < 0:
		archives.show()
		archives.message.text = "Все 15 мест заняты. Сначала освободи одно место."
		return
	picker._select(0)
	picker.show()


func _input(event:InputEvent)->void:
	gesture.handle(event,settings_scroll)


func _exit_tree()->void:
	if OS.has_feature("mobile"): Engine.max_fps=G.FPS[int(G.settings.frames)]

func _process(delta: float) -> void:
	if OS.has_feature("mobile") and not settings_panel.visible:
		var cap:=mini(30,G.FPS[int(G.settings.frames)])
		if cap!=Engine.max_fps: Engine.max_fps=cap
	if settings_panel.visible or film == null:
		return
	var last_shot:=int(t/9)
	t += delta
	if G.still_art():
		if last_shot!=int(t/9): queue_redraw()
		return
	render_in -= delta
	if render_in <= 0.0:
		render_in = 1.0 / [15.0, 24.0, 30.0, 60.0][int(G.settings.motion)]
		queue_redraw()


func _draw() -> void:
	if film == null:
		_quiet_sky()
	else:
		film.paint(self, floorf(t/9)*9+(7.75 if int(t/9)%7==2 else 5.25) if G.still_art() else t)
