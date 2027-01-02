extends Node
# Глобальные данные, настройки, звук и общая тема интерфейса (автозагрузка "G").

const TILE := 32
const W := 120
const H := 120
const DAY_LEN := 480.0          # секунд реального времени на игровые сутки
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
	"copper":"Медь","gold":"Золото","emerald":"Изумруд","sword":"Меч",
	"wood": "Дерево", "stone": "Камень", "iron": "Железо", "coal": "Уголь", "plank": "Доски",
	"berries": "Ягоды", "mushrooms": "Грибы", "meat": "Мясо", "fish": "Рыба", "grain": "Зерно", "bread": "Хлеб", "apples": "Яблоки",
	"axe": "Топор", "pickaxe": "Кирка", "spear": "Копьё", "crystal": "Кристалл", "medicine": "Лекарство",
}
const RES_ORDER := ["wood", "plank", "stone", "iron", "coal", "crystal", "berries", "mushrooms", "apples", "meat", "fish", "grain", "bread",
	"axe", "pickaxe", "spear", "medicine","sword","copper","gold","emerald"]
const FOOD_VAL := {"bread": 38.0, "meat": 30.0, "fish": 24.0, "grain": 14.0, "berries": 12.0, "mushrooms": 10.0, "apples": 13.0}
const FOOD_ORDER := ["bread", "meat", "fish", "grain", "apples", "berries", "mushrooms"]

const RECRUITS := ["swordsman","archer","spearman"]
const PROF_ORDER := ["builder", "hunter", "farmer", "miner", "fisher", "explorer", "swordsman", "archer", "spearman", "none"]
const WANT_TOOLS_ALL := {"miner": ["axe", "pickaxe"], "guard": ["spear"]}
const PROF_NAME := {
	"builder": "Строитель", "hunter": "Охотник", "farmer": "Фермер", "miner": "Добытчик", "fisher": "Рыбак",
	"explorer": "Исследователь", "gatherer": "Добытчик", "guard": "Стражник", "swordsman": "Мечник", "spearman": "Копейщик", "archer": "Лучник", "none": "Без работы",
}
const PROF_DESC := {
	"builder": "Возводит здания", "hunter": "Охотится с кинжалом на овец и баранов при нехватке еды", "farmer": "Засевает пустые поля",
	"miner": "Добывает древесину, камень и руду, собирает ягоды, яблоки и грибы. Относит добычу в общий запас.", "fisher": "Ловит рыбу", "explorer": "Открывает новые земли, ищет руины и пещеры",
	"gatherer": "Собирает ягоды и грибы", "guard": "Охраняет посёлок (нужна казарма)", "none": "Отдыхает",
	"swordsman": "Ближний бой, большой урон (нужна казарма)", "spearman": "Бьёт с расстояния копья (нужна казарма)",
	"archer": "Стража · обороняет посёлок из лука (нужна казарма)",
}
# Воины: dmg — урон за удар, cd — пауза между ударами (с), reach — дальность удара (px, клетка = 32), tint — оттенок спрайта стражника
const WARRIOR := {
	"swordsman": {"dmg": 15.0, "cd": 0.8, "reach": 24.0, "tint": Color(1.0, 1.0, 1.0)},
	"spearman": {"dmg": 12.0, "cd": 1.0, "reach": 46.0, "tint": Color(0.78, 0.9, 1.2)},
	"archer": {"dmg": 9.0, "cd": 1.3, "reach": 190.0, "tint": Color(0.8, 1.15, 0.8)},
}


# Бонус от лучшей казармы. Базовые параметры уровня 1 сохраняются.
func military_hp_bonus(rank: int) -> float:
	return float(clampi(rank, 1, 3) - 1) * 15.0


func military_damage_multiplier(rank: int) -> float:
	return 1.0 + float(clampi(rank, 1, 3) - 1) * 0.2


func military_armor_reduction(rank: int) -> float:
	return 0.25 + float(clampi(rank, 1, 3) - 1) * 0.05


func military_bonus_text(rank: int) -> String:
	return "Урон +%d%% · Макс. здоровье +%d · Защита брони %d%%" % [
		roundi((military_damage_multiplier(rank) - 1.0) * 100.0),
		roundi(military_hp_bonus(rank)), roundi(military_armor_reduction(rank) * 100.0)]


func is_warrior(p: String) -> bool:
	return WARRIOR.has(p)


func is_fighter(p: String) -> bool:
	return p == "guard" or WARRIOR.has(p)


func prof_sprite(p: String) -> String:
	# отдельных спрайтов у воинов пока нет: берём спрайт стражника
	return "guard" if WARRIOR.has(p) else p

# Объекты мира. amt — запас ресурса, time — секунд на один цикл добычи
const OBJ := {
	"gold":{"name":"Золотая руда","res":"gold","time":8.0,"yield":1,"solid":true,"amt":50},
	"copper":{"name":"Медная руда","res":"copper","time":5.0,"yield":2,"solid":true,"amt":50},
	"emerald":{"name":"Изумруды","res":"emerald","time":10.0,"yield":1,"solid":true,"amt":50},
	"tree": {"name": "Дерево", "res": "wood", "time": 4.5, "yield": 2, "solid": false, "amt": 6},
	"dead": {"name": "Сухое дерево", "res": "wood", "time": 3.0, "yield": 2, "solid": false, "amt": 3},
	"rock": {"name": "Камень", "res": "stone", "time": 5.5, "yield": 2, "solid": true, "amt": 50},
	"iron": {"name": "Железная руда", "res": "iron", "time": 7.0, "yield": 1, "solid": true, "amt": 50},
	"coal": {"name": "Уголь", "res": "coal", "time": 6.0, "yield": 1, "solid": true, "amt": 50},
	"crystal": {"name": "Кристалл", "res": "crystal", "time": 9.0, "yield": 1, "solid": true, "amt": 2},
	"bush": {"name": "Ягодный куст", "res": "berries", "time": 2.5, "yield": 1, "solid": false, "amt": 1},
	"mush": {"name": "Грибы", "res": "mushrooms", "time": 2.0, "yield": 1, "solid": false, "amt": 3},
	"apple": {"name": "Яблоня", "res": "apples", "time": 3.0, "yield": 2, "solid": false, "amt": 0},
	"ruin": {"name": "Развалины дома", "res": "", "time": 6.0, "yield": 0, "solid": true, "amt": 1},
	"ruinwall": {"name": "Руины стены", "res": "", "time": 0.0, "yield": 0, "solid": true, "amt": 0},
	"cave": {"name": "Пещера", "res": "", "time": 8.0, "yield": 0, "solid": true, "amt": 1},
}

const BUILD_ORDER := ["campfire", "house", "townhall", "storage", "depot", "farm", "pen", "well", "workshop", "sawmill", "mine", "wall", "gate", "tower", "barracks","clinic","glasshouse"]
# Ратуша дороже: уровень 2 — вдвое против прежнего, уровень 3 — в полтора раза (округление вверх).
const HALL_UP := {2: {"cost": {"wood": 160, "stone": 100, "plank": 40}, "pop": 6, "time": 90.0}, 3: {"cost": {"wood": 225, "stone": 150, "iron": 23, "plank": 60}, "pop": 10, "time": 140.0}}
const BUILD := {

	"townhall": {"name": "Ратуша", "desc": "Центр посёлка: уровни развития, новые здания. Одна на посёлок.", "cost": {"wood": 180, "stone": 120, "iron": 12}, "time": 70.0, "size": [3, 3], "tex": "b_townhall", "solid": true},
	"campfire": {"name": "Костёр", "desc": "Тепло, свет, готовка. Хранит до 180 каждого ресурса.", "cost": {"wood": 15, "stone": 9}, "time": 3.0, "size": [1, 1], "tex": "b_campfire", "solid": false},
	"house": {"name": "Дом", "desc": "Тёплый сон для 2 жителей.", "cost": {"wood": 60, "stone": 18}, "time": 18.0, "size": [2, 2], "tex": "b_house", "solid": true},
	"depot": {"name": "Стройдвор", "desc": "Выдаёт материалы строителям. Пока его нет, выдача у костра.", "cost": {"wood": 30, "stone": 9}, "time": 16.0, "size": [3, 2], "tex": "b_storage", "solid": true},
	"storage": {"name": "Склад", "desc": "Увеличивает запас каждого ресурса на 360.", "cost": {"wood": 90, "stone": 24}, "time": 30.0, "size": [3, 2], "tex": "b_storage", "solid": true},
	"farm": {"name": "Ферма", "desc": "Фермер сеет. Когда поле созреет, нажмите «Собрать зерно». На 3-м уровне рядом с посевами появляется мельница.", "cost": {"wood": 45, "stone": 6}, "time": 20.0, "size": [3, 2], "tex": "b_farm", "solid": false},
	"pen": {"name": "Загон", "desc": "Жители приводят сюда овец и баранов. До 6 голов. Хищники на скот в загоне не охотятся.", "cost": {"wood": 80}, "time": 16.0, "size": [4, 3], "tex": "b_pen", "solid": false},
	"well": {"name": "Колодец", "desc": "Питьевая вода в посёлке.", "cost": {"stone": 36, "wood": 18}, "time": 12.0, "size": [1, 1], "tex": "b_well", "solid": true},
	"workshop": {"name": "Мастерская", "desc": "Инструменты: топор, кирка, копьё.", "cost": {"wood": 75, "stone": 45, "iron": 9}, "time": 40.0, "size": [3, 2], "tex": "b_workshop", "solid": true},
	"sawmill": {"name": "Лесопилка", "desc": "Распиливает брёвна на доски.", "cost": {"wood": 90, "stone": 18, "iron": 6}, "time": 35.0, "size": [3, 2], "tex": "b_sawmill", "solid": true},
	"mine": {"name": "Шахта", "desc": "Камень, железо, уголь без истощения. Только на горной породе.", "cost": {"wood": 90, "stone": 30, "iron": 12}, "time": 45.0, "size": [2, 2], "tex": "b_mine", "solid": true},
	"barracks": {"name": "Казарма", "desc": "Каждая казарма даёт по бойцу за уровень. 1 — мечник, 2 — лучник, 3 — конный копейщик. Улучшения усиливают воинов.", "cost": {"wood": 120, "stone": 90, "iron": 18}, "time": 60.0, "size": [3, 2], "tex": "b_barracks", "solid": true},
	"gate": {"name":"Ворота","desc":"Соединяются с забором. Закрываются при тревоге.","cost":{"wood":30,"stone":12},"time":8.0,"size":[1,1],"tex":"b_gate","solid":false},
	"wall": {"name": "Забор", "desc": "Частокол. Преграда для зверей.", "cost": {"wood": 12, "stone": 6}, "time": 4.0, "size": [1, 1], "tex": "b_wall", "solid": true},
	"tower": {"name": "Смотровая башня", "desc": "Открывает обзор, стреляет по хищникам.", "cost": {"wood": 75, "stone": 45, "iron": 6}, "time": 40.0, "size": [1, 1], "tex": "b_tower", "solid": true},
	"clinic":{"name":"Лазарет","desc":"Каждые 12 секунд лечит самого раненого рядом на 35 ОЗ за 1 лекарство.","cost":{"wood":105,"stone":72,"plank":21},"time":42.0,"size":[3,2],"tex":"b_clinic","solid":true,"lvl":2},
	"glasshouse":{"name":"Теплица","desc":"Каждые 45 секунд даёт 6 ягод и 1 лекарство. Зимой расходует 2 дерева на отопление.","cost":{"wood":135,"stone":90,"iron":24,"plank":30},"time":54.0,"size":[3,2],"tex":"b_glasshouse","solid":true,"lvl":3},
}

const RECIPES := [
	{"id":"sword","name":"Меч","in":{"iron":3,"wood":1},"out":{"sword":1},"t":14.0,"st":"workshop"},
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

var narrating := false
var _voice_gain := 1.0
var settings := {"voice": 1.0, "menu_track": -1, "low60": true, "music": 0.6, "sfx": 0.8, "amb": 0.7, "low_gfx": false, "pan": 0.5, "quality": 1, "detail": 1, "motion": 1, "light": 1, "frames": 2}
var want_continue := false
var _tex := {}
const TRACKS := ["hearth","valley","watch","frost","iron","siege","vigil","march","breach","rampart","embers","triumph","giants","market","moonwall","crown","meadow","river","dawn","fair","orchard","road","fireflies","lullaby","stars","snowfall","sleigh","wolves","shields","storm"]
# Ситуации, где музыка берётся из плейлиста: ключ -> номера треков. Боссы и тревога играют свою тему.
const ENDINGS := ["ashes","laurel"]
const PLAYLISTS := {
	"day":[0,1,13,16,17,18,19,20,21], "night":[2,14,22,23,24], "winter":[3,25,26], "raid":[4,5,27,28,29],
	"fort_day":[13,10,16,17,18,19,20,21], "fort_night":[14,22,23,24], "fort_raid":[8,9,27,28,29],
}
var _pl_key := ""
var _pl_track := -1
var _pl_time := 0.0
var _pl_bags := {}
const SFX_VARIANTS := {"chop": 3, "mine": 3, "sword": 2}
const XFADE := 6.0
const MENU_TRACKS := ["hearth","valley","meadow","river","orchard","stars"]
var from_intro := false
var _in_menu := false
var _fade_out := 0.0      # идёт затухание перед сменой музыки меню/игры
var _music := AudioStreamPlayer.new()
var _music_old := AudioStreamPlayer.new()
var _requested := -1
var _mus_track := -1
var _mus_fade := 0.0
var _mus_cache := {}
var _sfx_players: Array = []
var _fw_players: Array = []
var _sfx_cache := {}
var _sfx_last := {}
var volley_until:=0


func _press_feedback(control:Node)->void:
	if control is BaseButton and not control.pressed.is_connected(_pulse.bind(control)):
		control.pressed.connect(_pulse.bind(control))

func _pulse(control:BaseButton)->void:
	if not control.is_visible_in_tree(): return
	var tone:=control.self_modulate
	control.self_modulate=Color(1.22,1.16,1.04,tone.a)
	control.create_tween().tween_property(control,"self_modulate",tone,0.14)

const StartProfile = preload("res://scripts/start_profile.gd")
var compact_device := false

func _ready() -> void:
	if OS.has_feature("android"):
		compact_device = StartProfile.compact(true, OS.has_feature("32"), int(OS.get_memory_info().get("physical", 0)))
	StartProfile.defaults(settings, compact_device, FileAccess.file_exists(SET_PATH))
	get_tree().node_added.connect(_press_feedback)
	load_settings()
	Input.set_use_accumulated_input(false)
	for player in [_music, _music_old]:
		player.volume_db = -80.0
		add_child(player)
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_sfx_players.append(p)
	apply_settings()


func _get_track(idx:int)->AudioStreamOggVorbis:
	if not _mus_cache.has(idx):
		var cue:String=TRACKS[idx] if idx<TRACKS.size() else ENDINGS[idx-TRACKS.size()]
		var track=load("res://assets/score_%s.ogg"%cue)
		if track==null: return null
		track.loop=true
		_mus_cache[idx]=track
	return _mus_cache[idx]

func score(w)->int:
	if w==null: return 0
	if w.stronghold==null:
		if w.raid_on: return 4+w.raid_wave%2
		if w.season()==3: return 3
		if w.is_night(): return 2
		return w.day_num()%2
	if w.raid_on:
		if w.raid_wave%10==0: return 12
		if w.raid_wave%5==0: return 15
		return 8+w.raid_wave%2
	if w.stronghold.data.get("celebrate",0)>0: return 11
	if w.raid_cd<24: return 7
	if w.raid_cd<58: return 6
	if w.is_night(): return 14
	return 13 if w.raid_wave%2==0 else 10

func playlist_key(w,mood:int)->String:
	if w==null or w.stronghold==null:
		if mood<=1: return "day"
		if mood==2: return "night"
		if mood==3: return "winter"
		return "raid"
	if mood==10 or mood==13: return "fort_day"
	if mood==14: return "fort_night"
	if mood==8 or mood==9: return "fort_raid"
	return ""

# Новый вход в мир: следующий трек выбирается заново.
func new_entry()->void:
	_pl_key=""
	_pl_track=-1

# Следующий трек из перемешанного списка: без повторов, пока не сыграют все.
func playlist(w)->int:
	var mood:=score(w)
	var key:=playlist_key(w,mood)
	if key=="": return mood
	var done:=false
	if _pl_track>=0 and _get_track(_pl_track)!=null: done=_pl_time>=_get_track(_pl_track).get_length()-XFADE
	if key!=_pl_key or _pl_track<0 or done:
		var last:=int(settings.get("last_track",-1))
		var bag:Array=_pl_bags.get(key,[])
		if bag.is_empty():
			bag=PLAYLISTS[key].duplicate()
			bag.shuffle()
		if bag.size()>1 and bag.back()==last: bag.push_front(bag.pop_back())
		_pl_track=bag.pop_back()
		_pl_bags[key]=bag
		_pl_key=key
		_pl_time=0.0
		settings.last_track=_pl_track
		_settings_dirty=true
	return _pl_track

# Случайная тема меню, не та же, что в прошлый раз. Звучит только одна дорожка.
func menu_music()->void:
	var bag:Array=[]
	for name in MENU_TRACKS:
		var i:=TRACKS.find(name)
		if i>=0 and i!=int(settings.get("menu_track",-1)): bag.append(i)
	var pick:int=bag.pick_random()
	settings.menu_track=pick
	_settings_dirty=true
	_in_menu=true
	_start_track(pick)

func game_music(idx:int)->void:
	if _in_menu:
		_in_menu=false
		_fade_out=1.0
	_start_track(idx)

func _start_track(idx:=0)->void:
	if idx != _requested and _get_track(idx) != null:
		_requested = idx


func _process(delta: float) -> void:
	if _settings_dirty and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		save_settings()
	if _requested < 0:
		return
	if _mus_track == _pl_track: _pl_time += delta
	_voice_gain = move_toward(_voice_gain, 0.18 if narrating else 1.0, delta * (5.0 if narrating else 1.8))
	var gain := float(settings.music) * 0.95 * _voice_gain
	var menu_switch := _in_menu or _fade_out > 0.0
	if menu_switch:
		if _music_old.playing: _music_old.stop()
		if _requested != _mus_track:
			# сначала старая тема стихает, потом новая нарастает из тишины
			if _mus_track >= 0 and _music.playing and _fade_out >= 0.0:
				if _fade_out == 0.0: _fade_out = 1.0
				_fade_out = maxf(0.0, _fade_out - delta / 0.8)
				_music.volume_db = linear_to_db(maxf(0.0001, gain * _fade_out * _mus_fade))
				if _fade_out > 0.0: return
			_fade_out = 0.0
			_mus_track = _requested
			_mus_fade = 0.0
			_music.stop()
			_music.stream = _get_track(_mus_track)
			_music.volume_db = -80.0
			_music.play()
		_fade_out = 0.0
		_mus_fade = move_toward(_mus_fade, 1.0, delta / 1.5)
		_music.volume_db = linear_to_db(maxf(0.0001, gain * _mus_fade))
		return
	# Новый трек нарастает, пока старый одновременно затихает. Начатый переход не обрывается.
	if _requested != _mus_track and (_mus_fade >= 1.0 or _mus_track < 0):
		var spare := _music_old
		_music_old = _music
		_music = spare
		_mus_track = _requested
		_mus_fade = 0.0
		_music.stop()
		_music.volume_db = -80.0
		_music.stream = _get_track(_mus_track)
		_music.play()
	_mus_fade = move_toward(_mus_fade, 1.0, delta / XFADE)
	_music.volume_db = linear_to_db(maxf(0.0001, gain * sin(_mus_fade * PI * 0.5)))
	_music_old.volume_db = linear_to_db(maxf(0.0001, gain * cos(_mus_fade * PI * 0.5)))
	if _mus_fade >= 1.0 and _music_old.playing:
		_music_old.stop()


# Общие кэши картинок лежат в static-переменных и сами при выходе не освобождаются.
# Остановить звук и отпустить потоки: иначе они остаются занятыми при выходе.
func silence() -> void:
	_requested = -1
	_mus_track = -1
	for p in [_music, _music_old] + _sfx_players + _fw_players:
		if is_instance_valid(p):
			p.stop()
			p.stream = null
	_mus_cache.clear()
	_sfx_cache.clear()


func _exit_tree() -> void:
	silence()
	for path in ["res://scripts/skins.gd", "res://scripts/items.gd", "res://scripts/farm_art.gd", "res://scripts/pen_art.gd", "res://scripts/enemy_art.gd", "res://scripts/water_layer.gd", "res://scripts/foliage.gd", "res://scripts/frontier.gd"]:
		load(path).release()
	_tex.clear()


func _refresh_item_icons() -> void:
	for name in ["i_pickaxe","i_axe","i_spear"]:
		if _tex.has(name): _tex[name].update(preload("res://scripts/items.gd").icon(name.substr(2),Vector2i(32,32)))


func tex(name: String) -> Texture2D:
	if name in ["b_clinic","b_glasshouse"]:
		name+="_%d"%texture_slot()
	if name in ["b_gate","b_gate_open"]:
		var gate_key:=name+str(art_slot())
		if not _tex.has(gate_key): _tex[gate_key]=preload("res://scripts/gate_art.gd").make(art_slot(),name=="b_gate_open")
		return _tex[gate_key]
	if _tex.has(name):
		return _tex[name]
	if name in ["i_pickaxe","i_axe","i_spear"]:
		# значок следует за уровнем графики: картинка обновляется на месте
		var item_icon:=ImageTexture.create_from_image(preload("res://scripts/items.gd").icon(name.substr(2),Vector2i(32,32)))
		_tex[name]=item_icon
		if not graphics_changed.is_connected(_refresh_item_icons): graphics_changed.connect(_refresh_item_icons)
		return item_icon
	if name in ["i_gold","i_copper","i_emerald"]:
		var icon:=AtlasTexture.new()
		icon.atlas=load("res://assets/kingdom.webp")
		var i:=3+["i_gold","i_copper","i_emerald"].find(name)
		icon.region=Rect2((i%4)*313,(i/4)*313,313,313)
		_tex[name]=icon
		return icon
	if name=="a_polar":
		# Shared animation sheet, remap the fur once and keep eyes, nose and outline.
		var img:=tex("a_bear").get_image()
		if img.is_compressed(): img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		var fur:={28:Color("647b91"),56:Color("adcadb"),88:Color("e5eff0"),122:Color("fffbea"),138:Color("c8cbd2")}
		for y in img.get_height():
			for x in img.get_width():
				var pixel:=img.get_pixel(x,y)
				if pixel.a>0 and fur.has(pixel.r8): img.set_pixel(x,y,fur[pixel.r8])
		_tex[name]=ImageTexture.create_from_image(img)
		return _tex[name]
	if name=="i_sword": return tex("i_spear")
	var t = load("res://assets/%s.png" % name)
	_tex[name] = t
	return t


func sfx(name: String, vol: float = 1.0, pitch: float = 0.0, ambient: bool = false) -> void:
	var now := Time.get_ticks_msec()
	var key := name
	if name in ["bow","arrowhit"] and now<volley_until: return
	if SFX_VARIANTS.has(name):
		var n := randi_range(1, int(SFX_VARIANTS[name]))
		if n > 1:
			name = "%s%d" % [name, n]
	var cooldown:=180 if key in ["bow","arrowhit"] else 90
	if _sfx_last.has(key) and now - int(_sfx_last[key]) < cooldown:
		return
	_sfx_last[key] = now
	if not _sfx_cache.has(name):
		_sfx_cache[name] = load("res://assets/s_%s.wav" % name)
	var st = _sfx_cache[name]
	var level := float(settings.amb) if ambient else float(settings.sfx)
	if st == null or level <= 0.001:
		return
	var chosen: AudioStreamPlayer = _sfx_players[0]
	for p in _sfx_players:
		if not p.playing:
			chosen = p
			break
	chosen.stream = st
	chosen.volume_db = linear_to_db(level * vol)
	chosen.pitch_scale = pitch * randf_range(0.97, 1.03) if pitch > 0.0 else randf_range(0.93, 1.07)
	chosen.play()


# салют играет на своих каналах, чтобы не обрывать голоса и не обрываться самому
func firework(name: String, vol: float = 1.0) -> void:
	var level := float(settings.sfx)
	if level <= 0.001:
		return
	if name=="s_volley": volley_until=Time.get_ticks_msec()+1100
	if name=="s_arrival": volley_until=Time.get_ticks_msec()+350
	if _fw_players.is_empty():
		for i in 8:
			var made := AudioStreamPlayer.new()
			add_child(made)
			_fw_players.append(made)
	var chosen: AudioStreamPlayer = _fw_players[0]
	for p in _fw_players:
		if not p.playing:
			chosen = p
			break
	_fw_players.erase(chosen)
	_fw_players.append(chosen)   # в начале очереди всегда самый давний
	if not _sfx_cache.has(name):
		_sfx_cache[name]=load("res://assets/%s.ogg"%name)
	chosen.stream=_sfx_cache[name]
	chosen.volume_db = linear_to_db(level * vol)
	chosen.pitch_scale = randf_range(0.96, 1.04) if name != "fw_show" else 1.0
	chosen.play()


signal graphics_changed
const PRESETS := ["Низкая", "Средняя", "Ультра"]
# Keep existing save values and the four independent motion/light levels.
const ART_LEVELS := [0,1,3]

func still_art()->bool:
	return int(settings.quality)==0 or int(settings.detail)==0

func texture_slot() -> int:
	return 2 if settings.detail==3 else mini(1,int(settings.detail))

# Наборы зданий: «Средняя» — прежние здания Ультра, «Ультра» — прежние рисованные здания Средней.
# Единственный источник цены постройки. Улучшения и ремонт считаются по старой базе.
func build_cost(t:String) -> Dictionary:
	var out := {}
	var base: Dictionary = BUILD[t].cost
	# Ратуша — исключение из половинных цен: постройка стоит полную базу.
	if t=="townhall": return base.duplicate()
	for k in base:
		out[k] = 0 if int(base[k])<=0 else maxi(1,ceili(int(base[k])/2.0))
	return out

func classic_rich() -> bool:
	return texture_slot()==1

# Уровень отделки ворот и троп, идёт вместе с наборами зданий.
func art_slot() -> int:
	return [0,2,1][texture_slot()]

func painted(kind:String) -> bool:
	return texture_slot()>=(2 if kind=="campfire" else 1) and kind in preload("res://scripts/facades.gd").TYPES
var next_difficulty := 1
const VICTORY_DAYS := [60,120,250]
const DIFFICULTIES := ["Лёгкая","Средняя","Очень трудная"]
# Столбец задаёт уровень готовой ратуши. Строка — сложность.
const WAVES := [[12,22,56],[15,27,68],[18,32,80]]
const FPS := [30, 45, 60, 80, 90, 120]
var _knob: ImageTexture
var _active_knob: ImageTexture
var _settings_dirty := false


const Ultra = preload("res://scripts/ultra.gd")
var ultra: Ultra


func apply_settings() -> void:
	if settings.detail >= 1:
		if ultra == null:
			ultra = Ultra.new()
	else:
		ultra = null
	settings.low_gfx = int(settings.light) == 0
	Engine.max_fps = FPS[int(settings.frames)]
	if DisplayServer.get_name()!="headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED if Engine.max_fps>60 else DisplayServer.VSYNC_ENABLED)
	graphics_changed.emit()


func choose_profile(index: int) -> void:
	settings.quality = 1 if index==2 else index
	for key in ["detail", "motion", "light"]:
		settings[key] = settings.quality if key=="detail" else index
	settings.frames = FPS.size()-1 if index==3 else 2
	apply_settings()


func load_settings() -> void:
	if not FileAccess.file_exists(SET_PATH):
		return
	var f := FileAccess.open(SET_PATH, FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	if d is Dictionary:
		settings.last_track = int(d.get("last_track",-1))
		settings.menu_track = int(d.get("menu_track",-1))
		var legacy := 0 if d.get("low_gfx",false) else 1
		for k in ["music","sfx","amb","pan","voice"]:
			settings[k] = clampf(float(d.get(k,settings[k])),0,1)
		for k in ["quality","detail","motion","light"]:
			settings[k] = clampi(int(d.get(k,legacy)),0,3)
		if settings.quality==2: settings.quality=1
		if settings.detail==2: settings.detail=1
		settings.frames = clampi(int(d.get("frames",2)),0,FPS.size()-1)
		if not d.has("fps_limit") and settings.frames>=3: settings.frames=mini(5,settings.frames+1)
		elif d.has("fps_limit") and FPS.has(int(d.fps_limit)): settings.frames=FPS.find(int(d.fps_limit))
		# прежняя «Низкая» ставила предел 30 кадров: один раз поднимаем до 60
		if not d.has("low60") and settings.quality==0 and settings.frames==0: settings.frames=2


func save_settings() -> void:
	_settings_dirty = false
	var f := FileAccess.open(SET_PATH, FileAccess.WRITE)
	if f != null:
		settings.fps_limit=FPS[int(settings.frames)]
		f.store_string(JSON.stringify(settings))


const FEATS := "user://achievements_v1.json"
var feats := {}
var feats_dirty := false

func load_feats(cache:Dictionary) -> void:
	if feats_dirty: return
	if FileAccess.file_exists(FEATS):
		var saved = JSON.parse_string(FileAccess.get_file_as_string(FEATS))
		if saved is Dictionary: feats = saved
		return
	# Older saves recorded only aggregate siege kills and giants. Count clones once.
	var worlds := {}
	for item in cache.values():
		if not item.get("endless",false): continue
		var key := str(item.get("seed",0))
		var best:Dictionary = worlds.get(key,{})
		for stat in ["kills","giants"]:
			best[stat] = maxi(int(best.get(stat,0)),int(item.get(stat,0)))
		worlds[key] = best
	feats = {"total":0,"giant":0}
	for best in worlds.values():
		feats.total += best.kills
		feats.giant += best.giants
	feats_dirty = true
	flush_feats()

func record_feat(key:String) -> void:
	feats[key] = int(feats.get(key,0))+1
	if key!="trees": feats.total = int(feats.get("total",0))+1
	feats_dirty = true

func flush_feats() -> void:
	if not feats_dirty: return
	if _write_atomic(FEATS,JSON.stringify(feats)): feats_dirty=false
	else: push_warning("Не удалось записать достижения")

var active_slot := 0
var next_story := false
var endless := false
var world_title := "Прежний мир"

func slot_path(i: int) -> String:
	return SAVE_PATH if i==0 else "user://world_%02d.json"%(i+1)

func free_slot() -> int:
	for i in 15:
		if not slot_exists(i): return i
	return -1

func _numbers(values: Array) -> bool:
	for value in values:
		if not (value is int or value is float) or not is_finite(float(value)): return false
	return true

func valid_world(d) -> bool:
	if not d is Dictionary: return false
	if not _numbers([d.get("map_w",120),d.get("map_h",120)]): return false
	var mw:=int(d.get("map_w",120))
	var mh:=int(d.get("map_h",120))
	if Vector2i(mw,mh) not in [Vector2i(120,120),Vector2i(225,128)]: return false
	for key in ["seed","time","spawn","tiles","tvar","rev","weather","weather_t","next_bid","next_vid","event_t","dead","stock","b","v","a","objs","craft"]:
		if not d.has(key): return false
	for k in ["tiles","tvar","rev"]:
		if not d[k] is String or Marshalls.base64_to_raw(d[k]).size()!=mw*mh: return false
	for k in ["spawn","b","v","a","objs","craft"]:
		if not d[k] is Array: return false
	if d.spawn.size()!=2 or d.v.is_empty() or not d.stock is Dictionary: return false
	if not _numbers(d.spawn) or d.spawn[0]<0 or d.spawn[0]>=mw or d.spawn[1]<0 or d.spawn[1]>=mh: return false
	if d.has("cam"):
		if not d.cam is Array or d.cam.size()!=3 or not _numbers(d.cam) or d.cam[2]<=0: return false
	if d.get("endless",false):
		if not d.get("fort") is Dictionary or not d.fort.has("gate"): return false
		if d.spawn[0]<18 or d.spawn[0]>=mw-18 or d.spawn[1]<18 or d.spawn[1]>=mh-18: return false
	for unit in d.v:
		if not unit is Dictionary or not PROF_NAME.has(unit.get("pr","")): return false
		for k in ["x","y","hp","id","n","hu","th","en","wa","age","sk","carry","home","hair","tools"]:
			if not unit.has(k): return false
	for beast in d.a:
		if not beast is Dictionary or not Animal.STATS.has(beast.get("k","")): return false
		for k in ["hp","x","y","hx","hy"]:
			if not beast.has(k): return false
		if beast.get("enemy","")!="":
			if not d.get("endless",false) or beast.enemy not in ["bow","pike","rider","giant"]: return false
	for b in d.b:
		if not b is Dictionary or (b.get("type","")!="market" and not BUILD.has(b.get("type",""))): return false
		if not _numbers([b.get("x"),b.get("y"),b.get("sx"),b.get("sy")]): return false
		if b.sx<=0 or b.sy<=0 or b.get("x",-1)<0 or b.get("y",-1)<0 or b.x+b.get("sx",mw+1)>mw or b.y+b.get("sy",mh+1)>mh: return false
	for o in d.objs:
		if not o is Array or o.size()<6 or not _numbers([o[0],o[1]]) or o[0]<0 or o[0]>=mw or o[1]<0 or o[1]>=mh: return false
	return true

var recovered_slot := -1
var restored_staging := {}
var manual_slot := -1
const COPIES := ["", ".1", ".2", ".3", ".manual"]

func slot_exists(i:int) -> bool:
	for suffix in COPIES:
		if FileAccess.file_exists(slot_path(i)+suffix): return true
	return not _orphan(i).is_empty()

# Only a complete, checksummed staging file can rescue an interrupted first save.
func _orphan(i:int)->Dictionary:
	var path:=slot_path(i)+".tmp"
	if not FileAccess.file_exists(path): return {}
	var raw:=FileAccess.get_file_as_string(path)
	var parsed:=JSON.new()
	if parsed.parse(raw)!=OK: return {}
	var packet=parsed.data
	if not packet is Dictionary or not packet.has("payload"): return {}
	return _decode_slot(i,raw)

func _decode_slot(i:int, raw:String) -> Dictionary:
	var parsed := JSON.new()
	if parsed.parse(raw)!=OK: return {}
	var d = parsed.data
	if d is Dictionary and d.has("payload"):
		if d.get("format")!=1 or d.get("slot")!=i or not d.payload is String: return {}
		var payload:String=d.payload
		if payload.sha256_text()!=d.get("checksum"): return {}
		if parsed.parse(payload)!=OK: return {}
		d=parsed.data
	return d if valid_world(d) else {}

func read_copy(i:int, suffix:String) -> Dictionary:
	var file:=slot_path(i)+suffix
	if not FileAccess.file_exists(file): return {}
	return _decode_slot(i,FileAccess.get_file_as_string(file))

func read_slot(i: int) -> Dictionary:
	recovered_slot=-1
	for suffix in COPIES:
		var d:=read_copy(i,suffix)
		if not d.is_empty():
			recovered_slot=i if suffix!="" else -1
			return d
	var staged:=_orphan(i)
	if not staged.is_empty():
		var path:=slot_path(i)
		# Do not let the next autosave truncate the only recoverable copy.
		if not _move_file(path+".tmp",path): return {}
		restored_staging[i]=true
		recovered_slot=i
	return staged

func write_snapshot(i:int, snapshot:Dictionary)->bool:
	# This dictionary belongs to the worker only.
	return write_slot(i,JSON.stringify(snapshot,"",true,true))

func write_slot(i: int, raw: String, manual:=false) -> bool:
	if i<0 or i>=15 or not valid_world(JSON.parse_string(raw)): return false
	var path:=slot_path(i)
	var packet:=JSON.stringify({"format":1,"slot":i,"payload":raw,"checksum":raw.sha256_text()})
	# Finish staging first. Running out of space must not evict the oldest backup.
	if not _stage_file(path,packet): return false
	if manual and not _stage_file(path+".manual",packet): return false
	if FileAccess.file_exists(path):
		var previous:=FileAccess.get_file_as_string(path)
		if not _decode_slot(i,previous).is_empty():
			if not _stage_file(path+".1",previous): return false
			# Compact valid generations only. A corrupt .1 must not displace a good .3.
			var valid:Array[String]=[]
			for suffix in [".1",".2",".3"]:
				if not read_copy(i,suffix).is_empty(): valid.append(path+suffix)
				if valid.size()==2: break
			for n in range(valid.size()-1,-1,-1):
				var destination:=path+"."+str(n+2)
				if valid[n]!=destination and not _move_file(valid[n],destination): return false
			if not _move_file(path+".1.tmp",path+".1"): return false
	if not _move_file(path+".tmp",path): return false
	return not manual or _move_file(path+".manual.tmp",path+".manual")

func _move_file(source:String,target:String)->bool:
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(source),ProjectSettings.globalize_path(target))==OK

func _stage_file(file:String,raw:String)->bool:
	var temp:=file+".tmp"
	var f:=FileAccess.open(temp,FileAccess.WRITE)
	if f==null: return false
	f.store_string(raw)
	f.flush()
	var ok:=f.get_error()==OK
	f.close()
	return ok and FileAccess.get_file_as_string(temp)==raw

func _write_atomic(file:String,raw:String) -> bool:
	return _stage_file(file,raw) and _move_file(file+".tmp",file)

func has_save() -> bool:
	for i in 15:
		if slot_exists(i): return true
	return false

func erase_slot(i:int) -> bool:
	restored_staging.erase(i)
	for suffix in [".3",".2",".1",".manual",""]:
		var file:=ProjectSettings.globalize_path(slot_path(i)+suffix)
		if FileAccess.file_exists(file+".tmp") and DirAccess.remove_absolute(file+".tmp")!=OK: return false
		if FileAccess.file_exists(file) and DirAccess.remove_absolute(file)!=OK: return false
	return true

func delete_save() -> void:
	erase_slot(active_slot)

# Блок настроек звука и графики (используется в меню и в игре)
func _gold_knob(active: bool) -> ImageTexture:
	var img := Image.create(30,30,false,Image.FORMAT_RGBA8)
	for y in 30:
		for x in 30:
			var d := Vector2(x-14.5,y-14.5).length()
			var color := Color.TRANSPARENT
			if d <= 14:
				color = Color("211a16")
			if d < 12:
				color = Color("ffedbb").lerp(Color("976124"), y/30.0)
			if d < 9:
				color = Color("714220") if active else Color("32251e")
			if absf(x-14.5) + absf(y-14.5) < 6:
				color = Color("fff3c5") if active else Color("e3b664")
			img.set_pixel(x,y,color)
	return ImageTexture.create_from_image(img)


func _settings_row(box: Control, key: String, caption: String, values: Array, reset: Callable) -> HSlider:
	var row := HBoxContainer.new()
	box.add_child(row)
	var label := Label.new()
	label.text = caption
	label.custom_minimum_size.x = 160
	label.add_theme_font_size_override("font_size",18)
	row.add_child(label)
	var slider := preload("res://scripts/settings_slider.gd").new()
	slider.name = key
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size = Vector2(175,42)
	slider.max_value = 1 if values.is_empty() else values.size()-1
	slider.step = 0.001 if values.is_empty() else 1.0
	slider.value = float(texture_slot() if key=="detail" else settings[key])
	slider.scrollable = false
	slider.add_theme_icon_override("grabber",_knob)
	slider.add_theme_icon_override("grabber_highlight",_active_knob)
	for style in ["slider","grabber_area","grabber_area_highlight"]:
		var bar := StyleBoxFlat.new()
		bar.set_content_margin_all(4)
		bar.set_corner_radius_all(4)
		bar.bg_color = Color("312b29") if style == "slider" else (Color("efc277") if style.ends_with("highlight") else Color("b4823e"))
		bar.border_color = Color("735537")
		bar.set_border_width_all(1)
		slider.add_theme_stylebox_override(style,bar)
	row.add_child(slider)
	var readout := Label.new()
	readout.custom_minimum_size.x = 106
	readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	readout.add_theme_color_override("font_color",Color("f0c57e"))
	readout.add_theme_font_size_override("font_size",17)
	row.add_child(readout)
	var display := func(v: float):
		readout.text = ("%d%%" % roundi(v*100)) if values.is_empty() else str(values[roundi(v)])
	var commit := func(v: float):
		var level:int = ART_LEVELS[roundi(v)] if key=="detail" else roundi(v)
		if int(settings[key]) != level:
			settings[key] = level
			reset.call()
			apply_settings()
			_settings_dirty = true
	display.call(slider.value)
	slider.profile_preview.connect(display)
	slider.value_changed.connect(func(v: float):
		display.call(v)
		if values.is_empty():
			settings[key] = v
			_settings_dirty = true
		elif not slider.tracking:
			slider.stop_glide()
			commit.call(v))
	slider.drag_ended.connect(func(_changed):
		if not values.is_empty():
			commit.call(slider.value)
			slider.settle(roundf(slider.value))
		save_settings())
	return slider


func build_settings_box(parent: Control) -> void:
	if _knob == null:
		_knob = _gold_knob(false)
		_active_knob = _gold_knob(true)
	var pages := TabContainer.new()
	pages.tab_alignment = TabBar.ALIGNMENT_CENTER
	pages.use_hidden_tabs_for_min_size = true
	pages.add_theme_font_size_override("font_size",18)
	parent.add_child(pages)
	var visual := VBoxContainer.new()
	visual.name = "Графика"
	pages.add_child(visual)
	var audio := VBoxContainer.new()
	audio.name = "Звук и камера"
	pages.add_child(audio)
	var profiles := HBoxContainer.new()
	visual.add_child(profiles)
	var group := ButtonGroup.new()
	var sliders := []
	var clear := func():
		for button in group.get_buttons():
			button.set_pressed_no_signal(false)
	var custom := false
	for key in ["detail","motion","light"]:
		custom = custom or settings[key] != settings.quality
	custom = custom or settings.frames != (FPS.size()-1 if settings.quality==3 else 2)
	for i in PRESETS.size():
		var button := Button.new()
		button.text = PRESETS[i]
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = not custom and ART_LEVELS[i] == settings.quality
		button.custom_minimum_size.y = 43
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size",17)
		button.add_theme_stylebox_override("pressed",_btn_style(Color("704c22"),Color("f9c879")))
		button.pressed.connect(func():
			choose_profile(ART_LEVELS[i])
			for r in sliders:
				r.sync_profile(float(texture_slot() if r.name=="detail" else settings[str(r.name)]))
			save_settings())
		profiles.add_child(button)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation",1)
	visual.add_child(box)
	sliders.append(_settings_row(box,"detail","Текстуры",["Низкие","Средние","Ультра"],clear))
	sliders.append(_settings_row(box,"light","Освещение",["Выкл.","Мягкое","Полное","Ультра"],clear))
	sliders.append(_settings_row(box,"motion","Анимации",["Минимум","Обычные","Плавные","Ультра"],clear))
	sliders.append(_settings_row(box,"frames","Частота кадров",["30 FPS","45 FPS","60 FPS","80 FPS","90 FPS","120 FPS"],clear))
	var tip := Label.new()
	tip.add_theme_color_override("font_color",Color("d8bd8d"))
	tip.add_theme_font_size_override("font_size",15)
	tip.text = "При нагреве телефона выберите низкую графику."
	visual.add_child(tip)
	_settings_row(audio,"pan","Ход камеры",[],clear)
	_settings_row(audio,"music","Музыка",[],clear)
	_settings_row(audio,"voice","Рассказчик",[],clear)
	_settings_row(audio,"sfx","Звуки",[],clear)
	_settings_row(audio,"amb","Окружение",[],clear)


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


func _variant(th: Theme, nm: String, bg: Color, border: Color) -> void:
	th.set_type_variation(nm, "Button")
	th.set_stylebox("normal", nm, _btn_style(bg, border))
	th.set_stylebox("hover", nm, _btn_style(bg.lightened(0.12), border.lightened(0.12)))
	th.set_stylebox("pressed", nm, _btn_style(bg.lightened(0.28), border.lightened(0.3)))
	th.set_stylebox("disabled", nm, _btn_style(Color(0.12, 0.11, 0.1), Color(0.25, 0.22, 0.18)))
	th.set_stylebox("focus", nm, StyleBoxEmpty.new())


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
	_variant(th, "BtnBuild", Color(0.15, 0.30, 0.14), Color(0.42, 0.75, 0.32))
	_variant(th, "BtnPeople", Color(0.13, 0.22, 0.38), Color(0.38, 0.58, 0.95))
	_variant(th, "BtnStock", Color(0.38, 0.25, 0.09), Color(0.95, 0.65, 0.25))
	_variant(th, "BtnMap", Color(0.09, 0.30, 0.31), Color(0.3, 0.78, 0.78))
	_variant(th, "BtnMenu", Color(0.23, 0.21, 0.26), Color(0.65, 0.6, 0.7))
	_variant(th, "BtnChat", Color(0.31, 0.14, 0.32), Color(0.78, 0.42, 0.8))
	_variant(th, "BtnClose", Color(0.48, 0.12, 0.12), Color(0.95, 0.38, 0.32))
	_variant(th, "BtnGo", Color(0.12, 0.34, 0.16), Color(0.4, 0.85, 0.4))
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
