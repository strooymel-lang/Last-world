extends Node

func _ready()->void:
	var w:=World.new()
	add_child(w)
	w.new_world(4242,true,true)
	var c:=Vector2i(12,12)
	var i:=c.y*World.W+c.x
	w.tiles[i]=G.T_SHALLOW
	w.revealed[i]=1
	var sides:=[-1,1,-World.W,World.W]
	for offset in sides: w.tiles[i+offset]=G.T_SAND
	for profile in G.ART_LEVELS:
		G.choose_profile(profile)
		var img:Image=World.LAND[G.texture_slot()].get_image()
		if img.is_compressed(): img.decompress()
		var n:=img.get_width()>>2
		for mask in 16:
			for k in 4: w.revealed[i+sides[k]]=(mask>>k)&1
			assert(w.coast_mask(c.x,c.y)==mask)
			var x:=(mask%4)*n
			var y:=(3+(mask>>2))*n
			assert(img.get_pixel(x,y+(n>>1)).a>0.8 if mask&1 else img.get_pixel(x,y+(n>>1)).a<0.1)
		w.revealed[i]=0
		assert(w.coast_mask(c.x,c.y)==0)
		w.revealed[i]=1
		assert(w.tiles[i]==G.T_SHALLOW)
	for voice in ["fish","shark","dolphin","hen","rooster","goat"]:
		var stream=load("res://assets/s_%s.wav"%voice)
		assert(stream!=null and stream.get_length()>0.5)
	var from:=w.spawn_cell
	var to:=from+Vector2i.RIGHT
	w._set_blocked(from,false)
	w._set_blocked(to,false)
	var path:=w._astar_path(from,to)
	assert(not path.is_empty())
	path.clear()
	assert(not w._astar_path(from,to).is_empty())
	w._set_blocked(to,true)
	assert(w.paths_cache.is_empty())
	assert(w._astar_path(from,to).is_empty())
	w._set_blocked(to,false)
	assert(not w._astar_path(from,to).is_empty())
	w.tracking_targets=true
	assert(w._targets(true).size()==w.raiders_alive())
	var a=w.spawn_animal("wolf",w.center_of(from))
	var rng:=RandomNumberGenerator.new()
	rng.seed=709
	for k in 10000:
		a.pos=Vector2(rng.randf_range(0,World.W*World.T),rng.randf_range(0,World.H*World.T))
		var dest:Vector2=a.pos+Vector2(rng.randf_range(-48,48),rng.randf_range(-48,48))
		assert(a._can_step(dest)==(w.walkable_px(dest) and (w.in_deep_px(a.pos) or not w.in_deep_px(dest))))
	a.raider=true
	assert(w._targets(true).has(a))
	a.alive=false
	assert(w.nearest_raider(a.pos)!=a)
	w.free()
	print("PASS coast 48 masks, fog, 6 voices, invalidation, live targets, 10000 movement checks")
	get_tree().quit()
