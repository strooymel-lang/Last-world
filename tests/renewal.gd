extends RefCounted

static func run(root)->void:
	var w:=World.new()
	root.add_child(w)
	w.new_world(341,false,false,1,true)
	w.revealed.fill(1)
	var old:=G.settings.duplicate()
	w.night_f=1
	w.time_s=G.DAY_LEN*10
	for tier in [0,1,3]:
		G.settings.detail=tier
		G.settings.quality=tier
		root.check("Зимнее сияние · "+str(tier),w.wilds.sky_visible(w)==(tier==3))
	w.night_f=0
	root.check("Днём без сияния",not w.wilds.sky_visible(w))
	w.night_f=1
	w.time_s=0
	root.check("Весной без сияния",not w.wilds.sky_visible(w))
	G.settings=old
	var home:=w.spawn_cell
	var cell:=Vector2i.ZERO
	for pos in w.land_cells_near(w.center_of(home),12,48):
		if w.can_place("well",pos) and not w.wilds.decor.has(pos):
			cell=pos
			break
	w.wilds.decor[cell]=15
	var p:=w.pick(w.center_of(cell)-Vector2(0,13))
	root.check("Колодец · выбор",p.get("kind")=="old_site" and p.ref.type=="well")
	if p.get("kind")=="old_site":
		w.stock.wood=0
		w.stock.stone=200
		root.check("Без дерева колодец остаётся",w.renew_site(p.ref)!="" and w.wilds.decor.has(cell) and w.stock.stone==200)
		w.stock.wood=200
		var price:=G.build_cost("well")
		var result:=w.renew_site(p.ref)
		root.check("Колодец · обычная цена",result=="" and w.stock.wood==200-price.wood and w.stock.stone==200-price.stone,result)
		root.check("Нельзя восстановить дважды",w.renew_site(p.ref)!="" and w.stock.wood==200-price.wood)
		if result=="":
			var site=w.selected.ref
			root.check("Доставка материалов",not site.done and site.supply==price)
			site.erase("supply")
			w.finish_building(site)
			root.check("Колодец даёт воду",w.water_spots(w.center_of(home)).size()>0)
	var tower:Vector2i=w.wilds.sites[1]
	var obj=w.old_pick(w.center_of(tower)-Vector2(0,29))
	w.stock.iron=100
	var reason:=w.renew_site(obj.ref)
	root.check("Заброшенная башня",reason=="",reason)
	var copy=JSON.parse_string(JSON.stringify(w.to_dict()))
	root.check("Загрузка после восстановления",w.load_dict(copy) and tower==w.wilds.sites[1] and not w.wilds.decor.has(tower) and not w.wilds.decor.has(cell))
	w.drop_links()
	w.free()
