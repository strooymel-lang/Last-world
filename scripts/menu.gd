extends Control
# Главное меню.

var t := 1.0
var film = preload("res://scripts/menu_film.gd").new()
var render_in := 0.0
var box: VBoxContainer
var settings_panel: PanelContainer
var new_armed := false
var btn_new: Button


func _ready() -> void:
	theme = G.make_theme()
	get_tree().set_auto_accept_quit(true)
	box = VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_TOP_LEFT)
	box.position = Vector2(70, 70)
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
		settings_panel.visible = true
		box.visible = false)
	box.add_child(b3)
	var b4 := Button.new()
	b4.text = "Выход"
	b4.custom_minimum_size = Vector2(0, 54)
	b4.pressed.connect(func(): get_tree().quit())
	box.add_child(b4)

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
	G.build_settings_box(sv)
	var back := Button.new()
	back.text = "Назад"
	back.add_theme_font_size_override("font_size", 18)
	back.custom_minimum_size = Vector2(0, 48)
	back.pressed.connect(func():
		settings_panel.visible = false
		box.visible = true)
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
	if settings_panel.visible:
		return
	t += delta
	render_in -= delta
	if render_in <= 0.0:
		render_in = 1.0 / [15.0, 24.0, 30.0, 60.0][int(G.settings.motion)]
		queue_redraw()


func _draw() -> void:
	film.paint(self, t)
