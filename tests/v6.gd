extends RefCounted

static func run(root)->void:
	var slot:=G.free_slot()
	if slot<0:
		root.check("V6 нужен свободный тестовый слот",false)
		return
	var old:=[G.active_slot,G.want_continue,G.endless,G.world_title,G.manual_slot]
	G.active_slot=slot
	G.want_continue=false
	G.endless=false
	G.world_title="V6"
	var scene=load("res://scenes/game.tscn").instantiate()
	root.add_child(scene)
	scene._show_menu()
	var w:World=scene.world
	w.stock.wood=87
	var pressed:=false
	for button in scene.find_children("*","Button",true,false):
		if button.text=="Сохранить сейчас":
			button.pressed.emit()
			pressed=true
			break
	var d:=G.read_slot(slot)
	root.check("V6 кнопка сохраняет текущий мир",pressed and not d.is_empty() and d.stock.wood==87)
	if not d.is_empty():
		for n in range(88,92):
			w.stock.wood=n
			root.check("V6 автосохранение %d"%n,scene.save_game(true))
		w.stock.wood=92
		scene.save_game(true,true)
		w.stock.wood=93
		scene._join_save()
		root.check("V6 фоновый снимок независим от следующего кадра",G.read_slot(slot).stock.wood==92)
		var archive=preload("res://scripts/archives.gd").new()
		root.add_child(archive)
		var card=archive.card(slot,{"time":d.time,"people":d.v.size()},"Мир")
		var captions=card.find_children("*","Button",true,false).map(func(b):return b.text)
		root.check("Мир с ручной копией открывается одной кнопкой",captions.count("Войти")==1 and not captions.any(func(t):return t.begins_with("Ручное")))
		card.free()
		archive.free()
		root.check("V6 ручная точка не затирается",G.read_copy(slot,".manual").stock.wood==87)
		root.check("V6 ротация трёх копий",G.read_copy(slot,".3").stock.wood==89)
		var temp:=ProjectSettings.globalize_path(G.slot_path(slot)+".tmp")
		var blocked:=DirAccess.make_dir_absolute(temp)==OK
		root.check("V6 отказ записи сохраняет все исправные поколения",blocked and not scene.save_game(true) and G.read_copy(slot,".3").stock.wood==89 and G.read_slot(slot).stock.wood==92)
		if blocked: DirAccess.remove_absolute(temp)
		var raw:=FileAccess.get_file_as_string(G.slot_path(slot))
		root.check("V6 защита от подмены номера слота",G._decode_slot((slot+1)%15,raw).is_empty())
		var packet:Dictionary=JSON.parse_string(raw)
		packet.payload+=" "
		G._write_atomic(G.slot_path(slot),JSON.stringify(packet))
		root.check("V6 восстановление после повреждения",G.read_slot(slot).stock.wood==91)
		root.check("V6 старый JSON читается",G._decode_slot(slot,JSON.stringify(d)).stock.wood==87)
		root.check("V6 запись отклоняет неполный мир",not G.write_slot(slot,"{}"))
		G._write_atomic(G.slot_path(slot),raw)
		G._write_atomic(G.slot_path(slot)+".1","broken")
		G.world_title="V6 переименован"
		root.check("V6 испорченная копия не вытесняет исправную",scene.save_game(true) and G.read_copy(slot,".2").stock.wood==90 and G.read_copy(slot,".3").stock.wood==89)
		G.manual_slot=slot
		G.want_continue=true
		scene.free()
		scene=load("res://scenes/game.tscn").instantiate()
		root.add_child(scene)
		w=scene.world
		root.check("V6 ручная точка сохраняет новое имя",G.world_title=="V6 переименован")
		root.check("V6 загрузка ручной точки в новой сцене",w.get_stock("wood")==87)
		var bad:=d.duplicate(true)
		bad.cam=[0,1]
		root.check("V6 обрезанная камера",not G.valid_world(bad))
		bad.cam=[0,1,0]
		root.check("V6 нулевой масштаб",not G.valid_world(bad))
		bad.erase("cam")
		bad.spawn=[-1,0]
		root.check("V6 точка за картой",not G.valid_world(bad))
		G.erase_slot(slot)
		var path:=G.slot_path(slot)
		G._stage_file(path,"{")
		root.check("V6 обрыв записи не занимает слот",not G.slot_exists(slot) and G.read_slot(slot).is_empty() and G.recovered_slot==-1)
		G._stage_file(path,raw)
		root.check("V6 восстановление первой записи",G.slot_exists(slot) and G.read_slot(slot).get("stock",{}).get("wood")==92 and G.recovered_slot==slot and FileAccess.file_exists(path))
		root.check("V6 оповещение ожидает входа после просмотра списка",not G.read_slot(slot).is_empty() and G.restored_staging.has(slot))
		G._write_atomic(path,JSON.stringify(d))
		G._stage_file(path,raw)
		root.check("V6 завершённая запись важнее временной",G.read_slot(slot).stock.wood==87)
		root.check("V6 миграция старого мира",G.write_slot(slot,JSON.stringify(d)) and JSON.parse_string(FileAccess.get_file_as_string(path)).format==1 and G.read_copy(slot,".1").stock.wood==87)
	G.erase_slot(slot)
	root.check("V6 удаление слота вместе с копиями",not G.slot_exists(slot))
	scene.free()
	G.active_slot=old[0]
	G.want_continue=old[1]
	G.endless=old[2]
	G.world_title=old[3]
	G.manual_slot=old[4]
	root.check("V6 волк без воя",Animal.STATS.wolf.death_snd=="")
	for mode in [false,true]:
		w=World.new()
		root.add_child(w)
		w.new_world(341,mode)
		var v:Villager=w.villagers[0]
		v.interrupt()
		v.prof="builder"
		v.order={"type":"gather","cell":w.spawn_cell}
		root.check("V6 строитель отказывается от добычи",not v._do_order() and v.order.is_empty())
		w.stock.wood=80
		w.stock.stone=60
		var loc=root.find_free(w,"depot",0,[])
		var b=w.place_building("depot",loc) if loc!=null else null
		root.check("V6 стройдвор из стартовых запасов",b!=null and b.has("supply"))
		if b!=null:
			var paid:=w.get_stock("wood")
			root.check("V6 запрос выдачи",v._job_build() and v.goal=="pickup" and b.carrier==v.id)
			if v.goal=="pickup":
				if not v.path.is_empty(): v.pos=v.path[-1]
				v._arrive()
				root.check("V6 груз в пути",v.goal=="build" and b.issued and b.prog==0)
				var copy:=World.new()
				root.add_child(copy)
				var snapshot:Dictionary=JSON.parse_string(JSON.stringify(w.to_dict()))
				var loaded:=copy.load_dict(snapshot)
				var carrier:Villager=copy.villagers[0]
				root.check("V6 после загрузки тот же строитель продолжает доставку",loaded and copy.buildings[b.id].has("supply") and copy.buildings[b.id].carrier==v.id and carrier.goal=="build" and carrier.gdata.get("cargo",false) and copy.get_stock("wood")==paid)
				carrier.interrupt()
				root.check("V6 прерванная доставка освобождает резерв без нового списания",copy.buildings[b.id].carrier==0 and not copy.buildings[b.id].issued and copy.get_stock("wood")==paid)
				for saved in snapshot.b:
					if saved.id==b.id: saved.carrier=-1
				var orphan:=World.new()
				root.add_child(orphan)
				root.check("V6 исчез перевозчик — заказ доступен другому строителю",orphan.load_dict(snapshot) and orphan.buildings[b.id].carrier==0 and orphan.buildings[b.id].has("supply"))
				orphan.free()
				copy.free()
				if not v.path.is_empty(): v.pos=v.path[-1]
				v._arrive()
				root.check("V6 доставка до начала стройки",b.has("delivered") and not b.has("supply") and w.get_stock("wood")==paid)
				v.interrupt()
			w.demolish(b)
			root.check("V6 отмена возвращает резерв один раз",w.get_stock("wood")==80)
		w.free()

		# A complete but inaccessible yard must not block a reachable one.
		var town:=World.new()
		root.add_child(town)
		town.new_world(341,mode)
		var mover:Villager=town.villagers[0]
		mover.interrupt()
		mover.prof="builder"
		var depot_cell=root.find_free(town,"depot",0,[])
		if depot_cell!=null:
			var yard=town.place_building("depot",depot_cell,true)
			yard.done=true
			var blocked_yard={"id":-40,"type":"depot","x":-10,"y":-10,"sx":3,"sy":2,"done":true}
			town.buildings[-40]=blocked_yard
			var request:={"id":-50,"type":"house","carrier":0,"supply":{"wood":5},"done":false}
			town.buildings[-50]=request
			# Force the closest option to have no passable entrance.
			var close_cell:=town.cell_of(mover.pos)
			blocked_yard.x=close_cell.x-1
			blocked_yard.y=close_cell.y-1
			var previous:={}
			for point in town.access_cells(blocked_yard):
				previous[point]=town.solid[point.y*town.map_w+point.x]
				town.solid[point.y*town.map_w+point.x]=1
			root.check("V6 доступный стройдвор вместо перекрытого",mover._request_supply(request) and mover.gdata.source==yard.id)
			for point in previous: town.solid[point.y*town.map_w+point.x]=previous[point]
			mover.interrupt()
		else: root.check("V6 место для проверки стройдвора",false)
		town.free()
