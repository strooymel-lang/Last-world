extends Node
# Снимки экрана настоящей игры для визуальной проверки (запуск на сервере сборки под xvfb).

var gs: Node
var w: World
var base: Vector2i

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/shots"))
	_run()

func _wait(n: int) -> void:
	for i in n: await get_tree().process_frame

func _shot(name: String) -> void:
	await _wait(12)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://build/shots/%s.png" % name))
	print("SHOT ", name)

func _stage() -> void:
	# ровная поляна с образцами всего нового
	base = w.spawn_cell + Vector2i(-8, -4)
	for b in w.buildings.values():
		var r := Rect2i(b.x, b.y, b.sx, b.sy)
		if r.intersects(Rect2i(base - Vector2i(1, 1), Vector2i(19, 11))): w.demolish(b)
	for y in range(-1, 11):
		for x in range(-1, 18):
			var c := base + Vector2i(x, y)
			var i := c.y * World.W + c.x
			w.remove_obj(c)
			w.tiles[i] = G.T_DARK if x > 13 else G.T_GRASS
			w.revealed[i] = 1
	w.stumps.clear()
	w.animals.clear()
	for k in w.stock: w.stock[k] = 500
	w.stock.wood = 500
	w.stock.stone = 500
	w.stock.iron = 200
	w.place_building("campfire", base + Vector2i(1, 1), true)
	w.place_building("house", base + Vector2i(3, 0), true)
	var farm = w.place_building("farm", base + Vector2i(7, 1), true)
	farm.stage = 1
	farm.grow = 30.0
	farm = w.place_building("farm", base + Vector2i(11, 1), true)
	farm.stage = 2
	var row := ["bush", "bush", "rock", "iron", "coal", "gold", "copper", "emerald", "crystal"]
	for i in row.size():
		w._put(base.x + 1 + i * 2 - (1 if i > 0 else 0), base.y + 4, row[i], i % 6)
	w.obj_at(base + Vector2i(2, 4)).amt = 0
	for i in 3: w._put(base.x + 2 + i * 3, base.y + 7, "apple", i)
	w._put(base.x + 11, base.y + 7, "tree", 0)
	while w.villagers.size() > 4: w.villagers.pop_back()
	for i in w.villagers.size():
		var v = w.villagers[i]
		v.pos = w.center_of(base + Vector2i(11 + i, 6))
		v.render_prev = v.pos
		v.state = "idle"
		v.act = ""
	var bandit = w.spawn_animal("bandit", w.center_of(base + Vector2i(14, 7)))
	bandit.render_prev = bandit.pos
	for b in w.buildings.values():
		b.done = true
		b.prog = b.time
		b.fuel = 100.0
		b.up = 0.0
		b.upg = 0.0

func _run() -> void:
	await _wait(2)
	var scene: PackedScene = load("res://scenes/game.tscn")
	gs = scene.instantiate()
	add_child(gs)
	await _wait(5)
	w = gs.world
	w.frozen = true
	_stage()
	gs.layer.visible = false
	for quality in [[0, "low"], [1, "medium"], [3, "ultra"]]:
		G.choose_profile(quality[0])
		for season in [[3.5, "summer"], [6.5, "autumn"], [9.5, "winter"], [9.95, "night"]]:
			w.time_s = G.DAY_LEN * float(season[0])
			w.weather = "clear"
			w.snow_cover = 0.85 if w.season() == 3 else 0.0
			w._season_apples()
			w.memorials.clear()
			var ghost = w.villagers[3]
			w.memorials.append({"p": w.center_of(base + Vector2i(15, 6)), "t": 8.0, "v": ghost})
			gs.cam.zoom = Vector2(2.1, 2.1)
			gs.cam.position = w.center_of(base + Vector2i(8, 4)) + Vector2(0, -8)
			w._clear_chunks()
			await _shot("%s_%s" % [quality[1], season[1]])
		w.time_s = G.DAY_LEN * 3.5
		w.snow_cover = 0.0
		gs.cam.zoom = Vector2(0.6, 0.6)
		w._clear_chunks()
		await _wait(30)
		await _shot("%s_far" % quality[1])
		# лучи живут в слое интерфейса: для этого снимка слой включаем
		if quality[0] > 0:
			gs.layer.visible = true
			w.weather = "clear"
			var hour_at := 0.0
			for step in 200:
				w.time_s = G.DAY_LEN * (3.0 + step / 200.0)
				if absf(w.hour() - 12.0) < 0.2:
					hour_at = w.time_s
					break
			w.time_s = hour_at
			await _wait(90)
			print("RAYS hour ", w.hour(), " weather ", w.weather)
			await _shot("%s_rays" % quality[1])
			gs.layer.visible = false
	for quality in [[0, "low"], [1, "medium"], [3, "ultra"]]:
		G.choose_profile(quality[0])
		await _zoo(quality[1])
	for quality in [[0, "low"], [1, "medium"], [3, "ultra"]]:
		G.choose_profile(quality[0])
		await _sea(quality[1])
	for quality in [[0, "low"], [1, "medium"], [3, "ultra"]]:
		G.choose_profile(quality[0])
		await _work(quality[1])
	for quality in [[0, "low"], [1, "medium"], [3, "ultra"]]:
		G.choose_profile(quality[0])
		await _fields(quality[1])
	for quality in [[0, "low"], [1, "medium"], [3, "ultra"]]:
		G.choose_profile(quality[0])
		await _enemies(quality[1])
	gs.layer.visible = true
	gs._banner(gs.NIGHT_WARNING, "night")
	gs.cam.zoom = Vector2(2.3, 2.3)
	await _wait(30)
	await _shot("hud_warning")
	gs.queue_free()   # сначала игра: иначе она снова включит музыку и звуки природы
	await get_tree().process_frame
	await get_tree().process_frame
	G.silence()
	await get_tree().create_timer(0.5).timeout
	get_tree().quit()

# Стены всех уровней, ворота, звери, море, птицы, шкалы, повреждения и молния на одной поляне.
func _zoo(tag: String) -> void:
	var at := w.spawn_cell + Vector2i(-9, -5)
	for b in w.buildings.values():
		if Rect2i(b.x, b.y, b.sx, b.sy).intersects(Rect2i(at - Vector2i(1, 1), Vector2i(21, 14))): w.demolish(b)
	for y in range(-1, 13):
		for x in range(-1, 20):
			var c := at + Vector2i(x, y)
			var i := c.y * World.W + c.x
			w.remove_obj(c)
			w.tiles[i] = G.T_GRASS
			w.revealed[i] = 1
	w.animals.clear()
	w.memorials.clear()
	w.villagers.clear()
	for k in w.stock: w.stock[k] = 500
	for level in 3:
		for dx in 5:
			var wall = w.place_building("wall", at + Vector2i(level * 6 + dx, 0), true)
			if wall != null: wall.lvl = level + 1
		for dy in [1, 2]:
			var side = w.place_building("wall", at + Vector2i(level * 6, dy), true)
			if side != null: side.lvl = level + 1
		var gate = w.place_building("gate", at + Vector2i(level * 6 + 2, 2), true)
		if gate != null: gate.lvl = level + 1
	var house = w.place_building("house", at + Vector2i(15, 3), true)
	for b in w.buildings.values():
		b.done = true
		b.prog = b.time
		b.fuel = 100.0
	if house != null: house.wounds = 90.0
	var kinds := ["bear", "polar", "boar", "deer", "fox", "rabbit", "ram", "sheep", "wolf"]
	for i in kinds.size():
		var a = w.spawn_animal(kinds[i], w.center_of(at + Vector2i(1 + i * 2, 5)))
		a.render_prev = a.pos
		if i % 3 == 0: a.hp *= 0.55
		if i % 3 == 0: a.raider = true
	for y in range(7, 11):
		for x in range(0, 10):
			w.tiles[(at.y + y) * World.W + at.x + x] = G.T_DEEP
	for i in 3:
		var kind: String = ["fish", "dolphin", "shark"][i]
		var a = w.spawn_animal(kind, w.center_of(at + Vector2i(1 + i * 3, 9)))
		a.render_prev = a.pos
	var bird = w.spawn_animal("bird", w.center_of(at + Vector2i(11, 9)))
	bird.render_prev = bird.pos
	var field := w.center_of(at + Vector2i(13, 8))
	w.province.data.crows = [{"field": -1, "x": field.x, "y": field.y, "time": 0.4, "phase": "peck"},
		{"field": -1, "x": field.x + 26, "y": field.y + 10, "time": 0.2, "phase": "land"}]
	w.horse_pos = w.center_of(at + Vector2i(16, 9))
	w.horse_rest = 0.0
	var v = w.add_villager(at + Vector2i(18, 7), "builder")
	v.hp *= 0.5
	v.render_prev = v.pos
	w.selected = {"kind": "villager", "ref": v}
	w.time_s = G.DAY_LEN * 3.5
	w.snow_cover = 0.0
	w.province.impact = w.center_of(at + Vector2i(19, 11))
	gs.cam.zoom = Vector2(1.9, 1.9)
	gs.cam.position = w.center_of(at + Vector2i(9, 5))
	w._clear_chunks()
	await _wait(20)
	w.province.lightning = 5.0
	await _shot("%s_zoo" % tag)
	w.province.lightning = 0.0
	# дальний вид с туманом и облаками
	for y in range(-30, 31):
		for x in range(-30, 31):
			var c := w.spawn_cell + Vector2i(x, y)
			if w.in_map(c): w.revealed[c.y * World.W + c.x] = 1 if x < 4 else 0
	w.terrain_revision += 1
	w.terrain_key.clear()
	gs.cam.zoom = Vector2(0.55, 0.55)
	gs.cam.position = w.center_of(w.spawn_cell)
	w._clear_chunks()
	gs.layer.visible = true
	gs.root.modulate.a = 1.0
	await _wait(90)
	await _shot("%s_fog" % tag)
	gs.layer.visible = false

# Настоящий берег из карты: днём, в дождь, зимой и ночью.
func _sea(tag: String) -> void:
	w.animals.clear()
	w.villagers.clear()
	w.memorials.clear()
	w.province.data.crows = []
	for i in World.W * World.H: w.revealed[i] = 1
	w.terrain_revision += 1
	w.terrain_key.clear()
	if w.water != null: w.water.reset()
	var best := Vector2i(20, 20)
	var score := 1e9
	for y in range(12, World.H - 12, 3):
		for x in range(12, World.W - 12, 3):
			var wet := 0
			var deep := 0
			for dy in range(-5, 6):
				for dx in range(-9, 10):
					var t: int = w.tiles[(y + dy) * World.W + x + dx]
					if t <= G.T_SHALLOW: wet += 1
					if t == G.T_DEEP: deep += 1
			var value := absf(wet - 100) + absf(deep - 45) * 0.6
			if value < score:
				score = value
				best = Vector2i(x, y)
	gs.cam.position = w.center_of(best)
	for view in [["coast_zoom_out", 3.5, "rain", 0.0, 0.5], ["shore_close", 3.5, "clear", 0.0, 3.6], ["sea", 3.5, "clear", 0.0, 2.0], ["sea_rain", 3.5, "rain", 0.0, 2.0], ["sea_winter", 9.5, "clear", 0.85, 2.0], ["sea_night", 9.95, "clear", 0.0, 2.0], ["sea_far", 3.5, "clear", 0.0, 0.7]]:
		w.time_s = G.DAY_LEN * float(view[1])
		w.weather = view[2]
		w.snow_cover = view[3]
		gs.cam.zoom = Vector2.ONE * float(view[4])
		w._clear_chunks()
		await _wait(30)
		await _shot("%s_%s" % [tag, view[0]])

# Рабочие позы: три момента удара для топора, кирки и молотка, плюс предметы в полёте.
func _work(tag: String) -> void:
	var at := w.spawn_cell + Vector2i(-6, -3)
	for b in w.buildings.values():
		if Rect2i(b.x, b.y, b.sx, b.sy).intersects(Rect2i(at - Vector2i(1, 1), Vector2i(15, 9))): w.demolish(b)
	for y in range(-1, 8):
		for x in range(-1, 14):
			var c := at + Vector2i(x, y)
			var i := c.y * World.W + c.x
			w.remove_obj(c)
			w.tiles[i] = G.T_GRASS
			w.revealed[i] = 1
	w.animals.clear()
	w.villagers.clear()
	w.memorials.clear()
	w.selected = {}
	for row in 3:
		for k in 3:
			var cell := at + Vector2i(1 + k * 4, 1 + row * 2)
			var v = w.add_villager(cell, ["miner", "miner", "builder"][row])
			v.id = 100
			v.state = "work"
			v.frame = [0.0, 0.45, 0.62][k] * 6.0 - 2.0 * 0.13 * 6.0 + 6.0
			v.dir = 3
			if row < 2:
				w._put(cell.x + 1, cell.y, "tree" if row == 0 else "rock", 0)
				w.obj_at(cell + Vector2i(1, 0)).amt = 5
				v.work_kind = "gather"
				v.gdata = {"cell": cell + Vector2i(1, 0)}
				v.pos = w.center_of(cell + Vector2i(1, 0)) + v._rock_offset(Vector2i(-1, 0))
			else:
				var wall = w.place_building("wall", cell + Vector2i(1, 0), true)
				wall.done = false
				v.work_kind = "build"
				v.gdata = {"bid": wall.id}
				v.pos = w.center_of(cell) + Vector2(10, 8)
			v.render_prev = v.pos
	w.time_s = G.DAY_LEN * 3.5
	w.weather = "clear"
	w.snow_cover = 0.0
	gs.cam.zoom = Vector2(3.4, 3.4)
	gs.cam.position = w.center_of(at + Vector2i(6, 3))
	w.terrain_revision += 1
	w.terrain_key.clear()
	w._clear_chunks()
	await _wait(20)
	await _shot("%s_work" % tag)

# Поля на всех этапах роста летом и зимой.
func _fields(tag: String) -> void:
	var at := w.spawn_cell + Vector2i(-7, -3)
	for b in w.buildings.values():
		if Rect2i(b.x, b.y, b.sx, b.sy).intersects(Rect2i(at - Vector2i(1, 1), Vector2i(17, 9))): w.demolish(b)
	for y in range(-1, 8):
		for x in range(-1, 16):
			var c := at + Vector2i(x, y)
			var i := c.y * World.W + c.x
			w.remove_obj(c)
			w.tiles[i] = G.T_GRASS
			w.revealed[i] = 1
	w.villagers.clear()
	w.animals.clear()
	var states := [[0, 0.0], [1, 3.0], [1, 12.0], [1, 28.0], [1, 44.0], [2, 60.0], [0, 0.0]]
	for i in states.size():
		var farm = w.place_building("farm", at + Vector2i((i % 4) * 4, (i / 4) * 3), true)
		farm.done = true
		farm.stage = states[i][0]
		farm.grow = states[i][1]
		if i == 6: farm.hay = true
	gs.cam.zoom = Vector2(2.4, 2.4)
	gs.cam.position = w.center_of(at + Vector2i(7, 2))
	w.terrain_revision += 1
	w.terrain_key.clear()
	for view in [["fields", 3.5, 0.0], ["fields_winter", 9.5, 0.85]]:
		w.time_s = G.DAY_LEN * float(view[1])
		w.snow_cover = view[2]
		w._clear_chunks()
		await _wait(20)
		await _shot("%s_%s" % [tag, view[0]])


# Все противники на поляне и загон со скотом.
func _enemies(tag: String) -> void:
	var at := w.spawn_cell + Vector2i(-8, -4)
	for b in w.buildings.values().duplicate():
		if Rect2i(b.x, b.y, b.sx, b.sy).intersects(Rect2i(at - Vector2i(1, 1), Vector2i(19, 11))): w.demolish(b)
	for y in range(-1, 10):
		for x in range(-1, 18):
			var c := at + Vector2i(x, y)
			var i := c.y * World.W + c.x
			w.remove_obj(c)
			w.tiles[i] = G.T_GRASS
			w.revealed[i] = 1
	w.animals.clear()
	w.villagers.clear()
	var had: bool = w.stronghold != null
	if not had: w.stronghold = preload("res://scripts/stronghold.gd").new(w)
	var x := 1
	for kind in ["bow", "pike", "rider", "giant", "elf", "dwarf", "bandit"]:
		for pose in 2:
			var a = w.spawn_animal("wolf" if kind in ["bow", "pike", "rider", "giant"] else kind, w.center_of(at + Vector2i(x + pose * 7, 1 + (x % 2) * 2)))
			if kind in ["bow", "pike", "rider", "giant"]:
				a.enemy = kind
				a.raider = true
			a.render_prev = a.pos
			a.attack_pose = 0.18 if pose == 1 else 0.0
		x += 1
	var pen = w.place_building("pen", at + Vector2i(1, 5), true)
	if pen != null:
		pen.done = true
		for i in 4:
			var s = w.spawn_animal("sheep" if i % 2 else "ram", w.center_of(at + Vector2i(2 + i % 3, 6 + i % 2)))
			s.pen = pen.id
			s.render_prev = s.pos
	gs.cam.zoom = Vector2(2.3, 2.3)
	gs.cam.position = w.center_of(at + Vector2i(8, 4))
	w.time_s = G.DAY_LEN * 3.5
	w._clear_chunks()
	await _wait(20)
	await _shot("%s_enemies" % tag)
	if not had: w.stronghold = null
