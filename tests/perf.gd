# Замер нагрузки на процессор: большая деревня, отдалённая камера. Печатает строки PERF в журнал сборки.
static func run(root:Node)->void:
	var w:=World.new()
	root.add_child(w)
	w.new_world(4242)
	w.revealed.fill(1)
	var cam:=Camera2D.new()
	w.add_child(cam)
	w.camera=cam
	cam.position=w.center_of(w.spawn_cell)
	cam.make_current()
	var cells:=w.land_cells_near(cam.position,14,36)
	var jobs:=["builder","farmer","miner","gatherer","hunter","archer"]
	for i in cells.size():
		w.add_villager(cells[i],jobs[i%jobs.size()])
	w.snow_cover=1.0
	for zoom in [2.0,0.8,0.5]:
		cam.zoom=Vector2(zoom,zoom)
		for i in 5: await root.get_tree().process_frame
		var sim:=0
		for i in 60:
			var t0:=Time.get_ticks_usec()
			w._sim(1.0/30)
			sim+=Time.get_ticks_usec()-t0
		w.perf={}
		for i in 60: await root.get_tree().process_frame
		var line:="PERF zoom %.1f · жителей %d · логика %.2f мс/шаг"%[zoom,w.villagers.size(),sim/60000.0]
		for key in w.perf: line+=" · %s %.2f мс×%d"%[key,w.perf[key][0]/1000.0/w.perf[key][1],w.perf[key][1]]
		print(line)
	w.queue_free()
