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
		var before:int=w.chunk_repaints
		for i in 60:
			w._process(1.0/30)
			await root.get_tree().process_frame
		var line:="PERF zoom %.1f · жителей %d · логика %.2f мс/шаг"%[zoom,w.villagers.size(),sim/60000.0]
		for key in w.perf: line+=" · %s %.2f мс×%d"%[key,w.perf[key][0]/1000.0/w.perf[key][1],w.perf[key][1]]
		print(line+" · кусков перерисовано за 60 кадров %d"%(w.chunk_repaints-before))
	# осень с листопадом и весенние пятна снега: сколько стоят новые эффекты
	for case in [["осень",6.5,0.0,1.0],["оттепель",9.5,0.5,1.0],["зима",9.5,1.0,0.0]]:
		for q in [0,1,3]:
			G.settings.quality=q
			w.time_s=G.DAY_LEN*case[1]
			w.snow_cover=case[2]
			w.leaf_litter=case[3]
			cam.zoom=Vector2(0.8,0.8)
			w._process(1.0/30)
			w.foliage.bits.clear()
			w.foliage.scan_t=0.0
			var spent:=0
			var most:=0
			for i in 240:
				var t0:=Time.get_ticks_usec()
				w.foliage.tick(1.0/30)
				spent+=Time.get_ticks_usec()-t0
				most=maxi(most,w.foliage.bits.size())
				await root.get_tree().process_frame
			w.perf={}
			for chunk in w.chunks.values(): chunk.dirty=true
			w._process(1.0/30)
			await root.get_tree().process_frame
			var line:="PERF %s · графика %d · частиц до %d из %d · %.3f мс/кадр"%[case[0],q,most,Foliage.budget(),spent/240000.0]
			if w.perf.has("ground"): line+=" · кусок земли %.2f мс"%(w.perf.ground[0]/1000.0/w.perf.ground[1])
			if w.perf.has("litter"): line+=" · листва куска %.2f мс"%(w.perf.litter[0]/1000.0/w.perf.litter[1])
			print(line)
			root.check("Частицы в пределах бюджета",most<=Foliage.budget())
	G.settings.quality=1
	# что дороже в логике: жители или звери
	var t_v:=Time.get_ticks_usec()
	for i in 60:
		for v in w.villagers: v.tick(1.0/30)
	t_v=Time.get_ticks_usec()-t_v
	var t_a:=Time.get_ticks_usec()
	for i in 60:
		for a in w.animals: a.tick(1.0/30)
	t_a=Time.get_ticks_usec()-t_a
	print("PERF логика по частям: жители %.2f мс/шаг (%d) · звери %.2f мс/шаг (%d)"%[t_v/60000.0,w.villagers.size(),t_a/60000.0,w.animals.size()])
	cam.zoom=Vector2(0.5,0.5)
	for i in 3:
		w._process(1.0/30)
		await root.get_tree().process_frame
	var at:Vector2i=w.cell_of(cam.position)/w.CHUNK
	var target:=-1
	for y in range(at.y*w.CHUNK,at.y*w.CHUNK+w.CHUNK):
		for x in range(at.x*w.CHUNK,at.x*w.CHUNK+w.CHUNK):
			if target<0 and w.objs[y*w.map_w+x]!=null: target=y*w.map_w+x
	if target>=0 and w.chunks.has(at):
		var before_mark:Array=w.chunks[at].tree_key
		w.objs[target]=null
		w._trees_changed(target)
		w._update_chunks()
		root.check("Убранное дерево сразу исчезает из кэша",w.chunks[at].tree_key!=before_mark and w.chunk_trees.visible)
	cam.zoom=Vector2(2,2)
	w._process(1.0/30)
	root.check("Вблизи деревья снова живые",not w.chunk_trees.visible)
	root.check("Земля рисуется кусками",not w.chunks.is_empty() and w.chunks.values().all(func(c):return c.painted))
	var count:=w.chunk_repaints
	w._update_chunks()
	w._update_chunks()
	root.check("Без изменений земля не перерисовывается",w.chunk_repaints-count<=w.CHUNKS_PER_FRAME*2)
	w.queue_free()
