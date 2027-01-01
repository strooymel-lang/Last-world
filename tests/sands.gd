extends RefCounted

static func run(root)->void:
	for endless in [false,true]:
		var w:=World.new()
		root.add_child(w)
		w.new_world(341,endless,false,1,true)
		var d=w.wilds.dunes
		var v=w.villagers[0]
		v.prof="guard"
		v.armor=0
		root.check("Поход в пески",d.hp==1000 and w.wilds.dispatch(w,1,true)==1 and d.team.has(str(v.id)))
		v.pos=w.center_of(w.wilds.sites[2])
		var start:float=v.hp
		d.tick(w,w.wilds,0.1)
		root.check("Паутина и удар",d.web.has(str(v.id)) and is_equal_approx(start-v.hp,25.0))
		v.atk_cd=0
		d.turn(w,w.wilds,v,0.1)
		root.check("Стража прикрывает королеву",d.guards[0]<55 and d.hp==1000)
		w.wilds.recall(w,true)
		d.tick(w,w.wilds,3.1)
		root.check("Отзыв и конец замедления",d.team.is_empty() and d.web.is_empty())
		w.stock.wood=w.stock_cap()
		w.stock.stone=0
		var before:=w.build_gems()
		for i in 6: d.strike(w,w.wilds,1100)
		root.check("Однократная награда",d.hp==0 and w.build_gems()==before+10 and d.wood==100 and w.get_stock("stone")==100)
		var saved=JSON.parse_string(JSON.stringify(w.to_dict()))
		root.check("Загрузка после битвы",w.load_dict(saved) and d.hp==0 and d.wood==100 and w.build_gems()==before+10)
		w.stock.wood=0
		d.collect(w)
		d.collect(w)
		root.check("Склад принял остаток",w.get_stock("wood")==100 and d.wood==0)
		var b=w.place_building("house",Vector2i(12,12),true)
		b.time=35.0
		b.supply={}
		root.check("До доставки без списания",not w.boost_site(b) and w.build_gems()==before+10)
		b.erase("supply")
		root.check("Ускорение на 20 с",w.boost_site(b) and w.site_eta(b)==15 and w.build_gems()==before+7)
		root.check("Завершение один раз",w.boost_site(b) and b.done and not w.boost_site(b) and w.build_gems()==before+4)
		b.upg=11.0
		root.check("Улучшение",w.boost_site(b) and b.lvl==2 and w.build_gems()==before+1)
		b.upg=30.0
		root.check("Мало алмазов",not w.boost_site(b) and b.upg==30)
		var c:=Vector2i(16,16)
		for j in 3:
			w.tiles[16*w.map_w+16+j]=G.T_SHALLOW if j==1 else G.T_GRASS
			w.solid[16*w.map_w+16+j]=0
		var a=w.spawn_animal("sheep",w.center_of(c))
		root.check("Выпас без перехода пруда",not a.pasture_route(a.pos+Vector2(64,0)))
		for i in 60: a._step(Vector2.RIGHT,24,0.033)
		root.check("Овца держится на берегу",a.pasture_clear(a.pos) and a.pos.x<=17*32-13)
		w.drop_links()
		w.free()
