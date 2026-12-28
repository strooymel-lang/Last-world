extends RefCounted
# Новый бесконечный мир: минимальный старт и постепенное развитие своими силами.

static func run(root) -> void:
	wildlife(root)
	var sun = preload("res://scripts/sun_layer.gd")
	root.check("Лучи только при ясном солнце и не на Низкой", sun.strength(12.0, "clear", 1) == 1.0 and sun.strength(12.0, "rain", 2) == 0.0 and sun.strength(23.0, "clear", 2) == 0.0 and sun.strength(12.0, "clear", 0) == 0.0)
	stalled(root)
	enemy_art(root)
	for endless in [false, true]:
		pens(root, endless)
	for sd in [341, 1207]:
		var w := World.new()
		root.add_child(w)
		w.new_world(sd, true)
		var f = w.stronghold
		var tag := " (мир %d)" % sd
		root.check("Старт без готовых построек" + tag, w.buildings.size() == 1 and w.villagers.size() == 6 and w.auto_build)
		root.check("Дорожки не проложены заранее" + tag, not f.paved(w.spawn_cell + Vector2i(7, 7)))
		var copy := World.new()
		root.add_child(copy)
		root.check("Растущий мир сохраняется и загружается" + tag, copy.load_dict(JSON.parse_string(JSON.stringify(w.to_dict()))) and copy.stronghold.data.growth and copy.buildings.size() == 1)
		copy.free()
		var start := Time.get_ticks_msec()
		for i in 18000:   # полчаса игры шагами по 0,1 с
			w._sim(0.1)
			if i % 3000 == 2999:
				var made := {}
				for b in w.buildings.values():
					if b.done: made[b.type] = int(made.get(b.type, 0)) + 1
				print("GROWTH %d t=%d жит=%d еда=%d дер=%d кам=%d жел=%d волна=%d %s" % [sd, (i + 1) / 10, w.villagers.size(), w.food_total(), w.get_stock("wood"), w.get_stock("stone"), w.get_stock("iron"), w.raid_wave, str(made)])
			if w.villagers.is_empty(): break
		print("GROWTH %d расчёт %d мс" % [sd, Time.get_ticks_msec() - start])
		# пожар от молнии или звери могут разрушить постройку: она стоит в очереди на восстановление
		var have := func(kind: String) -> int: return f.total(kind) + f.data.get("gaps", []).filter(func(g): return g[0] == kind).size()
		print("GROWTH %d разрушено: %s" % [sd, str(f.data.get("gaps", []))])
		root.check("Поселение выросло своими силами" + tag, have.call("house") >= 4 and have.call("farm") >= 2 and have.call("storage") >= 1)
		root.check("Жители живы и их стало больше" + tag, w.villagers.size() > 6)
		w.free()

static func stalled(root) -> void:
	var w := World.new()
	root.add_child(w)
	w.new_world(341, true)
	w.raid_cd = 100000.0
	var f = w.stronghold
	var sites := []
	for y in range(-10, 11):
		for x in range(-10, 11):
			var c: Vector2i = w.spawn_cell + Vector2i(x, y)
			if sites.size() < 2 and w.can_place("house", c) and sites.all(func(s): return Vector2i(s.x, s.y).distance_to(c) > 5):
				sites.append(w.place_building("house", c, true))
	root.check("Две стройки для проверки", sites.size() == 2)
	var closed = sites[0]
	for c in w.access_cells(closed): w._set_blocked(c, true)
	var v = w.villagers[0]
	v.prof = "builder"
	v.pos = w.center_of(Vector2i(closed.x, closed.y + closed.sy + 1))
	root.check("Недоступная стройка не держит строителя", v._job_build() and int(v.gdata.bid) == sites[1].id)
	for i in 40: w.watch_sites(5.0)
	root.check("Зависшая стройка распознана", w.is_stalled(closed))
	w.finish_building(sites[1])
	w.stock = {"wood": 400, "stone": 300, "iron": 60, "plank": 60}
	var before := w.buildings.size()
	f.grow()
	root.check("Зависшая стройка не останавливает развитие", w.buildings.size() > before)
	closed.prog = 0.5
	w.watch_sites(5.0)
	root.check("Ожившая стройка снова в обычной очереди", not w.is_stalled(closed))
	w.free()

static func wildlife(root) -> void:
	var w := World.new()
	root.add_child(w)
	w.new_world(341, false)
	var have := {}
	for a in w.animals: have[a.kind] = int(have.get(a.kind, 0)) + 1
	print("GROWTH звери: %s" % str(have))
	root.check("Наземных зверей примерно вчетверо больше", int(have.get("deer", 0)) >= 80 and int(have.get("wolf", 0)) >= 36 and int(have.get("sheep", 0)) >= 44)
	root.check("24 птицы, морские без изменений", have.get("bird",0)==24 and have.get("fish",0)==22 and have.get("dolphin",0)==4 and have.get("shark",0)==5)
	var bird=w.animals.filter(func(a):return a.kind=="bird")[0]
	var tree=w.objs.filter(func(o):return o!=null and o.t=="tree")[0]
	var old:Vector2=bird.pos
	bird.pos=w.center_of(Vector2i(tree.x,tree.y))
	bird.perch=2.5
	var state=w.rng.state
	w.province.behave(bird,0.5)
	root.check("На ветке без лишнего поиска пути",bird.perch==2.0 and w.rng.state==state)
	bird.pos=w.center_of(w.spawn_cell)
	w.province.behave(bird,0.1)
	root.check("Нет ветки — птица взлетает",bird.perch==0.0)
	bird.pos=old
	# восполнение после гибели: постепенно и не выше лимита
	for a in w.animals:
		if a.kind == "deer": a.alive = false
	w.animals = w.animals.filter(func(a): return a.alive)
	w._respawn_animals()
	var deer := w.animals.filter(func(a): return a.kind == "deer").size()
	root.check("Восполнение постепенное", deer >= 1 and deer <= 3)
	var near := w.animals_near(w.animals[0].pos, 100.0)
	root.check("Индекс зверей находит соседей", near.has(w.animals[0]) and near.size() < w.animals.size())
	w.free()

static func pens(root, endless: bool) -> void:
	var tag := " (%s)" % ("бесконечный" if endless else "стандарт")
	var w := World.new()
	root.add_child(w)
	w.new_world(515, endless)
	w.animals = []
	for y in range(-10, 11):
		for x in range(-10, 11):
			var c: Vector2i = w.spawn_cell + Vector2i(x, y)
			var i := c.y * World.W + c.x
			w.revealed[i] = 1
			w.objs[i] = null
			w.solid[i] = 0
			w.tiles[i] = G.T_GRASS
	var pen = w.place_building("pen", w.spawn_cell + Vector2i(3, 2), true)
	pen.done = true
	pen.prog = 1.0
	w.villagers = []
	var herder = w.add_villager(w.spawn_cell + Vector2i(0, 1), "gatherer")
	w.spawn_animal("sheep", w.center_of(w.spawn_cell + Vector2i(-6, 1)))
	var sheep = w.animals[-1]
	for i in 900:
		herder.hunger = 100.0
		herder.thirst = 100.0
		herder.energy = 100.0
		herder.warmth = 100.0
		w.time_s = G.DAY_LEN / 3.0
		w.raid_cd = 100000.0
		w._sim(0.1)
		if sheep.pen > 0: break
	root.check("Пастух приводит овцу в загон" + tag, sheep.pen == pen.id and w.pen_load(pen.id) == 1)
	for i in 100: w._sim(0.1)
	var room := Rect2(pen.x * 32, pen.y * 32, pen.sx * 32, pen.sy * 32)
	root.check("Скот не выходит из загона" + tag, sheep.alive and room.has_point(sheep.pos))
	w.spawn_animal("wolf", sheep.pos + Vector2(60, 0))
	root.check("Хищник не выбирает добычу в загоне" + tag, w.animals[-1]._find_prey(["sheep"], 400.0) != sheep)
	var copy := World.new()
	root.add_child(copy)
	var loaded: bool = copy.load_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	root.check("Загон и скот сохраняются" + tag, loaded and copy.animals.any(func(a): return a.pen == pen.id))
	copy.free()
	w.demolish(pen)
	for i in 3: w._sim(0.1)
	root.check("Без загона овца снова вольная" + tag, sheep.pen == 0)
	w.free()

static func enemy_art(root) -> void:
	var Art := preload("res://scripts/enemy_art.gd")
	var old: int = G.settings.detail
	var widths: Array = []
	for level in [0, 1, 3]:
		G.settings.detail = level
		widths.append(Art.sheet().get_width())
	G.settings.detail = old
	root.check("Свои листы противников на трёх уровнях", widths == [528, 1056, 1584])
	root.check("Все противники есть в листе", ["bow", "pike", "rider", "giant", "elf", "dwarf", "bandit"].all(func(k): return Art.has(k)))
