extends RefCounted

static func run(root)->void:
	var archive=preload("res://scripts/archives.gd").new()
	root.add_child(archive)
	archive.show_mode("story")
	root.check("I · архив",archive.shown({"story":true}) and not archive.shown({"endless":false}) and not archive.shown({"endless":true}))
	archive.filter="standard"
	root.check("I · старый формат",archive.shown({"seed":1}) and not archive.shown({"story":true}))
	root.check("I · метка по данным мира",archive.mode_name({"story":{"chapter":1}})=="Сюжетный" and archive.mode_name({"story":{}})=="Стандартный")
	archive.free()
	var world:=World.new()
	root.add_child(world)
	world.new_world(341)
	root.check("I · исходное выживание",world.story.is_empty())
	world.begin_story()
	var loc:=Vector2i(world.story.x,world.story.y)
	var o=world.obj_at(loc)
	root.check("I · доступные руины",o!=null and o.t=="ruin" and world.path_any(world.center_of(world.spawn_cell),world.target_cells(loc))!=null)
	root.check("I · нельзя получить награду заранее",not world.story_decide("signal"))
	var house=world.place_building("house",root.find_free(world,"house",0,[]),true)
	world.finish_building(house)
	root.check("I · готовый дом",world.story.house)
	var start:=world.start_craft("bread")
	root.check("I · заказ ещё не хлеб",start=="" and not world.story.bread)
	for i in 106: world._sim(0.05)
	root.check("I · хлеб испечён",world.story.bread)
	if o!=null: world.loot_obj(o,world.villagers[0])
	root.check("I · письмо до рассвета",world.story.note and not world.story_ready())
	world.time_s=G.DAY_LEN*1.25-0.01
	world._sim(0.05)
	var save:Dictionary=JSON.parse_string(JSON.stringify(world.to_dict()))
	root.check("I · формат записи",G.valid_world(save))
	for option in ["signal","silence"]:
		var other:=World.new()
		root.add_child(other)
		root.check("I · загрузка "+option,other.load_dict(save) and other.story_ready())
		var count:=other.villagers.size()
		var wood:=other.get_stock("wood")
		var meds:=other.get_stock("medicine")
		root.check("I · решение "+option,other.story_decide(option) and not other.story_decide(option))
		if option=="signal":
			root.check("I · новый разведчик",other.villagers.size()==count+1 and other.villagers.back().prof=="explorer")
		else:
			root.check("I · находка",other.get_stock("wood")==wood+18 and other.get_stock("medicine")==meds+2)
		var fresh:=World.new()
		root.add_child(fresh)
		root.check("I · решение сохраняется "+option,fresh.load_dict(JSON.parse_string(JSON.stringify(other.to_dict()))) and fresh.story.choice==option and not fresh.story_decide("signal"))
		fresh.free()
		other.free()
	save.erase("story")
	var classic:=World.new()
	root.add_child(classic)
	root.check("I · старый мир без главы",classic.load_dict(save) and classic.story.is_empty())
	classic.free()
	world.free()
	var fort:=World.new()
	root.add_child(fort)
	fort.new_world(341,true)
	fort.begin_story()
	root.check("I · крепость без главы",fort.story.is_empty())
	fort.free()
	var old:=[G.endless,G.want_continue,G.next_story]
	G.want_continue=false
	G.endless=false
	G.next_story=true
	var game=load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	root.check("I · вступление",game.panel_kind=="story" and game.world.frozen and not G.next_story)
	game._story_start()
	game._story_bake()
	root.check("I · выпечка из журнала",not game.world.frozen and game.world.craft_queue.size()==1)
	game._story_page()
	game._story_ruin()
	root.check("I · переход к метке",game.world.selected.get("kind")=="obj" and not game.world.frozen)
	game.free()
	G.endless=old[0]
	G.want_continue=old[1]
	G.next_story=old[2]
