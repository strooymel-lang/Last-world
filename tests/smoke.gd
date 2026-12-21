extends SceneTree
# Автотест без экрана: godot --headless --path . --script res://tests/smoke.gd
# Проверяет логику мира (заборы, фермы, уровни от ратуши, волны зверей, сохранение).
# Рисование и сенсорный ввод он НЕ проверяет — это смотрит человек на телефоне.

var passes := 0
var fails := 0


func check(name: String, cond: bool, info: String = "") -> void:
	if cond:
		passes += 1
		print("PASS  ", name)
	else:
		fails += 1
		print("FAIL  ", name, "  ", info)


func find_free(w, t: String, rot: int, pts: Array) -> Variant:
	# ищет клетку, где можно поставить здание (и все доп. клетки pts относительно неё)
	var base: Vector2i = w.spawn_cell
	for r in range(2, 20):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var c := base + Vector2i(dx, dy)
				var ok: bool = w.can_place(t, c, rot)
				if ok:
					for p in pts:
						if not w.can_place(t, c + (p as Vector2i), rot):
							ok = false
							break
				if ok:
					return c
	return null


func avg_dist(w) -> float:
	var s := 0.0
	var n := 0
	var ctr: Vector2 = w.settlement_center()
	for a in w.animals:
		if a.alive and a.raider:
			s += a.pos.distance_to(ctr)
			n += 1
	return s / float(maxi(n, 1))


func _initialize() -> void:
	var g = root.get_node("/root/G")
	var w := World.new()
	root.add_child(w)
	w.new_world(777)
	check("мир создан, жители и звери есть", w.villagers.size() > 0 and w.animals.size() > 0)

	print("PHASE уровни")
	# --- уровни зданий
	var bad: Array = []
	for k in g.BUILD:
		if int(g.BUILD[k].get("lvl", 1)) > 1:
			bad.append(k)
	check("все здания 1 уровня доступны без ратуши", bad.is_empty(), str(bad))
	check("без ратуши максимум уровня здания = 1", w.max_bld_level() == 1, str(w.max_bld_level()))

	print("PHASE заборы")
	# --- заборы
	var wc = find_free(w, "wall", 0, [Vector2i(1, 0), Vector2i(2, 0), Vector2i(2, 1)])
	check("нашлось место под забор", wc != null)
	if wc != null:
		var a1 = w.place_building("wall", wc, true, 3)
		w.place_building("wall", wc + Vector2i(1, 0), true, 0)
		w.place_building("wall", wc + Vector2i(2, 0), true, 0)
		w.place_building("wall", wc + Vector2i(2, 1), true, 0)
		check("забор: поворот не влияет, rot=0", int(a1.rot) == 0)
		check("забор: уровень 1 после постановки", int(a1.lvl) == 1)
		check("маска: левый край соединён вправо", w.wall_mask(wc) == 2, str(w.wall_mask(wc)))
		check("маска: середина соединена вправо и влево", w.wall_mask(wc + Vector2i(1, 0)) == 10, str(w.wall_mask(wc + Vector2i(1, 0))))
		check("маска: угол соединён влево и вниз", w.wall_mask(wc + Vector2i(2, 0)) == 12, str(w.wall_mask(wc + Vector2i(2, 0))))
		check("маска: нижний конец соединён вверх", w.wall_mask(wc + Vector2i(2, 1)) == 1, str(w.wall_mask(wc + Vector2i(2, 1))))
		var missing: Array = []
		for lv in ["", "_2", "_3"]:
			for m in 16:
				if not ResourceLoader.exists("res://assets/b_wall_m%d%s.png" % [m, lv]):
					missing.append("%d%s" % [m, lv])
		check("все 48 текстур заборов на месте", missing.is_empty(), str(missing))

	print("PHASE поле")
	# --- поле: поворот меняет размеры
	var fc = find_free(w, "farm", 1, [])
	check("нашлось место под повёрнутое поле", fc != null)
	if fc != null:
		var fb = w.place_building("farm", fc, true, 1)
		check("поле повёрнуто: размер 2x3", int(fb.sx) == 2 and int(fb.sy) == 3, "%dx%d" % [int(fb.sx), int(fb.sy)])
		check("текстура поля есть", ResourceLoader.exists("res://assets/b_farm.png"))

	print("PHASE улучшения")
	# --- улучшения зависят от ратуши
	var hc = find_free(w, "townhall", 0, [])
	var hc2 = find_free(w, "house", 0, [])
	if hc != null and hc2 != null:
		var hall = w.place_building("townhall", hc, true, 0)
		hall.done = true
		hall.prog = 1.0
		var house = w.place_building("house", hc2, true, 0)
		if house == null:
			house = w.place_building("house", find_free(w, "house", 0, []), true, 0)
		house.done = true
		house.prog = 1.0
		house.pri = true
		w.add_stock("wood", 500)
		w.add_stock("stone", 500)
		w.add_stock("iron", 100)
		w.upg_cd = 0.0
		var up1 = w.find_upgrade(w.center_of(hc2))
		check("ратуша 1: ничего не улучшается (уровень 2 закрыт)", up1 == null, "")
		hall.lvl = 2
		check("ратуша 2: максимум уровня = 2", w.max_bld_level() == 2)
		var up2 = w.find_upgrade(w.center_of(hc2))
		check("ратуша 2: дом можно улучшить до 2", up2 != null, "")
		hall.lvl = 3
		check("ратуша 3: максимум уровня = 3", w.max_bld_level() == 3)
		hall.lvl = 1
		house.pri = false

	print("PHASE симуляция 150с")
	# --- устойчивость симуляции без волн
	var alive0: int = w.villagers.size()
	for i in 1500:
		w._sim(0.1)
	check("150 с симуляции: все живы", w.villagers.size() == alive0, "%d из %d" % [w.villagers.size(), alive0])

	print("PHASE волна")
	# --- волна зверей
	w.raid_cd = 0.0
	w._raid_tick(0.1)
	var n0: int = w.raiders_alive()
	check("волна началась: 3-4 зверя", w.raid_on and n0 >= 3 and n0 <= 4, "raid_on=%s n=%d" % [str(w.raid_on), n0])
	var d0 := avg_dist(w)
	var reacted := false
	var hunted := false
	for i in 450:
		w._sim(0.1)
		if i % 5 == 0:
			for v in w.villagers:
				if v.goal == "raid":
					reacted = true
				if v.state == "hunt":
					hunted = true
	var d1 := avg_dist(w)
	print("INFO  дистанция зверей до центра: было %d, через 45 с стало %d, живых %d" % [int(d0), int(d1), w.raiders_alive()])
	check("звери приближаются к посёлку", d1 < d0 - 150.0 or w.raiders_alive() == 0, "%d -> %d" % [int(d0), int(d1)])
	check("жители реагируют на волну (бегут домой или идут в бой)", reacted or hunted, "reacted=%s hunted=%s" % [str(reacted), str(hunted)])

	print("PHASE сохранение")
	# --- сохранение посреди волны
	var raiders_now: int = w.raiders_alive()
	var txt := JSON.stringify(w.to_dict())
	var parsed = JSON.parse_string(txt)
	check("сохранение превращается в JSON и читается", parsed is Dictionary)
	var w2 := World.new()
	root.add_child(w2)
	var loaded: bool = parsed is Dictionary and w2.load_dict(parsed)
	check("загрузка сохранения", loaded)
	if loaded:
		check("после загрузки совпадают жители, здания, звери",
			w2.villagers.size() == w.villagers.size() and w2.buildings.size() == w.buildings.size() and w2.animals.size() == w.animals.size())
		check("после загрузки волна продолжается", w2.raiders_alive() == raiders_now and (raiders_now == 0 or w2.raid_on))
		for i in 100:
			w2._sim(0.1)
		check("загруженный мир живёт ещё 10 с", true)

	print("PHASE конец волны")
	# --- чем кончилась волна
	var steps := 0
	while w.raid_on and steps < 2400:
		w._sim(0.1)
		steps += 1
	print("INFO  волна завершилась через %d с после первых 45 с; живых жителей: %d из %d; зверей осталось: %d" % [steps / 10, w.villagers.size(), alive0, w.raiders_alive()])
	check("волна не длится вечно", not w.raid_on)

	print("ИТОГО: пройдено %d, провалено %d" % [passes, fails])
	quit(1 if fails > 0 else 0)
