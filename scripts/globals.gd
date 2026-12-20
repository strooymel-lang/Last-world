extends Node
# Глобальные данные, настройки, звук и общая тема интерфейса (автозагрузка "G").

const TILE := 32
const W := 120
const H := 120
const DAY_LEN := 240.0          # секунд реального времени на игровые сутки
const SAVE_PATH := "user://save_v1.json"
const SET_PATH := "user://settings.json"

const T_DEEP := 0
const T_SHALLOW := 1
const T_SAND := 2
const T_GRASS := 3
const T_DARK := 4
const T_DIRT := 5
const T_STONE := 6
const T_COBBLE := 7
const TILE_TEX := ["t_deep", "t_shallow", "t_sand", "t_grass", "t_dark", "t_dirt", "t_stone", "t_cobble"]
const TILE_COL := [Color(0.07, 0.16, 0.24), Color(0.14, 0.35, 0.42), Color(0.55, 0.48, 0.33), Color(0.19, 0.31, 0.18),
	Color(0.12, 0.21, 0.13), Color(0.30, 0.23, 0.15), Color(0.27, 0.28, 0.32), Color(0.29, 0.28, 0.31)]

const RES_NAME := {
	"wood": "Дерево", "stone": "Камень", "iron": "Железо", "coal": "Уголь", "plank": "Доски",
	"berries": "Ягоды", "mushrooms": "Грибы", "meat": "Мясо", "fish": "Рыба", "grain": "Зерно", "bread": "Хлеб",
	"axe": "Топор", "pickaxe": "Кирка", "spear": "Копьё", "crystal": "Кристалл", "medicine": "Лекарство",
}
const RES_ORDER := ["wood", "plank", "stone", "iron", "coal", "crystal", "berries", "mushrooms", "meat", "fish", "grain", "bread",
	"axe", "pickaxe", "spear", "medicine"]
const FOOD_VAL := {"bread": 38.0, "meat": 30.0, "fish": 24.0, "grain": 14.0, "berries": 12.0, "mushrooms": 10.0}
const FOOD_ORDER := ["bread", "meat", "fish", "grain", "berries", "mushrooms"]

const PROF_ORDER := ["builder", "hunter", "farmer", "miner", "fisher", "explorer", "gatherer", "guard", "none"]
const PROF_NAME := {
	"builder": "Строитель", "hunter": "Охотник", "farmer": "Фермер", "miner": "Добытчик", "fisher": "Рыбак",
	"explorer": "Исследователь", "gatherer": "Собиратель", "guard": "Стражник", "none": "Без работы",
}
const PROF_DESC := {
	"builder": "Возводит здания", "hunter": "Охотится на зверей", "farmer": "Сеет и собирает урожай",
	"miner": "Рубит лес, добывает камень и руду", "fisher": "Ловит рыбу", "explorer": "Открывает новые земли, ищет руины и пещеры",
	"gatherer": "Собирает ягоды и грибы", "guard": "Охраняет посёлок (нужна казарма)", "none": "Отдыхает",
}

# Объекты мира. amt — запас ресурса, time — секунд на один цикл добычи
const OBJ := {
	"tree": {"name": "Дерево", "res": "wood", "time": 4.5, "yield": 2, "solid": true, "amt": 6},
	"dead": {"name": "Сухое дерево", "res": "wood", "time": 3.0, "yield": 2, "solid": true, "amt": 3},
	"rock": {"name": "Камень", "res": "stone", "time": 5.5, "yield": 2, "solid": true, "amt": 8},
	"iron": {"name": "Железная руда", "res": "iron", "time": 7.0, "yield": 1, "solid": true, "amt": 6},
	"coal": {"name": "Уголь", "res": "coal", "time": 6.0, "yield": 1, "solid": true, "amt": 6},
	"crystal": {"name": "Кристалл", "res": "crystal", "time": 9.0, "yield": 1, "solid": true, "amt": 3},
	"bush": {"name": "Ягодный куст", "res": "berries", "time": 2.5, "yield": 2, "solid": false, "amt": 5},
	"mush": {"name": "Грибы", "res": "mushrooms", "time": 2.0, "yield": 1, "solid": false, "amt": 3},
	"ruin": {"name": "Развалины дома", "res": "", "time": 6.0, "yield": 0, "solid": true, "amt": 1},
	"ruinwall": {"name": "Руины стены", "res": "", "time": 0.0, "yield": 0, "solid": true, "amt": 0},
	"cave": {"name": "Пещера", "res": "", "time": 8.0, "yield": 0, "solid": true, "amt": 1},
}

const BUILD_ORDER := ["house", "storage", "campfire", "farm", "well", "workshop", "sawmill", "mine", "barracks", "wall", "tower"]
const BUILD := {
	"campfire": {"name": "Костёр", "desc": "Тепло, свет, готовка. Хранит до 60 каждого ресурса.", "cost": {"wood": 5, "stone": 3}, "time": 6.0, "size": [1, 1], "tex": "b_campfire", "solid": false},
	"house": {"name": "Дом", "desc": "Тёплый сон для 2 жителей.", "cost": {"wood": 20, "stone": 6}, "time": 25.0, "size": [2, 2], "tex": "b_house", "solid": true},
	"storage": {"name": "Склад", "desc": "Увеличивает запас каждого ресурса на 120.", "cost": {"wood": 30, "stone": 8}, "time": 30.0, "size": [3, 2], "tex": "b_storage", "solid": true},
	"farm": {"name": "Ферма", "desc": "Зерно. Нужен фермер.", "cost": {"wood": 15, "stone": 2}, "time": 20.0, "size": [3, 2], "tex": "b_farm", "solid": false},
	"well": {"name": "Колодец", "desc": "Питьевая вода в посёлке.", "cost": {"stone": 12, "wood": 6}, "time": 15.0, "size": [1, 1], "tex": "b_well", "solid": true},
	"workshop": {"name": "Мастерская", "desc": "Инструменты: топор, кирка, копьё.", "cost": {"wood": 25, "stone": 15, "iron": 3}, "time": 40.0, "size": [3, 2], "tex": "b_workshop", "solid": true},
	"sawmill": {"name": "Лесопилка", "desc": "Распиливает брёвна на доски.", "cost": {"wood": 30, "stone": 6, "iron": 2}, "time": 35.0, "size": [3, 2], "tex": "b_sawmill", "solid": true},
	"mine": {"name": "Шахта", "desc": "Камень, железо, уголь без истощения. Только на горной породе.", "cost": {"wood": 30, "stone": 10, "iron": 4}, "time": 45.0, "size": [2, 2], "tex": "b_mine", "solid": true},
	"barracks": {"name": "Казарма", "desc": "Открывает профессию стражника.", "cost": {"wood": 40, "stone": 30, "iron": 6}, "time": 60.0, "size": [3, 2], "tex": "b_barracks", "solid": true},
	"wall": {"name": "Стена", "desc": "Частокол. Преграда для зверей.", "cost": {"wood": 4, "stone": 2}, "time": 6.0, "size": [1, 1], "tex": "b_wall", "solid": true},
	"tower": {"name": "Смотровая башня", "desc": "Открывает обзор, стреляет по хищникам.", "cost": {"wood": 25, "stone": 15, "iron": 2}, "time": 40.0, "size": [1, 1], "tex": "b_tower", "solid": true},
}

const RECIPES := [
	{"id": "plank", "name": "Доски", "in": {"wood": 2}, "out": {"plank": 1}, "t": 6.0, "st": "sawmill"},
	{"id": "axe", "name": "Топор", "in": {"wood": 2, "iron": 1}, "out": {"axe": 1}, "t": 10.0, "st": "workshop"},
	{"id": "pickaxe", "name": "Кирка", "in": {"wood": 2, "iron": 2}, "out": {"pickaxe": 1}, "t": 12.0, "st": "workshop"},
	{"id": "spear", "name": "Копьё", "in": {"wood": 1, "iron": 1}, "out": {"spear": 1}, "t": 8.0, "st": "workshop"},
	{"id": "bread", "name": "Хлеб", "in": {"grain": 3}, "out": {"bread": 1}, "t": 5.0, "st": "campfire"},
	{"id": "medicine", "name": "Лекарство", "in": {"berries": 2, "mushrooms": 2}, "out": {"medicine": 1}, "t": 8.0, "st": "campfire"},
]
const STATION_NAME := {"sawmill": "лесопилка", "workshop": "мастерская", "campfire": "костёр"}

const NAMES_M := ["Артём", "Борис", "Глеб", "Дмитрий", "Егор", "Ждан", "Игорь", "Кирилл", "Лев", "Матвей", "Назар", "Олег", "Роман", "Семён", "Тимур", "Фёдор", "Яромир", "Захар", "Гордей", "Мирон"]
const NAMES_F := ["Алиса", "Вера", "Дарина", "Ева", "Злата", "Ирина", "Лада", "Мира", "Нина", "Ольга", "Полина", "Руслана", "София", "Таисия", "Ульяна", "Фаина", "Яна", "Белла", "Варя", "Майя"]

var settings := {"music": 0.6, "sfx": 0.8, "low_gfx": false}
var want_continue := false
var _tex := {}
var _music: AudioStreamPlayer
var _sfx_players: Array = []
var _sfx_cache := {}
var _sfx_last := {}


func _ready() -> void:
	load_settings()
	Input.set_use_accumulated_input(false)
	_music = AudioStreamPlayer.new()
	add_child(_music)
	var m = load("res://assets/m_theme.wav")
	if m is AudioStreamWAV:
		m.loop_mode = AudioStreamWAV.LOOP_FORWARD
		m.loop_begin = 0
		m.loop_end = int(m.data.size() / 2)
	_music.stream = m
	for i in 6:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_sfx_players.append(p)
	apply_settings()
	if m != null:
		_music.play()


func tex(name: String) -> Texture2D:
	if _tex.has(name):
		return _tex[name]
	var t = load("res://assets/%s.png" % name)
	_tex[name] = t
	return t


func sfx(name: String, vol: float = 1.0) -> void:
	var now := Time.get_ticks_msec()
	if _sfx_last.has(name) and now - int(_sfx_last[name]) < 90:
		return
	_sfx_last[name] = now
	if not _sfx_cache.has(name):
		_sfx_cache[name] = load("res://assets/s_%s.wav" % name)
	var st = _sfx_cache[name]
	if st == null or float(settings.sfx) <= 0.001:
		return
	var chosen: AudioStreamPlayer = _sfx_players[0]
	for p in _sfx_players:
		if not p.playing:
			chosen = p
			break
	chosen.stream = st
	chosen.volume_db = linear_to_db(float(settings.sfx) * vol)
	chosen.pitch_scale = randf_range(0.92, 1.08)
	chosen.play()


func apply_settings() -> void:
	if _music != null:
		_music.volume_db = linear_to_db(maxf(0.0001, float(settings.music) * 0.55))
		if float(settings.music) <= 0.001:
			_music.volume_db = -80.0
	Engine.max_fps = 30 if bool(settings.low_gfx) else 60


func load_settings() -> void:
	if FileAccess.file_exists(SET_PATH):
		var f := FileAccess.open(SET_PATH, FileAccess.READ)
		if f != null:
			var d = JSON.parse_string(f.get_as_text())
			if d is Dictionary:
				for k in d:
					if settings.has(k):
						settings[k] = d[k]


func save_settings() -> void:
	var f := FileAccess.open(SET_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(settings))


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


# Блок настроек звука и графики (используется в меню и в игре)
func build_settings_box(parent: Control) -> void:
	var box := VBoxContainer.new()
	parent.add_child(box)
	var l1 := Label.new()
	l1.text = "Музыка"
	box.add_child(l1)
	var s1 := HSlider.new()
	s1.min_value = 0.0
	s1.max_value = 1.0
	s1.step = 0.05
	s1.value = float(settings.music)
	s1.custom_minimum_size = Vector2(300, 36)
	s1.value_changed.connect(func(v: float): settings.music = v; apply_settings(); save_settings())
	box.add_child(s1)
	var l2 := Label.new()
	l2.text = "Звуки"
	box.add_child(l2)
	var s2 := HSlider.new()
	s2.min_value = 0.0
	s2.max_value = 1.0
	s2.step = 0.05
	s2.value = float(settings.sfx)
	s2.custom_minimum_size = Vector2(300, 36)
	s2.value_changed.connect(func(v: float): settings.sfx = v; save_settings(); sfx("click"))
	box.add_child(s2)
	var cb := CheckButton.new()
	cb.text = "Экономная графика (30 FPS, без освещения и дождя)"
	cb.button_pressed = bool(settings.low_gfx)
	cb.toggled.connect(func(on: bool): settings.low_gfx = on; apply_settings(); save_settings())
	box.add_child(cb)


func _btn_style(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(8)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s


func make_theme() -> Theme:
	var th := Theme.new()
	th.default_font_size = 20
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.07, 0.08, 0.11, 0.95)
	panel.border_color = Color(0.46, 0.36, 0.2)
	panel.set_border_width_all(2)
	panel.set_corner_radius_all(10)
	panel.set_content_margin_all(10)
	th.set_stylebox("panel", "PanelContainer", panel)
	th.set_stylebox("panel", "Panel", panel)
	th.set_stylebox("normal", "Button", _btn_style(Color(0.20, 0.16, 0.11), Color(0.55, 0.42, 0.22)))
	th.set_stylebox("hover", "Button", _btn_style(Color(0.27, 0.21, 0.13), Color(0.75, 0.58, 0.28)))
	th.set_stylebox("pressed", "Button", _btn_style(Color(0.36, 0.27, 0.14), Color(0.9, 0.7, 0.3)))
	th.set_stylebox("disabled", "Button", _btn_style(Color(0.12, 0.11, 0.1), Color(0.25, 0.22, 0.18)))
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	th.set_color("font_color", "Button", Color(0.96, 0.91, 0.8))
	th.set_color("font_hover_color", "Button", Color(1, 0.96, 0.85))
	th.set_color("font_pressed_color", "Button", Color(1, 1, 0.9))
	th.set_color("font_disabled_color", "Button", Color(0.5, 0.46, 0.4))
	th.set_color("font_color", "Label", Color(0.93, 0.9, 0.82))
	th.set_stylebox("normal", "OptionButton", _btn_style(Color(0.20, 0.16, 0.11), Color(0.55, 0.42, 0.22)))
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.1, 0.1, 0.12)
	bg.set_corner_radius_all(4)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.7, 0.5, 0.2)
	fill.set_corner_radius_all(4)
	th.set_stylebox("background", "ProgressBar", bg)
	th.set_stylebox("fill", "ProgressBar", fill)
	th.set_constant("separation", "VBoxContainer", 6)
	th.set_constant("separation", "HBoxContainer", 8)
	th.set_stylebox("panel", "TabContainer", panel)
	th.set_stylebox("tab_selected", "TabContainer", _btn_style(Color(0.30, 0.23, 0.13), Color(0.8, 0.6, 0.3)))
	th.set_stylebox("tab_unselected", "TabContainer", _btn_style(Color(0.14, 0.12, 0.1), Color(0.4, 0.3, 0.2)))
	th.set_stylebox("tab_hovered", "TabContainer", _btn_style(Color(0.22, 0.17, 0.11), Color(0.6, 0.45, 0.25)))
	th.set_color("font_selected_color", "TabContainer", Color(1, 0.95, 0.8))
	th.set_color("font_unselected_color", "TabContainer", Color(0.75, 0.7, 0.6))
	return th
