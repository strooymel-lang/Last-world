extends RefCounted

static func run(root)->void:
	var saved:Dictionary=G.settings.duplicate()
	for endless in [false,true]:
		var w:=World.new()
		root.add_child(w)
		w.new_world(812,endless, true)
		var mode:="Крепость" if endless else "Деревня"
		var p=w.province
		if not endless:
			var house=w.place_building("house",w.spawn_cell+Vector2i(3,-2),true)
			house.prog=1.0
			house.done=true
			var second=w.place_building("house",w.spawn_cell+Vector2i(-4,2),true)
			second.prog=1.0
			second.done=true
			p.routes()
		for profile in [0,1,3]:
			G.choose_profile(profile)
			var tree=w._tree_tex(0)
			# Средняя: прежние здания Ультра; Ультра: прежние рисованные здания. Люди и природа подробные на обеих.
			var valid:bool=G.painted("house")==(profile!=0) and G.classic_rich()==(profile==1) and (G.ultra!=null)==(profile!=0)
			valid=valid and tree[1]==(64 if profile!=0 else 40)
			valid=valid and w._art_height("house",2,68)==(51 if profile==1 else 68)
			root.check(mode+" • графика "+str(profile),valid)
		var dry:=true
		for edge in p.plans.values():
			dry=dry and p._clear_lane(edge[0]) and p._clear_lane(edge[1])
		root.check(mode+" • обход воды и построек",dry and not p.plans.is_empty())
		var farmer=w.villagers[0]
		var other=w.villagers[1]
		farmer.prof="farmer"
		other.prof="miner"
		other.travelling=true
		p.tick(5.0)
		root.check(mode+" • прохожий не строит",not p.offer_lane(other) and p.data.progress==0)
		if endless:
			root.check("Поле важнее тропы",farmer._do_job() and farmer.goal=="farm")
			var assigned=w.get_building(farmer.claim_b)
			farmer.interrupt()
			root.check("После тревоги поле свободно",assigned!=null and assigned.tender==0)
		for b in w.buildings.values():
			if b.type=="farm": b.stage=1
		var ok:bool=farmer._do_job() and farmer.goal=="lane"
		root.check(mode+" • фермер идёт к тропе",ok)
		if ok:
			other.prof="farmer"
			root.check(mode+" • участки не дублируются",not p.offer_lane(other) or other.gdata.lane!=farmer.gdata.lane)
			other.interrupt()
			for step in 600:
				if farmer.state!="walk": break
				farmer.tick(.05)
			root.check(mode+" • работа на месте",farmer.state=="work" and farmer.work_kind=="lane" and p.data.progress==0)
			for step in 80:
				if farmer.state!="work": break
				farmer.tick(.05)
			root.check(mode+" • готовый участок",p.data.progress==1 and p.junctions.size()==2)
			var saved_world=JSON.parse_string(JSON.stringify(w.to_dict()))
			var restored:=World.new()
			root.add_child(restored)
			root.check(mode+" • сохранены координаты тропы",restored.load_dict(saved_world) and restored.province.data.lanes==p.data.lanes and restored.province.junctions==p.junctions)
			restored.free()
			saved_world.province.erase("lanes")
			restored=World.new()
			root.add_child(restored)
			root.check(mode+" • прежние тропы",restored.load_dict(saved_world) and restored.province.data.lanes.size()==1)
			restored.free()
			w.raid_on=true
			root.check(mode+" • при тревоге тропа ждёт",not p.offer_lane(farmer))
		var images:=[]
		for profile in [0,1,3]:
			G.choose_profile(profile)
			var tile=p._trail_tile(17,0)
			var mid:int=tile.get_width()>>1
			var img=tile.get_image()
			root.check(mode+" • кромка и кеш "+str(profile),tile==p._trail_tile(17,0) and img.get_pixel(mid,mid).a>0.8 and img.get_pixel(mid,5).a==0)
			images.append(img.get_data())
		root.check(mode+" • три покрытия",images[0]!=images[2] and images[2].size()==4*images[0].size() and images[1].size()==images[0].size())
		w.free()
	G.settings=saved
	G.apply_settings()
