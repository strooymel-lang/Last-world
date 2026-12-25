extends RefCounted
# Новый бесконечный мир: минимальный старт и постепенное развитие своими силами.

static func run(root) -> void:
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
