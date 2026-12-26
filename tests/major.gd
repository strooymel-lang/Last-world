extends Node

var checks:=0
var failed:=0

func verify(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		print("FAIL ",label)
		failed+=1

func _ready()->void:
	G.settings.sfx=0.0
	for idx in G.ENDINGS.size():
		var theme=G._get_track(G.TRACKS.size()+idx)
		verify(theme!=null and theme.loop and theme.get_length()>23.5,"ending "+str(idx))
	for animal in ["hen","rooster","goat"]:
		var clip=load("res://assets/s_%s.wav"%animal)
		verify(clip is AudioStreamWAV and clip.get_length()>1.0,"voice "+animal)
	for profile in G.ART_LEVELS:
		G.choose_profile(profile)
		verify(Engine.max_fps==(120 if profile==3 else 60),"preset")
		for endless in [false,true]:
			for level in 3:
				run_case(endless,level,profile)
	var village:=World.new()
	add_child(village)
	village.new_world(341,true)
	var fence=village.stronghold
	var gate:Vector2i=fence.gate()
	for side in [Vector2i.LEFT,Vector2i.RIGHT]:
		village._set_blocked(gate+side,true)
	fence.raise_fence()
	verify(not fence.has_done("gate"),"gate requires a wall")
	village.free()
	village=World.new()
	add_child(village)
	village.new_world(341,true)
	for i in 30: village.stronghold.raise_fence()
	var gates:=village.buildings.values().filter(func(b):return b.type=="gate")
	verify(gates.size()==4 and gates.all(func(b):return village.stronghold._beside_fence(Vector2i(b.x,b.y))),"four connected gates")
	village.free()
	var fort:=World.new()
	add_child(fort)
	fort.new_world(875,true,true,2)
	for b in fort.buildings.values():
		if b.type=="townhall": b.lvl=3
	fort.stronghold.data.gems=9
	verify(not fort.stronghold.recruit() and fort.stronghold.data.gems==9,"short funds")
	fort.stronghold.data.gems=10
	verify(fort.stronghold.recruit() and fort.stronghold.data.gems==0 and not fort.stronghold.recruit(),"purchase once")
	var restored:=World.new()
	add_child(restored)
	verify(restored.load_dict(JSON.parse_string(JSON.stringify(fort.to_dict()))) and restored.villagers.filter(func(v): return v.spartan).size()==1 and restored.stronghold.data.gems==0,"purchase persisted")
	restored.free()
	fort.raid_wave=39
	var gems:int=fort.stronghold.data.get("gems",0)
	for turn in 2:
		fort.stronghold.launch()
		verify(fort.raiders_alive()==80,"80 raiders")
		fort.tracking_targets=true
		fort.target_count=-1
		var intruders:=fort.animals.filter(func(unit):return unit.raider and unit.alive)
		var closest:Animal=intruders[0]
		var origin:=closest.pos
		verify(fort.nearest_hostile(origin,1.0)==closest,"tower nearest target")
		closest.alive=false
		verify(fort.nearest_hostile(origin,1.0)!=closest,"tower ignores fallen")
		fort.tracking_targets=false
		for a in fort.animals:
			if a.raider: a.alive=false
		fort.stronghold.waves(0.1)
	verify(fort.stronghold.data.gems>=gems+1,"repeat gem")
	fort.free()
	G.silence()
	await get_tree().create_timer(0.2).timeout
	print("MAJOR checks=",checks," failures=",failed)
	get_tree().quit(int(failed>0))

func run_case(endless:bool,level:int,profile:int)->void:
	seed(987)
	var tag:="%s/%d/%d"%[endless,level,profile]
	var w:=World.new()
	add_child(w)
	w.new_world(987,endless,false,level)
	verify(not w.villagers.any(func(u):return u.spartan),tag+" starter")
	var site:=w.spawn_cell+(Vector2i(10,-11) if endless else Vector2i(-3,-3))
	verify(w.can_place("mine",site),tag+" initial mine site")
	var v:Villager=w.villagers[0]
	v.prof="spearman"
	v.mounted=true
	v.horse_name="Бриз"
	v.energy=45
	v.state="talk"
	v._needs(0.2)
	verify(v.energy>45,tag+" energy")
	v.state="idle"
	v.hp=50
	v.pocket={"medicine":0}
	w.stock.medicine=10
	v._needs(0.1)
	verify(v.hp<51 and w.stock.medicine==10,tag+" empty")
	v.pocket.medicine=5
	verify(v.use_medicine() and not v.use_medicine() and v.pocket.medicine==4,tag+" consume")
	v.thirst=0
	w.time_s=G.DAY_LEN*3
	var hp:=v.hp
	v._needs(1.75)
	verify(is_equal_approx(hp,v.hp),tag+" early")
	if endless: w.stronghold.launch()
	else: w._start_raid()
	var n:=w.raiders_alive()
	verify(w.diamond().get_width()==[12,24,36][G.texture_slot()],tag+" gem")
	verify(n>0 and n<=18 and w.wave_title().ends_with(str(n)),tag+" raid")
	var d:Dictionary=JSON.parse_string(JSON.stringify(w.to_dict()))
	var other:=World.new()
	add_child(other)
	verify(G.valid_world(d) and other.load_dict(d) and other.difficulty==level and other.raid_on and other.raiders_alive()==n,tag+" load")
	var rider:Villager=other.villagers[0]
	verify(rider.horse_name=="Бриз" and rider.pocket.medicine==4,tag+" inventory")
	rider._needs(0.25)
	verify(is_equal_approx(rider.hp,hp-3),tag+" thirst")
	for a in other.animals:
		if a.raider:
			a.alive=false
			break
	verify(other.raiders_alive()==n-1,tag+" count")
	verify(other.wave_title(n-1)==other.wave_title(),tag+" live banner")
	other.speed=0
	var paused:=rider.thirst
	var old_clock:=other.time_s
	other._process(0.25)
	verify(other.time_s==old_clock and rider.thirst==paused,tag+" pause")
	for multiplier in [1,2,3]:
		other.speed=multiplier
		rider.thirst=0
		rider.dry_time=0
		rider.hp=80
		rider.hunger=80
		rider.warmth=80
		rider.energy=80
		rider.pocket.medicine=0
		for step in range(120/multiplier):
			rider._needs(multiplier/60.0)
		verify(is_equal_approx(rider.hp,77.0),tag+" dry x"+str(multiplier))
	d.erase("difficulty")
	verify(other.load_dict(d) and other.difficulty==1,tag+" legacy")
	other.free()
	w.buildings[-1]={"type":"townhall","done":true,"lvl":1}
	for rank in 3:
		w.buildings[-1].lvl=rank+1
		verify(w.wave_size(999)==[18,32,80][rank],tag+" cap")
	w.buildings.erase(-1)
	verify(w.wave_size(8)==[6,8,10][level],tag+" difficulty")
	var sun=preload("res://scripts/sun_layer.gd")
	verify(sun.strength(12,"clear",G.texture_slot())==(0.0 if profile==0 else 1.0) and sun.strength(22,"clear",G.texture_slot())==0.0,tag+" daylight")
	w.time_s=G.DAY_LEN*G.GOALS[level]-0.01
	verify(not w.reached_goal(),tag+" premature")
	w._sim(0.02)
	verify(w.won==(not endless) and w.frozen==(not endless),tag+" victory")
	w.free()
