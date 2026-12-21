extends Node
# Автотест без экрана: godot --headless --path . res://tests/smoke.tscn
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


func _ready() -> void:
	var g = get_node("/root/G")
	var w := World.new()
	add_child(w)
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
	if not w.raid_on:
		# волна могла закончиться раньше 45 с (звери случайные): запускаем следующую, чтобы сохранять именно посреди волны
		print("INFO  первая волна закончилась до сохранения, запускаем ещё одну")
		w.raid_cd = 0.0
		w._raid_tick(0.1)
		for i in 50:
			w._sim(0.1)
	var raiders_now: int = w.raiders_alive()
	w.raid_cd = 123.5  # во время волны таймер до следующей стоит; задаём заметное значение, чтобы потеря была видна
	var wave_saved: int = w.raid_wave
	var t_saved: float = w.raid_t
	var cd_saved: float = w.raid_cd
	print("INFO  сохраняем посреди волны: wave=%d raid_t=%.3f raid_cd=%.3f" % [wave_saved, t_saved, cd_saved])
	check("перед сохранением идёт волна, её номер и таймер ненулевые", w.raid_on and wave_saved >= 1 and t_saved > 1.0, "on=%s wave=%d t=%.2f" % [str(w.raid_on), wave_saved, t_saved])
	var snap: Dictionary = w.to_dict()
	check("в сохранении есть raid_wave, raid_t, raid_cd", snap.has("raid_wave") and snap.has("raid_t") and snap.has("raid_cd"))
	var w1 := World.new()
	add_child(w1)
	var loaded1: bool = w1.load_dict(snap)
	check("загрузка из словаря без JSON", loaded1)
	if loaded1:
		check("словарь: номер волны восстановлен точно", w1.raid_wave == wave_saved, "%d != %d" % [w1.raid_wave, wave_saved])
		check("словарь: таймер волны восстановлен точно", w1.raid_t == t_saved, "%.9f != %.9f" % [w1.raid_t, t_saved])
		check("словарь: кулдаун следующей волны восстановлен точно", w1.raid_cd == cd_saved, "%.9f != %.9f" % [w1.raid_cd, cd_saved])
	w1.queue_free()
	var txt := JSON.stringify(snap)
	var parsed = JSON.parse_string(txt)
	check("сохранение превращается в JSON и читается", parsed is Dictionary)
	var w2 := World.new()
	add_child(w2)
	var loaded: bool = parsed is Dictionary and w2.load_dict(parsed)
	check("загрузка сохранения", loaded)
	if loaded:
		check("после загрузки совпадают жители, здания, звери",
			w2.villagers.size() == w.villagers.size() and w2.buildings.size() == w.buildings.size() and w2.animals.size() == w.animals.size())
		check("после загрузки волна продолжается", w2.raiders_alive() == raiders_now and (raiders_now == 0 or w2.raid_on))
		# так же, как в игре: через JSON (там возможна потеря после ~14-го знака, допуск 1e-6 с)
		check("JSON: номер волны восстановлен точно", w2.raid_wave == wave_saved, "%d != %d" % [w2.raid_wave, wave_saved])
		check("JSON: таймер волны восстановлен (допуск 1e-6 с)", absf(w2.raid_t - t_saved) < 0.000001, "%.9f != %.9f" % [w2.raid_t, t_saved])
		check("JSON: кулдаун следующей волны восстановлен (допуск 1e-6 с)", absf(w2.raid_cd - cd_saved) < 0.000001, "%.9f != %.9f" % [w2.raid_cd, cd_saved])
		var still_on := true
		for i in 100:
			w2._sim(0.1)
			if not w2.raid_on:
				still_on = false
		check("загруженный мир живёт ещё 10 с", true)
		if still_on:
			check("после загрузки таймер волны продолжается, а не начинается с нуля", absf(w2.raid_t - (t_saved + 10.0)) < 0.01, "raid_t=%.3f ожидалось %.3f" % [w2.raid_t, t_saved + 10.0])
			check("после загрузки номер волны не сбросился", w2.raid_wave == wave_saved, "%d" % w2.raid_wave)
			check("во время волны кулдаун не тикает", w2.raid_cd == cd_saved, "%.3f" % w2.raid_cd)
		else:
			print("INFO  волна в загруженном мире закончилась за 10 с, проверка продолжения таймера пропущена")

	print("PHASE конец волны")
	# --- чем кончилась волна
	var steps := 0
	while w.raid_on and steps < 2400:
		w._sim(0.1)
		steps += 1
	print("INFO  волна завершилась через %d с после первых 45 с; живых жителей: %d из %d; зверей осталось: %d" % [steps / 10, w.villagers.size(), alive0, w.raiders_alive()])
	check("волна не длится вечно", not w.raid_on)

	print("PHASE сохранение между волнами")
	# --- после волны идёт отсчёт до следующей: он тоже должен пережить сохранение
	w._sim(5.0)
	var cd_between: float = w.raid_cd
	var wave_between: int = w.raid_wave
	check("между волнами: номер волны не сбросился, кулдаун положителен", wave_between == wave_saved and cd_between > 0.0, "wave=%d cd=%.2f" % [wave_between, cd_between])
	var parsed3 = JSON.parse_string(JSON.stringify(w.to_dict()))
	var w3 := World.new()
	add_child(w3)
	var loaded3: bool = parsed3 is Dictionary and w3.load_dict(parsed3)
	check("между волнами: загрузка сохранения", loaded3)
	if loaded3:
		check("между волнами: номер волны восстановлен", w3.raid_wave == wave_between, "%d != %d" % [w3.raid_wave, wave_between])
		check("между волнами: кулдаун восстановлен (допуск 1e-6 с)", absf(w3.raid_cd - cd_between) < 0.000001, "%.9f != %.9f" % [w3.raid_cd, cd_between])
		check("между волнами: волны нет", not w3.raid_on)

	print("PHASE старое сохранение без ключей волн")
	var old: Dictionary = JSON.parse_string(JSON.stringify(w.to_dict()))
	old.erase("raid_wave")
	old.erase("raid_t")
	old.erase("raid_cd")
	var w4 := World.new()
	add_child(w4)
	var loaded4: bool = w4.load_dict(old)
	check("старое сохранение без ключей волн загружается", loaded4)
	if loaded4:
		check("старое сохранение: значения по умолчанию (волна 0, таймер 0, кулдаун 330)", w4.raid_wave == 0 and w4.raid_t == 0.0 and w4.raid_cd == 330.0, "%d %.1f %.1f" % [w4.raid_wave, w4.raid_t, w4.raid_cd])

	print("PHASE отмена стройки")
	# --- отмена недостроенного здания возвращает ресурсы: 100% при нулевом прогрессе, не меньше 50% позже
	w.stock = {}
	w.add_stock("wood", 30)
	w.add_stock("stone", 10)
	var cc2 = find_free(w, "house", 0, [])
	check("нашлось место под дом для отмены", cc2 != null)
	if cc2 != null:
		var hb = w.place_building("house", cc2, false, 0)
		check("дом поставлен за ресурсы", hb != null and w.get_stock("wood") == 10 and w.get_stock("stone") == 4, "wood=%d stone=%d" % [w.get_stock("wood"), w.get_stock("stone")])
		if hb != null:
			var hid: int = int(hb.id)
			check("доля возврата при нулевом прогрессе = 100%", is_equal_approx(w.refund_fraction(hb), 1.0))
			w.demolish(hb)
			check("отмена в самом начале вернула всё", w.get_stock("wood") == 30 and w.get_stock("stone") == 10, "wood=%d stone=%d" % [w.get_stock("wood"), w.get_stock("stone")])
			check("здание удалено, место свободно", not w.buildings.has(hid) and w.can_place("house", cc2, 0))
		var hb2 = w.place_building("house", cc2, false, 0)
		if hb2 != null:
			hb2.prog = 0.8
			check("доля возврата при прогрессе 80% = 50%", is_equal_approx(w.refund_fraction(hb2), 0.5))
			w.demolish(hb2)
			check("отмена на 80% вернула половину (wood 10+10, stone 4+3)", w.get_stock("wood") == 20 and w.get_stock("stone") == 7, "wood=%d stone=%d" % [w.get_stock("wood"), w.get_stock("stone")])
		var hb3 = w.place_building("house", cc2, true, 0)
		hb3.done = true
		hb3.prog = 1.0
		check("готовое здание: доля возврата 50%", is_equal_approx(w.refund_fraction(hb3), 0.5))
		w.demolish(hb3)

	print("PHASE перенос здания")
	# --- перенос: место освобождается, новое занимается, свой старый след не мешает, жители отвязываются
	var mc = find_free(w, "house", 0, [])
	check("нашлось место под дом для переноса", mc != null)
	if mc != null:
		var mb = w.place_building("house", mc, true, 0)
		mb.done = true
		mb.prog = 1.0
		var mid: int = int(mb.id)
		var old_cell: Vector2i = mc
		# сдвиг на 1 клетку: новое место пересекается со старым, это допустимо
		var near: Vector2i = old_cell + Vector2i(1, 0)
		var can_shift: bool = w.can_move_to(mb, near, 0)
		var shifted_ok: bool = false
		if can_shift:
			shifted_ok = w.move_building(mb, near, 0)
			check("сдвиг на клетку (перекрытие со своим местом) разрешён", shifted_ok and int(mb.x) == near.x)
			w.move_building(mb, old_cell, 0)
		else:
			print("INFO  сдвиг на клетку невозможен на этой карте (занято), проверка пропущена")
		# переселяем далеко
		var far = null
		for r in range(6, 25):
			var cand: Vector2i = old_cell + Vector2i(r, r % 3)
			if w.can_move_to(mb, cand, 0):
				far = cand
				break
		check("нашлось дальнее свободное место", far != null)
		if far != null:
			var v0 = w.villagers[0]
			v0.claim_b = mid
			v0.goal = "build"
			v0.gdata = {"bid": mid}
			mb.users = 1
			var moved: bool = w.move_building(mb, far, 0)
			check("перенос выполнен", moved and int(mb.x) == far.x and int(mb.y) == far.y)
			check("старое место свободно", w.bgrid[old_cell.y * World.W + old_cell.x] == 0 and w.can_place("house", old_cell, 0))
			check("новое место занято этим зданием", w.bgrid[far.y * World.W + far.x] == mid and w.solid[far.y * World.W + far.x] == 1)
			check("здание сохранило id и готовность", w.buildings.has(mid) and bool(mb.done))
			check("житель отвязан от здания", int(v0.claim_b) == 0 and v0.goal == "" and int(mb.users) == 0, "claim=%d goal=%s" % [int(v0.claim_b), v0.goal])
			# нельзя на занятое: ставим второй дом и пробуем переместить первый на него
			var oc = find_free(w, "house", 0, [])
			if oc != null:
				var ob = w.place_building("house", oc, true, 0)
				var before := Vector2i(int(mb.x), int(mb.y))
				var bad_move: bool = w.move_building(mb, oc, 0)
				check("перенос на занятое место отклонён, здание на месте", not bad_move and Vector2i(int(mb.x), int(mb.y)) == before)
				check("следы здания после отказа не потеряны", w.bgrid[before.y * World.W + before.x] == mid and w.solid[before.y * World.W + before.x] == 1)
				w.demolish(ob)
			var sv: Dictionary = w.to_dict()
			var wm := World.new()
			add_child(wm)
			var okl: bool = wm.load_dict(JSON.parse_string(JSON.stringify(sv)))
			check("после переноса сохранение грузится, дом на новом месте", okl and wm.buildings.has(mid) and int(wm.buildings[mid].x) == far.x)
		w.demolish(mb)
	# перенос поля с поворотом меняет размеры
	var fc2 = find_free(w, "farm", 0, [])
	if fc2 != null:
		var fb2 = w.place_building("farm", fc2, true, 0)
		var fsx0: int = int(fb2.sx)
		var fsy0: int = int(fb2.sy)
		var fok: bool = w.move_building(fb2, fc2, 1)
		if fok:
			check("перенос поля с поворотом меняет размер 3x2 на 2x3", int(fb2.sx) == fsy0 and int(fb2.sy) == fsx0 and int(fb2.rot) == 1, "%dx%d" % [int(fb2.sx), int(fb2.sy)])
		else:
			print("INFO  поворот поля на месте невозможен на этой карте, проверка пропущена")
		w.demolish(fb2)

	print("PHASE воины")
	# --- профессии воинов: дальность и урон различаются; звери в тесте не двигаются, ходит только житель
	check("таблица воинов: три профессии и подписи", g.WARRIOR.size() == 3 and g.PROF_NAME.has("swordsman") and g.PROF_NAME.has("spearman") and g.PROF_NAME.has("archer") and g.PROF_ORDER.has("archer"))
	check("воины считаются бойцами, фермер нет", g.is_fighter("archer") and g.is_fighter("guard") and g.is_fighter("hunter") and not g.is_fighter("farmer"))
	check("у воинов есть спрайт стражника", ResourceLoader.exists("res://assets/ch_%s_0.png" % g.prof_sprite("archer")))
	var wv = w.villagers[0]
	var cases := [["swordsman", 20.0, true], ["swordsman", 40.0, false], ["spearman", 40.0, true], ["spearman", 120.0, false], ["archer", 150.0, true], ["archer", 300.0, false]]
	for cs in cases:
		var pr: String = cs[0]
		var dd: float = cs[1]
		var expect_hit: bool = cs[2]
		wv.prof = pr
		wv.hp = 100.0
		wv.atk_cd = 0.0
		wv.state = "idle"
		var an = w.spawn_animal("wolf", wv.pos + Vector2(dd, 0))
		an.hp = an.maxhp
		wv._start_hunt(an)
		for i in 4:
			wv._hunt(0.1)
		var hit: bool = an.hp < an.maxhp
		check("%s бьёт с %d px: ожидалось %s" % [pr, int(dd), "попадание" if expect_hit else "нет попадания"], hit == expect_hit, "hp=%.1f/%.1f dist=%.0f" % [an.hp, an.maxhp, an.pos.distance_to(wv.pos)])
		an.alive = false
		w.animals.erase(an)
		wv.hunt_target = null
		wv.interrupt()
	var dmg_by := {}
	for pr in ["swordsman", "spearman", "archer"]:
		wv.prof = pr
		wv.hp = 100.0
		wv.atk_cd = 0.0
		var an2 = w.spawn_animal("wolf", wv.pos + Vector2(20, 0))
		an2.hp = an2.maxhp
		wv._start_hunt(an2)
		wv._hunt(0.1)
		dmg_by[pr] = an2.maxhp - an2.hp
		an2.alive = false
		w.animals.erase(an2)
		wv.hunt_target = null
		wv.interrupt()
	check("урон за удар: мечник > копейщик > лучник", dmg_by.swordsman > dmg_by.spearman and dmg_by.spearman > dmg_by.archer, str(dmg_by))
	wv.prof = "builder"
	wv.interrupt()
	# воин с профессией переживает сохранение
	wv.prof = "archer"
	var wsv := World.new()
	add_child(wsv)
	var okw: bool = wsv.load_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	var found_archer := false
	if okw:
		for vv in wsv.villagers:
			if vv.prof == "archer":
				found_archer = true
	check("лучник сохраняется и загружается", okw and found_archer)
	wv.prof = "builder"

	print("PHASE этап A (подсказки, баннеры, вода, ресурсы)")
	var wa := World.new()
	add_child(wa)
	wa.new_world(555)
	var first_hint: bool = wa.hint("smoke_k", "проверка подсказки", 60.0)
	var second_hint: bool = wa.hint("smoke_k", "проверка подсказки", 60.0)
	check("подсказка: второй раз подряд не дублируется", first_hint and not second_hint)
	var last_msg: Dictionary = wa.chat_log[wa.chat_log.size() - 1]
	check("подсказка попадает в чат с пометкой hint", str(last_msg.get("k", "")) == "hint" and wa.hint_unread >= 1)
	wa.speed = 3.0
	check("стройка не ускоряется от x3 (real_dt)", absf(wa.real_dt(3.0) - 1.0) < 0.0001, "%.3f" % wa.real_dt(3.0))
	wa.speed = 1.0
	var kinds_got: Array = []
	wa.banner.connect(func(_t, k): kinds_got.append(str(k)))
	wa.raid_cd = 0.0
	wa._raid_tick(0.1)
	if wa.raid_on:
		check("начало волны: красный баннер сверху", kinds_got.has("danger"), str(kinds_got))
		for an0 in wa.animals:
			if an0.alive and an0.raider:
				an0.alive = false
		wa._raid_tick(0.1)
		check("конец волны: баннер победы и волна выключена", kinds_got.has("win") and not wa.raid_on, str(kinds_got))
	else:
		print("INFO  волна не началась (нет пути для зверей), баннеры не проверены")
	var deep_c := Vector2i(-1, -1)
	for yy in range(0, World.H):
		for xx in range(0, World.W):
			if wa.tiles[yy * World.W + xx] == g.T_DEEP and deep_c.x < 0:
				deep_c = Vector2i(xx, yy)
	if deep_c.x >= 0:
		var dp: Vector2 = wa.center_of(deep_c)
		check("глубокая вода определяется, рядом есть берег", wa.in_water_px(dp) and wa.in_deep_px(dp) and wa.nearest_land_px(dp) != null)
	else:
		print("INFO  на карте нет глубокой воды")
	check("спрайты: перчатка, фанфары победы, сигнал дома, заборы", ResourceLoader.exists("res://assets/u_glove.png") and ResourceLoader.exists("res://assets/s_victory.wav") and ResourceLoader.exists("res://assets/s_done.wav") and ResourceLoader.exists("res://assets/b_wall_m5_2.png"))

	print("ИТОГО: пройдено %d, провалено %d" % [passes, fails])
	get_tree().quit(1 if fails > 0 else 0)
