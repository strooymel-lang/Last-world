extends RefCounted

static func run(root) -> void:
	var w:=World.new()
	root.add_child(w)
	w.new_world(875,true)
	var f=w.stronghold
	root.check("Крепость: 10 жителей и 120 секций",w.villagers.size()==10 and w.buildings.values().filter(func(b): return b.type=="wall").size()==119 and w.buildings[f.data.gate].type=="gate")
	root.check("Крепость: жильё, вода, шахта, ферма", w.free_beds()>=2 and w.has_station("well") and w.has_station("mine") and w.has_station("farm"))
	var d=JSON.parse_string(JSON.stringify(w.to_dict()))
	var other:=World.new()
	root.add_child(other)
	root.check("Загрузка крепости",G.valid_world(d) and other.load_dict(d) and other.stronghold.data.gate==f.data.gate)
	var paths:={}
	for i in 15: paths[G.slot_path(i)]=true
	root.check("15 мест и старый путь",paths.size()==15 and G.slot_path(0)==G.SAVE_PATH)
	other.free()
	var pop:=w.villagers.size()
	f.data.birth=0
	f.data.plan=0
	f.economy(0.1)
	root.check("Пополнение за еду и запуск стройки",w.villagers.size()==pop+1 and f.total("workshop")==1)
	w._auto_assign_jobs()
	root.check("Безработный получает профессию",w.villagers[-1].prof!="none")
	f.data.birth=0
	w.stock={}
	f.economy(0.1)
	root.check("Без еды население не растёт",w.villagers.size()==pop+1)
	f.launch()
	root.check("Штурм издалека",w.raid_wave==1 and w.raiders_alive()>=5 and w.animals.all(func(a):return not a.raider or a.pos.distance_to(w.center_of(f.gate()))>=500))
	root.check("Облачная копия крепости",G.valid_world(JSON.parse_string(JSON.stringify(w.to_dict()))) and not G.valid_world({"endless":true}))
	var saved:=World.new()
	root.add_child(saved)
	root.check("Армия после загрузки",saved.load_dict(JSON.parse_string(JSON.stringify(w.to_dict()))) and saved.animals.any(func(a):return a.enemy=="rider"))
	var scout=saved.villagers[9]
	root.check("Ограниченная вылазка к вражеским лучникам",saved.defense_zone(saved.center_of(saved.stronghold.gate()+Vector2i.DOWN*5)) and not saved.defense_zone(saved.center_of(saved.stronghold.gate()+Vector2i.DOWN*8)))
	var fort=saved.stronghold
	var invader=saved.animals.filter(func(a):return a.raider)[0]
	invader.pos=saved.center_of(fort.gate()+Vector2i.DOWN*2)
	scout.pos=saved.center_of(fort.gate()+Vector2i.UP*2)
	scout.prof="swordsman"
	scout.interrupt()
	saved.sync_gates()
	root.check("За ворота выходит только стража",not fort.intercept(saved.villagers[0]) and fort.intercept(scout))
	for i in 45:
		scout.tick(0.05)
		saved._separate_villagers()
	root.check("Стража прошла закрытые ворота и атаковала",scout.cell().y>fort.gate().y and invader.hp<invader.maxhp and not saved.walkable_px(saved.center_of(fort.gate())))
	invader.alive=false
	for i in 60: scout.tick(0.05)
	root.check("Возврат после перехвата",fort.inside(scout.cell()))
	saved.free()
	for a in w.animals:
		if a.raider: a.alive=false
	w._raid_tick(0.1)
	root.check("Победа и таймер",not w.raid_on and f.data.wins==1 and w.raid_cd>0)
	var gate=w.buildings[f.data.gate]
	f.strike(gate,30)
	root.check("Урон воротам",gate.wounds==30)
	f.strike(gate,500)
	root.check("Пролом без возврата материалов",not w.buildings.has(gate.id) and w.get_stock("wood")==0)
	w.stock={"wood":35,"stone":20,"plank":12}
	root.check("Восстановление ворот",f.mend() and w.buildings.has(f.data.gate))
	var reserve=f.ready_build("tower",f.gate()+Vector2i(10,-1))
	root.check("Передислокация после прорыва",f.reinforce() and reserve.x==f.gate().x+2)
	var guard=w.villagers[6]
	guard.pos=w.center_of(f.gate()+Vector2i(-3,-2))
	f.station(guard)
	root.check("Лучник на вышке",guard.post!=0 and f.staffed(w.buildings[guard.post]))
	f.strike(w.buildings[guard.post],800)
	root.check("Лучник покинул разрушенную вышку",guard.post==0)
	f.recruit()
	root.check("Спартанец",w.villagers.any(func(v):return v.spartan and v.hp==250 and v.hp_limit()==250))
	w.raid_wave=9
	f.launch()
	var giant=w.animals.filter(func(a):return a.enemy=="giant")[0]
	root.check("Музыка десятой волны",G.score(w)==12)
	root.check("Разрушитель на десятой волне",giant.maxhp>=410)
	f.data.charge=100
	giant.hp=100
	root.check("Залп без мгновенного урона",f.volley() and giant.hp==100 and not f.volley() and f.rain.size()==w.raiders_alive())
	root.check("Запись залпа и прилёт",load("res://assets/s_volley.ogg").get_length()>0.9 and load("res://assets/s_arrival.ogg").get_length()>0.3 and load("res://assets/s_bow.wav").get_length()>0.45)
	f.arrows(0.3)
	root.check("Без преждевременного звука попадания",not f.volley_landed)
	var dodge=f.rain[1].unit
	var initial_hp:float=dodge.hp
	dodge.pos.x+=100
	root.check("Полёт залпа и звук",giant.hp==100 and f.rain[0].has("b") and ResourceLoader.exists("res://assets/s_volley.ogg"))
	f.arrows(1.7)
	root.check("Звук прилёта при попадании",f.volley_landed)
	f.arrows(1.0)
	root.check("Залп 100 → 80 один раз и промах при уклонении",giant.hp==80 and dodge.hp==initial_hp and f.rain.is_empty())
	f.data.kills=99
	w.stock={}
	w.hit_animal(giant,1000,null)
	f.medals()
	f.medals()
	root.check("Сотня и гном без дублей",f.data.gems==2 and w.get_stock("wood")==20 and w.get_stock("stone")==20 and f.data.giants==1)
	root.check("Алмазы и здоровье",f.buy("health") and w.villagers[0].hp_limit()==180 and not f.buy("armor"))
	var again:=World.new()
	root.add_child(again)
	again.load_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	again.stronghold.medals()
	root.check("Награды после загрузки",again.stronghold.data.gems==0 and again.villagers[0].hp_limit()==180)
	again.free()
	w.free()
	for mode in [false,true]:
		var arena:=World.new()
		root.add_child(arena)
		arena.new_world(231,mode)
		root.check("Разные наборы музыки "+str(mode),(G.score(arena)>=6)==mode)
		var v=arena.villagers[0]
		var a=arena.spawn_animal("wolf",v.pos+Vector2(20,0))
		arena.hurt_villager(v,1,"Удар",a)
		arena.hit_animal(a,1,v)
		root.check("Реакция на удар "+str(mode),v.flinch>0 and a.flinch>0 and v.recoil!=a.recoil)
		arena._update_visuals(0.25)
		root.check("Вспышка закончилась "+str(mode),v.flinch==0 and a.flinch==0)
		arena.free()
	var ok:=true
	for i in G.TRACKS.size():
		var audio=G._get_track(i)
		ok=ok and audio!=null and audio.get_length()>55
	root.check("Все музыкальные файлы",ok)
	var archive=preload("res://scripts/archives.gd").new()
	root.add_child(archive)
	preload("res://tests/realms.gd").run(root)
	root.check("Название не задаёт режим",archive.mode_name({"title":"Бесконечный"})=="Стандартный" and archive.mode_name({"title":"Стандартный","endless":true})=="Бесконечный")
	var free:=G.free_slot()
	if free>=0:
		var prior:=G.world_title
		var source:Dictionary=d.duplicate(true)
		source.title="Север"
		if G.write_slot(free,JSON.stringify(source)):
			archive.refresh()
			archive.begin_name(free)
			var row=archive.list.get_child(archive.list.get_child_count()-1)
			var enter=row.get_child(2)
			root.check("Вход доступен при переименовании",enter.text=="Войти" and not enter.disabled)
			archive.edit_name.text="Черновик"
			enter.pressed.emit()
			root.check("Вход с правкой требует подтверждения и сохраняет исходный мир",archive.confirm.visible and G.read_slot(free).title=="Север")
			archive.confirm.hide()
			archive.edit_name.text="   "
			archive.apply_name()
			root.check("Пустое имя отклонено",G.read_slot(free).title=="Север")
			archive.cancel_name()
			archive.begin_name(free)
			archive.edit_name.text="  Стандартный  "
			archive.apply_name()
			var result:=G.read_slot(free)
			source.title="Стандартный"
			root.check("Меняется только название",result.recursive_equal(source,20))
			root.check("В облаке виден фактический режим",archive.slot.get_item_text(free).ends_with("Бесконечный  ·  Стандартный"))
			DirAccess.remove_absolute(ProjectSettings.globalize_path(G.slot_path(free)))
			G.world_title=prior
	archive.free()
	var intro=load("res://scenes/intro.tscn").instantiate()
	root.add_child(intro)
	root.check("Подпись автора при запуске",intro.get_node("Title/Author").text=="𝙰𝚁𝙺𝙰𝙳𝙰_𝙿𝚕𝚊𝚢")
	root.check("Старт без старой заставки",not ProjectSettings.get_setting("application/boot_splash/show_image") and intro.MENU.resource_path=="res://scenes/menu.tscn")
	root.check("Звук заставки без повтора",not intro.SOUND.loop and intro.SOUND.get_length()>2.5 and intro.SOUND.get_length()<=intro.DURATION)
	intro._process(3.16)
	root.check("Блик проходит по видимой надписи",intro.title.modulate.a>0.99 and absf(intro.shine.get_shader_parameter("sweep"))<100)
	root.check("Пять секунд с подписью автора",intro.DURATION==5.0 and intro.get_node("Credit").text=="АВТОР")
	intro._process(1.24)
	root.check("Имя и роль хорошо видны на 4,4 секунды",intro.title.modulate.a==1.0 and intro.get_node("Credit").modulate.a==1.0 and not intro.leaving)
	intro._process(0.35)
	root.check("Обе строки плавно исчезают",intro.title.modulate.a>0 and intro.title.modulate.a<1 and intro.title.modulate.a==intro.get_node("Credit").modulate.a)
	intro.free()
	var sky:=World.new()
	root.add_child(sky)
	var lens:=Camera2D.new()
	sky.add_child(lens)
	sky.camera=lens
	lens.zoom=Vector2(2,2)
	lens.position=Vector2(1900,1900)
	lens.make_current()
	lens.force_update_scroll()
	var dragon=preload("res://scripts/dragon.gd").new()
	dragon.world=sky
	sky.add_child(dragon)
	dragon._process(0.01)
	var span:float=dragon.extent.x
	root.check("Дракон начинает за правым краем",dragon.position.x-dragon.scale.x*768>dragon.origin.x+span*0.5)
	dragon._process(2.29)
	var pos:Vector2=dragon.position
	var screen:Vector2=dragon.get_global_transform_with_canvas().origin
	lens.position.x+=120
	lens.force_update_scroll()
	dragon._process(0.0)
	root.check("Панорама сдвигает дракона на экране, маршрут остаётся в мире",dragon.position.is_equal_approx(pos) and absf(dragon.get_global_transform_with_canvas().origin.x-screen.x+240)<1)
	root.check("Длина дракона близка к ширине экрана",is_equal_approx(dragon.scale.x*1536/span,0.96))
	root.check("Рык один раз за пролёт",dragon.sounded and not dragon.ROAR.loop and dragon.ROAR.get_length()>2.9)
	root.check("Крылья используют общую геометрию",dragon.get_child(0).mesh==dragon.get_child(2).mesh and dragon.get_child(0).texture==dragon.get_child(1).texture)
	sky.frozen=true
	dragon._process(1)
	root.check("Пауза останавливает полёт",dragon.position.is_equal_approx(pos))
	sky.frozen=false
	dragon._process(1.94)
	root.check("Хвост ушёл полностью до затухания",dragon.visible and dragon.modulate.a>0.99 and dragon.position.x+768*dragon.scale.x<dragon.origin.x-span*0.5)
	dragon._process(0.45)
	root.check("После пролёта дракон и рык выключены",not dragon.visible and not dragon.call_player.playing)
	dragon.clock=dragon.INTERVAL
	dragon._process(0.01)
	lens.zoom=Vector2.ONE*0.55
	lens.force_update_scroll()
	dragon._process(4.7)
	root.check("После отдаления хвост остаётся видимым",dragon.visible and dragon.modulate.a==1.0)
	dragon._process(4.0)
	root.check("При дальнем обзоре пролёт завершается за краем",not dragon.visible)
	sky.free()
	preload("res://tests/expansion.gd").run(root)
	preload("res://tests/settlement_ui.gd").hazards(root)
	preload("res://tests/winter.gd").run(root)
	preload("res://tests/paths.gd").run(root)
	preload("res://tests/barter.gd").run(root)
	preload("res://tests/frontier.gd").run(root)
	preload("res://tests/ambient_fire.gd").run(root)
	preload("res://tests/foliage.gd").run(root)
