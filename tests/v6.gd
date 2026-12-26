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
		root.check("V6 ручная точка не затирается",G.read_copy(slot,".manual").stock.wood==87)
		root.check("V6 ротация трёх копий",G.read_copy(slot,".3").stock.wood==89)
		var raw:=FileAccess.get_file_as_string(G.slot_path(slot))
		root.check("V6 защита от подмены номера слота",G._decode_slot((slot+1)%15,raw).is_empty())
		var packet:Dictionary=JSON.parse_string(raw)
		packet.payload+=" "
		G._write_atomic(G.slot_path(slot),JSON.stringify(packet))
		root.check("V6 восстановление после повреждения",G.read_slot(slot).stock.wood==91)
		root.check("V6 старый JSON читается",G._decode_slot(slot,JSON.stringify(d)).stock.wood==87)
		root.check("V6 запись отклоняет неполный мир",not G.write_slot(slot,"{}"))
		G.manual_slot=slot
		G.want_continue=true
		scene.free()
		scene=load("res://scenes/game.tscn").instantiate()
		root.add_child(scene)
		w=scene.world
		root.check("V6 загрузка ручной точки в новой сцене",w.get_stock("wood")==87)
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
				root.check("V6 резерв сохранён при перезапуске",copy.load_dict(JSON.parse_string(JSON.stringify(w.to_dict()))) and copy.buildings[b.id].has("supply") and copy.buildings[b.id].carrier==0)
				copy.free()
				if not v.path.is_empty(): v.pos=v.path[-1]
				v._arrive()
				root.check("V6 доставка до начала стройки",b.has("delivered") and not b.has("supply") and w.get_stock("wood")==paid)
				v.interrupt()
			w.demolish(b)
			root.check("V6 отмена возвращает резерв один раз",w.get_stock("wood")==80)
		w.free()
