extends RefCounted
# Регрессии пакета «День 6».

static func run(root)->void:
	var saved:=G.settings.duplicate()
	var w:=World.new()
	root.add_child(w)
	w.new_world(606,false)
	# цены строительства вдвое ниже, улучшения по прежней базе
	var halved:=true
	for t in G.BUILD:
		if t=="townhall": continue
		var cost:Dictionary=G.build_cost(t)
		for k in G.BUILD[t].cost:
			halved=halved and int(cost[k])==maxi(1,ceili(int(G.BUILD[t].cost[k])/2.0))
	root.check("Цены строительства вдвое ниже",halved)
	var house={"type":"house","lvl":1}
	root.check("Улучшение стоит как раньше",w.upgrade_cost(house).wood==ceili(int(G.BUILD.house.cost.wood)*0.7))
	for k in G.BUILD.house.cost: w.stock[k]=100
	var site=w.place_building("house",w.spawn_cell+Vector2i(3,-2),false)
	root.check("Списана половина",site!=null and w.get_stock("wood")==100-int(G.build_cost("house").wood) and w.get_stock("stone")==100-int(G.build_cost("house").stone))
	if site!=null:
		w.demolish(site)
		root.check("Отмена не приносит больше, чем заплачено",w.get_stock("wood")<=100 and w.get_stock("stone")<=100)
	apples(root,w)
	night(root,w)
	winter(root,w)
	preload("res://tests/day6b.gd").run(root)
	preload("res://tests/day6c.gd").run(root)
	preload("res://tests/growth.gd").run(root)
	G.settings=saved
	G.apply_settings()
	w.free()

static func orchard(w)->Array:
	return w.objs.filter(func(o): return o!=null and o.t=="apple")

static func apples(root,w)->void:
	var trees:=orchard(w)
	root.check("В новом мире есть яблони",trees.size()>=5,str(trees.size()))
	if trees.is_empty(): return
	var old_time:float=w.time_s
	w.time_s=G.DAY_LEN*7.0
	w._season_apples()
	root.check("Осенью на яблонях плоды",w.season()==2 and int(trees[0].amt)==4)
	trees[0].amt=0
	var save=JSON.parse_string(JSON.stringify(w.to_dict()))
	var copy:=World.new()
	root.add_child(copy)
	var loaded:bool=copy.load_dict(save)
	var again:=orchard(copy)
	root.check("Загрузка не возвращает собранные яблоки и не сажает новые",loaded and again.size()==trees.size() and again.filter(func(o): return int(o.amt)==0).size()==1)
	save.erase("apples")
	save.objs=save.objs.filter(func(o): return o[2]!="apple")
	var older:=World.new()
	root.add_child(older)
	var opened:bool=older.load_dict(save)
	root.check("Старый мир получает яблони",opened and orchard(older).size()>=5)
	copy.free()
	older.free()
	var food:int=w.food_total()
	w.add_stock("apples",3)
	root.check("Яблоки считаются едой",w.food_total()==food+3)
	w.time_s=G.DAY_LEN*10.0
	w._season_apples()
	root.check("Зимой плодов нет",w.season()==3 and trees.filter(func(o): return int(o.amt)>0).is_empty())
	root.check("Зимний вид яблони - голые ветки",int(w._obj_art(trees[0]).fr)==3)
	w.time_s=old_time

static func night(root,w)->void:
	var p=w.province
	var bandits:=func(): return w.animals.filter(func(a): return a.kind=="bandit").size()
	var before:int=bandits.call()
	var old_time:float=w.time_s
	w.raid_on=false
	w.time_s=G.DAY_LEN*(12.0/24.0)
	p.data.danger=0.0
	p.interval=0.0
	p.tick(0.05)
	root.check("Днём новый налёт не начинается",bandits.call()==before)
	w.time_s=G.DAY_LEN*(23.0/24.0)
	p.data.danger=0.0
	p.interval=0.0
	p.tick(0.05)
	root.check("Ночью налёт начинается",w.is_night() and (bandits.call()>before or p.data.danger>0.0))
	w.time_s=old_time

static func winter(root,w)->void:
	var old_time:float=w.time_s
	w.time_s=G.DAY_LEN*1.0
	var summer:Array=w._farm_art()
	var green:Rect2=w.grass_src(3,4,1,false,64)
	w.time_s=G.DAY_LEN*10.0
	var cold:Array=w._farm_art()
	var frozen_grass:Rect2=w.grass_src(3,4,1,false,64)
	root.check("Зимнее поле и трава меняются по сезону",summer[1]!=cold[1] and frozen_grass.position.y==green.position.y+128)
	var kinds:={}
	for x in 12:
		for y in 12: kinds[w.grass_src(x,y,0,false,64).position.x]=true
	root.check("Трава не повторяется одним узором",kinds.size()>=6)
	var first:Array=w.flame_frame(1)
	w.anim_t+=0.2
	root.check("Пламя костра движется",w.flame_frame(1)[0]!=first[0])
	w.time_s=old_time
