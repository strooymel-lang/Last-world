extends RefCounted

static func run(root)->void:
	var old:=G.settings.duplicate()
	var ui=preload("res://scripts/game.gd")
	var tower:={"type":"tower","done":true}
	root.check("Башни",ui.needs_towers([tower,tower,tower,{"type":"tower","done":false}]) and not ui.needs_towers([tower,tower,tower,tower]))
	root.check("Уровни",["gate","clinic","glasshouse","depot","pen"].all(func(k):return k in World.UPGRADABLE))
	for mode in [false,true]:
		var tag:="Endless" if mode else "Standard"
		var w:=World.new()
		root.add_child(w)
		w.new_world(341,mode)
		w.set_process(false)
		var fire=w.place_building("campfire",root.find_free(w,"campfire",0,[]),true)
		fire.done=true
		for sky in ["rain","storm"]:
			fire.fuel=96
			w.weather=sky
			w.weather_t=100
			w._sim(0.05)
			root.check(tag+" "+sky,fire.fuel==0 and not w.campfire_lit(fire) and w.fire_needing(w.villagers[0])==null)
		w.weather="clear"
		fire.fuel=100
		root.check(tag+" fire",w.campfire_lit(fire) and w.near_fire(w.province.middle(fire)))
		var house=w.place_building("house",root.find_free(w,"house",0,[]),true)
		house.done=true
		var person:Villager=w.villagers[0]
		person.interrupt()
		person.home=house.id
		var entry:=w.entrance(house)
		w._set_blocked(entry,false)
		person.pos=w.center_of(entry)
		person.goal="sleep_home"
		person._arrive()
		root.check(tag+" entry",not person.inside and person.state=="enter_home")
		person.timer=0
		person.tick(0.05)
		var restore:=Villager.from_dict(JSON.parse_string(JSON.stringify(person.to_dict())),w)
		root.check(tag+" sleep",restore.inside and restore.state=="sleep" and restore.pos==w.center_of(entry))
		restore.energy=100
		restore._sleep(0.05)
		root.check(tag+" exit",not restore.inside and restore.pos==w.center_of(entry))
		var thief=w.spawn_animal("bandit",w.center_of(w.spawn_cell))
		thief.robbery={"loot":{},"id":house.id,"x":0,"y":0,"life":55}
		var center:Vector2=w.province.middle(house)
		for k in G.RES_ORDER: w.stock[k]=101
		w.stock.stone=14
		house.wounds=140
		w.province.blast(center,thief)
		var once:=w.get_stock("wood")
		w.province.blast(center,thief)
		root.check(tag+" loss",not w.buildings.has(house.id) and once==94 and w.get_stock("wood")==once and w.get_stock("stone")==14 and w.get_stock("medicine")==101 and w.get_stock("bread")==101 and w.get_stock("pickaxe")==101)
		var restored:=Animal.from_dict(JSON.parse_string(JSON.stringify(thief.to_dict())),w)
		root.check(tag+" loot",restored.maxhp==158 and restored.robbery.loot.get("wood")==7)
		var n:=w.chat_log.size()
		w.msg("Готово: Хлеб +1 (на складе 12)")
		w.msg("Готово: Хлеб +1 (на складе 13)")
		root.check(tag+" chat",w.chat_log.size()==n+1 and w.chat_log.back().t.contains("13") and w.chat_log.back().n==2)
		var bird=w.spawn_animal("bird",person.pos+Vector2.RIGHT*20)
		person.interrupt()
		person.prof="archer"
		person.arrows=0
		root.check(tag+" no melee",not person._start_hunt(bird))
		person.arrows=5
		bird.pos=person.pos+Vector2.RIGHT*600
		root.check(tag+" no chase",not person._start_hunt(bird))
		var guard:Villager=w.villagers[1]
		guard.interrupt()
		guard.prof="swordsman"
		guard.post=0
		guard.pos=person.pos
		person.prof="explorer"
		root.check(tag+" escort",person._escort() and w.villagers.any(func(v):return v.goal=="escort" and v.gdata.leader==person.id))
		var spot:=w.spawn_cell
		for axis in [Vector2i.RIGHT,Vector2i.DOWN]:
			var at:Vector2i=spot+axis
			var i:int=at.y*w.map_w+at.x
			var prev:=w.bgrid[i]
			w.buildings[9999]={"type":"wall"}
			w.bgrid[i]=9999
			root.check(tag+" gate "+str(axis),w.vertical_gate(spot)==(axis==Vector2i.DOWN))
			w.bgrid[i]=prev
			w.buildings.erase(9999)
		var loc=root.find_free(w,"gate",0,[])
		if loc!=null:
			var gate=w.place_building("gate",loc,true)
			gate.done=true
			gate.lvl=3
			w.gate_hold=1
			w.sync_gates()
			var dest=root.find_free(w,"gate",0,[])
			var moved:bool=dest!=null and w.move_building(gate,dest)
			root.check(tag+" gate move",moved and gate.lvl==3 and w.walkable_px(w.center_of(loc)) and not w.walkable_px(w.center_of(dest)))
			w.gate_hold=0
			w.sync_gates()
		else: root.check(tag+" gate place",false)
		var lamb=w.spawn_animal("sheep",w.center_of(w.spawn_cell))
		var bank:=w.spawn_cell+Vector2i.RIGHT
		w._set_blocked(bank,false)
		w.tiles[bank.y*w.map_w+bank.x]=G.T_SHALLOW
		root.check(tag+" bank",not lamb._can_step(w.center_of(bank)))
		for profile in [0,1,3]:
			G.choose_profile(profile)
			var art:=w._obj_art({"t":"mush","v":0,"amt":G.OBJ.mush.amt})
			root.check(tag+" mushrooms "+str(profile),art.tex!=null and art.fw>0)
		w.free()
	G.settings=old
	G.apply_settings()
