extends RefCounted

static func meet(w,a,b,job:="farmer")->bool:
	var t=w.province.barter
	t.cancel()
	t.cooldown=0
	for v in [a,b]:
		v.interrupt()
		v.prof=job if v==a else "farmer"
		v.post=0
		v.say_t=0
		v.trade_after=0
		v.thirst=90
		v.energy=90
	a.think()
	if t.buyer!=a: return false
	for i in 120:
		if t.phase!="walk": break
		a.tick(.05)
		t.tick(.05)
	return t.phase=="ask" and t.seller==b and a.pos.distance_to(b.pos)<=43

static func run(root)->void:
	for endless in [false,true]:
		var w:=World.new()
		root.add_child(w)
		w.new_world(812,endless, true)
		w.animals.clear()
		var a=w.villagers[0]
		var b=w.villagers[1]
		var cells=w.land_cells_near(w.center_of(w.spawn_cell),4,12)
		a.pos=w.center_of(cells[0])
		b.pos=w.center_of(cells[5])
		a.hunger=47
		b.hunger=90
		a.pocket={"gold":3,"grain":2}
		b.pocket={"bread":1}
		var t=w.province.barter
		root.check("Встреча и цена хлеба",meet(w,a,b) and "3 золотых и 2 зерна" in a.say)
		t.tick(3.7)
		root.check("Сначала анимация",t.phase=="handoff" and b.pocket.bread==1)
		t.tick(1.9)
		t.tick(2.1)
		root.check("Обмен и благодарность",a.pocket.get("bread",0)==1 and a.pocket.gold==0 and a.pocket.grain==0 and b.pocket.bread==0 and b.pocket.get("gold",0)==3 and b.pocket.get("grain",0)==2 and "спасибо" in b.say)
		a.pocket={"emerald":1}
		b.pocket={"bread":1}
		b.hunger=61
		var ok:=meet(w,a,b)
		t.tick(3.7)
		root.check("Отказ от продажи последней порции",ok and t.phase=="end" and "живот" in b.say and b.pocket.bread==1 and a.pocket.emerald==1)
		a.hp=105
		b.pocket={"medicine":1}
		ok=meet(w,a,b)
		t.tick(3.7)
		w.raid_on=true
		t.tick(2)
		w.raid_on=false
		root.check("Тревога отменяет передачу",ok and t.buyer==null and b.pocket.medicine==1 and a.pocket.emerald==1)
		ok=meet(w,a,b)
		t.tick(3.7)
		t.tick(2)
		root.check("Лекарство за изумруд",ok and a.pocket.get("medicine",0)==1 and b.pocket.get("emerald",0)==1 and w.province.data.trades==2)
		var d=JSON.parse_string(JSON.stringify(w.to_dict()))
		d.b.append({"type":"market","id":999,"x":2,"y":3,"sx":2,"sy":2})
		var restored:=World.new()
		root.add_child(restored)
		root.check("Возврат за рынок",G.valid_world(d) and restored.load_dict(d) and restored.get_stock("wood")==w.get_stock("wood")+24 and restored.get_stock("stone")==w.get_stock("stone")+8 and not restored.buildings.has(999) and restored.villagers[0].pocket.get("medicine",0)==1)
		restored.free()
		a.hp=140
		a.hunger=90
		a.tools={}
		a.pocket={"gold":2}
		b.pocket={"iron":1}
		w.stock={"wood":4}
		w.buildings[999]={"type":"workshop","done":true,"lvl":1}
		ok=meet(w,a,b,"miner")
		t.tick(3.7)
		t.tick(1.9)
		root.check("Железо для топора",ok and b.pocket.get("gold",0)==2 and b.pocket.iron==0 and w.craft_queue.size()==1 and w.craft_queue[0].id=="axe" and w.get_stock("wood")==2 and w.get_stock("iron")==0)
		w.free()
