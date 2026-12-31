extends Node

func _ready()->void:
	for mode in 3:
		var w:=World.new()
		add_child(w)
		w.new_world(341,mode==1,false,1,mode!=2)
		if mode==2: w.begin_story()
		assert(w.tiles.size()==(14400 if mode==2 else 28800))
		assert(w.wilds.sites.size()==8 and w.wilds.hp==400)
		var data=JSON.parse_string(JSON.stringify(w.to_dict()))
		assert(G.valid_world(data))
		var copy:=World.new()
		add_child(copy)
		assert(copy.load_dict(data))
		assert(copy.wilds.sites==w.wilds.sites)
		if mode==2:
			for field in ["map_w","map_h","wilds"]: data.erase(field)
			assert(G.valid_world(data))
			assert(copy.load_dict(data) and copy.map_w==120)
		var v=w.villagers[0]
		v.prof="guard"
		assert(w.wilds.dispatch(w,1)==1 and w.wilds.team.size()==1)
		w.wilds.recall(w)
		var start:float=v.hp
		w.wilds.infect(v)
		for j in 300: w.wilds.tick(w,1.0/30)
		assert(is_equal_approx(v.hp,start-100) and w.wilds.poison.is_empty())
		for speed in [1.0,2.0]:
			var local=copy.villagers[0]
			local.interrupt()
			local.prof="none"
			local.pos=copy.center_of(copy.spawn_cell)
			local.toss=-1
			local.stone_cd=0
			local.toss_target=null
			local.inside=false
			copy.speed=speed
			var foe=copy.spawn_animal("wolf",local.pos+Vector2(55,0))
			assert(local.ready_stone(foe))
			var frames:=[]
			copy.stones.clear()
			for i in 145:
				var previous:int=copy.stones.size()
				local.tick(speed/30.0)
				if previous!=copy.stones.size(): frames.append(i)
			print("Throw frames ",speed," ",frames)
			assert(frames.size()>=3 and frames[1]-frames[0]==45 and frames[2]-frames[1]==45)
		w.drop_links()
		copy.drop_links()
		w.free()
		copy.free()
		print("PASS region mode ",mode)
	get_tree().quit()
