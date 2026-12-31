extends RefCounted

static func run(root)->void:
	var w:=World.new()
	root.add_child(w)
	w.new_world(784)
	var old:=w.to_dict()
	old.erase("ore_version")
	var cells:={}
	var amounts:={"rock":5,"iron":6,"copper":10}
	for e in old.objs:
		if amounts.has(e[2]) and not cells.has(e[2]):
			cells[e[2]]=Vector2i(e[0],e[1])
			e[4]=amounts[e[2]]
	root.check("Старое сохранение с тремя типами жил",cells.size()==3 and w.load_dict(old))
	for kind in cells:
		var o=w.obj_at(cells[kind])
		root.check("Разовое обновление "+kind,o.amt==50)
		o.amt=7
	var snap:Dictionary=JSON.parse_string(JSON.stringify(w.to_dict()))
	root.check("Повторная загрузка карты",w.load_dict(snap))
	for kind in cells:
		var o=w.obj_at(cells[kind])
		root.check("Запас не восполняется "+kind,o.amt==7)
		o.amt=0
		w.deplete_obj(o)
	w._regrow(3600)
	root.check("Сохранение выработанной карты",w.load_dict(JSON.parse_string(JSON.stringify(w.to_dict()))))
	for kind in cells:
		var c:Vector2i=cells[kind]
		root.check("Исчезает без обломков "+kind,w.obj_at(c)==null and w.remains_at(c)==null and w.mined_cells.has(c.y*w.map_w+c.x))
	var v:Villager=w.villagers[0]
	v.prof="swordsman"
	v.hp=v.hp_limit()
	v.armor=100
	var before:=v.hp
	w.hurt_villager(v,10.0,"меч")
	var actual:=before-v.hp
	v.heal(1)
	var readout:=preload("res://scripts/health_readout.gd").new()
	readout.refresh(v,w.time_s)
	root.check("Панель учитывает броню, лечение не скрывает потери",actual>0 and is_equal_approx(actual,v.loss.total(w.time_s)) and "−" in readout.damage_label.text and is_equal_approx(readout.bar.value,v.hp))
	var a:Animal=w.animals[0]
	a.hurt(1.0,null)
	readout.refresh(a,w.time_s)
	root.check("Панель противника показывает потерю",a.loss.total(w.time_s)==1 and "−1" in readout.damage_label.text)
	readout.refresh(v,w.time_s+3.1)
	root.check("Устаревший урон исчезает",v.loss.total(w.time_s+3.1)==0 and "Без потерь" in readout.damage_label.text)
	readout.free()
	w.free()
