extends RefCounted

static func run(root)->void:
	var w:=World.new()
	root.add_child(w)
	w.new_world(676,true)
	var p=w.province
	root.check("Доступен атлас мира",p.atlas!=null and p.atlas.get_width()==1254 and G.tex("i_gold").get_width()>0)
	var old_frames:int=G.settings.frames
	G.settings.frames=4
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
	var peak=p.data.peaks[0]
	var top:=w.center_of(Vector2i(peak[0],peak[1]))
	root.check("Перепад высот",p.height_at(top)>20 and p.height_at(top+Vector2(88,0))==0)
	root.check("Тропинки между постройками",not p.roads.is_empty())
	p.tick(2)
	var site=null
	for b in w.buildings.values():
		if b.type=="market": site=b
	root.check("Жители заказали рынок",site!=null and not site.done and not "market" in G.BUILD_ORDER)
	if site!=null:
		w.finish_building(site)
		p.market=site
		v.pocket={"gold":1}
		other.pocket={"medicine":2}
		var going:bool=p.shop(v)
		root.check("Покупатель идёт на рынок",going and v.goal=="trade")
		if going:
			v.pos=v.path[v.path.size()-1]
			v._arrive()
			root.check("Обмен без дублирования",v.pocket.get("medicine",0)==1 and other.pocket.medicine==1 and v.pocket.gold==0 and other.pocket.get("gold",0)==1)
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
	var bench=w.stronghold.ready_build("workshop",w.stronghold.plots.pop_back())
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
		var initial:int=w.get_stock("medicine")
		for i in 26: thief.tick(0.05)
		root.check("Петарда и кража",store.get("wounds",0)==60 and w.get_stock("medicine")<initial)
		w.hit_animal(thief,100,v)
		root.check("Стража вернула добычу",w.get_stock("medicine")==initial)
	var save=JSON.parse_string(JSON.stringify(w.to_dict()))
	var load_world:=World.new()
	root.add_child(load_world)
	root.check("Загрузка рынка, сделок и запасов",G.valid_world(save) and load_world.load_dict(save) and load_world.province.data.trades==1 and load_world.villagers[0].pocket.get("gold",0)==1)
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
		normal.stock.wood=40
		normal.stock.stone=20
		normal.province.mend()
		root.check("За восстановление списаны материалы",normal.province.data.rebuild.is_empty() and normal.stock.wood==10 and not normal.buildings.has(store.id))
	normal.free()
