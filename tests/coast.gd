extends Node

func _ready()->void:
	var w:=World.new()
	add_child(w)
	w.new_world(4242,true,true)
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
	print("PASS coast 6 voices, invalidation, live targets, 10000 movement checks")
	get_tree().quit()
