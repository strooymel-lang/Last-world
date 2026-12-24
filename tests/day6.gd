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
	G.settings=saved
	w.free()
