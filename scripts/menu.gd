extends Control
# Главное меню.

var t := 0.0
var box: VBoxContainer
var settings_panel: PanelContainer
var new_armed := false
var btn_new: Button


func _ready() -> void:
	theme = G.make_theme()
	get_tree().set_auto_accept_quit(true)
	box = VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	box.position = Vector2(70, 150)
	box.custom_minimum_size = Vector2(380, 0)
	add_child(box)
	var title := Label.new()
	title.text = "ПОСЛЕДНИЙ МИР"
	title.add_theme_font_size_override("font_size", 54)
	title.add_theme_color_override("font_color", Color(0.95, 0.78, 0.45))
	title.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.02))
	title.add_theme_constant_override("outline_size", 10)
	box.add_child(title)
	var sub := Label.new()
	sub.text = "Выживание · Строительство · Исследование"
	sub.add_theme_font_size_override("font_size", 18)
	box.add_child(sub)
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 18)
	box.add_child(sp)
	var b1 := Button.new()
	b1.text = "Продолжить"
	b1.disabled = not G.has_save()
	b1.custom_minimum_size = Vector2(0, 54)
	b1.pressed.connect(func():
		G.sfx("click")
		G.want_continue = true
		get_tree().change_scene_to_file("res://scenes/game.tscn"))
	box.add_child(b1)
	btn_new = Button.new()
	btn_new.text = "Новая игра"
	btn_new.custom_minimum_size = Vector2(0, 54)
	btn_new.pressed.connect(_on_new)
	box.add_child(btn_new)
	var b3 := Button.new()
	b3.text = "Настройки"
	b3.custom_minimum_size = Vector2(0, 54)
	b3.pressed.connect(func():
		G.sfx("click")
		settings_panel.visible = true)
	box.add_child(b3)
	var b4 := Button.new()
	b4.text = "Выход"
	b4.custom_minimum_size = Vector2(0, 54)
	b4.pressed.connect(func(): get_tree().quit())
	box.add_child(b4)

	settings_panel = PanelContainer.new()
	settings_panel.set_anchors_preset(Control.PRESET_CENTER)
	settings_panel.position = Vector2(420, 120)
	settings_panel.visible = false
	add_child(settings_panel)
	var sv := VBoxContainer.new()
	settings_panel.add_child(sv)
	var st := Label.new()
	st.text = "Настройки"
	st.add_theme_font_size_override("font_size", 26)
	sv.add_child(st)
	G.build_settings_box(sv)
	var back := Button.new()
	back.text = "Назад"
	back.custom_minimum_size = Vector2(0, 48)
	back.pressed.connect(func(): settings_panel.visible = false)
	sv.add_child(back)


func _on_new() -> void:
	G.sfx("click")
	if G.has_save() and not new_armed:
		new_armed = true
		btn_new.text = "Нажмите ещё раз: сохранение будет стёрто"
		return
	G.delete_save()
	G.want_continue = false
	get_tree().change_scene_to_file("res://scenes/game.tscn")


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func _draw() -> void:
	var s := size
	var top := Color(0.04, 0.05, 0.1)
	var bot := Color(0.32, 0.15, 0.12)
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(s.x, 0), Vector2(s.x, s.y), Vector2(0, s.y)]), PackedColorArray([top, top, bot, bot]))
	draw_circle(Vector2(s.x * 0.78, s.y * 0.2), 38.0, Color(0.9, 0.82, 0.65, 0.95))
	draw_circle(Vector2(s.x * 0.78 + 14, s.y * 0.2 - 6), 34.0, Color(0.07, 0.07, 0.12, 0.9))
	for layer in 2:
		var pts := PackedVector2Array([Vector2(0, s.y)])
		var n := 40
		for i in n + 1:
			var x := s.x * i / n
			var y := s.y * (0.62 + layer * 0.1) - (sin(i * 0.55 + layer * 2.0) * 0.5 + 0.5) * s.y * 0.16
			pts.append(Vector2(x, y))
		pts.append(Vector2(s.x, s.y))
		var c := Color(0.09, 0.07, 0.11) if layer == 0 else Color(0.05, 0.05, 0.07)
		draw_colored_polygon(pts, c)
	var pine: Texture2D = G.tex("o_pine")
	var k := 0
	var x := -20.0
	while x < s.x:
		var sc := 2.4 + (k % 3) * 0.4
		draw_texture_rect_region(pine, Rect2(x, s.y - 64 * sc + 10, 40 * sc, 64 * sc), Rect2((k % 3) * 40, 0, 40, 64), Color(0.5, 0.55, 0.6))
		x += 70 + (k * 37) % 50
		k += 1
	var fire: Texture2D = G.tex("b_campfire")
	var fr := int(t * 8.0) % 3
	var fp := Vector2(s.x * 0.72, s.y * 0.8)
	draw_circle(fp, 120.0 + sin(t * 9.0) * 5.0, Color(1.0, 0.6, 0.25, 0.10))
	draw_texture_rect_region(fire, Rect2(fp.x - 64, fp.y - 120, 128, 128), Rect2(fr * 32, 0, 32, 32))
	var ch: Texture2D = G.tex("ch_builder_1")
	draw_texture_rect_region(ch, Rect2(fp.x - 150, fp.y - 100, 64, 96), Rect2(0, 0, 16, 24))
	var ch2: Texture2D = G.tex("ch_hunter_0")
	draw_texture_rect_region(ch2, Rect2(fp.x + 90, fp.y - 100, 64, 96), Rect2(0, 48, 16, 24))
