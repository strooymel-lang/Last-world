extends Node
# Одна и та же тяжёлая сцена для сравнения версий: Ультра, зима, максимальное отдаление, 60 жителей, 14 костров.
# Использует только общий для версий код. Числа программного рендера - для сравнения, не FPS телефона.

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
	for y in range(-20, 21):
		for x in range(-20, 21):
			var c := sp + Vector2i(x, y)
			w.revealed[c.y * World.W + c.x] = 1
	var fires := 0
	for y in range(-12, 13, 5):
		for x in range(-12, 13, 4):
			if fires < 14 and w.can_place("campfire", sp + Vector2i(x, y)):
				w.place_building("campfire", sp + Vector2i(x, y), true)
				fires += 1
	for b in w.buildings.values():
		b.done = true
		b.fuel = 100.0
	while w.villagers.size() < 60:
		w.add_villager(sp + Vector2i(w.villagers.size() % 9 - 4, w.villagers.size() / 9 - 3), "none")
	w.time_s = G.DAY_LEN * 9.9
	w.snow_cover = 0.85
	w.raid_cd = 100000.0
	gs.cam.zoom = Vector2(0.5, 0.5)
	gs.cam.position = w.center_of(sp)
	w._clear_chunks()
	for i in 90: await get_tree().process_frame
	var start := Time.get_ticks_usec()
	var frames := 240
	for i in frames: await get_tree().process_frame
	var ms := float(Time.get_ticks_usec() - start) / 1000.0 / frames
	print("BENCH кадр %.2f мс · жителей %d · костров %d · draw calls %d" % [ms, w.villagers.size(), fires, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	get_tree().quit()
