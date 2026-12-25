extends Node
func _ready()->void:
	var w:=World.new()
	add_child(w)
	w.new_world(341,true,true)
	w.raid_wave=9
	w.raid_cd=30
	for i in 3800:
		w._sim(0.1)
		if i%300==0:
			var f=w.stronghold
			print(i/10," pop ",w.villagers.size()," food ",w.food_total()," wave ",w.raid_wave," live ",w.raiders_alive()," wins ",f.data.get("wins",0)," gate ",w.buildings.has(f.data.gate)," posts ",w.villagers.filter(func(v):return v.post!=0).size()," buildings ",w.buildings.size())
		if w.villagers.is_empty(): break
	w.free()
	get_tree().quit()
