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
	verify(World.night_strength(12)==0.0 and World.night_strength(0)==1.0,"day/night")
	verify(World.night_strength(20)<World.night_strength(21) and World.night_strength(5)>World.night_strength(6),"twilight")
	var river:=World.new()
	add_child(river)
	river.tiles.resize(World.W*World.H)
	river.tiles.fill(G.T_GRASS)
	river.revealed.resize(World.W*World.H)
	river.revealed.fill(1)
	for x in World.W: river.tiles[x+World.W*(23+x/24)]=G.T_SHALLOW
	river.water.sync()
	var drawn:={}
	for block in river.water.cells:
		for idx in block: drawn[idx]=true
	for x in World.W:
		var idx:=x+World.W*(23+x/24)
		verify(drawn.has(idx) and drawn.has(idx+World.W) and drawn.has(idx-World.W),"river "+str(x))

	for idx in G.ENDINGS.size():
		var theme=G._get_track(G.TRACKS.size()+idx)
		verify(theme!=null and theme.loop and theme.get_length()>23.5,"ending "+str(idx))
	for animal in ["hen","rooster","goat"]:
		var clip=load("res://assets/s_%s.wav"%animal)
		verify(clip is AudioStreamWAV and clip.get_length()>1.0,"voice "+animal)
	for profile in G.ART_LEVELS:
		G.choose_profile(profile)
		for q in 4:
			river.time_s=q*3*G.DAY_LEN
			for kind in 4:
				for stage in 3:
					var spr:=river.growth_art(kind,stage/3.0)
					verify(spr.row==G.texture_slot()*4+q and spr.fr==kind*3+stage and spr.tex.get_size()==Vector2(768,768),"plant stages")
		var tier:=G.texture_slot()
		verify(G.tex("b_glasshouse").get_size()==Vector2(96,64)*(tier+1),"greenhouse tier")
		for idx in World.DEPOSITS.size():
			var mineral=river._obj_art({"t":World.DEPOSITS[idx],"amt":50,"v":1})
			verify(mineral.tex==World.SEAM_ART[tier] and mineral.tex.get_size()==Vector2(2,3)*mineral.fw and mineral.fr*3+mineral.row==idx,"deposit sprite")
		var village_art:=preload("res://scripts/skins.gd").atlas("village")
		verify(village_art.get_size()==Vector2(324,96)*(G.texture_slot()+1),"mill/ram/stump tier")
		var atlas:=preload("res://scripts/skins.gd").atlas("livestock")
		verify(atlas.get_size()==Vector2(324,56)*[1,2,4][G.texture_slot()],"livestock")
		verify(Engine.max_fps==(120 if profile==3 else 60),"preset")
		for endless in [false,true]:
			for level in 3:
				run_case(endless,level,profile)
	river.free()
	for mode in [false,true]:
		check_stones(mode)
		check_village(mode)
		check_map_flight(mode)
	var village:=World.new()
	add_child(village)
	village.new_world(341,true)
	var fence=village.stronghold
	var overlap:=village.spawn_cell+Vector2i(8,-10)
	verify(fence.reserved(overlap,"farm"),"farm cannot block mine")
	for i in village.objs.size():
		var obj=village.objs[i]
		if obj!=null and obj.t=="rock":
			village.objs[i]=null
			village._set_blocked(Vector2i(i%village.map_w,i/village.map_w),false)
	village.stock.stone=0
	fence._recover_quarry()
	fence._recover_quarry()
	var rock=village.objs.filter(func(o):return o!=null and o.t=="rock")
	verify(rock.size()==1 and rock[0].amt==50 and village.stock.stone==0,"one workable stone seam without free stock")
	village.stock.stone=30
	var old_farm=village.place_building("farm",overlap,true)
	village.stock.iron=30
	verify(fence._place_planned("mine") and village.buildings.has(old_farm.id) and fence.total("mine")==1,"old farm retained and shaft relocated")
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
	var posts:={}
	var watch=village.stronghold
	var cells:=gates.map(func(b):return Vector2i(b.x,b.y))
	while village.villagers.size()<9: village.add_villager(village.spawn_cell,"none")
	for i in 9:
		var unit:Villager=village.villagers[i]
		unit.prof="archer" if i%2==0 else "spearman"
		unit.post=123 if i==0 else 0
	for i in range(1,9):
		var unit:Villager=village.villagers[i]
		var rank:int=watch.gate_rank(unit)
		var dest:Vector2i=watch.gate_position(cells,rank)
		verify(rank==(i/2 if i%2 else 3+i/2) and not posts.has(dest) and watch.territory(dest) and village.walkable_px(village.center_of(dest)),"mixed gate duty "+str(i))
		posts[dest]=true
	for gate_cell in cells:
		verify(posts.keys().filter(func(cell):return cell.distance_to(gate_cell)<2.5).size()==2,"two guards at "+str(gate_cell))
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
	var rooted:=true
	for idx in w.tiles.size():
		if w.tiles[idx]==G.T_STONE and w.objs[idx]!=null and w.objs[idx].t in ["tree","bush","mush"]: rooted=false
	verify(rooted,tag+" soil")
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
	verify(n==[12,15,18][level] and w.wave_title().ends_with(str(n)),tag+" raid")
	w.add_chat("Беседа №7 · Лев и Юра","Лев — Привет!\nЮра — Привет!")
	w.chat_log.back().dialogue=7
	w.dialogue_id=7
	w.add_chat("","Временное событие")
	var snapshot:=w.to_dict()
	w.chat_log[-2].t+="!"
	var d:Dictionary=JSON.parse_string(JSON.stringify(snapshot))
	var other:=World.new()
	add_child(other)
	verify(G.valid_world(d) and other.load_dict(d) and other.difficulty==level and other.raid_on and other.raiders_alive()==n,tag+" load")
	verify(other.chat_log.size()==1 and other.dialogue_id==7 and other.chat_log[0].t=="Лев — Привет!\nЮра — Привет!" and other.chat_unread==0,tag+" saved conversation")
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
	d.erase("dialogue_id")
	d.erase("dialogues")
	verify(other.load_dict(d) and other.difficulty==1 and other.dialogue_id==0 and other.chat_log.is_empty(),tag+" legacy")
	other.free()
	var hall:Dictionary={}
	for cell in w.land_cells_near(w.center_of(w.spawn_cell),20,200):
		if w.can_place("townhall",cell):
			hall=w.place_building("townhall",cell,true)
			hall.done=true
			break
	verify(not hall.is_empty(),tag+" hall placement")
	for number in [2,3,4]:
		hall.lvl=[1,3,2][number-2]
		for a in w.animals:
			if a.raider: a.alive=false
		w.raid_on=false
		if endless: w.stronghold.launch()
		else: w._start_raid()
		var wanted:int=[[12,15,18],[56,68,80],[22,27,32]][number-2][level]
		verify(w.raid_wave==number and w.raiders_alive()==wanted,tag+" wave "+str(number))
	var actor:Villager=w.villagers[0]
	var logger:=Villager.from_dict(actor.to_dict(),w)
	logger.carry={}
	for tree in w.objs:
		if tree==null or tree.t!="tree": continue
		var cell:=Vector2i(tree.x,tree.y)
		logger.pos=w.center_of(cell)+Vector2(0,14)
		if not w.walkable_px(logger.pos): continue
		logger.gdata={"cell":cell}
		var total:=int(tree.amt)
		for turn in 6:
			if tree.amt<=0: break
			logger._finish_gather()
		verify(total==6 and logger.carry.get("wood",0)==15,tag+" wood")
		break
	var wet:=w.tiles.find(G.T_SHALLOW)
	actor.pos=w.center_of(Vector2i(wet%w.map_w,wet/w.map_w))
	actor.swim=100
	actor.hp=90
	actor._swim_tick(19.99)
	verify(not actor.drowning and actor.swim>0,tag+" air")
	actor._swim_tick(0.51)
	var copy:=Villager.from_dict(JSON.parse_string(JSON.stringify(actor.to_dict())),w)
	var before:=copy.pos
	copy.tick(0.5)
	copy.heal(65)
	copy.hp+=10
	verify(copy.drowning and copy.pos==before and copy.hp==80 and not copy.use_medicine(),tag+" drowning save")
	verify(copy.rescue() and not w.in_water_px(copy.pos) and not copy.rescue(),tag+" rescue")
	copy.heal(1)
	verify(copy.hp==81,tag+" recovery")
	actor.rescue()
	var mask:=PackedByteArray()
	mask.resize(World.W*World.H)
	mask[0]=1
	var ui=preload("res://scripts/game.gd")
	verify(ui.visible_flake(mask,Vector2(16,16),4) and not ui.visible_flake(mask,Vector2(30,16),4) and not ui.visible_flake(mask,Vector2(-1,16),1),tag+" fog")
	var sun=preload("res://scripts/sun_layer.gd")
	verify(sun.strength(12,"clear",G.texture_slot())==(0.0 if profile==0 else 1.0) and sun.strength(22,"clear",G.texture_slot())==0.0,tag+" daylight")
	w.time_s=G.DAY_LEN*[60,120,250][level]-0.01
	verify(not w.reached_goal(),tag+" premature")
	w._sim(0.02)
	verify(w.won==(not endless) and w.frozen==(not endless),tag+" victory")
	w.free()

func check_village(mode:bool)->void:
	var w:=World.new()
	add_child(w)
	w.new_world(516,mode,false,1)
	verify(not G.PROF_ORDER.has("gatherer") and w.villagers.all(func(u):return u.prof!="gatherer"),"merged jobs")
	var initial:=w.time_s
	w.time_s=G.DAY_LEN*9
	var flock=w.province
	flock.data.crows=[{"phase":"peck","time":7.99,"field":-4}]
	var losses=flock.data.losses.duplicate()
	flock.flock_tick(0.1)
	verify(not flock.crows_here() and flock.data.crows[0].phase=="flee" and losses==flock.data.losses,"no winter peck")
	flock.flock_tick(2)
	flock.data.next_flock=0
	flock.flock_tick(100)
	verify(flock.data.crows.is_empty() and flock.data.next_flock==0,"no winter respawn")
	w.time_s=initial
	verify(World.SHARDS.values().size()==World.MINERALS.size() and World.SHARDS.gold!=World.SHARDS.rock,"ore colours")
	var old:Dictionary=w.villagers[0].to_dict()
	old.pr="gatherer"
	old.sk.gatherer=8.0
	old.locked=true
	var miner:=Villager.from_dict(old,w)
	verify(miner.prof=="miner" and miner.job_locked and miner.sk("miner")>=8,"old forest skill")
	var gold:=w.get_stock("gold")
	miner.carry={"gold":3,"berries":2}
	miner._do_deliver()
	verify(w.fxs.any(func(f):return f.txt.begins_with("+3 ")),"delivery receipt")
	w.damage_fx(miner,1)
	verify(w.fxs.back().c==World.DAMAGE_INK and w.fxs.back().impact==miner.pos,"hit location")
	verify(w.get_stock("gold")==gold+3 and miner.carry.is_empty(),"whole batch delivered")
	var cell:=miner.cell()
	if w.obj_at(cell)!=null: w.remove_obj(cell)
	w._put(cell.x,cell.y,"apple",0)
	var apple=w.obj_at(cell)
	apple.amt=4
	miner.order={"type":"gather","cell":cell}
	verify(miner._do_order() and miner.state=="walk" and apple.amt==4,"apple order needs travel")
	if not miner.path.is_empty():
		miner.pos=miner.path[-1]
		miner._arrive()
		verify(miner.state=="work" and miner._at_resource(),"apple contact")
		miner._work(miner.timer*0.5)
		verify(apple.amt==4 and miner.carry.is_empty(),"no advance fruit")
		miner.interrupt()
		verify(apple.amt==4 and miner.carry.is_empty(),"interrupted harvest")
		for batch in 2:
			miner._begin_gather()
			miner._work(miner.timer)
		verify(miner.carry.get("apples",0)==4 and apple.amt==0 and w.obj_at(cell)==apple,"fruit leaves tree intact")
		miner.order={"type":"gather","cell":cell,"fell":true}
		verify(miner._do_order() and w.obj_at(cell)!=null,"felling needs travel")
		miner._arrive()
		miner._work(miner.timer)
		verify(w.obj_at(cell)==null and miner.carry.get("wood",0)==4,"wood after axe work")
	miner.sample_stats(0)
	miner.hp-=10
	miner.energy-=2
	for i in 30: miner.sample_stats(1.0/30)
	verify(miner.stats_ready and miner.hp_change==-10 and miner.rates.z==-2,"actual changes")
	var n:=w.villagers.size()
	var b=w.place_building("barracks",w.spawn_cell+Vector2i(-5,10),true)
	verify(not w.can_train("swordsman"),"unfinished barracks")
	for rank in 3:
		if rank==0: w.finish_building(b)
		else: w.finish_upgrade(b)
		w._recruit(b)
		verify(w.villagers.size()==n+rank+1 and w.villagers.back().prof==G.RECRUITS[rank] and w.villagers.back().mounted==(rank==2),"one recruit per level")
		for k in 3: verify(w.can_train(G.RECRUITS[k])==(k<=rank),"military unlock")
	var f=w.place_building("farm",w.spawn_cell+Vector2i(7,5),true,2)
	w.finish_building(f)
	f.stage=1
	f.grow=27
	w.finish_upgrade(f)
	w.finish_upgrade(f)
	var restored:=World.new()
	add_child(restored)
	verify(restored.load_dict(JSON.parse_string(JSON.stringify(w.to_dict()))),"village reload")
	if restored.buildings.has(b.id):
		restored._recruit(restored.buildings[b.id])
	verify(restored.villagers.size()==n+3 and restored.villagers.back().mounted,"no repeated recruit")
	verify(restored.buildings[f.id].lvl==3 and restored.buildings[f.id].grow==27,"mill retains crops")
	restored.free()
	# пока открыт предпросмотр, самостоятельные жители не строят и не тратят запасы
	w.auto_build=true
	for k in w.stock: w.stock[k]=500
	w.ghost={"type":"house","cell":w.spawn_cell+Vector2i(6,-6),"ok":false,"rot":0}
	var sites:=w.buildings.size()
	var spent:=w.stock.duplicate()
	if w.stronghold!=null:
		w.stronghold.data.plan=0
		w.stronghold.data.trade=999
		w.craft_queue.clear()
		w.stronghold.economy(1.0)
	w._plan_pen()
	if w.buildings.size()!=sites or w.stock!=spent: print("preview diff ",mode," ",w.buildings.size()-sites," ",spent," ",w.stock)
	verify(w.buildings.size()==sites and w.stock==spent,"preview pauses planners")
	w.ghost={}
	w.free()

func check_map_flight(endless:bool)->void:
	var w:=World.new()
	add_child(w)
	w.new_world(341,endless)
	var birds:=w.animals.filter(func(a):return a.kind=="bird")
	var regions:={}
	var travelled:=0
	var safe:=true
	for bird in birds:
		var origin:Vector2=bird.pos
		var away:=false
		for step in 420:
			bird.tick(0.4)
			if not w.province.sky_clear(bird.pos): safe=false
			if bird.pos.distance_to(origin)>World.T*15: away=true
			if step>=80: regions[Vector2i(bird.pos/960.0)]=true
		if away: travelled+=1
	print("FLIGHT ",endless," sectors ",regions.size()," travelled ",travelled," birds ",birds.size())
	verify(birds.size()==24 and regions.size()==16 and travelled>=20 and safe,"map-wide flight "+str(endless))
	w.free()

func check_stones(mode:bool)->void:
	var w:=World.new()
	add_child(w)
	w.new_world(516,mode,false,1)
	var v:Villager=w.villagers[0]
	v.prof="farmer"
	v.inside=false
	v.state="idle"
	v.pos=w.center_of(w.spawn_cell)
	var a:=w.spawn_animal("wolf",v.pos+Vector2(66,0))
	a.raider=true
	a.hp=30
	w.raid_on=true
	verify(v._raid_think() and v.toss==0,"civilian windup")
	v.advance_throw(0.28)
	verify(w.stones.is_empty() and a.hp==30,"no early damage")
	v.advance_throw(0.1)
	verify(w.stones.size()==1 and a.hp==30,"stone release")
	w._advance_stones(0.12)
	verify(a.hp==30,"no damage during flight")
	w._advance_stones(0.3)
	w._advance_stones(0.3)
	v.advance_throw(0.35)
	verify(a.hp==23 and w.stones.is_empty() and not v.ready_stone(a),"single seven HP hit and cooldown")
	v.stone_cd=0
	v.prof="hunter"
	verify(v.ready_stone(a),"hunter defends")
	v.advance_throw(0.4)
	a.pos.y+=45
	w._advance_stones(0.5)
	verify(a.hp==23 and w.stones.is_empty(),"dodge")
	v.advance_throw(0.3)
	v.stone_cd=0
	v.prof="guard"
	verify(not v.ready_stone(a),"guard retains weapon")
	v.prof="farmer"
	verify(not v.ready_stone(w.spawn_animal("sheep",v.pos)),"no civilian hunting")
	v.ready_stone(a)
	a.alive=false
	v.advance_throw(0.4)
	verify(v.toss<0 and w.stones.is_empty(),"cancel dead target")
	w.free()
