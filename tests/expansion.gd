extends RefCounted

static func run(root)->void:
	var w:=World.new()
	root.add_child(w)
	w.new_world(676,true,true)
	var p=w.province
	root.check("Доступен атлас мира",p.atlas!=null and p.atlas.get_width()==1254 and G.tex("i_gold").get_width()>0)
	var old_frames:int=G.settings.frames
	G.settings.frames=G.FPS.find(120)
	G.apply_settings()
	root.check("Предел движка 120 FPS",Engine.max_fps==120)
	G.settings.frames=old_frames
	G.apply_settings()
	var v=w.villagers[0]
	var other=w.villagers[1]
	v.female=false
	var male=p.skin(v)
	v.female=true
	root.check("Отдельная текстура, одинаковая разметка кадров",p.skin(v)!=male and p.skin(v).get_size()==male.get_size())
	for ore in p.MONEY:
		root.check("В крепости есть "+ore,w.find_resource(ore,v.pos,v.id)!=null)
	root.check("Холмов и гор нет",not p.data.has("peaks"))
	root.check("Тропинки между постройками",not p.roads.is_empty())
	p.tick(2)
	root.check("Рынок не строится",not "market" in G.BUILD and not w.buildings.values().any(func(b):return b.type=="market"))
	var swimmer=null
	var bird=null
	for a in w.animals:
		if a.kind=="shark": swimmer=a
		if a.kind=="bird": bird=a
	root.check("Летающие и морские виды",swimmer!=null and bird!=null and w.animals.any(func(a):return a.kind=="fish") and w.animals.any(func(a):return a.kind=="dolphin"))
	if bird!=null:
		bird.pos=v.pos
		w.hit_animal(bird,90,v)
		var protected_bird:bool=bird.alive and not v._can_hunt(bird)
		v.prof="archer"
		w.hit_animal(bird,90,v)
		root.check("Птицу добывает только лучник",protected_bird and not bird.alive)
	if swimmer!=null:
		var old:Vector2=v.pos
		v.pos=swimmer.pos
		v.swim=1
		var health:float=v.hp
		swimmer.tick(0.05)
		var untouched:bool=v.hp==health
		v.swim=0
		swimmer.tick(0.05)
		root.check("Акула атакует при нулевом воздухе",untouched and v.hp<health)
		v.pos=old
	var before:=w.get_stock("iron")
	var bench=null
	for x in range(-13,11):
		for y in range(-13,11):
			var lot=w.spawn_cell+Vector2i(x,y)
			if w.can_place("workshop",lot) and not w.stronghold.reserved(lot,"workshop"):
				bench=w.stronghold.ready_build("workshop",lot)
				break
		if bench!=null: break
	other.prof="swordsman"
	w.villagers.push_front(w.villagers.pop_at(1))
	w.stock.iron=0
	p.tools()
	var unpaid:=w.craft_queue.is_empty()
	w.stock.iron=before
	p.tools()
	p.tools()
	root.check("Меч оплачен один раз",unpaid and w.craft_queue.size()==1 and w.craft_queue[0].id=="sword" and w.get_stock("iron")==before-3)
	p.raid()
	var thief=p.threat(w.center_of(w.spawn_cell))
	root.check("Налёт на склад",thief!=null)
	if thief!=null:
		thief.pos=Vector2(thief.robbery.x,thief.robbery.y)
		var store=w.get_building(thief.robbery.id)
		w.stock.gold=9
		var initial:int=w.get_stock("medicine")
		for i in 26: thief.tick(0.05)
		root.check("Петарда и кража",store.get("wounds",0)==60 and w.get_stock("medicine")==initial and w.get_stock("gold")==6)
		w.hit_animal(thief,thief.maxhp,v)
		root.check("Стража вернула добычу",w.get_stock("medicine")==initial and w.get_stock("gold")==9)
	var save=JSON.parse_string(JSON.stringify(w.to_dict()))
	var load_world:=World.new()
	root.add_child(load_world)
	root.check("Загрузка сделок и запасов",G.valid_world(save) and load_world.load_dict(save) and load_world.province.data.trades==p.data.trades and load_world.villagers[0].pocket==w.villagers[0].pocket)
	load_world.free()
	w.free()
	var normal:=World.new()
	root.add_child(normal)
	normal.new_world(631)
	var farmer=normal.villagers[0]
	var wolf=normal.spawn_animal("wolf",farmer.pos)
	var hp:float=farmer.hp
	wolf.tick(0.1)
	root.check("Волк кусает рядом даже днём",farmer.hp<hp)
	var store=null
	for x in range(52,68):
		for y in range(52,68):
			if normal.can_place("storage",Vector2i(x,y)):
				store=normal.place_building("storage",Vector2i(x,y),true)
				break
		if store!=null: break
	if store!=null:
		normal.finish_building(store)
		normal.province.strike(store,180)
		normal.stock.wood=120
		normal.stock.stone=60
		normal.province.mend()
		root.check("За восстановление списаны материалы",normal.province.data.rebuild.is_empty() and normal.stock.wood==30 and not normal.buildings.has(store.id))
	normal.free()
	for endless in [false,true]:
		var test:=World.new()
		root.add_child(test)
		test.new_world(875,endless,true)
		var worker=test.villagers[0]
		worker.prof="builder"
		var beast=test.spawn_animal("wolf",worker.pos+Vector2(15,0))
		test.hurt_villager(worker,10,"Волк",beast)
		test.hurt_villager(worker,10,"Волк",beast)
		root.check("Слабая самозащита без погони "+str(endless),beast.hp==beast.maxhp-2 and worker.state!="hunt")
		worker.heal(10)
		root.check("Эффект лечения "+str(endless),worker.heal_time>0 and worker.hp==worker.hp_limit()-10)
		var fence=null
		var house=null
		if endless:
			root.check("План улиц и кварталов",test.stronghold.streets.size()>120 and test.stronghold.total("farm")>=3 and test.stronghold.total("tower")>=8)
			fence=test.buildings[test.stronghold.data.gate]
			house=test.nearest_building_of(worker.pos,["house"])
		else:
			for x in range(-6,7):
				for y in range(-6,7):
					var cell=test.spawn_cell+Vector2i(x,y)
					if house==null and test.can_place("house",cell): house=test.place_building("house",cell,true)
					elif fence==null and test.can_place("wall",cell): fence=test.place_building("wall",cell,true)
		house.done=true
		fence.done=true
		fence.lvl=2
		test.stock={"wood":240,"stone":135}
		test.auto_build=true
		test.raid_on=true
		test.province.strike(house,2000)
		test.province.strike(fence,2000)
		test.province.tick(0.1)
		root.check("Ремонт ждёт конца боя",test.find_site(worker.pos,true)==null)
		test.raid_on=false
		test.province.tick(0.1)
		var first=test.find_site(worker.pos,true)
		root.check("Сначала периметр "+str(endless),first!=null and first.type==fence.type and first.lvl==2)
		test.province.tick(1.1)
		root.check("Строитель выбирает защиту перед домом",worker._job_build(true) and worker.gdata.bid==first.id)
		if first!=null:
			test.finish_building(first)
			var second=test.find_site(worker.pos,true)
			root.check("Затем жилой дом",second!=null and second.type=="house")
		test.free()
	var winter:=World.new()
	root.add_child(winter)
	winter.new_world(875,true,true)
	winter.time_s=9.5*G.DAY_LEN
	winter.snow_cover=1.0
	var hearth:=winter.center_of(winter.spawn_cell)
	var fire=winter.nearest_building_of(hearth,["campfire"])
	var tile:=winter.spawn_cell.y*winter.map_w+winter.spawn_cell.x
	winter.collect_heat()
	winter.update_thaw(4)
	root.check("Зимой тепло ослабевает с расстоянием",winter.season()==3 and winter.heat_at(hearth)>winter.heat_at(hearth+Vector2(32,0)) and winter.heat_at(hearth+Vector2(100,0))==0 and winter.thaw.has(tile))
	var cold=winter.villagers[0]
	cold.interrupt()
	cold.pos=hearth+Vector2(0,32)
	cold.warmth=20
	cold.think()
	root.check("Замёрзший житель греется",cold.work_kind=="warm")
	fire.fuel=0
	winter.collect_heat()
	winter.update_thaw(25)
	root.check("Остывание после угасания",winter.heat_at(hearth)==0 and not winter.thaw.has(tile))
	var offshore:=true
	var count_sea:=0
	for a in winter.animals:
		if a.kind not in ["shark","fish","dolphin"]: continue
		count_sea+=1
		for j in 60:
			a.tick(0.1)
			offshore=offshore and winter.province.open_water(a.pos)
	root.check("Морские животные держатся глубины",offshore and count_sea>0)
	winter.stock={"wood":2,"medicine":1}
	cold.hp=20
	winter.service_tick({"type":"clinic","x":fire.x,"y":fire.y,"service":0.1},0.2)
	root.check("Лазарет лечит за лекарство",cold.hp==55 and winter.get_stock("medicine")==0 and G.tex("b_clinic")!=null)
	var greenhouse={"type":"glasshouse","x":fire.x,"y":fire.y}
	winter.service_tick(greenhouse,45)
	winter.service_tick(greenhouse,45)
	root.check("Зимой теплице нужно топливо",winter.get_stock("wood")==0 and winter.get_stock("berries")==6 and winter.get_stock("medicine")==1 and G.tex("b_glasshouse")!=null)
	winter.free()
