extends RefCounted

const Guide=preload("res://scripts/story_path.gd")

static func run(root)->void:
	var probe:=World.new()
	for i in 55: probe.sample_load(0.05)
	root.check("Просадка · облегчение эффектов",probe.relief)
	for i in 900: probe.sample_load(1.0/60)
	root.check("Возврат детализации после восстановления",not probe.relief)
	probe.free()
	var archive=preload("res://scripts/archives.gd").new()
	root.add_child(archive)
	archive.show_mode("story")
	root.check("I · архив",archive.shown({"story":true}) and not archive.shown({"endless":false}) and not archive.shown({"endless":true}))
	archive.filter="standard"
	root.check("I · старый формат",archive.shown({"seed":1}) and not archive.shown({"story":true}))
	root.check("I · метка по данным мира",archive.mode_name({"story":{"chapter":1}})=="Сюжетный" and archive.mode_name({"story":{}})=="Стандартный")
	root.check("X · архив",archive.mode_name({"story":{"chapter":10}})=="Сюжетный")
	archive.free()
	var world:=World.new()
	root.add_child(world)
	world.new_world(341)
	root.check("I · исходное выживание",world.story.is_empty())
	var opening_stock:=world.stock.duplicate(true)
	var opening_people:=world.villagers.size()
	var opening_wave:=world.wave_size()
	world.begin_story()
	root.check("Основа сюжета · стандартный старт",world.stronghold==null and opening_stock==world.stock and opening_people==world.villagers.size() and opening_wave==world.wave_size())
	root.check("Ключ · первая глава",world.story_gems()==0 and not world.buy_gate_key() and not world.enter_silence())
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
	root.check("II · переход",world.campaign_step() and world.story.chapter==2)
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
		if option=="signal": complete(root,fresh)
		fresh.free()
		other.free()
	save.erase("story")
	var classic:=World.new()
	root.add_child(classic)
	root.check("I · старый мир без главы",classic.load_dict(save) and classic.story.is_empty())
	classic.time_s=G.VICTORY_DAYS[classic.difficulty]*G.DAY_LEN
	root.check("Стандартный · прежняя победа и нет ключа",classic.reached_goal() and classic.story_gems()==0 and not classic.buy_gate_key() and not classic.enter_silence())
	classic.free()
	world.free()
	var fort:=World.new()
	root.add_child(fort)
	fort.new_world(341,true)
	fort.begin_story()
	root.check("I · крепость без главы",fort.story.is_empty())
	root.check("Бесконечный · нет сюжетных трат",fort.story_gems()==0 and not fort.buy_gate_key() and not fort.enter_silence())
	fort.free()
	var old:=[G.endless,G.want_continue,G.next_story]
	G.want_continue=false
	G.endless=false
	G.next_story=true
	var game=load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	root.check("I · вступление",game.panel_kind=="story" and game.world.frozen and not G.next_story)
	var voice=game.holder.find_child("StoryVoice",true,false)
	var old_stream=voice.player.stream
	for scene in 15:
		voice.conversation(scene)
		root.check("Диалог %d"%scene,voice.echo_id==scene and voice.player.playing and voice.player.stream.get_length()>11.8 and voice.echo.mouth_levels.size()>=239)
		voice._ended()
	root.check("Диалоги · возврат к главе",voice.player.stream==old_stream and not voice.screen.visible)
	var saved_voice=G.settings.voice
	G.settings.voice=1.0
	root.check("Голос · без автозапуска",not voice.player.playing and not voice.words.visible and not G.narrating)
	for i in 12:
		voice.select_record(i,"Тест")
		root.check("Голос · запись %d"%(i+1),voice.player.stream!=null and voice.length>3 and not voice.player.stream.loop)
	voice.select_record(0,"Тест")
	voice.action.pressed.emit()
	root.check("Голос · старт",G.narrating and voice.player.playing and voice.screen.visible)
	voice.action.pressed.emit()
	root.check("Голос · пауза",not G.narrating and voice.player.stream_paused)
	voice.action.pressed.emit()
	voice.toggle.pressed.emit()
	root.check("Голос · продолжение с текстом",G.narrating and not voice.player.stream_paused and voice.words.visible)
	game._story_start()
	root.check("Голос · выход",not G.narrating)
	G.settings.voice=saved_voice
	game._close_panel()
	var was_frozen:bool=game.world.frozen
	game._exit_to_menu()
	root.check("Выход приостанавливает мир",game.panel_kind=="exit" and game.world.frozen)
	game._close_panel()
	root.check("Продолжить игру",game.panel_kind=="" and game.world.frozen==was_frozen)
	game._start_build("house")
	var pad=game.site_pad
	pad.sync()
	root.check("Макет · подпись не перекрывает панель",not pad.keys[0].get_global_rect().intersects(game.build_label.get_global_rect()) and not pad.keys[4].visible and not pad.keys[5].visible)
	root.check("Панель ресурсов",game.top_labels.has_all(["gold","emerald","crystal","copper"]) and game.top_labels.size()==16)
	game._end_build()
	game._story_page()
	game._show_map()
	root.check("Атлас · пауза",game.panel_kind=="atlas" and game.world.frozen and game.atlas.pins.size()==9)
	game.atlas.pins[6].pressed.emit()
	game._close_panel()
	root.check("Атлас · возврат",not game.world.frozen and game.atlas==null)
	game._story_page()
	game._story_bake()
	root.check("I · выпечка из журнала",not game.world.frozen and game.world.craft_queue.size()==1)
	game._story_page()
	game._story_ruin()
	root.check("I · переход к метке",game.world.selected.get("kind")=="obj" and not game.world.frozen)
	game.free()
	G.want_continue=false
	G.endless=false
	var standard=load("res://scenes/game.tscn").instantiate()
	root.add_child(standard)
	standard._show_map()
	root.check("Стандартный · карта биомов без сюжетного атласа",standard.panel_kind=="atlas" and standard.atlas!=null and not standard.world.atlas_cache())
	standard._local_map()
	root.check("Стандартный · мини-карта доступна",standard.panel_kind=="map" and standard.atlas==null)
	standard._close_panel()
	root.check("Стандартный после сюжета",standard.world.story.is_empty() and standard.story_button==null and standard.world.stronghold==null)
	standard.free()
	G.endless=old[0]
	G.want_continue=old[1]
	G.next_story=old[2]

static func complete(root,w:World)->void:
	var snapshot:=w.story.duplicate(true)
	for chapter in range(1,11):
		w.story.chapter=chapter
		w.story.note=false
		root.check("Дневник · глава %d"%chapter,not Guide.entry(w.story).is_empty() and not Guide.task(w).is_empty())
	w.story=snapshot
	root.check("Дневник · разгадка без подмены названий",Guide.SIGNS==["Корни","Годы","Волна","Огонь","Равновесие"])
	var archive:=w.to_dict()
	archive.story={"choice":"signal","chapter":1,"house":true,"note":true,"bread":true,"opening":false}
	var old:=World.new()
	root.add_child(old)
	root.check("Перенос 206 без повтора награды",old.load_dict(archive) and old.story.chapter==3 and old.villagers.size()==w.villagers.size() and not old.story_decide("signal"))
	old.free()
	for n in 6:
		var site=w.obj_at(Vector2i(w.story.x,w.story.y))
		root.check("Экспедиция %d"%n,site!=null and site.t=="ruin" and not w.campaign_step())
		if site==null: return
		w.loot_obj(site,w.villagers[0])
		root.check("Запись %d"%n, Guide.entry(w.story)==Guide.CLUES[n] and not Guide.task(w).is_empty())
		root.check("Находка %d"%n,w.story.found==n+1 and w.campaign_step())
	root.check("Храм · ошибка",w.story.chapter==6 and not w.ignite(3) and w.story.lit==0)
	for n in 5: root.check("Светильник %d"%n,w.ignite(n))
	root.check("VII · Игнар",w.campaign_step() and not w.campaign_step())
	var cell=root.find_free(w,"tower",0,[])
	if cell!=null:
		var tower=w.place_building("tower",cell,true)
		w.finish_building(tower)
	root.check("VIII · оборона",w.campaign_step() and w.campaign_step() and w.raid_on and w.story.battle)
	var bosses:=w.animals.filter(func(a):return a.commander)
	root.check("VIII · один командир",bosses.size()==1)
	if bosses.size()==1:
		var boss:Animal=bosses[0]
		var loss:=10 if w.raiders_alive()>1 else 20
		w.hit_animal(boss,20,null,true)
		root.check("VIII · щит и сохранение",boss.hp==320-loss and Animal.from_dict(boss.to_dict(),w).commander)
	for a in w.animals:
		if a.raider: a.alive=false
	w._raid_tick(0.05)
	root.check("IX · разлом",w.story.victory and w.campaign_step() and w.campaign_step() and not w.campaign_step())
	w.time_s+=10.0
	root.check("X · храм",w.campaign_step() and w.story.chapter==10)
	root.check("Ключ · храм ещё закрыт",w.story_gems()==27 and not w.buy_gate_key())
	var end=w.obj_at(Vector2i(w.story.x,w.story.y))
	if end!=null: w.loot_obj(end,w.villagers[0])
	root.check("Ключ · нельзя обойти ворота",w.story_gems()==30 and not w.enter_silence() and not w.campaign_step())
	var legacy:=w.to_dict()
	legacy.story.erase("gate_key")
	legacy.story.erase("crossed")
	root.check("Ключ · перенос 208",w.load_dict(JSON.parse_string(JSON.stringify(legacy))) and w.story_gems()==30)
	for flag in ["house","bread","victory","note"]:
		w.story[flag]=false
		root.check("Ключ · без "+flag,not w.buy_gate_key())
		w.story[flag]=true
	root.check("Ключ · списание один раз",w.buy_gate_key() and w.story_gems()==0 and not w.buy_gate_key() and not w.campaign_step())
	root.check("Ключ · загрузка покупки",w.load_dict(JSON.parse_string(JSON.stringify(w.to_dict()))) and w.story.gate_key and not w.buy_gate_key())
	root.check("Ключ · переход",w.enter_silence() and not w.enter_silence())
	root.check("Ключ · по ту сторону",w.load_dict(JSON.parse_string(JSON.stringify(w.to_dict()))) and w.story.crossed)
	root.check("Безмолвие · закрытая печать",not w.campaign_step() and not w.atlas_travel(4))
	var at_gate:=JSON.parse_string(JSON.stringify(w.to_dict())) as Dictionary
	for path in [1,2]:
		root.check("Мост %d"%path,w.load_dict(at_gate) and w.atlas_travel(path) and not w.atlas_travel(3-path))
		root.check("Кристалл %d"%path,not w.atlas_relic(3) and w.atlas_relic(2-path))
		root.check("Круг памяти %d"%path,w.load_dict(JSON.parse_string(JSON.stringify(w.to_dict()))) and w.story.branch==path and w.story.trail==3 and not w.campaign_step())
		root.check("Печать %d"%path,w.atlas_relic(2) and w.story.trail==4)
	root.check("Финал · Роща",w.final_route()==1)
	w.story.choice="silence"
	root.check("Финал · Фонарь",w.final_route()==0)
	w.wilds.hp=0
	w.wilds.dunes.hp=0
	root.check("Финал · Пропавшие",w.final_route()==2)
	var medicine:=w.get_stock("medicine")
	root.check("Оазис · однократная находка",w.atlas_cache() and not w.atlas_cache() and w.get_stock("medicine")==medicine+2)
	root.check("Эпилог",w.campaign_step() and w.story.done and not w.campaign_step())
	var snap:=w.to_dict()
	var crystal:Vector2i=Vector2i(-1,-1)
	for o in snap.objs:
		if o[2]=="crystal":
			o[4]=50
			crystal=Vector2i(o[0],o[1])
			break
	root.check("Эпилог после загрузки",w.load_dict(JSON.parse_string(JSON.stringify(snap))) and w.story.done and w.final_route()==2)
	root.check("Кристаллы · остаток",G.OBJ.crystal.amt==2 and (crystal.x<0 or w.obj_at(crystal).amt==2))
