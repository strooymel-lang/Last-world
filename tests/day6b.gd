extends RefCounted
# Дополнение к «Дню 6»: текстуры трёх уровней, облака, молнии, прочность, ремонт, шкалы.

const Skins := preload("res://scripts/skins.gd")

static func run(root) -> void:
	var saved: Dictionary = G.settings.duplicate()
	art(root)
	for endless in [false, true]:
		storm(root, endless)
		repair(root, endless)
	clouds(root)
	for endless in [false, true]: choice(root, endless)
	G.settings = saved
	G.apply_settings()

static func _filled(img: Image, r: Rect2) -> bool:
	return img.get_region(Rect2i(r)).get_used_rect().size.x > 2

static func art(root) -> void:
	var sizes := []
	for quality in [0, 1, 3]:
		G.choose_profile(quality)
		var fauna: Image = Skins.atlas("fauna").get_image()
		var walls: Image = Skins.atlas("walls").get_image()
		sizes.append(fauna.get_width())
		var ok := true
		for kind in Skins.Table.ROWS:
			for f in int(Skins.Table.ROWS[kind][3]):
				ok = ok and _filled(fauna, Skins.src(kind, f, Skins.Table.PAD))
		root.check("Атлас зверей: все виды и кадры, набор %d" % quality, ok)
		ok = true
		for level in [1, 2, 3]:
			for mask in 16: ok = ok and _filled(walls, Skins.wall_region(level, mask))
			for opened in [false, true]: ok = ok and _filled(walls, Skins.gate_region(level, opened))
		root.check("Стены и ворота всех уровней, набор %d" % quality, ok)
	root.check("Три разных набора по настройке", sizes[0] < sizes[1] and sizes[1] < sizes[2], str(sizes))

static func _make(root, endless: bool) -> World:
	var w := World.new()
	root.add_child(w)
	w.new_world(911, endless, true)
	return w

static func _building(w: World) -> Dictionary:
	for b in w.buildings.values():
		if b.type != "campfire" and b.type != "wall" and b.type != "gate" and b.done: return b
	for y in range(-8, 9):
		for x in range(-8, 9):
			var c: Vector2i = w.spawn_cell + Vector2i(x, y)
			if w.can_place("house", c):
				var b = w.place_building("house", c, true)
				b.done = true
				return b
	return {}

static func storm(root, endless: bool) -> void:
	var mode := "бесконечный" if endless else "стандартный"
	var w := _make(root, endless)
	var b := _building(w)
	var cell := Vector2i(b.x, b.y)
	var full: float = w.max_hp(b)
	b.wounds = 0.0
	w.province.ignite(cell)
	var once: float = b.wounds
	root.check("Молния снимает прочность один раз (%s)" % mode, once > 0 and once <= 45.0 and w.province.data.fires.is_empty(), str(once))
	for i in 40: w.province.ignite(cell)
	root.check("Гроза не сносит постройки (%s)" % mode, w.buildings.has(b.id) and full - float(b.wounds) >= full * 0.25 - 0.01)
	var open := true
	var hit_building := false
	for i in 120:
		var spot = w.province.strike_point()
		open = open and spot != null and w.revealed[spot.y * World.W + spot.x] == 1
		hit_building = hit_building or (spot != null and w.bgrid[spot.y * World.W + spot.x] != 0)
	root.check("Удары только по открытой территории (%s)" % mode, open)
	root.check("Постройки иногда под ударом (%s)" % mode, hit_building)
	w.free()

static func repair(root, endless: bool) -> void:
	var mode := "бесконечный" if endless else "стандартный"
	var w := _make(root, endless)
	var b := _building(w)
	b.wounds = 60.0
	var lvl: int = b.lvl
	var place := Vector3i(b.x, b.y, b.rot)
	var one = w.add_villager(w.access_cells(b)[0], "builder")
	var two = w.add_villager(w.access_cells(b)[0], "builder")
	w.stock.wood = 20
	w.raid_on = false
	root.check("Без приказа ремонт не начинается (%s)" % mode, not one._job_mend())
	w.restore_all()
	var took: bool = one._job_mend()
	var again = w.find_damaged(two.pos, two)
	root.check("Строитель берёт ремонт (%s)" % mode, took and one.goal == "mend")
	root.check("Ремонт не назначается дважды (%s)" % mode, again == null or again.id != b.id)
	# доводим работу: строитель на месте и чинит
	one.pos = w.center_of(w.access_cells(b)[0])
	one.gdata = {"bid": b.id}
	one.goal = "mend"
	one._begin_work("mend", 9999.0, "Чинит")
	for i in 80:
		if one.work_kind != "mend" or one.state != "work": break
		one._work(0.1)
	root.check("Ремонт восстанавливает прочность за дерево (%s)" % mode, float(b.wounds) == 0.0 and w.get_stock("wood") < 20, str(b.wounds))
	root.check("Уровень и место не меняются (%s)" % mode, b.lvl == lvl and Vector3i(b.x, b.y, b.rot) == place)
	b.wounds = 25.0
	var data := w.to_dict()
	var loaded := _make(root, endless)
	loaded.load_dict(JSON.parse_string(JSON.stringify(data)))
	root.check("Прочность сохраняется (%s)" % mode, float(loaded.buildings[b.id].wounds) == 25.0)
	for entry in data.b: entry.erase("wounds")
	var old := _make(root, endless)
	root.check("Старое сохранение без прочности грузится целым (%s)" % mode, old.load_dict(JSON.parse_string(JSON.stringify(data))) and float(old.buildings[b.id].wounds) == 0.0)
	var hp: float = one.hp
	w.health_strip(one.pos, one.hp * 0.5, one.hp_limit(), true, false, one)
	root.check("Шкала не меняет здоровье (%s)" % mode, one.hp == hp)
	w.free()
	loaded.free()
	old.free()

static func clouds(root) -> void:
	var w := _make(root, false)
	var camera := Camera2D.new()
	camera.zoom = Vector2.ONE * 0.55
	root.add_child(camera)
	var cloud := preload("res://scripts/cloud_layer.gd").new()
	cloud.camera = camera
	cloud.world = w
	root.add_child(cloud)
	G.choose_profile(0)
	cloud._process(0.5)
	root.check("На «Низкой» облаков нет", not cloud.visible and cloud.cover == 0.0 and cloud.texture == null)
	G.choose_profile(3)
	cloud._process(0.5)
	root.check("Маска облаков повторяет открытую территорию", cloud.visible and cloud.mask_data == w.revealed)
	w.reveal(Vector2i(8, 8), 3)
	cloud._process(0.5)
	root.check("Открытие клеток обновляет маску", cloud.mask_data == w.revealed)
	cloud.free()
	camera.free()
	w.free()

static func choice(root, endless: bool) -> void:
	var mode := "бесконечный" if endless else "стандартный"
	var w := _make(root, endless)
	var b := _building(w)
	var cell := Vector2i(b.x, b.y)
	var type: String = b.type
	root.check("По умолчанию решает игрок (%s)" % mode, not w.auto_build)
	for k in ["wood", "stone", "iron", "plank"]: w.stock[k] = 500
	w.restore_queue().clear()
	if endless: w.stronghold.data.gaps = [[type, cell.x, cell.y, 0, 1]]
	else: w.province.data.rebuild = [[type, cell.x, cell.y, 0, 1]]
	w.demolish(b, true)
	w.animals.clear()
	for i in 5:
		w.province.repair_clock = 0.0
		w.province.tick(0.1)
	root.check("Сами не отстраивают (%s)" % mode, w.bgrid[cell.y * World.W + cell.x] == 0 and w.restore_queue().size() == 1)
	w.restore_all()
	w.province.repair_clock = 0.0
	w.province.tick(0.1)
	var site = w.get_building(w.bgrid[cell.y * World.W + cell.x])
	root.check("«Отстроить всё» возвращает разрушенное (%s)" % mode, site != null and not site.done and w.restore_queue().is_empty() and not w.restore_order)
	if site != null:
		var farmer = w.add_villager(w.access_cells(site)[0], "farmer")
		farmer.goal = "build"
		farmer.gdata = {"bid": site.id}
		farmer._begin_work("build", 9999.0, "Строит")
		var before: float = site.prog
		farmer._work(1.0)
		root.check("Строит только строитель (%s)" % mode, site.prog == before and farmer.state != "work")
	w.auto_build = true
	var loaded := _make(root, endless)
	loaded.load_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	root.check("Выбор сохраняется (%s)" % mode, loaded.auto_build)
	var data: Dictionary = w.to_dict()
	data.erase("auto_build")
	loaded.load_dict(JSON.parse_string(JSON.stringify(data)))
	root.check("Старое сохранение: решает игрок (%s)" % mode, not loaded.auto_build)
	w.free()
	loaded.free()
