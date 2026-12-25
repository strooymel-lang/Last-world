extends RefCounted
# День 6, дополнения V3–V5: ратуша, шахта, цели, списки миров, справочник.

const Handbook := preload("res://scripts/handbook.gd")

static func run(root) -> void:
	hall(root)
	for endless in [false, true]:
		mine(root, endless)
		targets(root, endless)
	lists(root)
	handbook(root)
	links(root)

static func _make(root, endless: bool) -> World:
	var w := World.new()
	root.add_child(w)
	w.new_world(909, endless, true)
	return w

static func hall(root) -> void:
	root.check("Постройка ратуши вдвое дороже прежней", G.build_cost("townhall") == {"wood": 180, "stone": 120, "iron": 12})
	root.check("Уровни ратуши подорожали", G.HALL_UP[2].cost == {"wood": 160, "stone": 100, "plank": 40} and G.HALL_UP[3].cost == {"wood": 225, "stone": 150, "iron": 23, "plank": 60})
	root.check("Остальные здания не подорожали", G.build_cost("house") == {"wood": 30, "stone": 9})

static func mine(root, endless: bool) -> void:
	var tag := " (%s)" % ("бесконечный" if endless else "стандарт")
	var w := _make(root, endless)
	var cell: Vector2i = w.spawn_cell + Vector2i(3, -3)
	for dy in range(-1, 3):
		for dx in range(-1, 3):
			var i: int = (cell.y + dy) * World.W + cell.x + dx
			w.tiles[i] = G.T_STONE
			w.objs[i] = null
			w.solid[i] = 0
			w.bgrid[i] = 0
	var b: Dictionary = w.place_building("mine", cell, true)
	b.done = true
	var v = w.villagers[0]
	v.interrupt()
	v.prof = "miner"
	v.tools = {}
	v.carry = {}
	v.claim_b = b.id
	b.users = 1
	v.pos = w.center_of(w.entrance(b))
	v.goal = "mine"
	v.gdata = {"bid": b.id, "res": "stone"}
	v._arrive()
	root.check("Шахтёр заходит внутрь" + tag, v.inside and v.work_kind == "mine")
	v.timer = 3.5
	var saved: Dictionary = JSON.parse_string(JSON.stringify(w.to_dict()))
	var w2 := World.new()
	root.add_child(w2)
	w2.load_dict(saved)
	var v2 = w2.villagers[0]
	var b2: Dictionary = w2.buildings[b.id]
	root.check("Смена в шахте переживает загрузку" + tag, v2.inside and v2.work_kind == "mine" and absf(v2.timer - 3.5) < 0.01 and int(b2.users) == 1, "t=%s users=%s" % [v2.timer, b2.users])
	v2._work(4.0)
	root.check("Выход и одна порция добычи" + tag, not v2.inside and int(v2.carry.get("stone", 0)) == 2 and int(b2.users) == 0 and w2.walkable_px(v2.pos), str(v2.carry))
	w.demolish(b, true)
	root.check("Разрушение шахты возвращает шахтёра" + tag, not v.inside and w.walkable_px(v.pos) and v.carry.is_empty())
	w.free()
	w2.free()

static func targets(root, endless: bool) -> void:
	var w := _make(root, endless)
	var people: Array = w.villagers.slice(0, 3)
	for i in w.villagers.size():
		var v = w.villagers[i]
		v.post = 0
		v.inside = i >= 3
	for i in 3:
		people[i].pos = w.center_of(w.spawn_cell) + Vector2(100, i * 20)
	var foes: Array = []
	for i in 3:
		var a = w.spawn_animal("elf", w.center_of(w.spawn_cell))
		a.raider = true
		foes.append(a)
	var picked := {}
	for a in foes: picked[w.victim(a, INF).id] = true
	root.check("Враги делят цели между жителями (%s)" % endless, picked.size() == 3, str(picked.size()))
	var guards: Dictionary = {}
	for v in people:
		var foe = w.spread_foe(v, false)
		v.state = "hunt"
		v.hunt_target = foe
		guards[foe] = true
	root.check("Стража делит врагов (%s)" % endless, guards.size() == 3, str(guards.size()))
	w.free()

static func lists(root) -> void:
	var a = preload("res://scripts/archives.gd").new()
	root.add_child(a)
	a.filter = "standard"
	var ok: bool = a.shown({"endless": false}) and a.shown({"title": "старый"}) and not a.shown({"endless": true})
	a.filter = "endless"
	ok = ok and a.shown({"endless": true}) and not a.shown({"endless": false})
	root.check("Миры выживания и бесконечные в разных списках", ok)
	a.free()

static func handbook(root) -> void:
	for endless in [false, true]:
		var w := _make(root, endless)
		var game := {"world": w}
		var full := true
		for section in Handbook.SECTIONS.size():
			var cards: Array = Handbook.cards(game, section)
			full = full and not cards.is_empty()
			for c in cards:
				full = full and str(c.name) != "" and str(c.about) != "" and G.tex(str(c.icon)) != null
		root.check("Справочник: все разделы заполнены (%s)" % endless, full)
		w.free()


# Звери и жители с взаимными ссылками обязаны освобождаться вместе с миром и после смерти.
static func links(root) -> void:
	var w := _make(root, false)
	var refs := _pair(w)
	w.animals[-1].alive = false
	w.animals[-2].alive = false
	w._sim(0.05)
	w.villagers[0].hunt_target = null
	root.check("Погибшие звери освобождаются, несмотря на взаимные ссылки", refs[0].get_ref() == null and refs[1].get_ref() == null)
	refs.append_array(_pair(w))
	var water: Node2D = w.water
	water.set_far(true)
	var cheap: bool = water.blocks[0].material == water.far_mat and water.open_blocks[0].material == water.open_far_mat
	water.set_far(false)
	root.check("Вода переключает дешёвый материал на дальней камере и обратно", cheap and water.blocks[0].material == water.mat)
	w.free()
	root.check("Замена мира освобождает всех зверей и жителей", refs.all(func(r): return r.get_ref() == null))

# отдельная функция: локальные переменные не должны удерживать зверей
static func _pair(w: World) -> Array:
	var at := w.center_of(w.spawn_cell + Vector2i(5, 5))
	w.spawn_animal("wolf", at)
	w.spawn_animal("deer", at)
	var a = w.animals[-2]
	var b = w.animals[-1]
	a.prey_ref = b
	b.threat = a
	b.panic_source = a
	var v = w.villagers[0]
	v.hunt_target = a
	a.foe = v
	return [weakref(a), weakref(b), weakref(v)]
