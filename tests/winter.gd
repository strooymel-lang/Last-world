extends RefCounted

static func run(root)->void:
	var game=preload("res://scripts/game.gd").new()
	game.rain_count=140
	for weather in ["rain","storm","snow"]:
		game.particles.clear()
		for i in 140: game.particles.append(Vector2(i/140.0,0.98))
		for i in 480: game._advance_weather(.35 if i%11==0 else .03,weather)
		var rows:={}
		for point in game.particles.slice(0,game.drop_count(weather)):
			if point.y>=0: rows[int(point.y*30)]=true
		root.check("Осадки после пропуска кадров "+weather,rows.size()>=(24 if weather=="snow" else 18))
	root.check("Обычный дождь до 40 линий, ливень до 56",game.drop_count("rain")==40 and game.drop_count("storm")==56)
	root.check("Две скорости и пауза",game.speeds==[1.0,2.0,0.0])
	game.site_pad.free()
	game.free()
	for endless in [false,true]:
		var w:=World.new()
		root.add_child(w)
		w.new_world(613,endless)
		var v=w.villagers[0]
		v.prof="hunter"
		for mode in ["idle","rest","sleep","work","hunt","walk"]:
			v.state=mode
			v.hunger=90
			v._needs(10)
			root.check("Расход еды "+mode,is_equal_approx(v.hunger,89.25 if mode in ["idle","rest","sleep"] else 88.5))
		v.interrupt()
		var sheep:=w.spawn_animal("sheep",v.pos+Vector2(96,0))
		var wolf:=w.spawn_animal("wolf",v.pos)
		root.check("При достатке охотник не трогает скот",not v._can_hunt(sheep))
		w.stock={}
		v.prof="archer"
		root.check("Лучник в страже",not v._can_hunt(sheep) and v._can_hunt(wolf))
		v.prof="hunter"
		root.check("Охотник выбирает скот",not v._can_hunt(wolf) and v._start_hunt(sheep))
		v._hunt(.1)
		root.check("Охотник сближается без стрел",w.shots.is_empty() and sheep.hp==sheep.maxhp)
		sheep.pos=v.pos+Vector2(14,0)
		v._hunt(.1)
		root.check("Удар кинжалом вблизи",sheep.hp<sheep.maxhp and w.shots.is_empty())
		v.interrupt()
		for o in w.objs:
			if o!=null and o.t=="bush":
				var c:=Vector2i(o.x,o.y)
				if not w.walkable_px(w.center_of(c)): continue
				v.pos=w.center_of(c)+Vector2(0,14)
				v.gdata={"cell":c}
				o.amt=5
				v.skills[v.prof]=20.0
				v._finish_gather()
				root.check("Одна ягода даже со старого куста",v.carry.get("berries",0)==1 and o.amt==0)
				w._regrow(45)
				root.check("Куст возобновляет одну ягоду",o.amt==1)
				break
		if endless:
			var field=w.buildings.values().filter(func(b):return b.type=="farm")[0]
			v.prof="farmer"
			v.skills.farmer=20.0
			field.stage=2
			w.weather="rain"
			for i in 2:
				v.gdata={"bid":field.id}
				v.work_kind="farm_harvest"
				v._finish_work()
			root.check("Один урожай даже при повторном завершении",v.carry.get("grain",0)==8 and field.stage==0)
			var lens:=Camera2D.new()
			w.add_child(lens)
			w.camera=lens
			var dragon=preload("res://scripts/dragon.gd").new()
			dragon.world=w
			w.add_child(dragon)
			var lines:=[]
			w.banner.connect(func(line,kind):
				if kind=="watch": lines.append(line))
			dragon._process(299)
			root.check("До пяти минут не прилетает",not dragon.visible and lines.is_empty())
			dragon._process(1.1)
			dragon._process(6)
			dragon._process(294)
			root.check("Две разные надписи за 10 минут",lines.size()==2 and lines[0]!=lines[1])
		w.time_s=9.1*G.DAY_LEN
		w._winter_visitor()
		w._winter_visitor()
		var bears:=w.animals.filter(func(a):return a.kind=="polar")
		root.check("Один белый медведь на зиму",bears.size()==1 and G.tex("a_polar").get_size()==G.tex("a_bear").get_size())
		if not bears.is_empty():
			var polar=bears[0]
			polar.pos=v.pos+Vector2(4,0)
			v.inside=false
			var hp:float=v.hp
			polar.tick(.1)
			root.check("Медведь атакует и выдерживает несколько ударов",v.hp<hp and polar.hp==220)
			var restored:=World.new()
			root.add_child(restored)
			var saved=JSON.parse_string(JSON.stringify(w.to_dict()))
			root.check("Зима и время дозора после сохранения",G.valid_world(saved) and restored.load_dict(saved) and restored.bear_year==w.bear_year and is_equal_approx(w.dragon_clock,restored.dragon_clock) and restored.animals.any(func(a):return a.kind=="polar"))
			restored.free()
		w.free()
