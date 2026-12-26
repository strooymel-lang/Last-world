extends Node
# Большое поселение: 14 домов, 12 башен, 60 жителей, 460 зверей и 80 врагов, дождь и зима.
# Только общий для сравниваемых версий код. Числа программного рендера - не FPS телефона.

func _ready() -> void:
	_run()

func _run() -> void:
	await get_tree().process_frame
	seed(778)
	var gs: Node = load("res://scenes/game.tscn").instantiate()
	add_child(gs)
	for i in 5: await get_tree().process_frame
	var w: World = gs.world
	G.choose_profile(3)
	w.new_world(4242, true, true)
	var sp: Vector2i = w.spawn_cell
	w.revealed.fill(1)
	for want in [["house", 14], ["tower", 12]]:
		var have: int = w.buildings.values().filter(func(b): return b.type == want[0]).size()
		for r in range(4, 40):
			for y in range(-r, r + 1):
				for x in range(-r, r + 1):
					if have >= want[1] or maxi(absi(x), absi(y)) != r: continue
					var c := sp + Vector2i(x, y)
					if w.can_place(want[0], c):
						var b = w.place_building(want[0], c, true)
						if b != null:
							b.done = true
							have += 1
		print("BENCH город %s: %d" % [want[0], have])
	for b in w.buildings.values():
		b.done = true
		b.prog = 1.0
	while w.villagers.size() < 60:
		w.add_villager(sp + Vector2i(w.villagers.size() % 9 - 4, w.villagers.size() / 9 - 3), "none")
	var land := ["sheep", "deer", "fox", "ram", "boar", "rabbit", "deer", "rabbit"]
	var tries := 0
	while w.animals.size() < 460 and tries < 30000:
		tries += 1
		var c := Vector2i(randi_range(5, World.W - 6), randi_range(5, World.H - 6))
		var i := c.y * World.W + c.x
		if w.solid[i] == 1 or w.tiles[i] <= G.T_SHALLOW: continue
		w.spawn_animal(land[w.animals.size() % land.size()], w.center_of(c))
	for j in 80:
		var at: Vector2 = w.center_of(sp) + Vector2.from_angle(TAU * j / 80.0) * (560.0 + 24.0 * (j % 3))
		var a = w.spawn_animal("wolf", at)
		a.raider = true
		a.enemy = ["pike", "bow", "rider", "pike", "bow"][j % 5]
		a.rhome = at
		a.maxhp = 100000.0
		a.hp = 100000.0
		a.march_delay = 1.0e9   # враги стоят и никого не убивают: населённость не меняется
	w.raid_on = true
	w.raid_wave = 8
	gs.cam.position = w.center_of(sp)
	for scene in [["дождь", "rain", 3.45, 0.0], ["зима", "snow", 9.5, 1.0]]:
		w.time_s = G.DAY_LEN * scene[2]
		w.weather = scene[1]
		w.weather_t = 100000.0
		w.snow_cover = scene[3]
		for quality in [[3, "ультра"], [1, "средняя"], [0, "низкая"]]:
			G.choose_profile(quality[0])
			Engine.max_fps = 0
			for view in [[1.8, "вблизи"], [0.55, "далеко"]]:
				gs.cam.zoom = Vector2(view[0], view[0])
				w._clear_chunks()
				w.speed = 1.0
				for i in 40: await get_tree().process_frame
				var line := "BENCH город %s %s %s:" % [scene[0], quality[1], view[1]]
				for speed in [1.0, 2.0, 3.0]:
					w.speed = speed
					for v in w.villagers:
						v.hp = v.hp_limit()
						v.thirst = 100.0
						v.warmth = 100.0
						v.hunger = 100.0
					var start := Time.get_ticks_usec()
					for i in 60: await get_tree().process_frame
					line += " x%d %.2f мс" % [int(speed), float(Time.get_ticks_usec() - start) / 60000.0]
				print(line)
	print("BENCH город остаток: жителей %d, зверей и врагов %d" % [w.villagers.size(), w.animals.size()])
	if G.has_method("silence"): G.call("silence")
	await get_tree().create_timer(0.5).timeout
	get_tree().quit()
