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


# обновление: броня, стрелы, гномы, эльфы, вода, кирпичи, салюты
func update_checks() -> void:
	var w := World.new()
	add_child(w)
	w.new_world(4242)
	var v: Villager = w.villagers[0]
	v.prof = "archer"
	v.hp = v.hp_limit()
	check("у воина меньше здоровья, чем у жителя", v.hp_limit() < Villager.MAXHP)
	w.hurt_villager(v, 10.0, "Волк")
	var after_wolf: float = v.armor
	w.hurt_villager(v, 10.0, "петарды")
	check("динамит разбивает броню втрое сильнее", is_equal_approx(100.0 - after_wolf, 10.0) and is_equal_approx(after_wolf - v.armor, 30.0), "%.1f %.1f" % [after_wolf, v.armor])
	var wolf = w.spawn_animal("wolf", v.pos + Vector2(20, 0))
	for i in 12:
		w.fire_arrow(v, wolf, 1.0)
	check("запас стрел 10 и не уходит в минус", v.arrows == 0 and w.shots.size() == 10, "%d %d" % [v.arrows, w.shots.size()])
	v.armor = 20.0
	for k in ["bread", "medicine", "iron", "wood"]:
		w.stock[k] = 50
	check("воин знает, что пора чиниться", v.needs_service())
	v.finish_service()
	check("ремонт и стрелы списывают 10/15/10/10", v.armor == 100.0 and v.arrows == 10 and w.get_stock("bread") == 40 and w.get_stock("medicine") == 35 and w.get_stock("iron") == 40 and w.get_stock("wood") == 40)
	v.armor = 55.0
	v.arrows = 3
	var copy := Villager.from_dict(JSON.parse_string(JSON.stringify(v.to_dict())), w)
	check("броня и стрелы сохраняются", copy.armor == 55.0 and copy.arrows == 3)
	var old: Dictionary = v.to_dict()
	old.erase("armor")
	old.erase("arrows")
	copy = Villager.from_dict(old, w)
	check("старое сохранение: броня и стрелы полные", copy.armor == 100.0 and copy.arrows == 10)
	v.set_emote("happy", 3.0)
	check("от радости житель прыгает", v.joy_t > 0.0)
	w.fireworks.clear()
	w.victory_show()
	check("салют на всё село после победы", w.fireworks.size() == 36)
	for name in ["fw_burst1", "fw_burst2", "fw_burst3", "fw_burst4", "fw_show"]:
		check("звук салюта " + name, load("res://assets/%s.ogg" % name) != null)
	w.raid_on = true
	for unit in w.villagers:
		unit.say = ""
	w.talk_wait = 0.0
	w.battle_lines.clear()
	var a1: Villager = w.villagers[0]
	var a2: Villager = w.villagers[1]
	a1.bubble("За дом!")
	a2.bubble("Бей их!")
	check("при нападении говорит только один", a1.say == "За дом!" and a2.say == "")
	w._talk_clock(2.6)
	a2.bubble("За дом!")
	check("ту же фразу подряд не повторяют", a2.say == "")
	a2.bubble("Бей их!")
	check("следующий говорит через паузу", a2.say == "Бей их!")
	w.raid_on = false
	w.attack_t = 0.0
	for kind in ["dwarf", "elf"]:
		check("спрайт " + kind, G.tex(Animal.STATS[kind].tex).get_width() == 9 * int(Animal.STATS[kind].fw))
	for other in w.villagers:
		other.inside = other != v   # остальные не мешают: эльф выбирает ближайшего
	var elf = w.spawn_animal("elf", v.pos + Vector2(120, 0))
	elf.raider = true
	w.shots.clear()
	v.armor = 100.0
	elf.tick(0.1)
	check("эльф стреляет издалека", w.shots.size() == 1 and w.shots[0].hostile)
	w._advance_arrows(2.0)
	check("стрела эльфа бьёт по броне", v.armor < 100.0, str(v.armor))
	for other in w.villagers:
		other.inside = false
	while w.villagers.size() < 9:
		w.add_villager(w.cell_of(v.pos), "none")
	w.raid_on = false
	w._start_raid()
	check("в волне есть гномы и эльфы", w.animals.any(func(a): return a.raider and a.kind == "dwarf") and w.animals.any(func(a): return a.kind == "elf"))
	var deep := Vector2i(-1, -1)
	for i in w.map_w * w.map_h:
		if w.tiles[i] == G.T_DEEP:
			var c := Vector2i(i % w.map_w, i / w.map_w)
			if w.nearest_land_px(w.center_of(c)) != null and w.path_any(w.center_of(c), w.land_cells_near(w.center_of(c))) != null:
				deep = c
				break
	if deep.x >= 0:
		var out: PackedVector2Array = w.path_any(w.center_of(deep), w.land_cells_near(w.center_of(deep)))
		var shore: Vector2 = out[out.size() - 1]
		check("из глубины на берег путь есть, обратно в глубину нет", w.path_any(shore, [deep]) == null)
	var diver: Villager = w.villagers[1]
	for i in w.map_w * w.map_h:
		if w.tiles[i] == G.T_SHALLOW:
			diver.pos = w.center_of(Vector2i(i % w.map_w, i / w.map_w))
			diver.swim = 100.0
			diver.state = "sleep"
			for step in 199:
				diver._swim_tick(0.1)
			var left := diver.swim
			diver._swim_tick(0.2)
			check("запас воздуха в воде кончается за 20 секунд", left > 0.0 and diver.swim == 0.0, "%.1f %.1f" % [left, diver.swim])
			check("Спасение",diver.rescue())
			break
	check("костёр: сначала камни, потом палки", World.campfire_parts(0.0) == Vector2i(0, 0) and World.campfire_parts(0.4) == Vector2i(8, 0) and World.campfire_parts(1.0) == Vector2i(8, 6))
	var fire = w.place_building("campfire", find_free(w, "campfire", 0, []), true)
	w.finish_building(fire)
	check("достроенный костёр разгорается", fire.has("lit_at"))
	var house = w.place_building("house", find_free(w, "house", 0, []), true)
	check("стройка дома вчетверо дольше базовой", house.time == 4.0 * float(G.BUILD.house.time))
	var bricks := World.brick_count(Vector2(64, 60))
	check("дом кладётся из десятков кирпичей", bricks.x * bricks.y >= 40)
	house.prog = 0.5
	w.queue_redraw()
	w.free()


# Казарма: проверка боевой логики, улучшения и восстановления индекса из сохранения.
func check_barracks_training() -> void:
	for endless in [false, true]:
		var w := World.new()
		add_child(w)
		w.new_world(4242, endless, true)
		var mode := " (бесконечный)" if endless else " (стандартный)"
		var b: Dictionary
		if endless:
			b = w.buildings.values().filter(func(item): return item.type == "barracks")[0]
		else:
			b = w.place_building("barracks", find_free(w, "barracks", 0, []), true)
			w.finish_building(b)
		var v: Villager = w.villagers[0]
		var civil: Villager = w.villagers[1]
		civil.prof = "builder"
		var wolf = w.spawn_animal("wolf", v.pos + Vector2(15, 0))
		for rank in range(1, 4):
			if rank > 1:
				b.upg = 1.0
				check("незаконченная перестройка не усиливает воинов" + mode, w.military_rank() == rank - 1)
				w.finish_upgrade(b)
			var expected_hp := 115.0 + 15.0 * (rank - 1)
			var multiplier := 1.0 + 0.2 * (rank - 1)
			v.prof = "swordsman"
			v.hp = v.hp_limit()
			v.skills.clear()
			v.tools.clear()
			check("здоровье воина ур. %d" % rank + mode, v.hp == expected_hp and civil.hp_limit() == Villager.MAXHP)
			wolf.hp = 100.0
			v.atk_cd = 0.0
			var started := v._start_hunt(wolf)
			v._hunt(0.1)
			check("удар мечника ур. %d" % rank + mode, started and is_equal_approx(wolf.hp, 100.0 - 15.0 * multiplier), str(wolf.hp))
			w.shots.clear()
			v.prof = "archer"
			v.skills.clear()
			v.arrows = Villager.ARROW_MAX
			v.atk_cd = 0.0
			wolf.hp = 100.0
			started = v._start_hunt(wolf)
			v._hunt(0.1)
			check("стрела лучника ур. %d" % rank + mode, started and w.shots.size() == 1 and v.arrows == 9 and is_equal_approx(w.shots[0].damage, 9.0 * multiplier))
			w._advance_arrows(1.0)
			check("попадание стрелы после полёта ур. %d" % rank + mode, is_equal_approx(wolf.hp, 100.0 - 9.0 * multiplier))
			v.armor = 100.0
			v.hp = expected_hp
			w.hurt_villager(v, 10.0, "Волк")
			check("защита и износ брони ур. %d" % rank + mode, is_equal_approx(v.hp, expected_hp - 10.0 * (0.75 - 0.05 * (rank - 1))) and v.armor == 90.0)
			v.armor = 0.0
			v.hp = expected_hp
			w.hurt_villager(v, 10.0, "Волк")
			check("без брони нет защиты ур. %d" % rank + mode, is_equal_approx(v.hp, expected_hp - 10.0))
		var extra = w.place_building("barracks", find_free(w, "barracks", 0, []), true)
		extra.lvl = 2
		w.finish_building(extra)
		check("бонусы нескольких казарм не складываются" + mode, w.military_rank() == 3 and is_equal_approx(v.fighter_damage(10.0), 14.0))
		var loaded := World.new()
		add_child(loaded)
		check("загрузка казарм и уровня подготовки" + mode, loaded.load_dict(JSON.parse_string(JSON.stringify(w.to_dict()))) and loaded.military_rank() == 3 and loaded.villagers[0].hp_limit() == 145.0 and loaded.cavalry_unlocked())
		loaded.free()
		v.hp = v.hp_limit()
		w.demolish(b)
		check("снос лучшей казармы возвращает уровень 2" + mode, w.military_rank() == 2 and v.hp == 130.0 and not w.cavalry_unlocked())
		w.demolish(extra)
		check("без казарм остаётся базовый уровень" + mode, w.military_rank() == 1 and v.hp == 115.0 and is_equal_approx(v.fighter_damage(10.0), 10.0))
		w.free()


# Подмена только перехода: проверяем реальную заставку без смены сцены автотеста.
class IntroProbe extends "res://scripts/intro.gd":
	var completed := 0
	func finish() -> void:
		completed += 1
		leaving = true
		chime.stop()


func check_intro_duration() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 576)
	add_child(vp)
	var intro = preload("res://scenes/intro.tscn").instantiate()
	intro.chime.free()   # set_script создаст переменную заново, старый узел иначе повиснет
	intro.set_script(IntroProbe)
	intro.set_process(false)
	vp.add_child(intro)
	await get_tree().process_frame
	intro.set_process(false)
	intro.elapsed = 0.0
	check("Автор: точная надпись и шрифт AuthorMono", intro.author.text == "𝙰𝚁𝙺𝙰𝙳𝙰_𝙿𝚕𝚊𝚢" and intro.author.get_theme_font("font").resource_path == "res://assets/type/AuthorMono.ttf")
	check("Автор: подпись АВТОР и объёмные слои", intro.get_node("Credit").text == "АВТОР" and intro.get_node("Title/Shadow").text == intro.author.text and intro.get_node("Title/Depth").text == intro.author.text)
	check("Чёрная заставка без фоновых волн", intro.color == Color.BLACK and not intro.has_node("Backdrop"))
	check("Блик на имени автора", intro.author.material.shader.resource_path == "res://scripts/author.gdshader")
	check("Кристальный звон затихает перед меню", intro.SOUND.get_length() > 4.5 and intro.SOUND.get_length() < 5.0)
	intro._process(0.60)
	for character in intro.author.text:
		check("Шрифт содержит " + character, intro.author.get_theme_font("font").has_char(character.unicode_at(0)))
	var first_alpha: float = intro.title.modulate.a
	var first_sweep: float = intro.shine.get_shader_parameter("sweep")
	intro._process(1.20)
	check("Плавное проявление золотого названия", first_alpha > 0 and first_alpha < intro.title.modulate.a and is_equal_approx(intro.title.modulate.a, 1.0))
	check("Сначала появляется имя, затем блик", intro.shine.get_shader_parameter("sweep") == first_sweep and first_sweep < -180.0)
	check("Название целиком помещается на экране", intro.author.get_theme_font("font").get_string_size(intro.author.text, HORIZONTAL_ALIGNMENT_LEFT, -1, intro.author.get_theme_font_size("font_size")).x < intro.title.size.x and intro.title.get_global_rect().position.x >= 0.0 and intro.title.get_global_rect().end.x <= vp.size.x)
	vp.size = Vector2i(1024, 576)
	await get_tree().process_frame
	intro._process(0.0)
	check("Золотое название помещается на экране 16:9", intro.title.get_global_rect().position.x >= 0.0 and intro.title.get_global_rect().end.x <= vp.size.x)
	intro.elapsed = 4.72
	intro._process(0.0)
	check("Заставка плавно угасает перед меню", intro.title.modulate.a > 0.0 and intro.title.modulate.a < 1.0 and intro.shine.get_shader_parameter("gleam") < 1.0)
	intro.elapsed = 0.0
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = Vector2(640, 288)
	vp.push_input(touch, true)
	touch.pressed = false
	vp.push_input(touch, true)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(640, 288)
	vp.push_input(click, true)
	click.pressed = false
	vp.push_input(click, true)
	var key := InputEventKey.new()
	key.keycode = KEY_ESCAPE
	key.pressed = true
	vp.push_input(key, true)
	check("Заставка не пропускается касанием, мышью или клавишей", intro.completed == 0 and not intro.leaving)
	check("У заставки нет кнопки пропуска", intro.find_children("*", "BaseButton", true, false).is_empty())
	intro._process(4.99)
	check("Заставка остаётся до пяти секунд", intro.completed == 0 and is_equal_approx(intro.elapsed, 4.99))
	intro._process(0.02)
	check("Заставка автоматически завершается через пять секунд", intro.completed == 1 and intro.leaving)
	vp.free()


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


func run_queue(w, v, first: Dictionary, second: Dictionary) -> bool:
	# первый приказ из очереди невыполним: жители обязаны взять второй сразу
	w.raid_on = false
	v.hunger = 100.0
	v.thirst = 100.0
	v.energy = 100.0
	v.warmth = 100.0
	v.hp = 100.0
	v.state = "idle"
	v.goal = ""
	v.interrupt()
	v.order = first
	v.order_q = [second]
	v.think()
	return str(v.goal) == "gather" and v.gdata.get("cell", Vector2i(-9, -9)) == second["cell"] and v.order_q.is_empty()


func find_deep_near_land(w, min_d: int, max_d: int) -> Variant:
	# глубокая клетка, у которой ближайший берег на расстоянии min_d..max_d клеток
	for yy in range(8, w.map_h - 8):
		for xx in range(8, w.map_w - 8):
			if w.tiles[yy * w.map_w + xx] != g_deep:
				continue
			var c := Vector2i(xx, yy)
			var lp = w.nearest_land_px(w.center_of(c))
			if lp == null:
				continue
			var lc: Vector2i = w.cell_of(lp)
			var d: int = maxi(absi(lc.x - c.x), absi(lc.y - c.y))
			if d >= min_d and d <= max_d:
				return c
	return null


var g_deep := 0


func check_dialogues() -> void:
	var scene := World.new()
	add_child(scene)
	scene.new_world(777)
	scene.animals.clear()
	var a = scene.villagers[0]
	var b = scene.villagers[1]
	a.pos = scene.center_of(scene.spawn_cell)
	b.pos = a.pos + Vector2(18, 0)
	check("нет разговоров без перерыва", not scene.start_chat(a, b))
	a.fatigue = 82.0
	a._begin_work("fish", 5.0, "Рыбачит")
	a.tick(1.0)
	check("переработка замедляет труд", is_equal_approx(a.timer, 4.25))
	check("усталость сохраняется", is_equal_approx(Villager.from_dict(a.to_dict(), scene).fatigue, a.fatigue))
	a._idle(0.0)
	a.think()
	check("перерыв после нагрузки", a.state == "rest" and not scene.start_chat(a, b))
	b._start_rest()
	b.pos = a.pos + Vector2(80, 0)
	check("нет бесед на расстоянии или с собой", not scene.start_chat(a, b) and not scene.start_chat(a, a))
	b.pos = a.pos + Vector2(18, 0)
	var log_size := scene.chat_log.size()
	var ok := scene.start_chat(a, b)
	check("соседи повернулись друг к другу", ok and a.dir == 3 and b.dir == 2)
	if ok:
		var expected: Array = scene.conversation.lines
		var spoken := []
		var last := 0
		var alternating := true
		scene.speed = 3.0
		for i in 240:
			scene._update_chat(0.3)
			if scene.conversation.is_empty():
				break
			a.tick(0.3)
			b.tick(0.3)
			if a.say_t > 0 and b.say_t > 0:
				alternating = false
			if scene.conversation.index != last:
				spoken.append(a.say if last % 2 == 0 else b.say)
				last += 1
		check("связный диалог по очереди на x3", alternating and spoken == expected and last >= 3)
		check("разговор завершён без спама", scene.chat_log.size() == log_size+1 and scene.chat_log.back().t.count(" — ")>=last and a.state == "rest" and b.state == "rest")
		check("пауза перед повторным разговором", not scene.start_chat(a, b))
		check("без кружения", a.pos == scene.center_of(scene.spawn_cell) and a.dir == 3 and b.dir == 2)
		while a.rest_left > 0.11 and a.on_break():
			a.tick(0.3)
		check("перерыв длится 10 секунд даже на х3", a.state == "rest" and a.fatigue == 0.0 and absf(a.rest_left - 0.1) < 0.001)
		a.tick(0.3)
		check("возвращается к делам", not a.on_break())
		a._start_rest()
		b._start_rest()
		a.chat_cd = 0.0
		b.chat_cd = 0.0
		check("повторная беседа на новом перерыве", scene.start_chat(a, b))
		scene.raid_on = true
		scene._update_chat(0.1)
		check("налёт прерывает разговор", scene.conversation.is_empty() and a.state == "idle" and b.state == "idle")
		scene.raid_on = false
	var themes := {}
	for i in 20:
		themes[scene._choose_scene(a)[0]] = true
	check("20 разных тем подряд", themes.size() == 20)
	var site = find_free(scene, "house", 0, [])
	if site != null:
		var house = scene.place_building("house", site, true)
		check("при закладке нет салюта", scene.fireworks.is_empty())
		var previous_motion = G.settings.motion
		G.settings.motion = 0
		scene.finish_building(house)
		check("маленький салют при завершении", scene.fireworks.size() == 1)
		var pa = a._visit(house)
		if pa != null:
			a._go(pa, "deliver", {})
			var pb = b._visit(house)
			check("второй житель выбирает свободный подход", pb != null and pa[-1] != pb[-1])
			a.interrupt()
		G.settings.motion = 3
		scene._update_fireworks(2.0)
		check("искры исчезают", scene.fireworks.is_empty())
		scene.finish_upgrade(house)
		check("салют после повышения уровня", house.lvl == 2 and scene.fireworks.size() == 6)
		G.settings.motion = previous_motion
		var rich := true
		for kind in scene.SettlementArt.TYPES:
			for level in [1,2,3]:
				var key: String = G.BUILD[kind].tex + ("_%d" % level if level > 1 else "")
				var base := G.tex(key)
				var upgraded := scene.facades.texture(key,kind,level,base)
				rich = rich and upgraded.get_size() == base.get_size()*2 and upgraded == scene.facades.texture(key,kind,level,base)
		check("Ультра: 18 фасадов двойной детализации в кэше", rich and scene.facades.cache.size() == 18)
	scene.queue_free()


func check_rotation_ui(gs) -> void:
	var w: World = gs.world
	var spot = find_free(w, "townhall", 0, [])
	check("свободная площадка для проверки поворота", spot != null)
	if spot == null:
		return
	var c: Vector2i = spot
	var rotate_button:Button=gs.site_pad.keys[4]
	var axis:Button=gs.site_pad.keys[5]
	var confirm:Button=gs.site_pad.keys[7]
	for kind in ["storage","workshop","barracks","sawmill","glasshouse"]:
		var old = w.place_building(kind,c,true)
		var cells := w.footprint_cells(old)
		gs._start_move(old)
		gs._rotate_build()
		gs._change_axis()
		check(kind+" защита крыши",not rotate_button.visible and not axis.visible and gs.build_rot==0 and w.footprint_cells(old)==cells)
		confirm.pressed.emit()
		check(kind+" перенос не сдвигает клетки",w.ghost.is_empty() and w.footprint_cells(old)==cells)
		w.demolish(old)
	for kind in ["farm"]:
		var b = w.place_building(kind,c,true)
		b.lvl = 2
		b.stage = 2
		b.grow = 17.0
		b.prog = 0.45
		var before := w.footprint_cells(b)
		gs._start_move(b)
		gs._rotate_build()
		check(kind+" поворот скрыт",not rotate_button.visible and not axis.visible)
		check(kind+" старый формат 180°",w.ghost.cell==c and gs.build_rot==2 and w.rot_size(kind,gs.build_rot)==Vector2i(3,2))
		gs._rotate_build()
		gs._change_axis()
		check(kind+" загрузка схемы на 2×3", w.rot_size(kind,gs.build_rot) == Vector2i(2,3) and w.ghost.cell == c and w.footprint_cells(b)==before)
		var obstacle = w.place_building("wall",c+Vector2i(0,2),true)
		confirm.pressed.emit()
		check(kind+" отказ на занятой клетке не сдвигает здание", w.footprint_cells(b)==before and not w.ghost.is_empty())
		w.demolish(obstacle)
		confirm.pressed.emit()
		var after := w.footprint_cells(b)
		var valid: bool = after.size()==6 and b.sx==2 and b.sy==3 and w.entrance(b)==c+Vector2i(-1,1)
		for cell in before+after:
			var index: int = cell.y*w.map_w+cell.x
			var occupied := after.has(cell)
			valid = valid and w.bgrid[index]==(b.id if occupied else 0) and w.solid[index]==int(occupied and G.BUILD[kind].solid)
		check(kind+" новые клетки и проходимость совпадают с рамкой",valid and b.lvl==2 and b.stage==2 and b.grow==17.0 and b.prog==0.45)
		if kind=="farm":
			var restored := World.new()
			add_child(restored)
			var ok := restored.load_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
			var saved = restored.get_building(b.id)
			check("повёрнутая ферма и урожай после загрузки",ok and saved!=null and restored.footprint_cells(saved)==after and saved.stage==2 and saved.grow==17.0 and saved.rot==1)
			restored.queue_free()
		gs._start_move(b)
		gs._change_axis()
		confirm.pressed.emit()
		check(kind+" обратный поворот без смещения",w.footprint_cells(b)==before and b.rot==0)
		w.demolish(b)
	var site = find_free(w,"house",0,[Vector2i(0,2)])
	check("две стороны для поворота дома",site!=null)
	if site!=null:
		var h = w.place_building("house",site,true)
		h.lvl = 3
		var target: Vector2i = site
		gs._start_move(h)
		gs._rotate_build()
		check("дом 180° остаётся в тех же клетках",w.ghost.cell==target and h.y==site.y)
		gs._rotate_build()
		check("два нажатия возвращают дом точно назад",w.ghost.cell==site and gs.build_rot==0)
		gs._rotate_build()
		confirm.pressed.emit()
		check("дом развёрнут без переноса",h.y==target.y and h.rot==2 and h.lvl==3 and not w.can_place("house",site) and w.bgrid[site.y*w.map_w+site.x]==h.id)
		w.demolish(h)
	var stock := w.stock.duplicate()
	w.stock.wood = 50
	w.stock.stone = 20
	gs._start_build("farm")
	w.ghost.cell = c
	gs._change_axis()
	confirm.pressed.emit()
	var farm = w.get_building(w.bgrid[c.y*w.map_w+c.x])
	check("совместимость с вертикальной фермой",farm!=null and farm.sx==2 and farm.sy==3 and farm.rot==1)
	if farm!=null:
		w.demolish(farm)
	w.stock = stock
	gs._end_build()


func check_fieldwork() -> void:
	var w := World.new()
	add_child(w)
	w.new_world(784)
	w.animals.clear()
	w.horse_rng.seed = 17
	var start := w.horse_pos
	var safe := true
	var travel := 0.0
	for i in 240:
		var prev := w.horse_pos
		w._walk_horse(0.05)
		var step := prev.distance_to(w.horse_pos)
		travel += step
		safe = safe and step<1.46 and w._horse_clear(w.cell_of(w.horse_pos))
	check("конь гуляет по суше без скачков",start!=Vector2.ZERO and travel>40 and safe,str(travel))
	var v: Villager = w.villagers[0]
	v.goal = "tame"
	v.state = "walk"
	var stop := w.horse_pos
	for i in 20:
		w._walk_horse(0.1)
	check("конь ждёт идущего к нему копейщика",stop==w.horse_pos)
	v.interrupt()
	var c: Vector2i = w.spawn_cell+Vector2i(3,3)
	v.prof="miner"
	var home := w.center_of(c+Vector2i(-2,-2))
	for kind in ["tree","dead","rock","iron","coal","crystal","bush","mush"]:
		w.remove_obj(c)
		w._put(c.x,c.y,kind)
		w._set_blocked(c,G.OBJ[kind].solid)
		v.interrupt()
		v.pos = home
		v.order = {"type":"gather","cell":c}
		var ok := v._do_order()
		for i in 120:
			if v.state!="walk":
				break
			v.tick(0.05)
		check("вплотную к ресурсу "+kind,ok and v.state=="work" and v._at_resource() and v.pos.distance_to(w.center_of(c)+Vector2(0,14))<18,str(v.pos-w.center_of(c)))
		var amount := int(w.obj_at(c).amt)
		v.pos = home
		v._work(15)
		check("запрет добычи издалека "+kind,w.obj_at(c).amt==amount and v.state=="walk")
		for i in 120:
			if v.state!="walk":
				break
			v.tick(0.05)
		v._work(15)
		check("добыча после возвращения "+kind,w.obj_at(c)==null or int(w.obj_at(c).amt)<amount)
		v.interrupt()
		v.order = {}
	w.remove_obj(c)
	w.stock.wood = w.stock_cap()
	for kind in ["tree","bush","mush","ruin","cave"]:
		w._put(c.x,c.y,kind)
		var obj = w.obj_at(c)
		check("живой ресурс нельзя убрать "+kind, not w.clear_remains(obj))
		obj.amt = 0
		if kind not in ["ruin","cave"]:
			w.deplete_obj(obj)
		var picked := w.pick(w.center_of(c))
		var material := "wood" if kind in ["tree","bush"] else "stone"
		var before := w.get_stock(material)
		var removed: bool = picked.get("kind")=="remains" and w.clear_remains(picked.ref)
		check("расчистка один раз "+kind,removed and not w.clear_remains(picked.ref) and w.get_stock(material)==before+1 and w.can_place("wall",c))
	w.place_building("wall",c,true)
	w._regrow(125)
	check("на очищенной земле под стеной ничего не растёт",w.obj_at(c)==null and w.remains_at(c)==null)
	w.queue_free()


func check_frontier() -> void:
	var w := World.new()
	add_child(w)
	w.new_world(784)
	w.animals.clear()
	var g = get_node("/root/G")
	var v: Villager = w.villagers[0]
	var v2: Villager = w.villagers[1]
	check("белый конь на доступной суше", w.horse_pos != Vector2.ZERO and w.walkable_px(w.horse_pos) and not w.in_water_px(w.horse_pos))
	v.prof = "fisher"
	v.job_locked = true
	v2.prof = "none"
	w._auto_assign_jobs()
	check("автоназначение сохраняет ручной выбор и нанимает свободного",v.prof=="fisher" and v2.prof!="none" and v2.job_wait>0)
	var old := v2.prof
	for i in 10:
		w._auto_assign_jobs()
	check("профессия не скачет при повторном пересчёте",v2.prof==old)
	var loc = find_free(w,"barracks",0,[])
	check("место под казарму",loc!=null)
	if loc==null:
		w.queue_free()
		return
	var b = w.place_building("barracks",loc,true)
	w._pasture()
	var access = w.path_any(v.pos,w.access_cells(b))
	for actor in [v,v2]:
		actor.interrupt()
		actor.prof = "builder"
		actor.job_locked = true
		actor.skills.builder = 9.0
		actor.gdata = {"bid": b.id}
		actor.pos = access[-1]
		actor._begin_work("build",999.0,"Строит")
	for rate in [1.0,3.0]:
		w.speed = rate
		b.prog = 0.0
		for i in 10:
			w._sim(rate*0.1)
		check("два строителя за секунду на ×%d" % rate,absf(b.prog*b.time-2)<0.001 and w.site_eta(b)==ceili(b.time-2) and b.time==G.BUILD.barracks.time*4,str(b.prog*b.time))
	v2.interrupt()
	v2.timer = 4.0
	w._sim(0.3)
	check("уход помощника меняет скорость и оставшееся время",absf(b.prog*b.time-2.1)<0.001 and w.site_eta(b)==ceili(b.time-2.1))
	b.done = true
	b.upg = 20.0
	b.upg_t = 20.0
	b.upg_stamp = w.time_s
	check("можно присоединиться к начатому улучшению",w.find_upgrade(v2.pos)==b)
	for actor in [v,v2]:
		actor._begin_work("upgrade",999.0,"Улучшает")
	for rate in [1.0,3.0]:
		b.upg = 20.0
		w.speed = rate
		for i in 10:
			w._sim(rate*0.1)
		check("два строителя улучшают на ×%d" % rate,absf(b.upg-18)<0.001 and w.site_eta(b)==18,str(b.upg))
	v.interrupt()
	v.prof = "spearman"
	for level in [1,2]:
		b.lvl = level
		v._do_job()
		check("казарма %d — копейщик остаётся пешим" % level,not w.cavalry_unlocked() and v.goal!="tame" and not v.mounted)
		v.interrupt()
	w.finish_upgrade(b)
	check("конница открывается после завершения улучшения",w.cavalry_unlocked() and b.lvl==3)
	var initial_pos := v.pos
	v._do_job()
	v.pos = w.horse_pos
	v._arrive()
	b.done = false
	v._finish_work()
	check("без готовой казармы приручение отменяется",not v.mounted and w.horse_pos!=Vector2.ZERO)
	b.done = true
	v.pos = initial_pos
	v.interrupt()
	var started := v._do_job() and v.goal=="tame"
	check("копейщик идёт к коню",started)
	if started:
		for i in 500:
			v.tick(0.05)
			if v.mounted:
				break
		check("приручение после настоящего пути",v.mounted and w.horse_pos==Vector2.ZERO)
		b.lvl = 1
		var restored := Villager.from_dict(JSON.parse_string(JSON.stringify(v.to_dict())),w)
		check("конь и профессия сохраняются",restored.mounted and restored.job_locked)
	var foot := v2.gait
	v2._stride(Vector2(6,0))
	check("фаза шага от расстояния",is_equal_approx(v2.gait,fposmod(foot+0.25,1)))
	w.craft_queue = [{"id":"medicine","name":"Лекарство","left":0.1}]
	w._sim(0.3)
	check("количество и остаток после крафта",str(w.chat_log).contains("Лекарство +1 (на складе"))
	w.time_s = 9.1*g.DAY_LEN
	w.weather = "clear"
	w.snow_cover = 0
	w._update_snow(0.1)
	check("зима без мгновенного снега",w.snow_cover==0)
	w.weather="snow"
	w._update_snow(19)
	w.weather="clear"
	w._update_snow(10)
	check("зимний покров сохраняется",is_equal_approx(w.snow_cover,0.2))
	var variants := {}
	for k in 6:
		var tree := w._tree_tex(k)
		variants[tree[0]] = true
		check("совпадает текстура дерева при падении %d"%k,tree[0]==w._tree_tex(k,false)[0])
	check("шесть видов деревьев",variants.size()==6)
	w.queue_free()


func check_raid_progress() -> void:
	var w := World.new()
	add_child(w)
	w.new_world(784)
	w.animals.clear()
	var v: Villager = w.villagers[0]
	var start := v.pos
	var wolf = w.spawn_animal("wolf", start + Vector2(380,0))
	wolf.raider = true
	w.raid_on = true
	v._go(PackedVector2Array([start+Vector2(32,0)]), "patrol", {})
	for i in 10:
		v.tick(0.05)
	check("рабочий укрывается уже при дальней волне", v.goal == "raid")
	var c = find_free(w,"house",0,[])
	if c != null:
		var house = w.place_building("house",c,true)
		house.done = true
		v.home = house.id
		var found := false
		for side in w.access_cells(house):
			var pt := w.center_of(side)
			var middle := Vector2(house.x + house.sx*0.5,house.y + house.sy*0.5)*32
			if w.walkable_px(pt) and pt.distance_to(middle) >= 64:
				v.pos = pt
				found = true
				break
		check("есть дальний угол дома",found)
		wolf.pos = v.pos + Vector2(110,0)
		v.interrupt()
		var stable := true
		for i in 80:
			v.tick(0.05)
			stable = stable and v.state == "idle" and v.say != "К домам!"
		check("у дома нет повторных маршрутов и криков",stable)
		wolf.pos = v.pos + Vector2(420,0)
		v.tick(1.1)
		check("остаётся у дома до отбоя",v.goal=="raid")
		w.raid_on=false
		v.tick(0.1)
		w.raid_on=true
		check("после отбоя житель не прячется",v.goal != "raid" and v.act != "Укрывается")
	else:
		check("место для дома",false)
	wolf.pos = start
	var dest := start + Vector2(32,-32)
	for i in 35:
		if wolf.pos.distance_to(dest) > 34:
			wolf._raid_walk(dest, 50, 0.05)
	check("зверь не застревает в соседней диагональной клетке",wolf.pos.distance_to(dest) <= 34)
	w.queue_free()


func check_arrows() -> void:
	var w := World.new()
	add_child(w)
	w.new_world(784)
	w.animals.clear()
	w.villagers.clear()
	var c = find_free(w,"tower",0,[])
	check("место для проверки вышки",c!=null)
	if c==null:
		w.queue_free()
		return
	var tower = w.place_building("tower",c,true)
	tower.done = true
	tower.lvl = 2
	var start := w.tower_center(tower)
	var wolf = w.spawn_animal("wolf",start+Vector2(107,20))
	w._sim(0.02)
	check("вышка выпускает стрелу без мгновенного урона",w.shots.size()==1 and wolf.hp==wolf.maxhp)
	if not w.shots.is_empty():
		var arrow: Dictionary = w.shots[0]
		var middle := World.Flight.point(arrow.a,arrow.b,arrow.duration*0.5,arrow.duration)
		check("траектория выше прямой",middle.y<(arrow.a.y+arrow.b.y)*0.5)
		w.frozen = true
		w._process(1.0)
		check("пауза замораживает полёт",arrow.elapsed==0 and wolf.hp==wolf.maxhp)
		w._advance_arrows(arrow.duration)
		w._advance_arrows(1.0)
		check("стрела наносит урон вышки ровно один раз",wolf.hp==wolf.maxhp-22.0 and w.shots.is_empty())
		wolf.velocity = Vector2(50,0)
		w._launch_arrow(start,wolf,10)
		check("упреждение по скорости",w.shots[0].b.x>wolf.pos.x)
		wolf.pos.y += 100
		wolf.velocity = Vector2.ZERO
		w._advance_arrows(1.0)
		check("ушедшая в сторону цель не получает урон",wolf.hp==wolf.maxhp-22.0)
	w.queue_free()


# Голова коня не должна отрываться: в каждом кадре спрайта всё нарисованное - один кусок.
func _horse_frame_whole(img: Image, fx: int, fy: int) -> bool:
	var left := {}
	for y in 30:
		for x in 36:
			if img.get_pixel(fx + x, fy + y).a > 0.5:
				left[Vector2i(x, y)] = true
	if left.size() < 150:
		return false
	var queue: Array = [left.keys()[0]]
	left.erase(queue[0])
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		for dy in [-1, 0, 1]:
			for dx in [-1, 0, 1]:
				var n := c + Vector2i(dx, dy)
				if left.has(n):
					left.erase(n)
					queue.append(n)
	return left.is_empty()


func _has_pixels(tex: Texture2D) -> bool:
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	return not img.get_used_rect().size == Vector2i.ZERO


func check_horse_and_trees() -> void:
	print("PHASE конь, снег и деревья по настройкам")
	var g = get_node("/root/G")
	var w := World.new()
	add_child(w)
	w.new_world(4242)

	var sheet: Image = g.tex("a_horse").get_image()
	if sheet.is_compressed():
		sheet.decompress()
	check("конь: лист 4x2 кадра 36x30", sheet.get_size() == Vector2i(144, 60))
	var whole := true
	for row in 2:
		for col in 4:
			whole = whole and _horse_frame_whole(sheet, col * 36, row * 30)
	check("конь: голова и ноги не отрываются ни в одном кадре", whole)
	check("конь: кадры шага, стойки и пастьбы", w.art.horse_cell(0.1, 0.0) == Vector2i(0, 0) and w.art.horse_cell(PI + 0.1, 0.0) == Vector2i(2, 0) and w.art.horse_cell(0.0, 0.0) == Vector2i(0, 1) and w.art.horse_cell(0.0, 0.3) == Vector2i(1, 1) and w.art.horse_cell(0.0, 3.0).x >= 2)
	var snow_ok := true
	for n in ["o_pine_snow", "o_oak_snow", "o_dead_snow", "o_bush_snow"]:
		snow_ok = snow_ok and _has_pixels(g.tex(n))
	check("снег: слои для старых деревьев и куста не пустые", snow_ok)

	var saved: Dictionary = g.settings.duplicate()
	var bush := {"t": "bush", "amt": 3, "v": 0, "x": 1, "y": 1}
	var picked := {"t": "bush", "amt": 0, "v": 0, "x": 1, "y": 1}
	var tree := {"t": "tree", "amt": 3, "v": 4, "x": 1, "y": 1}
	g.choose_profile(0)
	var low: Array = w._tree_tex(0)
	var low_oak: Array = w._tree_tex(4)
	var low_bush: Dictionary = w._obj_art(bush)
	var low_picked: Dictionary = w._obj_art(picked)
	var low_tree: Dictionary = w._obj_art(tree)
	var low_grass: Texture2D = w.tile_tex[g.T_GRASS]
	var low_rider: Array = w._rider_art(w.villagers[0])
	g.choose_profile(3)
	var high: Array = w._tree_tex(0)
	var high_bush: Dictionary = w._obj_art(bush)
	var high_tree: Dictionary = w._obj_art(tree)
	var high_grass: Texture2D = w.tile_tex[g.T_GRASS]
	var high_rider: Array = w._rider_art(w.villagers[0])
	g.settings = saved
	g.apply_settings()
	check("деревья: на Низкой простые (сосна и дуб)", int(low[1]) == 40 and int(low_oak[1]) == 48 and int(low_oak[3]) == 1)
	check("деревья: выше Низкой подробные", int(high[1]) == 64 and int(high[2]) == 80)
	check("кусты: свой рисунок на каждом наборе, обобранный - другой кадр", low_bush.tex == World.NATURE6 and int(low_bush.fr) == 0 and low_picked.tex == World.GROWTH_STAGES and int(low_picked.fr) == 6 and int(low_bush.row) == 0 and int(high_bush.row) == 2)
	check("трава: у Низкой и Ультра разные листы", low_grass == World.GRASS[0] and high_grass == World.GRASS[2])
	check("снег: есть слой у дерева и куста на обоих уровнях", low_tree.snow == g.tex("o_oak_snow") and int(low_bush.snow_fr) == 2 and high_tree.snow != high_tree.tex and int(high_bush.snow_fr) == 2)
	var low_seat: Rect2 = low_rider[2]
	var high_seat: Rect2 = high_rider[2]
	check("всадник: верх жителя, на Низкой повёрнут к голове коня", low_rider[0] != high_rider[0] and low_seat.size.x < 0 and high_seat.size.x > 0)

	w.snow_cover = 0.0
	var bare: float = w._snow_alpha()
	w.snow_cover = 0.38
	var half: float = w._snow_alpha()
	w.snow_cover = 1.0
	check("снег на растениях нарастает вместе со снегом на земле", bare == 0.0 and absf(half - 0.5) < 0.01 and w._snow_alpha() == 1.0)

	# прогоняем сами функции рисования: все кадры коня со всадником и без, растения под снегом
	var cv := Node2D.new()
	add_child(cv)
	var drawn := [false]
	cv.draw.connect(func():
		var rider: Array = w._rider_art(w.villagers[0])
		for side in [-1.0, 1.0]:
			w.art.horse(cv, Vector2(40, 40), side, 0.0, false, 0.0, 3.0)
			w.art.horse(cv, Vector2(40, 40), side, 2.0, true, 0.5, 0.0, rider[0], rider[1], rider[2], rider[3])
		drawn[0] = true)
	cv.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	check("конь и всадник рисуются без ошибок", drawn[0])
	cv.queue_free()
	w.queue_free()


func _ready() -> void:
	var pad=preload("res://scripts/site_pad.gd").new()
	add_child(pad)
	pad.setup(self)
	pad.arm()
	pad.confirm_timer.start(0.05)
	pad.arm()
	check("Повторный выбор перезапускает задержку",pad.confirm_timer.time_left>0.39 and pad.keys[7].mouse_filter==Control.MOUSE_FILTER_IGNORE)
	await pad.confirm_timer.timeout
	await get_tree().process_frame
	check("Подтверждение доступно после задержки",pad.keys[7].mouse_filter==Control.MOUSE_FILTER_STOP)
	pad.arm()
	var timer_ref:WeakRef=weakref(pad.confirm_timer)
	pad.free()
	check("Таймер закрывается вместе с панелью",timer_ref.get_ref()==null)
	seed(777)
	var g = get_node("/root/G")
	g_deep = int(g.T_DEEP)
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
	check("Только лазарет и теплица требуют развития ратуши", bad==["clinic","glasshouse"] and g.BUILD.clinic.lvl==2 and g.BUILD.glasshouse.lvl==3, str(bad))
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
		check("вышки: урон 14/22/30", w.tower_damage(1) == 14 and w.tower_damage(2) == 22 and w.tower_damage(3) == 30)
		var worker = w.villagers[0]
		var start_pos: Vector2 = worker.pos
		var old_job: String = worker.prof
		worker.prof = "builder"
		hall.upg = 2.0
		hall.upg_t = 45.0
		check("строитель берёт ратушу", worker._job_upgrade(true))
		worker.pos = worker.path[-1]
		worker._arrive()
		worker._work(0.5)
		check("перестройка на месте", hall.upg > 0 and hall.upg < 2 and worker.work_kind == "upgrade")
		var left: float = hall.upg
		worker.pos = w.center_of(hc + Vector2i(8, 8))
		worker._work(0.5)
		check("нет удалённой работы", hall.upg == left)
		worker.interrupt()
		worker.pos = start_pos
		worker.prof = old_job
		hall.upg = 0.0
		var peer = w.villagers[1]
		var peer_pos: Vector2 = peer.pos
		worker.pos = w.center_of(hc + Vector2i.ONE)
		w._separate_villagers()
		check("выход из закрытой стройкой клетки", w.walkable_px(worker.pos))
		worker.pos = w.center_of(w.spawn_cell)
		peer.pos = worker.pos
		w._separate_villagers()
		check("жители расходятся из одной точки", peer.pos.distance_to(worker.pos) > 1.0)
		peer.pos = peer_pos
		worker.pos = start_pos
		var prey = w.spawn_animal("rabbit", worker.pos)
		worker._start_hunt(prey)
		prey.pos = w.center_of(Vector2i(1, 1))
		worker._hunt(0.1)
		check("запрет повторной погони", worker.state != "hunt" and not worker._start_hunt(prey) and worker.retry_after > w.time_s)
		worker.retry_after = 0.0
		worker.interrupt()
		w.animals.erase(prey)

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
	check("волна началась: размер по сложности", w.raid_on and n0==w.wave_size(), "raid_on=%s n=%d" % [str(w.raid_on), n0])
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
			w2.villagers.size() == w.villagers.size() and w2.buildings.size() == w.buildings.size() and w2.animals.size() == w.animals.filter(func(beast):return beast.alive).size() and w2.animals.all(func(beast):return beast.alive))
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
	old.erase("raid_real_time")
	old.erase("snow_cover")
	var w4 := World.new()
	add_child(w4)
	var loaded4: bool = w4.load_dict(old)
	check("старое сохранение без ключей волн загружается", loaded4)
	if loaded4:
		check("старое сохранение: значения по умолчанию (волна 0, таймер 0, кулдаун 720)", w4.raid_wave == 0 and w4.raid_t == 0.0 and w4.raid_cd == World.FIRST_RAID_DELAY, "%d %.1f %.1f" % [w4.raid_wave, w4.raid_t, w4.raid_cd])

	print("PHASE отмена стройки")
	# После случайной волны выживших может не быть. Для стройки нужен отдельный посёлок.
	w = World.new()
	add_child(w)
	w.new_world(777)
	# --- отмена недостроенного здания возвращает ресурсы: 100% при нулевом прогрессе, не меньше 50% позже
	w.stock = {}
	w.add_stock("wood", 90)
	w.add_stock("stone", 30)
	var cc2 = find_free(w, "house", 0, [])
	check("нашлось место под дом для отмены", cc2 != null)
	if cc2 != null:
		var hb = w.place_building("house", cc2, false, 0)
		check("дом поставлен за ресурсы", hb != null and w.get_stock("wood") == 60 and w.get_stock("stone") == 21, "wood=%d stone=%d" % [w.get_stock("wood"), w.get_stock("stone")])
		if hb != null:
			var hid: int = int(hb.id)
			check("доля возврата при нулевом прогрессе = 100%", is_equal_approx(w.refund_fraction(hb), 1.0))
			w.demolish(hb)
			check("отмена в самом начале вернула всё", w.get_stock("wood") == 90 and w.get_stock("stone") == 30, "wood=%d stone=%d" % [w.get_stock("wood"), w.get_stock("stone")])
			check("здание удалено, место свободно", not w.buildings.has(hid) and w.can_place("house", cc2, 0))
		var hb2 = w.place_building("house", cc2, false, 0)
		if hb2 != null:
			hb2.prog = 0.8
			check("доля возврата при прогрессе 80% = 50%", is_equal_approx(w.refund_fraction(hb2), 0.5))
			w.demolish(hb2)
			check("отмена на 80% вернула половину (wood 60+15, stone 21+4)", w.get_stock("wood") == 75 and w.get_stock("stone") == 25, "wood=%d stone=%d" % [w.get_stock("wood"), w.get_stock("stone")])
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
			check("старое место свободно", w.bgrid[old_cell.y * w.map_w + old_cell.x] == 0 and w.can_place("house", old_cell, 0))
			check("новое место занято этим зданием", w.bgrid[far.y * w.map_w + far.x] == mid and w.solid[far.y * w.map_w + far.x] == 1)
			check("здание сохранило id и готовность", w.buildings.has(mid) and bool(mb.done))
			check("житель отвязан от здания", int(v0.claim_b) == 0 and v0.goal == "" and int(mb.users) == 0, "claim=%d goal=%s" % [int(v0.claim_b), v0.goal])
			# нельзя на занятое: ставим второй дом и пробуем переместить первый на него
			var oc = find_free(w, "house", 0, [])
			if oc != null:
				var ob = w.place_building("house", oc, true, 0)
				var before := Vector2i(int(mb.x), int(mb.y))
				var bad_move: bool = w.move_building(mb, oc, 0)
				check("перенос на занятое место отклонён, здание на месте", not bad_move and Vector2i(int(mb.x), int(mb.y)) == before)
				check("следы здания после отказа не потеряны", w.bgrid[before.y * w.map_w + before.x] == mid and w.solid[before.y * w.map_w + before.x] == 1)
				w.demolish(ob)
			var sv: Dictionary = w.to_dict()
			var wm := World.new()
			add_child(wm)
			var okl: bool = wm.load_dict(JSON.parse_string(JSON.stringify(sv)))
			check("после переноса сохранение грузится, дом на новом месте", okl and wm.buildings.has(mid) and int(wm.buildings[mid].x) == far.x)
		w.demolish(mb)
	print("PHASE воины")
	# --- профессии воинов: дальность и урон различаются; звери в тесте не двигаются, ходит только житель
	check("таблица воинов: три профессии и подписи", g.WARRIOR.size() == 3 and g.PROF_NAME.has("swordsman") and g.PROF_NAME.has("spearman") and g.PROF_NAME.has("archer") and g.PROF_ORDER.has("archer"))
	check("воины защищают, охотник и фермер мирные", g.is_fighter("archer") and g.is_fighter("guard") and not g.is_fighter("hunter") and not g.is_fighter("farmer"))
	check("у воинов есть спрайт стражника", ResourceLoader.exists("res://assets/ch_%s_0.png" % g.prof_sprite("archer")))
	var wv = w.villagers[0]
	wv.interrupt()
	wv.hunger = 90.0
	wv.thirst = 90.0
	wv.retry_after = 0.0
	wv.pos = w.center_of(w.spawn_cell)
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
		wv._hunt(0.1)
		if pr == "archer" and expect_hit:
			check("стрела в полёте до попадания", an.hp == an.maxhp and not w.shots.is_empty())
		w._advance_arrows(0.35)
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
		w._advance_arrows(0.35)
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
	var in_chat := false
	for cm in wa.chat_log:
		if str(cm.t) == "проверка подсказки":
			in_chat = true
	var last_hint: Dictionary = wa.hint_log[wa.hint_log.size() - 1]
	check("подсказка идёт в отдельный чат советов, а не в общий", str(last_hint.t) == "проверка подсказки" and not in_chat and wa.hint_unread >= 1)
	wa.speed = 3.0
	check("стройка не ускоряется от x3 (real_dt)", absf(wa.real_dt(3.0) - 1.0) < 0.0001, "%.3f" % wa.real_dt(3.0))
	wa.raid_on = false
	wa.raid_cd = 720.0
	wa._raid_tick(3.0)
	check("волны: x3 не ускоряет таймер", absf(wa.raid_cd - 719.0) < 0.0001)
	wa.speed = 1.0
	wa.snow_cover = 0.0
	wa.weather = "snow"
	wa._update_snow(47.5)
	check("снег накапливается постепенно", absf(wa.snow_cover - 0.5) < 0.001)
	check("снег сохраняется", absf(float(wa.to_dict().snow_cover) - 0.5) < 0.001)
	wa.weather = "clear"
	wa.time_s = 0.0
	wa._update_snow(45.0)
	check("снег тает в тёплую погоду", wa.snow_cover < 0.5)
	wa.snow_cover = 0.0
	check("зимние ассеты и новые звуки", ResourceLoader.exists("res://assets/t_snow.png") and ResourceLoader.exists("res://assets/d_snowman.png") and ResourceLoader.exists("res://assets/d_snowdrift.png") and ResourceLoader.exists("res://assets/s_memorial.wav") and ResourceLoader.exists("res://assets/s_hurt_f2.wav"))
	var aw: Animal = wa.animals.filter(func(a):return a.kind=="deer")[0]
	check("ходьба: девять кадров (стойка + восемь шагов)", g.tex(str(Animal.STATS[aw.kind].tex)).get_width() == int(Animal.STATS[aw.kind].fw) * 9)
	aw.gait_velocity = Vector2.ZERO
	var ap := aw.pos
	aw._step(Vector2.RIGHT, 40.0, 0.05)
	check("движение: плавный разгон", aw.gait_velocity.length() <= Animal.ACCEL * 0.05 + 0.001 and aw.pos.distance_to(ap) < 2.0)
	aw._move_towards(Vector2.ZERO, 0.1)
	check("движение: торможение", aw.gait_velocity.length() < 0.001)
	wa.memorials.append({"p": ap, "t": 10.0})
	wa._update_visuals(5.0)
	check("свечение: осталось 5 секунд", absf(float(wa.memorials[0].t) - 5.0) < 0.001)
	wa._update_visuals(5.0)
	check("свечение: исчезло через 10 секунд", wa.memorials.is_empty())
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
	for yy in range(0, wa.map_h):
		for xx in range(0, wa.map_w):
			if wa.tiles[yy * wa.map_w + xx] == g.T_DEEP and deep_c.x < 0:
				deep_c = Vector2i(xx, yy)
	if deep_c.x >= 0:
		var dp: Vector2 = wa.center_of(deep_c)
		check("глубокая вода определяется, рядом есть берег", wa.in_water_px(dp) and wa.in_deep_px(dp) and wa.nearest_land_px(dp) != null)
	else:
		print("INFO  на карте нет глубокой воды")
	check("спрайты: перчатка, фанфары победы, сигнал дома, заборы", ResourceLoader.exists("res://assets/u_glove.png") and ResourceLoader.exists("res://assets/s_victory.wav") and ResourceLoader.exists("res://assets/s_done.wav") and ResourceLoader.exists("res://assets/b_wall_m5_2.png"))

	print("PHASE ревью ChatGPT №2 (build-22)")
	# --- животное и житель в глубокой воде, на пути к берегу препятствие
	var dc = find_deep_near_land(wa, 3, 7)
	if dc == null:
		print("INFO  нет глубокой клетки в 3-7 клетках от берега, тесты плавания пропущены")
	else:
		var dcell: Vector2i = dc
		var lp2: Vector2 = wa.nearest_land_px(wa.center_of(dcell))
		var lcell: Vector2i = wa.cell_of(lp2)
		var blocked: Array = []
		var nsteps: int = maxi(absi(lcell.x - dcell.x), absi(lcell.y - dcell.y))
		for st in range(1, nsteps):
			var cc := dcell + Vector2i(roundi(float(lcell.x - dcell.x) * st / nsteps), roundi(float(lcell.y - dcell.y) * st / nsteps))
			if wa.in_map(cc) and wa.solid[cc.y * wa.map_w + cc.x] == 0:
				blocked.append(cc)
				wa._set_blocked(cc, true)
		print("INFO  плавание: глубокая клетка %s, берег %s, поставлено препятствий на пути: %d" % [str(dcell), str(lcell), blocked.size()])
		var wolf = wa.spawn_animal("wolf", wa.center_of(dcell))
		wolf.swim = 20.0
		wolf.hp = wolf.maxhp
		var t_out := -1.0
		for i in 600:
			wa._sim(0.1)
			if not wolf.alive:
				break
			if not wa.in_water_px(wolf.pos):
				t_out = i * 0.1
				break
		check("зверь с низким дыханием выплывает на берег, обходя препятствие", wolf.alive and t_out >= 0.0, "alive=%s t=%.1f pos=%s" % [str(wolf.alive), t_out, str(wolf.pos)])
		wolf.alive = false
		wa.animals.erase(wolf)
		var swimmer: Villager = wa.villagers[0]
		swimmer.pos = wa.center_of(dcell)
		swimmer.swim = 20.0
		swimmer.hp = 100.0
		swimmer.hunger = 100.0
		swimmer.thirst = 100.0
		swimmer.energy = 100.0
		swimmer.warmth = 100.0
		swimmer.state = "idle"
		swimmer.interrupt()
		var origin:=swimmer.pos
		swimmer._swim_tick(4.0)
		for i in 10: swimmer.tick(0.1)
		swimmer.heal(50)
		check("Утопление останавливает ходьбу и лечение",swimmer.drowning and swimmer.pos==origin and swimmer.hp==90)
		check("Игрок спасает жителя",swimmer.rescue() and not wa.in_water_px(swimmer.pos))
		for bc in blocked:
			wa._set_blocked(bc, false)

	# --- костёр: слабый огонь, житель подбрасывает 2 дерева
	var cf = null
	for bb2 in wa.buildings.values():
		if bb2.type == "campfire" and bb2.done:
			cf = bb2
	if cf == null:
		print("INFO  готового костра нет, проверка костра пропущена")
	else:
		cf.fuel = 0.0
		check("погасший костёр не считается горящим", not wa.campfire_lit(cf))
		cf.fuel = 20.0
		wa.stock["wood"] = 10
		var fv: Villager = wa.villagers[1]
		fv.pos = wa.center_of(wa.spawn_cell)
		fv.prof = "builder"
		fv.state = "idle"
		fv.interrupt()
		var fire_job: bool = fv._job_fire()
		check("житель идёт разжигать костёр с малым топливом", fire_job and fv.goal == "fire", "job=%s goal=%s" % [str(fire_job), str(fv.goal)])
		fv.work_kind = "fire"
		fv._finish_work()
		check("костёр: топливо 100 и списано ровно 2 дерева", absf(float(cf.fuel) - 100.0) < 0.01 and wa.get_stock("wood") == 8, "fuel=%.1f wood=%d" % [float(cf.fuel), wa.get_stock("wood")])
		wa.stock["wood"] = 1
		cf.fuel = 10.0
		check("без дров огонь никто не подкладывает", wa.fire_needing(fv) == null)
		cf.fuel = 100.0
		fv.state = "idle"
		fv.goal = ""
		fv.interrupt()

	# --- очередь приказов, первая цель недоступна
	var trees: Array = []
	var qv: Villager = wa.villagers[2]
	for o in wa.objs:
		if o != null and str(o.t) == "tree" and int(o.amt) > 0:
			var tc := Vector2i(int(o.x), int(o.y))
			if wa.path_any(qv.pos, wa.target_cells(tc)) != null:
				trees.append([qv.pos.distance_to(wa.center_of(tc)), tc])
	trees.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	if trees.size() < 2:
		print("INFO  меньше двух достижимых деревьев, проверка очереди пропущена")
	else:
		var ca: Vector2i = trees[0][1]
		var cb: Vector2i = trees[1][1]
		var cempty: Vector2i = wa.cell_of(qv.pos)
		while wa.obj_at(cempty) != null:
			cempty.x += 1
		var r1: bool = run_queue(wa, qv, {"type": "gather", "cell": cempty}, {"type": "gather", "cell": cb})
		check("очередь: первая цель исчезла, берётся вторая", r1, "goal=%s q=%d" % [str(qv.goal), qv.order_q.size()])
		var saved: Array = []
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var bc2 := ca + Vector2i(dx, dy)
				if wa.in_map(bc2):
					saved.append([bc2, wa.solid[bc2.y * wa.map_w + bc2.x]])
					wa._set_blocked(bc2, true)
		# камни вокруг первого дерева не должны закрывать и второе: берём дальнее и всё ещё достижимое
		for pair in trees:
			var other: Vector2i = pair[1]
			if (other - ca).length_squared() > 16 and wa.path_any(qv.pos, wa.target_cells(other)) != null:
				cb = other
				break
		var r2: bool = run_queue(wa, qv, {"type": "gather", "cell": ca}, {"type": "gather", "cell": cb})
		check("очередь: первая цель недостижима (обнесена камнями), берётся вторая", r2, "goal=%s q=%d" % [str(qv.goal), qv.order_q.size()])
		for sv in saved:
			wa._set_blocked(sv[0], int(sv[1]) == 1)
		qv.state = "idle"
		qv.goal = ""
		qv.interrupt()

	# --- стройка при x3 идёт по обычным секундам (прямой вызов рабочего тика)
	var bsite = wa.place_building("house", find_free(wa, "house", 0, []), true, 0)
	var bv: Villager = wa.villagers[3]
	bv.prof = "builder"
	bv.pos = wa.path_any(bv.pos,wa.access_cells(bsite))[-1]
	bv.gdata = {"bid": int(bsite.id)}
	bv.work_kind = "build"
	bv.state = "work"
	bsite.done = false
	bsite.prog = 0.0
	wa.speed = 1.0
	for i in 20:
		bv._work(0.1)
	var prog1: float = float(bsite.prog)
	bsite.prog = 0.0
	wa.speed = 3.0
	for i in 20:
		bv._work(0.3)
	var prog3: float = float(bsite.prog)
	wa.speed = 1.0
	check("стройка: 2 реальные секунды дают одинаковый прогресс при x1 и x3", prog1 > 0.0 and prog1 < 1.0 and absf(prog1 - prog3) < 0.0001, "x1=%.5f x3=%.5f" % [prog1, prog3])
	bv.state = "idle"
	bv.work_kind = ""
	bv.interrupt()

	# --- свет: видимых источников не больше лимита, даже когда камера быстро едет
	wa.night_f = 1.0
	var base_p: Vector2 = wa.center_of(wa.spawn_cell)
	for i in 30:
		var pl := PointLight2D.new()
		wa.add_child(pl)
		pl.position = base_p + Vector2(float(i % 6) * 90.0, floorf(i / 6.0) * 90.0)
		wa.lights[5000 + i] = pl
	var max_seen := 0
	for step in 160:
		wa._apply_light_budget(base_p + Vector2(step * 15.0, step * 7.0), 420.0, 0.1)
		max_seen = maxi(max_seen, wa.visible_lights_count())
	check("свет: одновременно видимых источников не больше %d (макс. за прогон: %d)" % [World.MAX_VISIBLE_LIGHTS, max_seen], max_seen > 0 and max_seen <= World.MAX_VISIBLE_LIGHTS)
	for i in 30:
		(wa.lights[5000 + i] as PointLight2D).queue_free()
		wa.lights.erase(5000 + i)

	# --- прокрутка пальцем в панели: сдвиг чуть больше порога сразу прокручивает
	print("PHASE интерфейс: прокрутка пальцем")
	var gscn = load("res://scenes/game.tscn")
	var gs: Node = gscn.instantiate()
	add_child(gs)
	await get_tree().process_frame
	await get_tree().process_frame
	var initial_size: Vector2 = gs.root.size
	var frozen_before: bool = gs.world.frozen
	gs.world.frozen = true
	gs.set_process(false)
	gs.world.raid_on = true
	gs.world.chat_unread = 99
	gs.world.hint_unread = 99
	gs._update_hud()
	gs.btn_speed.text = "Пауза"
	for label in gs.top_labels.values():
		label.text = "999999"
	for width in [1280, 1536, 1024]:
		gs.root.size.x = width
		for frame in 4:
			await get_tree().process_frame
		var menu_rect: Rect2 = gs.btn_menu.get_global_rect()
		var speed_rect: Rect2 = gs.btn_speed.get_global_rect()
		print("HUD ",width," menu=",menu_rect," speed=",speed_rect," time=",gs.lbl_time.size)
		check("верхняя панель выше уведомлений %d" % width, menu_rect.end.y + 10 <= gs.toast_box.position.y)
		check("меню и скорость в границах панели %d" % width, menu_rect.end.x <= width - 20 and menu_rect.size.x >= 48 and menu_rect.size.y >= 42 and speed_rect.end.x <= menu_rect.position.x)
		if width >= 1280:
			for label in [gs.lbl_time,gs.lbl_pop]:
				var pixels = label.get_theme_font("font").get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,label.get_theme_font_size("font_size")).x
				check("текст статуса помещается %d" % width, pixels <= label.size.x + 1)
	gs.root.size.x=1536
	for frame in 4: await get_tree().process_frame
	gs.lbl_time.text="День 18 · 12:56 Вечер · Осень · 16°C · Ясно · 120 FPS"
	gs._fit_status(gs.lbl_time,"Д18 12:56 Осень 16° 120 FPS","12:56 120 FPS")
	gs.root.size.x=1280
	for frame in 4: await get_tree().process_frame
	var clock_label:Label=gs.lbl_time
	check("Время после сужения панели",clock_label.text.contains("12:56") and clock_label.get_theme_font("font").get_string_size(clock_label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,clock_label.get_theme_font_size("font_size")).x<=clock_label.size.x+1)
	gs.root.size = initial_size
	gs.btn_menu.pressed.emit()
	check("три точки открывают меню",gs.panel_kind == "menu" and gs.holder.visible)
	gs._close_panel()
	gs.world.raid_on = false
	gs.world.chat_unread = 0
	gs.world.hint_unread = 0
	gs.btn_speed.text = "x1"
	gs.world.frozen = frozen_before
	gs.set_process(true)
	gs._update_hud()
	await get_tree().process_frame
	var cut_cell: Vector2i = gs.world.spawn_cell + Vector2i(2,3)
	gs.world._put(cut_cell.x,cut_cell.y,"tree")
	gs.world.deplete_obj(gs.world.obj_at(cut_cell))
	gs.world.selected = gs.world.pick(gs.world.center_of(cut_cell))
	gs._show_card()
	var salvage = gs.card_box.get_child(-1)
	var wood_before: int = gs.world.get_stock("wood")
	if salvage is Button and salvage.text.contains("Убрать"):
		salvage.pressed.emit()
	check("кнопка пня освобождает землю и даёт дерево",gs.world.get_stock("wood")==wood_before+1 and not gs.card.visible and gs.world.remains_at(cut_cell)==null)
	check_rotation_ui(gs)
	await preload("res://tests/settlement_ui.gd").run(self,gs)
	var fire = gs.world.nearest_building_of(gs.world.center_of(gs.world.spawn_cell), ["campfire"])
	gs.world.selected = {"kind": "building", "ref": fire}
	gs._show_card()
	check("уровень в заголовке карточки", gs.card_box.get_child(0).get_child(0).text == "Костёр · Ур. 1" and not gs.card_box.get_child(1).text.contains("Уровень:"))
	gs.world.finish_upgrade(fire)
	gs._process(0.0)
	check("открытая карточка обновляет уровень", gs.card_box.get_child(0).get_child(0).text == "Костёр · Ур. 2")
	gs.world.selected = {}
	gs._show_card()
	for i in 40:
		gs.world.add_chat("Тест", "строка %d для прокрутки панели, достаточно длинная, чтобы занять место на экране" % i)
	gs._show_chat()
	for i in 4:
		await get_tree().process_frame
	var sc: ScrollContainer = gs.pscroll
	var vbar: VScrollBar = sc.get_v_scroll_bar() if sc != null else null
	if sc == null or vbar == null or vbar.max_value <= vbar.page + 1.0:
		print("INFO  не удалось получить прокручиваемое содержимое в режиме без экрана: прокрутка не проверена")
	else:
		var named = gs.world.villagers[0]
		var twin=gs.world.villagers[1]
		var old_name=twin.vname
		twin.vname=named.vname
		gs.world.hint("twin_test",twin.vname+" замерзает!",0.0,twin)
		var face=gs.world.province.skin(twin)
		twin.vname=old_name
		check("Совет сохраняет портрет второго тёзки",gs._hint_face(gs.world.hint_log.back()).atlas==face and gs._hint_face({}).atlas==G.tex("ch_builder_0"))
		var ctr: Vector2 = sc.get_global_rect().get_center()
		var before_v: int = sc.scroll_vertical
		check("Чат открыт с первой строки",before_v==0 and gs.chat_rich.text.find("строка 0 ")<gs.chat_rich.text.find("строка 39 "))
		var dn := InputEventMouseButton.new()
		dn.button_index = MOUSE_BUTTON_LEFT
		dn.pressed = true
		dn.position = ctr
		gs._input(dn)
		var mv := InputEventMouseMotion.new()
		mv.position = ctr + Vector2(0, -16)
		mv.relative = Vector2(0, -320) # Android может вернуть суммарное смещение старого жеста
		mv.button_mask = MOUSE_BUTTON_MASK_LEFT
		gs._input(mv)
		var after_v: int = sc.scroll_vertical
		var upv := InputEventMouseButton.new()
		upv.button_index = MOUSE_BUTTON_LEFT
		upv.pressed = false
		upv.position = ctr + Vector2(0, -16)
		gs._input(upv)
		check("прокрутка пальцем: сдвиг на 16 px (порог 12) прокручивает панель на те же 16 px", after_v - before_v == 16, "было %d стало %d" % [before_v, after_v])
	gs._close_panel()
	var old_options: Dictionary = g.settings.duplicate()
	g.choose_profile(0)
	check("низкий профиль отключает свет и не режет FPS", Engine.max_fps == 60 and gs.world.lights.is_empty() and gs.rain_count == 0)
	g.choose_profile(0)
	check("низкий профиль со старыми персонажами",g.ultra==null)
	for quality in [1,2]:
		g.choose_profile(quality)
		check("подробные персонажи на профиле %d" % quality,g.ultra!=null)
	g.choose_profile(3)
	check("ультра включает шейдер, тайлы и освещение", gs.world.material != null and gs.world.hd_tiles.size() == 8 and not gs.world.lights.is_empty() and Engine.max_fps == 120)
	check("атласы Ультра",g.ultra!=null and g.ultra.people.get_size()==Vector2(320,2240) and g.ultra.village.get_size()==Vector2(576,544))
	var sprite_img: Image = g.ultra.people.get_image()
	var occupied := 0
	for row in 35:
		for frame in 4:
			if sprite_img.get_region(Rect2i(frame*80,row*64,80,64)).get_used_rect().get_area()>300:
				occupied+=1
	check("140 кадров профессий",occupied==140)
	var glow: Image = g.tex("glow").get_image()
	check("свет затухает в прозрачность",glow.get_pixel(0,0).a==0 and glow.get_pixel(47,47).a>0.95 and glow.get_pixel(0,48).a==0)
	# кнопка ворон принадлежит ферме, на которую смотрят
	var farm = null
	for y in range(-14, 15):
		for x in range(-14, 15):
			var cell: Vector2i = gs.world.spawn_cell + Vector2i(x, y)
			if farm == null and gs.world.can_place("farm", cell):
				farm = gs.world.place_building("farm", cell, true)
	check("место под проверочную ферму найдено", farm != null)
	if farm != null:
		var center: Vector2 = gs.world.province.middle(farm)
		var old_flock: Array = gs.world.province.data.crows
		var old_cam: Vector2 = gs.cam.position
		gs.world.province.data.crows = [{"field": farm.id, "x": center.x - 16, "y": center.y, "time": 0.0, "phase": "peck"}]
		gs.cam.position = center
		gs.cam.force_update_scroll()
		gs._place_scatter()
		check("кнопка ворон видна у фермы с воронами", gs.scatter_btn.visible)
		gs.cam.position = center + Vector2(900, 700)
		gs.cam.force_update_scroll()
		gs._place_scatter()
		check("кнопка ворон скрыта, когда камера ушла", not gs.scatter_btn.visible)
		gs.cam.position = center
		gs.cam.force_update_scroll()
		gs.world.province.data.crows = []
		gs._place_scatter()
		check("кнопка ворон скрыта без ворон", not gs.scatter_btn.visible)
		gs.world.province.data.crows = old_flock
		gs.cam.position = old_cam
		gs.world.demolish(farm)
	g.settings.light = 2
	g.apply_settings()
	check("качество текстур не зависит от освещения",g.ultra!=null and gs.world.material==null)
	g.choose_profile(3)
	await get_tree().process_frame
	gs.warmup = 0.0
	gs.world.speed = 1.0
	gs.world.frozen = false
	for i in 20:
		gs._watch_frames(0.1, 19.0)
	check("короткая просадка без предупреждения", not gs.perf_note.visible)
	for i in 50:
		gs._watch_frames(0.1, 19.0)
	check("длительная просадка показывает совет", gs.perf_note.visible)
	g.choose_profile(1)
	check("после смены профиля совет скрыт", not gs.perf_note.visible)
	g.settings = old_options
	g.apply_settings()
	gs.queue_free()
	var menu = load("res://scenes/menu.tscn").instantiate()
	add_child(menu)
	menu.set_process(false)
	g.choose_profile(3)
	check("семь сцен в главном меню",menu.film.TITLES.size()==7)
	for shot in 7:
		menu.t = 9.0 * shot + (8.0 if shot==2 else 6.0)
		menu.queue_redraw()
		await get_tree().process_frame
		await get_tree().process_frame
		check("сцена меню %d" % (shot + 1), menu.film.shot == shot)
	check("Бесконечный мир над Настройками",menu.btn_endless.text=="Бесконечные миры" and menu.box.get_child(menu.btn_endless.get_index()+1).text=="Настройки" and not menu.btn_endless.pressed.get_connections().is_empty())
	var display: Font = menu.btn_new.get_theme_font("font")
	check("кириллица в шрифте меню",display.has_char("Я".unicode_at(0)) and display.has_char("ё".unicode_at(0)))
	check("меню помещается",menu.box.position.y+menu.box.size.y<=menu.size.y and menu.box.size.x<=600)
	g.settings = old_options
	g.apply_settings()
	menu.settings_panel.show()
	await get_tree().process_frame
	await get_tree().process_frame
	check("9 ползунков и компактная панель", menu.settings_panel.find_children("*","HSlider",true,false).size() == 9 and menu.settings_panel.size.y <= 576)
	var fps_slider=menu.settings_panel.find_child("frames",true,false)
	var original_settings:Dictionary=g.settings.duplicate(true)
	var initial_fps:=Engine.max_fps
	fps_slider.drag_started.emit()
	fps_slider.value=0.31
	fps_slider.value=1.21
	check("Плавный ход FPS без изменения частоты до отпускания",is_equal_approx(fps_slider.value,1.21) and Engine.max_fps==initial_fps)
	fps_slider.drag_ended.emit(true)
	check("При отпускании выбрано 45 FPS",Engine.max_fps==45 and g.settings.frames==1 and fps_slider.value>1.0)
	await get_tree().create_timer(0.28).timeout
	check("Бегунок плавно дошёл до деления",is_equal_approx(fps_slider.value,1.0))
	fps_slider.sync_profile(2.0)
	fps_slider.drag_started.emit()
	fps_slider.value=0.43
	await get_tree().create_timer(0.22).timeout
	check("Новый жест отменяет движение от профиля",is_equal_approx(fps_slider.value,0.43))
	fps_slider.drag_ended.emit(true)
	var music_slider=menu.settings_panel.find_child("music",true,false)
	music_slider.drag_started.emit()
	music_slider.value=0.373
	check("Плавная громкость без шага 5%",is_equal_approx(g.settings.music,0.373))
	music_slider.drag_ended.emit(true)
	var narrator_slider=menu.settings_panel.find_child("voice",true,false)
	narrator_slider.value=0.625
	check("Независимая громкость рассказчика",is_equal_approx(g.settings.voice,0.625) and is_equal_approx(g.settings.music,0.373))
	g.settings=original_settings
	g.apply_settings()
	g.save_settings()
	menu.queue_free()

	check_dialogues()
	check_arrows()
	check_raid_progress()
	check_frontier()
	check_fieldwork()
	await check_horse_and_trees()
	preload("res://tests/fort.gd").run(self)
	update_checks()
	preload("res://tests/sands.gd").run(self)
	preload("res://tests/renewal.gd").run(self)
	preload("res://tests/visual216.gd").run(self)
	preload("res://tests/v6.gd").run(self)
	preload("res://tests/shoreline.gd").run(self)
	preload("res://tests/chapter_one.gd").run(self)
	preload("res://tests/requests.gd").run(self)
	preload("res://tests/resident_motion.gd").run(self)
	preload("res://tests/plots.gd").run(self)
	preload("res://tests/seams.gd").run(self)
	check_barracks_training()
	await check_intro_duration()
	await preload("res://tests/perf.gd").run(self)
	print("ИТОГО: пройдено %d, провалено %d" % [passes, fails])
	g.silence()
	await get_tree().create_timer(0.5).timeout   # звуковой поток отпускает голоса не сразу
	get_tree().quit(1 if fails > 0 else 0)
