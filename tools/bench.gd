extends Node
# Одна и та же тяжёлая сцена для сравнения версий: 60 жителей, 14 костров, 90 зверей, забор с воротами.
# Замер вблизи и на максимальном отдалении на «Ультра» и «Низкой». Только общий для версий код.
# Числа программного рендера - для сравнения версий, это не FPS телефона.

func _ready() -> void:
	_run()

func _run() -> void:
	await get_tree().process_frame
	seed(777)
	var gs: Node = load("res://scenes/game.tscn").instantiate()
	add_child(gs)
	for i in 5: await get_tree().process_frame
	var w: World = gs.world
	G.choose_profile(3)
	Engine.max_fps = 0
	w.new_world(4242, false)
	var sp: Vector2i = w.spawn_cell
	for y in range(-24, 25):
		for x in range(-24, 25):
			var c := sp + Vector2i(x, y)
			w.revealed[c.y * World.W + c.x] = 1
	var fires := 0
	for y in range(-12, 13, 5):
		for x in range(-12, 13, 4):
			if fires < 14 and w.can_place("campfire", sp + Vector2i(x, y)):
				w.place_building("campfire", sp + Vector2i(x, y), true)
				fires += 1
	for x in range(-14, 15):
		if w.can_place("wall", sp + Vector2i(x, 9)):
			w.place_building("gate" if x == 0 else "wall", sp + Vector2i(x, 9), true)
	for b in w.buildings.values():
		b.done = true
		b.fuel = 100.0
	while w.villagers.size() < 60:
		w.add_villager(sp + Vector2i(w.villagers.size() % 9 - 4, w.villagers.size() / 9 - 3), "none")
	var kinds := ["sheep", "deer", "fox", "ram", "boar", "rabbit"]
	for i in 90:
		var c := sp + Vector2i(i % 18 - 9, i / 18 - 8)
		w.spawn_animal(kinds[i % kinds.size()], w.center_of(c))
	# одинаковая популяция в обеих версиях: вчетверо больше прежней
	var land := ["sheep", "deer", "fox", "ram", "boar", "rabbit", "deer", "rabbit"]
	var tries := 0
	while w.animals.size() < 460 and tries < 20000:
		tries += 1
		var c := Vector2i(randi_range(5, World.W - 6), randi_range(5, World.H - 6))
		var i := c.y * World.W + c.x
		if w.solid[i] == 1 or w.tiles[i] <= G.T_SHALLOW: continue
		w.spawn_animal(land[w.animals.size() % land.size()], w.center_of(c))
	print("BENCH зверей: %d" % w.animals.size())
	w.time_s = G.DAY_LEN * 3.45
	w.raid_cd = 100000.0
	w.weather = "clear"
	w.weather_t = 100000.0
	gs.cam.position = w.center_of(sp)
	for quality in [[3, "ультра"], [0, "низкая"]]:
		G.choose_profile(quality[0])
		Engine.max_fps = 0
		for view in [[1.8, "вблизи"], [0.55, "далеко"]]:
			gs.cam.zoom = Vector2(view[0], view[0])
			w._clear_chunks()
			for i in 60: await get_tree().process_frame
			var start := Time.get_ticks_usec()
			var frames := 150
			for i in frames: await get_tree().process_frame
			var ms := float(Time.get_ticks_usec() - start) / 1000.0 / frames
			print("BENCH %s %s: кадр %.2f мс · draw calls %d · память %.1f МБ · видеопамять %.1f МБ · текстуры %.1f МБ" % [quality[1], view[1], ms,
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0,
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0])
	# диагностика: сколько стоит слой воды на дальнем плане
	if "water" in w and w.water != null:
		for quality in [[3, "ультра"], [0, "низкая"]]:
			G.choose_profile(quality[0])
			Engine.max_fps = 0
			gs.cam.zoom = Vector2(0.55, 0.55)
			w._clear_chunks()
			w.water.visible = false
			for i in 60: await get_tree().process_frame
			var start := Time.get_ticks_usec()
			for i in 150: await get_tree().process_frame
			print("BENCH %s далеко БЕЗ ВОДЫ: кадр %.2f мс" % [quality[1], float(Time.get_ticks_usec() - start) / 150000.0])
			w.water.visible = true
	for quality in [[3, "ультра"], [0, "низкая"]]:
		G.choose_profile(quality[0])
		Engine.max_fps = 0
		gs.cam.zoom = Vector2(0.55, 0.55)
		w._clear_chunks()
		w.animals.clear()
		for i in 60: await get_tree().process_frame
		var start := Time.get_ticks_usec()
		for i in 150: await get_tree().process_frame
		print("BENCH %s далеко БЕЗ ЗВЕРЕЙ: кадр %.2f мс" % [quality[1], float(Time.get_ticks_usec() - start) / 150000.0])
	if G.has_method("silence"): G.call("silence")
	await get_tree().create_timer(0.5).timeout
	get_tree().quit()
