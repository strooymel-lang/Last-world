extends RefCounted

static func run(root)->void:
	var saved:=G.settings.duplicate()
	for cap in [30,45,60,80,90,120]:
		G.settings.frames=G.FPS.find(cap)
		G.apply_settings()
		root.check("Ограничитель "+str(cap),Engine.max_fps==cap)
	var art:=[]
	for level in [0,1,3]:
		G.choose_profile(level)
		art.append(G.tex("b_gate").get_image().get_data())
	root.check("Три варианта ворот",art[0]!=art[1] and art[0]!=art[2] and art[1]!=art[2])
	G.settings=saved
	G.apply_settings()
	for endless in [false,true]:
		var w:=World.new()
		root.add_child(w)
		w.new_world(341,endless, true)
		var p=w.province
		root.check("Разведка зависит от режима",w.revealed.has(0)!=endless)
		root.check("Птицы за границей села",w.animals.any(func(a):return a.kind=="bird" and w.cell_of(a.pos).distance_to(w.spawn_cell)>20))
		var farm=w.nearest_building_of(w.center_of(w.spawn_cell),["farm"])
		if farm==null:
			farm=w.place_building("farm",w.spawn_cell+Vector2i(5,5),true)
			farm.done=true
		farm.stage=2
		p.data.next_flock=0
		p.flock_tick(0.1)
		root.check("Вороны прилетели",p.crows_here())
		var volume=G.settings.sfx
		G.settings.sfx=0.8
		p.scatter()
		var channel=G._fw_players.back()
		p.scatter()
		root.check("Один крик стаи при взлёте",channel==G._fw_players.back() and channel.stream.resource_path=="res://assets/s_crows.ogg")
		G.settings.sfx=volume
		p.flock_tick(2)
		root.check("Своевременный отпугиватель спас урожай",not p.crows_here() and p.harvest(farm)==8)
		p.flock_tick(70)
		p.flock_tick(2)
		p.flock_tick(8.1)
		var d=JSON.parse_string(JSON.stringify(w.to_dict()))
		var other:=World.new()
		root.add_child(other)
		if endless:
			for b in d.b:
				if b.id==d.fort.gate: b.type="wall"
		root.check("Урожай после загрузки",other.load_dict(d) and other.province.harvest(other.buildings[farm.id])==7)
		if endless: root.check("Старые ворота",other.buildings[other.stronghold.data.gate].type=="gate")
		other.free()
		p.flock_tick(8.1)
		root.check("Потери ограничены",p.harvest(farm)==6)
		var point=w.spawn_cell+Vector2i(22,0)
		var origin=w.center_of(point)
		w._set_blocked(point,false)
		var wall=w.place_building("wall",point+Vector2i.LEFT,true)
		var gate=w.place_building("gate",point,true)
		wall.done=true
		gate.done=true
		root.check("Стык стены с воротами",wall.type=="wall" and gate.type=="gate" and w.wall_mask(point+Vector2i.LEFT)&2 and w.walkable_px(origin))
		w.raid_on=true
		w.sync_gates()
		root.check("Закрытие при нападении",not w.walkable_px(origin))
		w.raid_on=false
		w.sync_gates()
		root.check("Открытие после тревоги",w.walkable_px(origin) and not w.walkable_px(origin+Vector2.LEFT*32))
		# В этой проверке должен оставаться один источник тревоги.
		for beast in w.animals:
			if beast.hostile(): beast.alive=false
		var intruder=w.spawn_animal("wolf",origin+Vector2.DOWN*64)
		w.gate_scan=0.0
		w._watch_gates(0.1)
		var villager=w.villagers[0]
		root.check("Ворота закрываются, когда зверь у города",w.gate_alarm and not w.walkable_px(origin) and villager.guard_pass(origin) and not w.astar.is_point_solid(point))
		intruder.alive=false
		w.animals.erase(intruder)
		w.gate_hold=0.0
		w.gate_scan=0.0
		w._watch_gates(0.1)
		root.check("Ворота открываются, когда зверь ушёл",not w.gate_alarm and w.walkable_px(origin))
		var bird=w.spawn_animal("bird",origin+Vector2.RIGHT*100)
		bird.target=origin-Vector2.RIGHT*70
		bird.timer=6
		var clear:=true
		for i in 70:
			bird.tick(0.05)
			if not p.sky_clear(bird.pos): clear=false
		root.check("Облёт постройки",clear and not p.sky_clear(origin))
		var v=w.villagers[0]
		var wolf=w.spawn_animal("wolf",v.pos)
		v.prof="farmer"
		root.check("Мирный не преследует волка",not v._start_hunt(wolf))
		v.prof="guard"
		root.check("Страж атакует рядом",v._start_hunt(wolf))
		wolf.pos=Vector2(50,50)
		v._hunt(.05)
		root.check("Страж прекращает дальнюю погоню",v.state!="hunt" and not v._start_hunt(wolf))
		if endless:
			w.stronghold.launch()
			var sides:={}
			for a in w.animals:
				if a.raider: sides[w.stronghold.flank(a.rhome)]=true
			root.check("Первая волна 15 врагов с четырёх сторон",sides.size()==4 and w.raiders_alive()==15)
		w.free()
