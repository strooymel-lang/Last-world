class_name Villager
extends RefCounted
# Житель посёлка: потребности, профессия и собственный ИИ (конечный автомат).

const SPEED := 54.0
const WANT_TOOLS := {"swordsman":["sword"],"spearman":["spear"],"miner": ["axe", "pickaxe"], "guard": ["spear"]}

var id := 0
var vname := ""
var female := false
var voice := 1
var vpitch := 1.0
var age := 25
const MAXHP := 170.0
const WARRIOR_HP := 115.0
const ARMOR_MAX := 100.0
const SWIM_DRAIN := 5.0
const ARROW_MAX := 10
const ARMOR_COST := {"bread": 10, "medicine": 15, "iron": 10}
const ARROW_COST := {"wood": 10}
var armor := ARMOR_MAX
var arrows := ARROW_MAX
var joy_t := 0.0
var drowning:=false
var drown_clock:=0.0
var loss:=preload("res://scripts/hp_loss.gd").new()
var hp := 170.0:
	set(value):
		if not drowning or value<hp: hp=value
var spartan:=false
func military_rank() -> int:
	return w.military_rank() if w != null and G.is_fighter(prof) else 1


func fighter_damage(base: float) -> float:
	return base * G.military_damage_multiplier(military_rank())


func hp_limit()->float:
	return (250.0 if spartan else (WARRIOR_HP if G.is_fighter(prof) else MAXHP)) + G.military_hp_bonus(military_rank()) + (10*int(w.stronghold.data.get("health",0)) if w!=null and w.stronghold!=null else 0)

var hunger := 90.0
var thirst := 90.0
var energy := 90.0
const BREAK_AT := 60.0
const OVERWORK := 80.0
var fatigue := 0.0
var rest_left := 0.0
var last_reveal:=Vector2i(-1,-1)
var last_radius:=0
var warmth := 85.0
var heat_retry:=0.0
var prof := "none"
var job_locked := false
var job_wait := 0.0
var mounted := false
const HORSES:=["Ветер","Янтарь","Север","Иней","Туман","Гром","Рассвет","Бриз"]
var horse_name:=""
var dry_time:=0.0
var medicine_cd:=0.0
var stone_cd:=0.0
const RELEASE:=0.36
const RECOVER:=0.57
var toss:=-1.0
var toss_target:WeakRef
var toss_side:=1.0

func ready_stone(enemy)->bool:
	if stone_cd>0 or toss>=0 or G.is_fighter(prof) or spartan or inside or drowning or state=="sleep" or hp<=0 or not alive: return false
	if enemy==null or not enemy.alive or not enemy.hostile() or enemy.kind in ["bird","shark"] or pos.distance_squared_to(enemy.pos)>92*92: return false
	if w.in_water_px(pos): return false
	toss_target=weakref(enemy)
	toss_side=1.0 if enemy.pos.x>=pos.x else -1.0
	dir=3 if toss_side>0 else 2
	joy_t=0
	flip_t=0
	toss=0
	stone_cd=1.5
	step_weight=0
	travelling=false
	return true

func stone_hand(at:float)->Vector2:
	var lift:=smoothstep(0,0.23,at)
	var push:=smoothstep(0.23,RELEASE,at)
	var back:=smoothstep(RELEASE,RECOVER,at)
	return pos+Vector2(toss_side*(3-9*lift+15*push-6*back),-9-10*lift+5*push+6*back)

func advance_throw(dt:float)->bool:
	if toss<0: return false
	var target=toss_target.get_ref()
	if inside or hp<=0 or not alive or state=="sleep" or G.is_fighter(prof) or (toss<RELEASE and (target==null or not target.alive or not target.hostile())):
		toss=-1
		return false
	var previous:=toss
	toss+=dt
	if previous<RELEASE and toss>=RELEASE:
		var start:=stone_hand(RELEASE)
		var duration:=clampf(pos.distance_to(target.pos)/245.0,0.22,0.39)
		var end:Vector2=target.pos+Vector2(0,-7)+target.velocity*duration
		w.stones.append({"a":start,"b":end,"elapsed":0.0,"duration":duration,"owner":self,"target":target})
	if toss>=RECOVER: toss=-1
	return true
var rest_pose:=0
var flip_t:=0.0
var hug_t:=0.0
var hug_offset:=Vector2.ZERO

func use_medicine()->bool:
	if drowning or hp<=0 or hp>=hp_limit() or medicine_cd>0 or pocket.get("medicine",0)<1: return false
	pocket.medicine-=1
	medicine_cd=3.0
	heal(60.0)
	bubble("Принял лекарство")
	return true

var saddle_distance:=0.0
var saddle_rest:=0.0

func mount_break(dt:float)->bool:
	if not mounted: return false
	if travelling: saddle_distance+=SPEED*1.38*dt
	var alarm:bool=w.raid_on or w.nearest_hostile(pos,235)!=null
	if alarm:
		if saddle_rest>0:
			saddle_rest=0
			interrupt()
		return false
	if saddle_rest>0:
		saddle_rest=maxf(0,saddle_rest-w.real_dt(dt))
		act="На привале с конём"
		energy=minf(100,energy+2*dt)
		if saddle_rest==0: interrupt()
		return saddle_rest>0
	if saddle_distance>=370 and not travelling and state=="idle" and order.is_empty() and order_q.is_empty() and not w.in_water_px(pos) and hunger>28 and thirst>28:
		saddle_rest=9
		saddle_distance=0
		act="На привале с конём"
		return true
	return false

var gait := 0.0
var step_dir:=Vector2.RIGHT
var step_span:=24.0
var phase_delta:=0.0
var step_weight:=0.0
var pace:=0.0

func _pace(target:float,delta:float,remaining:=INF)->float:
	# Brake only at a destination, never at every intermediate tile.
	var limit:=minf(target,sqrt(maxf(0.0,remaining)*820.0))
	pace=move_toward(pace,limit,delta*(410.0 if pace>limit else 350.0))
	return pace

var travelling := false
var facing := 1.0
var skills := {}
var render_prev:=Vector2.ZERO
var pos := Vector2.ZERO
var dir := 0
var frame := 0.0
var hair := 0
var state := "idle"
var timer := 0.5
var path := PackedVector2Array()
var path_i := 0
var goal := ""
var gdata := {}
var carry := {}
var tools := {}
var rates:=Vector4.ZERO
var hp_change:=0.0
var stats_time:=0.0
var stats_base:=Vector4.ZERO
var hp_base:=0.0
var stats_ready:=false

func sample_stats(dt:float)->void:
	var current:=Vector4(hunger,thirst,energy,warmth)
	if stats_time==0:
		stats_base=current
		hp_base=hp
		stats_time=0.000001
		return
	stats_time+=dt
	if stats_time>=1.0:
		rates=current-stats_base
		hp_change=hp-hp_base
		stats_base=current
		hp_base=hp
		stats_ready=true
		stats_time=maxf(0.000001,stats_time-1.0)

const TOOL_LIFE:=100
func remaining(item:String)->int:
	if not tools.has(item): return 0
	return TOOL_LIFE if tools[item] is bool else int(tools[item])

func use_tool(item:String)->void:
	if not tools.has(item): return
	var left:=remaining(item)-1
	if left>0: tools[item]=left
	else:
		tools.erase(item)
		bubble("Сломано · "+str(G.RES_NAME.get(item,item)))

var pocket:Dictionary={}
var trade_after:=0.0
var home := 0
var inside := false
var order := {}
var order_q: Array = []
var emote := ""
var emote_t := 0.0
var mood_cd := 20.0
var stuck_t := 0.0
var raid_chk := 0.0
var raid_call_after := 0.0
var swim := 100.0
var steer_mode := false
var steer_fail := 0.0
var last_say := ""
var last_say_t := -100.0
var w
var say := ""
var say_duration := 0.0
var say_t := 0.0
var act := "Отдыхает"
var work_kind := ""
var work_tot := 1.0
var snd_t := 0.0
var claim_idx := -1
var claim_b := 0
var chat_cd := 0.0
var alive := true
var reveal_cd := 0.0
var hunt_target = null
var herd_beast = null
var chase_left := 0.0
var chase_stall := 0.0
var best_distance := INF
var retry_after := 0.0
var hunt_repath := 0.0
var hunt_goal_pos := Vector2.ZERO
var atk_cd := 0.0
var death_cause := "ран"


func sk(p: String) -> float:
	return float(skills.get(p, 0.0))


func add_skill(p: String, x: float) -> void:
	skills[p] = minf(20.0, sk(p) + x)


func cell() -> Vector2i:
	return w.cell_of(pos)


func carry_total() -> int:
	var n := 0
	for k in carry:
		n += int(carry[k])
	return n


func _can_pay(cost: Dictionary) -> bool:
	for k in cost:
		if w.get_stock(k) < int(cost[k]):
			return false
	return true


func _pay(cost: Dictionary) -> void:
	for k in cost:
		w.take_stock(k, int(cost[k]))
	stock_notice(cost)


func needs_service() -> bool:
	if not G.is_fighter(prof):
		return false
	if prof == "archer" and arrows <= 0 and _can_pay(ARROW_COST):
		return true
	return armor < 40.0 and not w.raid_on and _can_pay(ARMOR_COST)


func _go_service() -> bool:
	var b = w.nearest_building_of(pos, ["barracks", "storage", "campfire"])
	if b == null:
		return false
	var p = _visit(b)
	if p == null:
		return false
	act = "Идёт за стрелами" if prof == "archer" and arrows <= 0 else "Идёт чинить броню"
	return _go(p, "repair", {})


func finish_service() -> void:
	if armor < 60.0 and _can_pay(ARMOR_COST):
		_pay(ARMOR_COST)
		armor = ARMOR_MAX
		w.msg("%s починил броню: −10 хлеба, −15 лекарств, −10 железа" % vname)
	if prof == "archer" and arrows < ARROW_MAX and _can_pay(ARROW_COST):
		_pay(ARROW_COST)
		arrows = ARROW_MAX
		w.msg("%s сделал стрелы: −10 дерева" % vname)


func set_emote(e: String, secs: float = 3.0) -> void:
	if e == "happy" and state != "work":
		joy_t = secs
	emote = e
	emote_t = secs


func _mood_tick(dt: float) -> void:
	joy_t = maxf(0.0, joy_t - dt)
	emote_t = maxf(0.0, emote_t - dt)
	mood_cd -= dt
	if mood_cd <= 0.0:
		mood_cd = randf_range(25.0, 60.0)
		if emote_t > 0.0:
			return
		if hp < 60.0:
			set_emote("hurt", 3.0)
		elif hunger < 30.0:
			set_emote("hungry", 3.0)
		elif warmth < 30.0:
			set_emote("cold", 3.0)
		elif energy < 25.0:
			set_emote("tired", 3.0)
		elif state == "work" and randf() < 0.5:
			set_emote("happy", 2.5)


func bubble(t: String, secs: float = 3.0, log: bool = true) -> void:
	if w != null and w.under_attack() and not w.take_turn(self, t):
		return
	say = t
	say_duration = secs
	say_t = secs
	if log and w != null:
		w.log_say(self, t)


func _swim_tick(dt: float) -> void:
	if not w.in_water_px(pos):
		drowning=false
		drown_clock=0
		swim=minf(100,swim+40*dt)
		return
	var left:=swim/SWIM_DRAIN
	swim=maxf(0,swim-SWIM_DRAIN*dt)
	if swim>0: return
	if not drowning:
		interrupt()
		drowning=true
		heal_time=0
		say_t=0
		path=PackedVector2Array()
		path_i=0
		w.msg(vname+" тонет! Нажми «Спасти».")
	travelling=false
	act="Тонет"
	drown_clock+=maxf(0,dt-left)
	if drown_clock>=0.999999:
		var ticks:=floori(drown_clock+0.000001)
		drown_clock=maxf(0,drown_clock-ticks)
		loss.note(w.time_s,hp,10*ticks)
		hp-=10*ticks
		death_cause="утопления"

func rescue()->bool:
	if not drowning or not alive or hp<=0: return false
	var shore=w.nearest_land_px(pos)
	if shore==null:
		var best:=INF
		for i in w.tiles.size():
			if w.tiles[i]<=G.T_SHALLOW or w.solid[i]!=0 or w.bgrid[i]!=0: continue
			var point:Vector2=w.center_of(Vector2i(i%w.map_w,i/w.map_w))
			var dist:=pos.distance_squared_to(point)
			if dist<best:
				shore=point
				best=dist
	if shore==null: return false
	pos=shore
	render_prev=pos
	drowning=false
	drown_clock=0
	swim=100
	death_cause="ран"
	interrupt()
	_idle(1.0)
	act="Спасён"
	return true


# ------------------------------------------------------------------ тик
func on_break() -> bool:
	return state == "rest" or state == "talk"


func status_text() -> String:
	if on_break():
		return "%s · %d с" % [act, ceili(rest_left)]
	return act + (" · Переработка" if fatigue >= OVERWORK else "")


func _start_rest() -> void:
	_idle(0.0)
	state = "rest"
	act = "Отдыхает"
	if prof=="spearman" and not mounted:
		rest_pose=(rest_pose+1+randi_range(0,2))%4
		act=["Отдыхает","Отжимается","Сидит","Дремлет"][rest_pose]
	rest_left = 10.0


func _break_due() -> bool:
	if fatigue >= BREAK_AT:
		return true
	if fatigue >= 32.0:
		for other in w.villagers:
			if other.state == "rest" and other.rest_left >= 6.0 and w._close_pair(self, other):
				return true
	return false


func _strain(dt: float) -> void:
	if state == "sleep":
		fatigue = maxf(0.0, fatigue - dt * 5.0)
	elif on_break():
		rest_left = maxf(0.0, rest_left - w.real_dt(dt))
		fatigue = maxf(0.0, fatigue - w.real_dt(dt) * 10.0)
		if rest_left < 0.001 or w.raid_on or not w._can_pause(self) or w.nearest_hostile(pos, 170.0) != null:
			_idle(0.0)
	elif state == "hunt" or (state == "work" and work_kind not in ["warm", "drink", "eat"]):
		fatigue = minf(100.0, fatigue + dt * 1.6)
	elif state == "walk" and goal in ["gather","deliver","mine","build","mend","upgrade","fish","explore","patrol","farm","loot","fire","herd_fetch","herd_bring"]:
		fatigue = minf(100.0, fatigue + dt)


var escort_check:=0.0

func _escort()->bool:
	var selected=null
	var best:=INF
	for guard in w.villagers:
		if not guard.alive or not G.is_fighter(guard.prof) or guard.inside or guard.hp<50 or guard.drowning or guard.hunger<18 or guard.thirst<18 or guard.energy<15: continue
		if not guard.order.is_empty() or not guard.order_q.is_empty() or guard.post!=0: continue
		if guard.goal=="escort":
			if guard.gdata.get("leader",-1)==id:
				selected=guard
				break
			continue
		if guard.state!="idle" and guard.goal!="patrol": continue
		var distance:float=guard.pos.distance_squared_to(pos)
		if distance<best:
			best=distance
			selected=guard
	if selected==null: return false
	if selected.goal=="escort" and selected.pos.distance_to(pos)<40: return true
	var route=w.path_any(selected.pos,[cell()])
	if route==null: return false
	selected.interrupt()
	selected.act="Сопровождает "+vname
	return selected._go(route,"escort",{"leader":id})

func _return_trip()->void:
	var route=w.path_any(pos,[w.spawn_cell])
	if route!=null and _go(route,"return_trip",{}):
		act="Возвращается в поселение"
		return
	_idle(0.5)

func tick(dt: float) -> void:
	if not alive:
		return
	_swim_tick(dt)
	if drowning:
		toss=-1
		return
	if goal in ["pickup","build"] and state=="walk":
		var site=w.get_building(int(gdata.get("bid",0)))
		if site==null or site.done or prof!="builder":
			_idle(0.2)
	if goal == "tame" and not _can_tame():
		_idle(0.2)
	job_wait = maxf(0.0, job_wait - w.real_dt(dt))
	var camped:=mount_break(dt)
	if not travelling: pace=0.0
	step_weight=move_toward(step_weight,0.0,dt*7.0)
	phase_delta=0.0
	travelling = false
	say_t = maxf(0.0, say_t - (w.real_dt(dt) if state in ["talk","deal"] else dt))
	chat_cd = maxf(0.0, chat_cd - dt)
	atk_cd = maxf(0.0, atk_cd - dt)
	_mood_tick(dt)
	_needs(dt)
	if w.wilds.take_turn(w,self,dt): return
	if toss>=0 and advance_throw(w.real_dt(dt)): return
	if toss_target!=null and toss<0:
		var foe=toss_target.get_ref()
		if foe!=null and foe.alive and foe.hostile() and pos.distance_squared_to(foe.pos)<=92*92 and not inside and state!="sleep" and hp>0 and not G.is_fighter(prof) and order.is_empty() and not w.in_water_px(pos):
			if stone_cd>0 or ready_stone(foe): return
		toss_target=null
	heat_retry=maxf(0,heat_retry-dt)
	if warmth<28 and heat_retry<=0 and not w.raid_on and not inside and goal not in ["warm","fire","shore","drink","eat_storage","return_guard"] and state not in ["sleep","hunt"] and work_kind!="warm" and order.is_empty():
		heat_retry=8
		if w.nearest_building_of(pos,["campfire"],true)!=null:
			interrupt()
			post=0
			_seek_warmth()
	_strain(dt)
	if camped and goal!="shore": return
	# внутри можно быть только во сне или в забое
	if inside and state!="sleep" and not (state=="work" and work_kind=="mine"): _end_mine()
	if inside and state!="sleep" and not (state=="work" and work_kind=="mine"): inside=false
	if goal == "raid" and not w.raid_on:
		interrupt()
	if w.raid_on and not G.is_fighter(prof) and hp>0 and goal not in ["shore","raid"] and state!="sleep":
		interrupt()
		_raid_think()
	if w.raid_on and G.is_fighter(prof) and goal not in ["shore","repair"] and state != "hunt" and hp > 0.0:
		raid_chk -= dt
		if raid_chk <= 0.0:
			raid_chk = 0.5
			var threat = _raid_threat()
			if goal == "raid":
				if threat == null or _can_defend(threat):
					interrupt()
			elif threat != null and not (goal in ["drink","eat_storage"] or (goal == "gather" and gdata.get("eat",false))):
				interrupt()
	if hp <= 0.0:
		return
	if goal=="escort" and (w.raid_on or hunger<18 or thirst<18 or energy<15 or not G.is_fighter(prof)):
		interrupt()
	if goal=="escort" or (prof=="explorer" and goal in ["loot","explore","return_trip"] and order.is_empty()):
		escort_check-=dt
		if escort_check<=0:
			escort_check=0.48
			if goal=="escort":
				var threat=w.nearest_hostile(pos,145)
				if threat!=null and _start_hunt(threat): return
				if not w.villagers.any(func(v):return v.id==gdata.get("leader",-1) and v.alive and v.goal in ["explore","loot","return_trip"]):
					_return_trip()
					return
			elif not _escort() and goal!="return_trip":
				_return_trip()
				return
	match state:
		"enter_home":
			timer-=dt
			var house=w.get_building(home)
			if house==null or not house.done or cell()!=w.entrance(house):
				_idle(0.3)
			elif timer<=0:
				state="sleep"
				inside=true
				act="Спит дома"
		"escort_wait":
			travelling=false
		"idle":
			timer -= dt
			if timer <= 0.0:
				think()
		"walk":
			if (goal == "warm" and w.heat_at(pos)>=0.58 and not w.in_water_px(pos)) or _move(dt):
				_arrive()
		"work":
			_work(dt * (0.75 if fatigue >= OVERWORK and work_kind not in ["warm","eat","drink","build","mend","upgrade"] else 1.0))
		"sleep":
			_sleep(dt)
		"hunt":
			_hunt(dt)


var heal_time:=0.0
var heal_wait:=0.0
func heal(amount:float)->void:
	if drowning or not alive or hp<=0: return
	var gained:=minf(amount,hp_limit()-hp)
	if gained<=0: return
	hp+=gained
	if gained>=1 or heal_wait<=0:
		heal_time=1.0
		heal_wait=3.0
		if gained>=1: w.fx_text(pos-Vector2(0,30),"+%d"%roundi(gained),Color("77ffaf"))

func _needs(dt: float) -> void:
	medicine_cd=maxf(0,medicine_cd-dt)
	stone_cd=maxf(0,stone_cd-w.real_dt(dt))
	if stone_cd<0.00001: stone_cd=0
	flip_t=maxf(0,flip_t-dt)
	hug_t=maxf(0,hug_t-dt) if state=="deal" else 0.0
	heal_time=maxf(0,heal_time-w.real_dt(dt))
	heal_wait=maxf(0,heal_wait-w.real_dt(dt))
	hp = minf(hp, hp_limit())
	var sl := state == "sleep"
	hunger = maxf(0.0, hunger - dt * (0.075 if (sl or state in ["idle","rest","talk","deal"]) and swing<=0 else 0.15))
	if goal in ["drink","warm"] and gdata.has("source_id"):
		var source=w.get_building(int(gdata.source_id))
		if source==null or not source.done or (goal=="warm" and not w.campfire_lit(source)) or (state=="work" and not w.access_cells(source).has(cell())):
			_idle(0.1)
	var drinking:=state=="work" and work_kind=="drink"
	var drain:=0.2 if sl else 0.42
	var dry_step:=maxf(0,dt-thirst/drain)
	thirst = minf(100,thirst+dt*40) if drinking else maxf(0.0, thirst - dt * drain)
	if state in ["talk","rest","deal"]:
		energy=minf(100,energy+dt*0.65)
	elif not sl:
		energy = maxf(0.0, energy - dt * (0.2 if (state == "work" or state == "hunt") else 0.12))
	var amb:float=w.winter_temp if w.scanning_residents else w.ambient_temp()
	var heat:float=w.heat_at(pos)
	if inside: warmth=minf(100,warmth+dt*1.1)
	elif heat>0.1: warmth=minf(100,warmth+dt*heat*3.8)
	elif amb<8 or w.weather in ["rain","storm"]:
		var chill:=clampf((8-amb)*0.017,0.0,0.85)+(0.32 if w.weather in ["rain","storm"] else 0.0)
		warmth=maxf(0,warmth-dt*chill*(1.6 if w.in_water_px(pos) else 1.0))
	else: warmth=minf(100,warmth+dt*0.5)
	var dmg := 0.0
	if hunger <= 0.0:
		dmg += 0.4
		death_cause = "голода"
	if thirst <= 0.0:
		if w.season()==1:
			dry_time+=dry_step
			while dry_time>=1.999999:
				loss.note(w.time_s,hp,3)
				hp-=3
				dry_time=maxf(0,dry_time-2)
		else:
			dry_time=0
			dmg += 0.6
		death_cause = "жажды"
	else:
		dry_time=0
	if warmth <= 0.0:
		dmg += 0.5
		death_cause = "холода"
	if energy <= 0.0:
		dmg += 0.2
		death_cause = "истощения"
	if dmg > 0.0:
		loss.note(w.time_s,hp,dmg*dt*0.5)
		hp -= dmg * dt * 0.5
	elif hunger > 50.0 and thirst > 50.0 and warmth > 40.0:
		heal(dt * (0.9 if sl else 0.3))
	if hunger<60 and pocket.get("bread",0)>0:
		pocket.bread-=1
		hunger=minf(100,hunger+38)
	if hp<120: use_medicine()


# ------------------------------------------------------------------ движение
func guard_pass(point:Vector2)->bool:
	if w.raid_on and not G.is_fighter(prof): return false
	var c:Vector2i=w.cell_of(point)
	for gate in w.alarm_gates:
		if Vector2i(gate.x,gate.y)==c: return true
	return false

func _in_range(a,point:Vector2)->bool:
	if a.raider and G.is_fighter(prof): return w.defense_zone(point)
	return w.settlement_area_contains(w.cell_of(point))

func _move(dt: float) -> bool:
	if path_i >= path.size():
		return true
	var tgt: Vector2 = path[path_i]
	var d := tgt - pos
	var dist := d.length()
	var sp := SPEED * (0.85 if warmth < 25.0 else 1.0) * (0.7 if thirst<=0 or warmth<=0 else 1.0)
	if w.is_shallow_px(pos):
		sp *= 0.8 if state == "hunt" else 0.6
	if state == "hunt":
		sp *= 1.55
	elif goal == "raid":
		sp *= 1.25
	if w.in_deep_px(pos):
		sp *= 0.85 if state == "hunt" else 0.5
	var last:bool=path_i==path.size()-1 and state=="walk"
	if not mounted: sp=_pace(sp,dt,dist if last else INF)
	if not w.wilds.dunes.web.is_empty() and w.wilds.dunes.web.has(str(id)): sp*=0.5
	var stp := sp * dt * (1.38 if mounted else 1.0)
	var before := pos
	if (path_i < path.size() - 1 or goal in ["gather","lane"]) and not w.walkable_px(tgt) and not guard_pass(tgt):
		_blocked()
		return true
	if dist <= stp:
		pos = tgt
		path_i += 1
	else:
		pos += d / dist * stp
	if pos.distance_to(before) < stp * 0.3:
		stuck_t += dt
	else:
		stuck_t = 0.0
	if stuck_t > 1.5:
		_blocked()
		return true
	if absf(d.x) > absf(d.y):
		dir = 3 if d.x > 0.0 else 2
	elif dist > 0.01:
		dir = 0 if d.y > 0.0 else 1
	_stride(pos - before)
	return path_i >= path.size()


func _stride(delta: Vector2) -> void:
	if delta.length_squared() < 0.00001:
		return
	travelling = true
	if absf(delta.x) > 0.01:
		facing = signf(delta.x)
	step_dir=delta.normalized()
	step_span=42.0 if mounted else lerpf(24.0,26.0,smoothstep(58,85,pace))
	phase_delta=delta.length()/step_span
	step_weight=1.0
	gait = fposmod(gait + phase_delta, 1.0)
	frame = gait * 4.0


func _blocked() -> void:
	if goal=="farm": _end_farm()
	stuck_t = 0.0
	if claim_idx >= 0:
		w.avoid[claim_idx] = w.time_s + 45.0
	path = PackedVector2Array()
	path_i = 0
	w.release_claim(self)
	state = "idle"
	goal = ""
	timer = 0.3
	if not order.is_empty():
		order = {}
		bubble("Не пройти — иду другим путём")


func _go(p, g: String, data: Dictionary) -> bool:
	if p == null:
		return false
	if w.stronghold!=null and g!="return_guard":
		for point in p:
			if not w.stronghold.territory(w.cell_of(point)):
				w.release_claim(self)
				return false
	if g!="post": post=0
	path = p
	path_i = 0
	goal = g
	gdata = data
	state = "walk"
	return true


func _idle(t: float) -> void:
	w.release_claim(self)
	state = "idle"
	timer = t
	goal = ""
	work_kind = ""


func interrupt() -> void:
	if goal=="farm": _end_farm()
	if goal=="mine" or work_kind=="mine": _end_mine()
	if goal == "raid":
		act = "Ожидает"
	w.release_claim(self)
	if state == "sleep":
		inside = false
	state = "idle"
	timer = 0.0
	goal = ""
	hunt_target = null
	herd_beast = null   # зверь на поводу сам заметит, что его больше не ведут


func _begin_work(kind: String, dur: float, text: String) -> void:
	state = "work"
	work_kind = kind
	work_tot = dur
	timer = dur
	snd_t = 0.2
	act = text


func _face(c: Vector2i) -> void:
	var d: Vector2 = w.center_of(c) - pos
	if absf(d.x) > absf(d.y):
		dir = 3 if d.x > 0.0 else 2
	else:
		dir = 0 if d.y > 0.0 else 1


# ------------------------------------------------------------------ принятие решений
var post:=0
func _raid_threat():
	if w.stronghold!=null and G.is_fighter(prof):
		if goal=="return_guard" or post!=0 or hp<=60 or not order.is_empty(): return null
		return w.spread_foe(self,true)
	var thr = w.spread_foe(self,false) if G.is_fighter(prof) else w.nearest_raider(pos)
	if thr == null:
		return null
	var distance: float = pos.distance_to(thr.pos)
	if G.is_fighter(prof) and hp > 60 and distance < 480 and _can_hunt(thr):
		return thr
	# Мирные жители реагируют локально. Небольшой запас при отходе
	# предотвращает смену цели на каждом шаге у границы тревоги.
	return thr if distance < (192.0 if goal == "raid" else 160.0) else null


func _raid_think() -> bool:
	var thr = _raid_threat()
	if thr == null and G.is_fighter(prof):
		return false
	if G.is_fighter(prof) and hp > 60 and _start_hunt(thr):
		set_emote("angry", 2.0)
		if G.is_fighter(prof):
			bubble(["За дом!", "Не отдадим!", "Держимся вместе!", "Бей их!"][randi() % 4], 2.0, false)
		return true
	var hb = w.get_building(home) if home != 0 else null
	if ready_stone(thr):
		_take_cover()
		return true
	var tb = hb
	if tb == null:
		tb = w.nearest_building_of(pos, ["house", "townhall", "barracks", "tower", "storage", "campfire"])
	if tb == null:
		_take_cover()
		return true
	if cell() in w.access_cells(tb):
		_take_cover()
		return true
	var p = _visit(tb)
	if p == null:
		_take_cover()
		return true
	act = "Бежит к дому"
	if thr!=null and w.time_s >= raid_call_after and randf() < 0.3:
		bubble("К домам!", 1.8, false)
		raid_call_after = w.time_s + 20.0
	return _go(p, "raid", {})


func _take_cover() -> void:
	_idle(0.8)
	goal = "raid"
	act = "Укрывается"


func think() -> void:
	if w.stronghold!=null and G.is_fighter(prof) and not w.stronghold.inside(cell()):
		if w.raid_on and hp>60 and order.is_empty() and w.stronghold.intercept(self): return
		var homeward=w.guard_path(pos,w.stronghold.gate()+Vector2i.UP)
		if homeward!=null:
			act="Возвращается в крепость"
			_go(homeward,"return_guard",{})
			return
	if w.raid_on and not G.is_fighter(prof) and thirst>0 and warmth>0 and _raid_think(): return
	if thirst < 18.0 and _seek_water():
		return
	if post!=0 and prof=="archer" and hp>60 and hunger>=18 and order.is_empty() and w.buildings.has(post) and warmth>35 and energy>20 and (w.raid_on or not w.is_night()):
		_idle(0.35)
		return
	post=0
	if hunger < 18.0 and _seek_food():
		return
	if warmth<43 and (not w.raid_on or warmth<=0) and order.is_empty() and _seek_warmth(): return
	if needs_service() and order.is_empty() and _go_service():
		return
	if not w.raid_on and G.is_fighter(prof) and order.is_empty():
		var thief=w.province.threat(pos)
		if thief!=null and _start_hunt(thief): return
	if w.stronghold!=null and w.raid_on and G.is_fighter(prof) and hp>60 and order.is_empty() and (prof!="archer" or post==0):
		if w.stronghold.intercept(self): return
	if w.stronghold!=null and G.is_fighter(prof) and order.is_empty() and order_q.is_empty() and thirst>16 and energy>12 and (w.raid_on or (not w.is_night() and energy>20 and not _can_tame())):
		var intruder=w.nearest_raider(pos)
		if intruder==null or not w.stronghold.inside(w.cell_of(intruder.pos)):
			if w.stronghold.station(self): return
	if w.raid_on and _raid_think():
		return
	if goal == "raid":
		goal = ""
		act = "Ожидает"
	var thr = w.nearest_hostile(pos, 150.0)
	var fighter: bool = G.is_fighter(prof)
	if thr != null:
		if fighter and hp > 60.0:
			if _start_hunt(thr):
				return
		elif ready_stone(thr) or _flee():
			return
	var night: bool = w.is_night()
	if thirst < 35.0 and _seek_water():
		return
	if not (prof=="miner" and w.request_left>0) and not w.raid_on and thr==null and w.province.barter.ask(self): return
	if hunger < 38.0 and _seek_food():
		return
	if (energy < 22.0 or (night and energy < 95.0 and prof != "guard" and not G.is_warrior(prof))) and _seek_sleep():
		return
	if not w.raid_on and thr == null and _break_due() and w._can_pause(self) and w.nearest_hostile(pos, 170.0) == null:
		_start_rest()
		return
	if prof=="miner" and carry_total()>=6 and _deliver(): return
	# очередь приказов: если текущий не выполнить (дерево срублено, не дойти), берём следующий сразу
	var tries := 0
	while tries < 8:
		tries += 1
		if order.is_empty() and not order_q.is_empty():
			order = order_q.pop_front()
		if order.is_empty():
			break
		if _do_order():
			return
	if (carry_total() >= 6 or (prof in ["hunter","miner"] and carry_total()>0)) and _deliver():
		return
	if prof=="builder" and not w.raid_on and (_job_build(true) or _job_mend()):
		return
	if not G.is_fighter(prof) and not (prof=="miner" and w.request_left>0) and _job_fire():
		return
	if _do_job():
		return
	if carry_total() > 0 and _deliver():
		return
	act = "Ждёт работы"
	timer = randf_range(1.5, 2.5)


func _seek_water() -> bool:
	# Prefer a working well. Test each separately so four blocked entrances
	# cannot exhaust path_any's search budget for the entire village.
	if _source_route("well","drink","Идёт к колодцу"): return true
	var cands: Array = w.water_spots(pos,false)
	if cands.is_empty():
		if randf() < 0.1:
			bubble("Нужна вода!")
		return false
	var p = w.path_any(pos, cands)
	if p == null:
		return false
	act = "Идёт к воде"
	return _go(p, "drink", {})


# Each visitor prefers a free spot, including spots claimed by incoming villagers.
func _visit(b):
	var cells: Array = w.access_cells(b)
	if w.stronghold!=null: cells=cells.filter(func(c):return w.stronghold.territory(c))
	var free := cells.duplicate()
	for other in w.villagers:
		if other == self or other.inside or not other.alive:
			continue
		free.erase(other.cell())
		if other.state == "walk" and not other.path.is_empty():
			free.erase(w.cell_of(other.path[other.path.size() - 1]))
	var route = w.path_any(pos, free)
	return route if route != null else w.path_any(pos, cells)


func _seek_food() -> bool:
	if w.food_total() > 0:
		var b = w.nearest_storage(pos)
		if b != null:
			var p = _visit(b)
			if p != null:
				act = "Идёт поесть"
				return _go(p, "eat_storage", {})
	var o = w.find_forage(pos, id)
	if o != null:
		var p2 = _resource_path(Vector2i(o.x, o.y))
		if p2 != null:
			w.claim_obj(o, self)
			act = "Ищет еду"
			return _go(p2, "gather", {"cell": Vector2i(o.x, o.y), "eat": true})
	if randf() < 0.1:
		bubble("Голодно...")
	return false


func _seek_sleep() -> bool:
	var hb = w.get_building(home)
	if hb != null and hb.done:
		var p = w.path_any(pos,[w.entrance(hb)])
		if p != null:
			act = "Идёт спать"
			return _go(p, "sleep_home", {"bid":home})
	var fb = w.nearest_building_of(pos, ["campfire"])
	if fb != null:
		var p2 = _visit(fb)
		if p2 != null:
			act = "Идёт спать"
			return _go(p2, "sleep_ground", {})
	_start_sleep()
	return true


func _source_route(kind:String,task:String,label:String)->bool:
	var choices:=[]
	for b in w.buildings.values():
		if not b.done or b.type!=kind: continue
		if kind=="campfire" and not w.campfire_lit(b): continue
		choices.append(b)
	choices.sort_custom(func(a,b):return pos.distance_squared_to(w.center_of(Vector2i(a.x,a.y)))<pos.distance_squared_to(w.center_of(Vector2i(b.x,b.y))))
	for b in choices:
		var route=_visit(b)
		if route!=null and _go(route,task,{"source_id":b.id}):
			act=label
			return true
	return false


func _seek_warmth() -> bool:
	if w.heat_at(pos)>=0.58:
		_begin_work("warm", 48.0, "Греется у огня")
		return true
	return _source_route("campfire","warm","Идёт греться")


func help_call(att, victim) -> void:
	if state == "hunt" or not G.is_fighter(prof) or not _can_hunt(att):
		return
	bubble("Иду на помощь!", 2.0)
	set_emote("angry", 2.0)
	w.release_claim(self)
	order = {}
	_start_hunt(att)


func _can_defend(thr) -> bool:
	# Обычный житель отбивается только от непосредственной угрозы себе.
	# Толпа жителей не превращается в бесплатный отряд стражи.
	if hp < MAXHP * 0.5 or thr == null or not thr.alive:
		return false
	return thr.pos.distance_to(pos) < 34.0 and (thr.foe == self or thr.state == "chase")


func _flee(warn := true) -> bool:
	var b = w.nearest_building_of(pos, ["tower", "barracks", "house", "storage", "campfire"])
	if warn:
		bubble("Звери!", 2.0)
	if b != null:
		var p = _visit(b)
		if p != null:
			act = "Убегает"
			return _go(p, "retreat", {})
	return false


func _deliver() -> bool:
	if prof=="miner":
		var room:=false
		for res in carry:
			if w.get_stock(res)<w.stock_cap(): room=true
		if not room: return false
	var b = w.nearest_storage(pos)
	if b == null:
		return false
	var p = _visit(b)
	if p == null:
		return false
	act = "Несёт добычу"
	return _go(p, "deliver", {})


func _do_order() -> bool:
	var t: String = str(order.get("type", ""))
	if prof!="miner" and t=="gather":
		order={}
		bubble("Нужен добытчик")
		return false
	if t == "gather" or t == "loot":
		var c: Vector2i = order.cell
		var o = w.obj_at(c)
		var fell:=bool(order.get("fell",false))
		if not _available(o,fell):
			order = {}
			return false
		var p = _resource_path(c,fell) if t == "gather" else w.path_any(pos, w.target_cells(c))
		if p == null:
			order = {}
			bubble("Не дойти туда")
			return false
		w.claim_obj(o, self)
		act = "Выполняет приказ"
		return _go(p, "loot" if t == "loot" else "gather", {"cell": c,"fell":fell})
	if t == "hunt":
		var a = order.get("animal")
		order = {}
		if a != null and a.alive:
			return _start_hunt(a)
	order = {}
	return false


func _can_tame() -> bool:
	return prof == "spearman" and not mounted and w.horse_pos != Vector2.ZERO and w.cavalry_unlocked()


func _do_job() -> bool:
	if prof=="miner" and w.request_left>0:
		var target:String=w.request_res
		if w.get_stock(target)>=w.stock_cap() or not w.request_needs_worker(): return false
		if _job_gather([target]): return true
		return target in ["stone","iron","coal"] and _mine_resource(target)
	if prof in ["farmer","miner"] and _job_herd(): return true
	match prof:
		"builder":
			if _job_upgrade(true) or _job_build() or _job_upgrade():
				return true
			return false
		"miner":
			var food:=["berries","mushrooms","apples"]
			var forage:bool=w.food_total()<maxi(25,w.villagers.size()*4) and (id%2==0 or w.short_of_food())
			if forage and _job_gather(w.rank_needs(food)): return true
			return _job_miner() or (not forage and _job_gather(w.rank_needs(food)))
		"hunter":
			if not w.short_of_food(): return false
			var a = w.find_prey(pos)
			if a != null:
				return _start_hunt(a)
			return false
		"farmer":
			return _job_farm() or w.province.offer_lane(self)
		"fisher":
			var c = w.find_bank(pos)
			if c == null:
				return false
			var p = w.path_any(pos, [c])
			if p == null:
				return false
			act = "Идёт рыбачить"
			return _go(p, "fish", {"cell": c})
		"explorer":
			return _job_explore()
		"guard", "swordsman", "spearman", "archer":
			if _can_tame():
				var route = w.path_any(pos, [w.cell_of(w.horse_pos)])
				if route != null:
					act = "Идёт к белому коню"
					return _go(route, "tame", {})
			var th = w.nearest_hostile(pos, 260.0)
			if th != null:
				return _start_hunt(th)
			if prof=="archer" and arrows>0 and w.short_of_food() and not w.raid_on:
				for bird in w.animals:
					if bird.kind=="bird" and _start_hunt(bird): return true
			var bb = w.nearest_building_of(pos, ["barracks", "tower"])
			if bb == null:
				return false
			var c2: Vector2i = Vector2i(bb.x, bb.y) + Vector2i(randi_range(-4, bb.sx + 3), randi_range(-3, bb.sy + 4))
			var p2 = w.path_any(pos, [c2])
			if p2 == null:
				return false
			act = "Патрулирует"
			return _go(p2, "patrol", {})
	return false


func _job_upgrade(hall_only := false) -> bool:
	var b = w.pending_hall() if hall_only else w.find_upgrade(pos)
	if b == null:
		return false
	var p = _visit(b)
	if p == null:
		return false
	act = "Идёт улучшать: " + str(G.BUILD[b.type].name)
	return _go(p, "upgrade", {"bid": b.id, "level": int(b.lvl)})


# Try another yard if the nearest gate is blocked. A camp is a fallback
# only when no completed yard is usable.
func _request_supply(site:Dictionary)->bool:
	var options:=[]
	for source in w.buildings.values():
		if not source.done or source.type not in ["depot","campfire"]: continue
		var centre:=Vector2(source.x+source.sx*0.5,source.y+source.sy*0.5)*World.T
		options.append([pos.distance_to(centre)+(0.0 if source.type=="depot" else 100000.0),source])
	options.sort_custom(func(a,b):return a[0]<b[0])
	for option in options:
		var source:Dictionary=option[1]
		if _go(_visit(source),"pickup",{"bid":site.id,"source":source.id}):
			site.carrier=id
			act="За материалами · "+str(G.BUILD[site.type].name)
			return true
	if options.is_empty() and _go(w.path_any(pos,w.target_cells(w.spawn_cell)),"pickup",{"bid":site.id,"source":0}):
		site.carrier=id
		act="За материалами на стартовую площадку"
		return true
	act="Нет пути к выдаче"
	return false

func resume_cargo(site:Dictionary)->bool:
	if not alive or inside or prof!="builder" or state!="idle" or site.done: return false
	if not _go(_visit(site),"build",{"bid":site.id,"cargo":true}): return false
	site.carrier=id
	site.issued=true
	act="Везёт материалы · "+str(G.BUILD[site.type].name)
	return true

func _job_build(restoration_only:=false) -> bool:
	# недоступная стройка не должна останавливать остальные: пробуем следующие по очереди
	var tries := 0
	for b in w.site_queue(pos,restoration_only):
		if b.has("supply"):
			if _visit(b)!=null and _request_supply(b):
				return true
		else:
			var p = _visit(b)
			if p != null and _go(p, "build", {"bid": b.id}):
				act = "Идёт строить"
				return true
		w.skip_site(b)
		tries += 1
		if tries >= 3:
			break
	return false


# Ремонт: строитель идёт к повреждённой постройке и тратит дерево, пока она не станет целой.
func _job_mend() -> bool:
	if w.raid_on or w.get_stock("wood")<1: return false
	var b = w.find_damaged(pos, self)
	if b == null: return false
	var p = _visit(b)
	if p == null: return false
	act = "Идёт чинить: " + str(G.BUILD[b.type].name)
	return _go(p, "mend", {"bid": b.id})


# Place the feet by the visible base of the object. Never swing across a corner.
func _available(o, fell:bool)->bool:
	if o==null: return false
	if fell: return o.t=="apple" and int(o.amt)==0
	return int(o.amt)>0


func _resource_path(c: Vector2i, fell:=false) -> Variant:
	var o = w.obj_at(c)
	if not _available(o,fell):
		return null
	var center: Vector2 = w.center_of(c)
	if not G.OBJ[o.t].solid:
		var route = w.path_any(pos,[c])
		if route == null:
			return null
		var side := -1.0 if pos.x<=center.x else 1.0
		var reach := 10.0 if o.t in ["mush","bush"] else 13.0
		var stand := center + Vector2(side*reach,15)
		if cell()==c:
			route.clear()
		route.append(stand)
		return route
	var route = w.path_any(pos,[c+Vector2i.LEFT,c+Vector2i.RIGHT,c+Vector2i.DOWN,c+Vector2i.UP])
	if route == null:
		return null
	var neighbour: Vector2i = w.cell_of(route[-1])
	var offset := _rock_offset(neighbour-c)
	if cell()==neighbour:
		route.clear()
	route.append(center+offset)
	return route


func _rock_offset(direction: Vector2i) -> Vector2:
	return Vector2(direction)*17 + Vector2(0,15 if direction.x!=0 else 0)


func _at_resource() -> bool:
	var c: Vector2i = gdata.cell
	var o = w.obj_at(c)
	if not _available(o,gdata.get("fell",false)) or not w.walkable_px(pos):
		return false
	var delta: Vector2 = pos-w.center_of(c)
	if G.OBJ[o.t].solid:
		var direction := cell()-c
		return direction.length_squared()==1 and delta.distance_squared_to(_rock_offset(direction))<4
	return cell()==c and absf(delta.x)<=14 and delta.y>=13


func _ensure_contact() -> bool:
	if _at_resource():
		return true
	var p = _resource_path(gdata.cell,gdata.get("fell",false))
	if p == null:
		_blocked()
	else:
		_go(p,"gather",gdata)
	return false


func _job_gather(res_list: Array) -> bool:
	for res in res_list:
		if prof=="miner" and w.get_stock(res)>=w.stock_cap(): continue
		var ordered:bool=prof=="miner" and res=="wood" and w.request_res=="wood"
		var o = w.ordered_tree(pos) if ordered else w.find_resource(res, pos, id)
		if o != null:
			var p = _resource_path(Vector2i(o.x, o.y))
			if p != null:
				w.claim_obj(o, self)
				act = "Идёт добывать: " + str(G.RES_NAME[res])
				return _go(p, "gather", {"cell": Vector2i(o.x, o.y)})
			# Не зацикливаться на ближайшей жиле, если она окружена препятствиями.
			w.avoid[int(o.y)*w.map_w+int(o.x)]=w.time_s+5.0
			if ordered: w._plan_wood(cell())
	return false


# Привести овцу или барана в загон: один пастух на загон.
func _job_herd() -> bool:
	if w.raid_on or w.is_night() or carry_total() > 0: return false
	for b in w.buildings.values():
		if b.type != "pen" or not b.done or w.pen_load(b.id) >= w.PEN_ROOM: continue
		if w.villagers.any(func(v): return v != self and v.alive and v.goal in ["herd_fetch","herd_bring"] and int(v.gdata.get("bid",0)) == b.id): continue
		var beast = w.find_stray(pos)
		if beast == null: return false
		var path = w.path_any(pos, [w.cell_of(beast.pos)])
		if path == null or w.path_any(beast.pos, [Vector2i(b.x + 2, b.y + 2)]) == null: return false
		herd_beast = beast
		act = "Идёт за скотиной"
		return _go(path, "herd_fetch", {"bid": b.id})
	return false


func _herd_arrive() -> void:
	var b = w.get_building(int(gdata.get("bid", 0)))
	var beast = herd_beast
	if b == null or not b.done or beast == null or not beast.alive:
		interrupt()
		return
	if goal == "herd_fetch":
		if beast.pen != 0 or pos.distance_to(beast.pos) > 110.0:
			interrupt()   # убежала или увёл другой
			return
		var path = w.path_any(pos, [Vector2i(b.x + 2, b.y + 2)])
		if path == null:
			interrupt()
			return
		beast.pen = -int(b.id)
		beast.leader = id
		act = "Ведёт скотину в загон"
		_go(path, "herd_bring", {"bid": b.id})
		return
	if beast.pen == -int(b.id) and beast.leader == id:
		beast.pen = int(b.id)
		beast.leader = 0
		beast.pos = w.center_of(Vector2i(b.x + 1, b.y + 1)) + Vector2(16, 8)
		beast.target = beast.pos
		w.msg(vname + " привёл скотину в загон.")
	herd_beast = null
	_idle(0.5)


func _job_fire() -> bool:
	var b = w.fire_needing(self)
	if b == null:
		return false
	var p = _visit(b)
	if p == null:
		return false
	act = "Идёт разжигать костёр"
	return _go(p, "fire", {"bid": int(b.id)})


func _job_miner() -> bool:
	if w.stronghold!=null and w.stronghold.data.get("growth",false):
		if w.get_stock("wood")<55 or w.get_stock("stone")<25:
			var wanted:Array=w.rank_needs(["wood","stone"])
			if w.get_stock("wood")>=55: wanted.erase("wood")
			if _job_gather(wanted): return true
			if w.get_stock("stone")<25 and _mine_resource("stone"): return true
	if w.province.needs_ore() and w.rng.randf()<0.52 and _job_gather(w.rank_needs(["copper","gold","emerald"])): return true
	var ranked: Array = w.rank_needs(["wood", "stone", "iron", "coal"])
	for res in ranked:
		if res != "wood":
			if _mine_resource(res): return true
	return _job_gather(ranked)

func _mine_resource(res:String)->bool:
	var m=w.find_mine(pos)
	if m==null: return false
	var route=_visit(m)
	if route==null or not _go(route,"mine",{"bid":m.id,"res":res}): return false
	m.users=int(m.users)+1
	claim_b=m.id
	act="Идёт в шахту"
	return true



func _job_farm() -> bool:
	var f = w.find_farm_job(pos)
	if f == null:
		return false
	var b = f.b
	var p = w.path_any(pos, w.footprint_cells(b))
	if p == null:
		return false
	b.tender = id
	claim_b = b.id
	act = "Идёт на ферму"
	if _go(p, "farm", {"bid": b.id, "act": f.act}): return true
	_end_farm()
	return false


func _job_explore() -> bool:
	var t = w.find_explore(pos, id)
	if t == null:
		return false
	if not _escort(): return false
	if t.kind == "loot":
		var o = t.obj
		var p = w.path_any(pos, w.target_cells(Vector2i(o.x, o.y)))
		if p == null:
			return false
		w.claim_obj(o, self)
		act = "Идёт обыскивать"
		return _go(p, "loot", {"cell": Vector2i(o.x, o.y)})
	var p2 = w.path_any(pos, [t.cell])
	if p2 == null:
		return false
	act = "Исследует земли"
	return _go(p2, "explore", {})


# ------------------------------------------------------------------ прибытие
func _arrive() -> void:
	if goal in ["herd_fetch","herd_bring"]:
		_herd_arrive()
		return
	match goal:
		"repair":
			_begin_work("repair", 6.0, "Чинит снаряжение")
		"lane":
			if not w.province.lane_valid(self) or cell()!=gdata.start:
				_idle(0.3)
				return
			_face(w.province.lane_end(self))
			_begin_work("lane",2.8,"Прокладывает тропу")
		"trade":
			w.province.barter.arrive(self)
		"post","return_guard": _idle(0.01)
		"tame":
			if _can_tame() and pos.distance_to(w.horse_pos) < 24:
				_begin_work("tame", 4.0, "Приручает коня")
			else:
				_idle(0.3)
		"gather":
			_begin_gather()
		"mine":
			var b = w.get_building(int(gdata.bid))
			if b == null or not b.done:
				_end_mine()
				_idle(0.3)
			else:
				var t: float = 7.0 / (1.0 + sk(prof) * 0.05)
				if tools.has("pickaxe"):
					t *= 0.65
				_begin_work("mine", t, "Работает в шахте")
				inside = true
		"pickup":
			var site=w.get_building(int(gdata.bid))
			var source=w.get_building(int(gdata.source))
			if prof!="builder" or site==null or site.done or site.get("carrier",0)!=id or (gdata.source!=0 and (source==null or not w.access_cells(source).has(cell()))):
				_idle(0.5)
				return
			var route=_visit(site)
			if route==null:
				bubble("Нет пути к стройке")
				w.skip_site(site)
				_idle(2)
				return
			bubble("Можно взять %s на %s №%d?"%[w.materials(site.supply),G.BUILD[site.type].name,site.id],2.2,false)
			act="Выдано · "+w.materials(site.supply)
			stock_notice(site.supply)
			site.issued=true
			if not _go(route,"build",{"bid":site.id,"cargo":true}): _idle(0.5)
		"build":
			var sb = w.get_building(int(gdata.bid))
			if sb!=null and sb.has("supply"):
				if sb.get("carrier",0)!=id or not sb.issued or not w.access_cells(sb).has(cell()) or prof!="builder":
					_idle(0.2)
					return
				sb["delivered"]=sb.supply
				sb.erase("supply")
				sb.carrier=0
				sb.issued=false
				bubble("Материалы доставлены")
			if sb == null or sb.done:
				_idle(0.2)
			else:
				_begin_work("build", 9999.0, "Строит: " + str(G.BUILD[sb.type].name))
				timer = 0.5
		"mend":
			var mb = w.get_building(int(gdata.bid))
			if mb == null or float(mb.get("wounds",0))<=0:
				_idle(0.2)
			else:
				_begin_work("mend", 9999.0, "Чинит: " + str(G.BUILD[mb.type].name))
		"upgrade":
			var ub = w.get_building(int(gdata.bid))
			if ub == null or not ub.done or int(ub.lvl) != int(gdata.get("level", ub.lvl)) or not w.begin_upgrade(ub):
				_idle(0.3)
			else:
				_begin_work("upgrade", 9999.0, "Улучшает: " + str(G.BUILD[ub.type].name))
				timer = 0.5
		"fish":
			_face(w.nearest_water_cell(cell()))
			_begin_work("fish", 6.5 / (1.0 + sk(prof) * 0.05), "Ловит рыбу")
		"farm":
			var fb = w.get_building(int(gdata.bid))
			if fb == null or not fb.done:
				_end_farm()
				_idle(0.3)
			elif str(gdata.act) == "plant" and int(fb.stage) == 0:
				_begin_work("farm_plant", 5.0, "Сажает зерно")
			else:
				_end_farm()
				_idle(0.3)
		"deliver":
			_do_deliver()
		"eat_storage":
			_do_eat()
		"drink":
			_face(w.nearest_water_cell(cell()))
			_begin_work("drink", 2.5, "Пьёт воду")
		"warm":
			_begin_work("warm", 48.0, "Греется у огня")
		"fire":
			_begin_work("fire", 3.5, "Разжигает костёр")
		"shore":
			_idle(0.3)
		"sleep_home":
			var house=w.get_building(home)
			if house==null or not house.done or cell()!=w.entrance(house) or not w.walkable_px(pos):
				_idle(0.5)
				return
			state="enter_home"
			timer=0.38
			act="Заходит домой"
		"escort":
			state="escort_wait"
			timer=0.6
		"sleep_ground":
			_start_sleep()
		"loot":
			var o = w.obj_at(gdata.cell)
			if o == null or int(o.amt) <= 0:
				_idle(0.2)
			else:
				_face(gdata.cell)
				_begin_work("loot", 6.0, "Обыскивает")
		"explore":
			_return_trip()
		"patrol", "retreat":
			_idle(randf_range(1.0, 3.0))
		"raid":
			_take_cover()
		_:
			_idle(0.3)


func _start_sleep() -> void:
	inside = false
	state = "sleep"
	act = "Спит на земле"


func _begin_gather() -> void:
	if prof=="builder" and not gdata.get("eat",false):
		_idle(0.2)
		return
	if not _ensure_contact():
		return
	var c: Vector2i = gdata.cell
	var o = w.obj_at(c)
	var info: Dictionary = G.OBJ[o.t]
	var dur: float = float(info.time) / (1.0 + sk(prof) * 0.05)
	if info.res == "wood" and tools.has("axe"):
		dur *= 0.6
	if (info.res == "stone" or info.res == "iron" or info.res == "coal" or info.res == "crystal" or info.res in w.province.MONEY) and tools.has("pickaxe"):
		dur *= 0.6
	_face(c)
	var dx: float = w.center_of(c).x-pos.x
	if absf(dx)>1:
		dir = 3 if dx>0 else 2
	frame = 0
	var label:="Добывает: "+str(info.name)
	if o.t=="apple": label="Рубит яблоню" if gdata.get("fell",false) else "Срывает яблоки"
	_begin_work("gather", dur, label)
	snd_t = 0.46


# ------------------------------------------------------------------ работа
func _work(dt: float) -> void:
	if work_kind=="lane":
		if not w.province.lane_valid(self):
			_idle(0.2)
			return
		var start:Vector2=w.center_of(gdata.start)
		var end:Vector2=w.center_of(w.province.lane_end(self))
		if pos.distance_to(start.lerp(end,1.0-timer/work_tot))>5:
			_idle(0.2)
			return
		pos=start.lerp(end,clampf(1.0-(timer-dt)/work_tot,0.0,1.0))
	if work_kind=="gather" and not _ensure_contact():
		return
	var previous_phase:=frame/6.0+float(id%7)*0.13
	frame += w.real_dt(dt) * 6.0
	var contact:=floori(previous_phase+0.5)!=floori(previous_phase+w.real_dt(dt)+0.5)
	snd_t -= w.real_dt(dt) if work_kind=="gather" else dt
	match work_kind:
		"build":
			var b = w.get_building(int(gdata.bid))
			if b == null or b.done or b.has("supply") or prof != "builder" or not w.access_cells(b).has(cell()):
				_idle(0.2)
				return
			b.prog = float(b.prog) + w.site_seconds(b, dt) / float(b.time)
			if contact: w.sfx_at(pos,"build")
			if float(b.prog) >= 1.0:
				b.prog = 1.0
				w.finish_building(b)
				add_skill("builder", 0.5)
				_idle(0.2)
			return
		"mend":
			var mb = w.get_building(int(gdata.bid))
			if mb == null or float(mb.get("wounds",0))<=0 or w.raid_on or not w.access_cells(mb).has(cell()):
				_idle(0.2)
				return
			_face(Vector2i(mb.x, mb.y) + Vector2i(int(mb.sx) / 2, int(mb.sy) / 2))
			gdata.clock = float(gdata.get("clock",0.0)) + w.real_dt(dt)
			if contact: w.sfx_at(pos,"build")
			if float(gdata.clock) >= 1.0:
				gdata.clock = float(gdata.clock) - 1.0
				if not w.take_stock("wood",1):
					_idle(1.0)
					return
				stock_notice({"wood":1})
				mb.wounds = maxf(0.0, float(mb.wounds) - (80.0 if w.stronghold!=null else 40.0))
				if mb.wounds <= 0.0:
					mb.fix = false
					add_skill("builder", 0.3)
					w.msg("Отремонтировано · " + str(G.BUILD[mb.type].name))
					_idle(0.2)
			return
		"upgrade":
			var ub2 = w.get_building(int(gdata.bid))
			if ub2 == null or float(ub2.upg) <= 0.0 or prof != "builder" or not w.access_cells(ub2).has(w.cell_of(pos)):
				_idle(0.2)
				return
			_face(Vector2i(ub2.x, ub2.y) + Vector2i(int(ub2.sx) / 2, int(ub2.sy) / 2))
			ub2.upg_stamp = w.time_s
			ub2.upg = float(ub2.upg) - w.site_seconds(ub2, dt)
			if contact: w.sfx_at(pos,"build")
			if float(ub2.upg) <= 0.0:
				w.finish_upgrade(ub2)
				add_skill("builder", 0.4)
				_idle(0.2)
			return
		"warm":
			if warmth >= 92.0 or not w.near_fire(pos):
				_idle(0.3)
				return
		"gather", "mine":
			if work_kind=="mine":
				var shaft = w.get_building(claim_b)
				if shaft==null or not shaft.done:
					_end_mine()
					_idle(0.3)
					return
			if contact:
				if work_kind=="mine" or gdata.get("fell",false) or w.obj_at(gdata.cell).t not in ["bush","mush","apple"]:
					w.sfx_at(pos, "chop" if (work_kind == "gather" and _gather_is_wood()) else "mine")
	timer -= dt
	if timer <= 0.0:
		_finish_work()


func _gather_is_wood() -> bool:
	var o = w.obj_at(gdata.cell)
	return o != null and (gdata.get("fell",false) or G.OBJ[o.t].res == "wood")


func _finish_work() -> void:
	match work_kind:
		"repair":
			finish_service()
			_idle(0.2)
		"lane":
			w.province.finish_lane(self)
			_idle(0.2)
		"tame":
			if _can_tame() and pos.distance_to(w.horse_pos) < 24:
				mounted = true
				horse_name=HORSES.pick_random()
				saddle_distance=w.horse_walk
				w.horse_walk=0
				w.horse_rest=0
				w.horse_pos = Vector2.ZERO
				w.msg("Новый конный рыцарь — " + vname + "!")
			_idle(0.2)
		"gather":
			_finish_gather()
		"mine":
			var res: String = str(gdata.res)
			var n: int = 2 + (1 if tools.has("pickaxe") else 0)
			use_tool("pickaxe")
			carry[res] = int(carry.get(res, 0)) + n
			w.fx_text(pos, "+%d %s" % [n, G.RES_NAME[res]], Color(1, 0.95, 0.7))
			add_skill(prof, 0.06)
			_end_mine()
			_idle(0.15)
		"fish":
			var n2: int = 1 + (1 if randf() < 0.25 + sk(prof) * 0.03 else 0)
			carry["fish"] = int(carry.get("fish", 0)) + n2
			w.fx_text(pos, "+%d Рыба" % n2, Color(0.7, 0.9, 1))
			add_skill(prof, 0.06)
			_idle(0.15)
		"drink":
			thirst = 100.0
			_idle(0.2)
		"fire":
			var fb2 = w.get_building(int(gdata.bid))
			if fb2 != null and w.weather not in ["rain","storm"] and w.take_stock("wood", 2):
				fb2.fuel = 100.0
				fb2.ftend = 0
				w.fx_text(pos, "Костёр · −"+w.materials({"wood":2}), Color(1.0, 0.75, 0.35))
				w.sfx_at(pos, "build")
				add_skill(prof, 0.03)
			_idle(0.3)
		"eat":
			_idle(0.2)
		"farm_plant":
			var pb = w.get_building(int(gdata.bid))
			if pb != null and pb.done and pb.type=="farm" and pb.stage==0:
				pb.stage = 1
				pb.grow = 0.0
				pb.hay = false
			add_skill(prof, 0.08)
			_end_farm()
			_idle(0.2)
		"loot":
			var o = w.obj_at(gdata.cell)
			if o != null and int(o.amt) > 0:
				w.loot_obj(o, self)
			add_skill(prof, 0.1)
			if prof=="explorer" and order.is_empty():
				_return_trip()
				return
			_idle(0.2)
		_:
			_idle(0.2)


func _finish_gather() -> void:
	if not _ensure_contact():
		return
	var c: Vector2i = gdata.cell
	var o = w.obj_at(c)
	if gdata.get("fell",false):
		w.remove_obj(c)
		w.sfx_at(pos,"treefall")
		carry.wood=int(carry.get("wood",0))+4
		order={}
		_idle(0.15)
		return
	var info: Dictionary = G.OBJ[o.t]
	var res: String = str(info.res)
	var y: int = int(info.yield)
	if res == "wood" and tools.has("axe"):
		use_tool("axe")
		y += 1
	if (res == "stone" or res == "iron" or res == "coal" or res == "crystal" or res in w.province.MONEY) and tools.has("pickaxe"):
		use_tool("pickaxe")
		y += 1
	if res not in ["berries","apples"] and randf() < sk(prof) * 0.03:
		y += 1
	if res=="berries": o.amt=mini(1,int(o.amt))
	y = mini(y, int(o.amt))
	o.amt = int(o.amt) - y
	if o.t in World.DEPOSITS and int(o.amt)>0 and ceili(o.amt/10.0)!=ceili((o.amt+y)/10.0):
		w._trees_changed(c.y*w.map_w+c.x)
	# Старые миры хранят 6 долей ствола. Разность округлений сохраняет остаток.
	if o.t=="tree": y=floori((int(o.amt)+y)*2.5)-floori(int(o.amt)*2.5)
	elif o.t=="dead": y*=2
	if bool(gdata.get("eat", false)):
		hunger = minf(100.0, hunger + float(G.FOOD_VAL.get(res, 8.0)) * y)
		w.fx_text(pos, "+еда", Color(0.6, 1, 0.5))
	else:
		carry[res] = int(carry.get(res, 0)) + y
		w.fx_text(pos, "+%d %s" % [y, G.RES_NAME[res]], Color(1, 0.95, 0.7))
	add_skill(prof, 0.06)
	if int(o.amt) <= 0:
		w.deplete_obj(o)
	elif prof=="miner" and (o.t=="tree" or (o.t=="dead" and w.request_res=="wood")) and state=="work" and work_kind=="gather":
		_begin_gather()
		return
	_idle(0.15)


func _end_mine() -> void:
	var b = w.get_building(claim_b)
	if b != null:
		b.users = maxi(0, int(b.users) - 1)
	claim_b = 0
	if inside and state!="sleep": _exit_mine(b)


# Шахтёр выходит на свободную проходимую клетку у входа.
func _exit_mine(b) -> void:
	inside = false
	var cells:Array=[]
	if b!=null:
		cells=[w.entrance(b)]+w.access_cells(b)
	cells=cells.filter(func(c): return w.walkable_px(w.center_of(c)) and (w.stronghold==null or w.stronghold.inside(c)))
	for c in cells:
		var free:=true
		for other in w.villagers:
			if other!=self and other.alive and not other.inside and other.pos.distance_squared_to(w.center_of(c))<196.0:
				free=false
				break
		if free:
			pos=w.center_of(c)
			return
	if cells.is_empty():
		if w.walkable_px(pos): return
		cells=w.land_cells_near(pos,4,1)
	if not cells.is_empty(): pos=w.center_of(cells[0])


func _end_farm() -> void:
	var b = w.get_building(claim_b)
	if b != null and int(b.tender) == id:
		b.tender = 0
	claim_b = 0


func stock_notice(items:Dictionary,incoming:=false)->void:
	var label:String=w.materials(items)
	if not label.is_empty():
		w.fx_text(pos+Vector2(0,-16 if incoming else 0),("+" if incoming else "−")+label,Color("99ffad" if incoming else "ffcd80"))


func _do_deliver() -> void:
	var delivered:={}
	var taken:={}
	for res in carry.keys():
		var n: int = int(carry[res])
		if prof!="miner" and res in ["gold","emerald"] and n>0:
			pocket[res]=int(pocket.get(res,0))+1
			n-=1
		var added: int = w.add_stock(str(res), n)
		if added>0: delivered[res]=added
		if prof=="miner": w.delivered_goods(str(res),added)
		if added < n:
			w.warn("Склад переполнен: нужен ещё склад!")
		if prof=="miner" and added<n: carry[res]=n-added
		else: carry.erase(res)
	var wants: Array = WANT_TOOLS.get(prof, [])
	for t in wants:
		if not tools.has(t) and w.take_stock(t, 1):
			tools[t] = true
			taken[t]=1
			bubble("Новый инструмент!")
	stock_notice(delivered,true)
	stock_notice(taken)
	_idle(0.2)


func _do_eat() -> void:
	var eaten:={}
	var ate := 0
	for f in G.FOOD_ORDER:
		while hunger < 88.0 and w.take_stock(f, 1):
			hunger = minf(100.0, hunger + float(G.FOOD_VAL[f]))
			ate += 1
			eaten[f]=int(eaten.get(f,0))+1
		if hunger >= 88.0:
			break
	if ate > 0:
		stock_notice(eaten)
		_begin_work("eat", 2.5, "Ест")
	else:
		_idle(0.5)


func _sleep(dt: float) -> void:
	energy = minf(100.0, energy + dt * (2.4 if inside else 1.3))
	if inside:
		heal(dt * 0.8)
	var night: bool = w.is_night()
	var danger: bool = (not inside) and w.nearest_hostile(pos, 110.0) != null
	if thirst < 12.0 or hunger < 12.0 or energy >= 99.0 or (energy >= 85.0 and not night) or danger:
		inside = false
		state = "idle"
		timer = 0.3
		act = "Проснулся"


# ------------------------------------------------------------------ охота и бой
func _can_hunt(a) -> bool:
	if a!=null and a.kind=="bird" and (prof!="archer" or arrows<=0 or pos.distance_to(a.pos)>G.WARRIOR.archer.reach): return false
	if a!=null and (a.hostile() or a.raider) and (not G.is_fighter(prof) or not w.defense_zone(a.pos)): return false
	if prof=="hunter" and (a==null or not a.livestock() or w.raid_on or not w.short_of_food()): return false
	if a!=null and a.livestock() and prof!="hunter": return false
	if a!=null and (a.kind in ["fish","shark","dolphin"] or (a.kind=="bird" and prof!="archer")): return false
	if a == null or not a.alive or not _in_range(a,a.pos):
		return false
	if hunger < 18.0 or thirst < 18.0 or hp < 50.0:
		return false
	if a.pos.distance_to(pos) <= 24.0 and a.hostile():
		return true
	return (a.raider and G.is_fighter(prof)) or w.time_s >= retry_after


func _lose_prey() -> void:
	retry_after = w.time_s + 16.0
	interrupt()
	steer_mode = false
	path = PackedVector2Array()
	bubble("Упустил добычу… В следующий раз обязательно догоню!", 4.0)
	if hunger < 38.0 and _seek_food():
		return
	if thirst < 35.0 and _seek_water():
		return
	if not _flee(false):
		_idle(0.4)


func _start_hunt(a) -> bool:
	if not _can_hunt(a):
		return false
	chase_left = 50.0 if a.raider else 14.0
	best_distance = INF
	chase_stall = 0.0
	steer_mode = false
	steer_fail = 0.0
	hunt_target = a
	state = "hunt"
	goal = "hunt"
	act = "Защищает поселение" if a.raider else "Охота: " + str(Animal.STATS[a.kind].name)
	hunt_repath = 0.0
	hunt_goal_pos = a.pos
	path = PackedVector2Array()
	path_i = 0
	return true


func _can_step(p: Vector2) -> bool:
	return w.walkable_px(p) and (w.in_deep_px(pos) or not w.in_deep_px(p))


func _steer(dv: Vector2, dt: float) -> bool:
	if dv.length() < 0.01:
		return false
	var before := pos
	var sp := SPEED * 1.65 * (1.38 if mounted else 1.0)
	if w.is_shallow_px(pos):
		sp *= 0.85
	if w.in_deep_px(pos):
		sp *= 0.85
	if not mounted: sp=_pace(sp,dt)
	var np := pos + dv.normalized() * sp * dt
	if _can_step(np):
		pos = np
	elif _can_step(Vector2(np.x, pos.y)):
		pos.x = np.x
	elif _can_step(Vector2(pos.x, np.y)):
		pos.y = np.y
	else:
		return false
	if absf(dv.x) > absf(dv.y):
		dir = 3 if dv.x > 0.0 else 2
	else:
		dir = 0 if dv.y > 0.0 else 1
	_stride(pos - before)
	return true


func _hunt(dt: float) -> void:
	var a = hunt_target
	if a!=null and (a.raider or a.hostile()) and (not G.is_fighter(prof) or not w.defense_zone(a.pos) or not w.defense_zone(pos)):
		interrupt()
		return
	if a == null or not a.alive or (prof=="hunter" and (not a.livestock() or not w.short_of_food() or w.raid_on)) or (prof!="hunter" and a.livestock()):
		hunt_target = null
		_idle(0.3)
		return
	# Добыча покинула территорию поселения: житель прекращает погоню и сообщает об упущенной добыче.
	if not _in_range(a,a.pos) or hunger < 18.0 or thirst < 18.0:
		_lose_prey()
		return
	if hp < 50.0 and a.hostile():
		hunt_target = null
		_idle(0.0)
		return
	var d: Vector2 = a.pos - pos
	var dist := d.length()
	var reach: float = float(G.WARRIOR[prof].reach) if G.is_warrior(prof) else 24.0
	if a.kind=="bird" and (prof!="archer" or arrows<=0 or dist>reach):
		hunt_target=null
		_idle(0.3)
		return
	if prof=="hunter": reach=18.0
	if prof=="archer" and arrows<=0:
		if _can_pay(ARROW_COST) and _go_service():
			hunt_target = null
			return
		reach=24.0
	if dist > reach or (prof!="archer" and a.raider and w.stronghold!=null and w.stronghold.inside(cell()) and not w.stronghold.inside(w.cell_of(a.pos))):
		chase_left -= dt
		chase_stall += dt
		if dist < best_distance - 5.0:
			best_distance = dist
			chase_stall = 0.0
		if chase_left <= 0.0 or chase_stall > (25.0 if a.raider else 3.0) or (prof!="hunter" and not G.is_fighter(prof) and dist > 40.0):
			_lose_prey()
			return
		var previous := pos
		# В соседней клетке идём до дистанции удара, не возвращаемся к её центру.
		if dist > reach and dist <= 48.0 and w.walkable_px(pos + d * 0.5) and _steer(d, minf(dt, (dist - reach + 1.0) / (SPEED * 1.65))):
			if not _in_range(a,pos):
				pos = previous
				_lose_prey()
			return
		hunt_repath -= dt
		if hunt_repath <= 0.0 or (path_i >= path.size() and not steer_mode) or a.pos.distance_to(hunt_goal_pos) > 48.0:
			hunt_repath = (0.8 + (id%5)*0.04) if a.raider else 0.3
			hunt_goal_pos = a.pos
			var p = w.guard_path(pos,w.cell_of(a.pos)) if a.raider else w.path_any(pos, [w.cell_of(a.pos)])
			if p == null:
				# пути нет (заросли, берег): идём к цели напрямую, скользя вдоль препятствий
				steer_mode = true
				path = PackedVector2Array()
				path_i = 0
			else:
				steer_mode = false
				path = p
				path_i = 0
		if steer_mode or path_i >= path.size():
			if _steer(d, dt):
				steer_fail = 0.0
			else:
				steer_fail += dt
				if steer_fail > 4.0:
					steer_fail = 0.0
					hunt_target = null
					steer_mode = false
					_idle(1.0)
					return
		else:
			_move(dt)
		if not _in_range(a,pos) or state != "hunt":
			pos = previous
			_lose_prey()
	else:
		chase_stall = 0.0
		best_distance = INF
		frame += w.real_dt(dt) * 4.0
		if absf(d.x) > absf(d.y):
			dir = 3 if d.x > 0.0 else 2
		else:
			dir = 0 if d.y > 0.0 else 1
		if atk_cd <= 0.0:
			swing=0.28
			aim=pos.direction_to(a.pos)
			atk_cd = 0.9
			var base_dmg := 6.0 if prof == "hunter" else 3.5
			var dmg := base_dmg + (5.0 if tools.has("sword") else 0.0) + (4.0 if tools.has("spear") else (1.5 if tools.has("axe") else 0.0)) + sk(prof) * 0.25
			if G.is_warrior(prof):
				atk_cd = float(G.WARRIOR[prof].cd)
				dmg = float(G.WARRIOR[prof].dmg) + (3 if tools.has("sword") else (2 if tools.has("spear") else 0)) + sk(prof) * 0.4 + (6.0 if mounted else 0.0)
			if prof=="hunter":
				atk_cd=0.85
				dmg=12.0+sk(prof)*0.25
			if prof=="archer" and arrows>0:
				w.fire_arrow(self, a, fighter_damage(dmg))
			elif prof=="archer":
				w.hit_animal(a, fighter_damage(4.0), self)
			else:
				w.hit_animal(a, fighter_damage(33.0 if spartan else dmg), self)
				if not spartan and prof!="hunter":
					use_tool("sword" if tools.has("sword") else ("spear" if tools.has("spear") else "axe"))
			add_skill(prof, 0.03)


# ------------------------------------------------------------------ отрисовка и сохранение
func sprite_cell() -> Vector2i:
	var f := int(frame) % 4
	if state == "work":
		if work_kind == "build" or work_kind == "mend" or work_kind == "upgrade" or work_kind == "gather" or work_kind == "mine" or work_kind=="lane" or work_kind=="repair" or work_kind.begins_with("farm"):
			return Vector2i(f, 3)
		return Vector2i(0, 0)
	if state == "hunt" and atk_cd > 0.45:
		return Vector2i(f, 3)
	var row := 0
	if dir == 1:
		row = 1
	elif dir == 2 or dir == 3:
		row = 2
	if travelling and (state == "walk" or state == "hunt"):
		return Vector2i(f, row)
	return Vector2i(0, row)


func to_dict() -> Dictionary:
	var shift:Dictionary={}
	if inside and state=="work" and work_kind=="mine":
		shift={"bid":claim_b,"res":str(gdata.res),"left":timer,"tot":work_tot}
	return {"asleep_home":inside and state=="sleep","swim":swim,"drown_clock":drown_clock,"horse_name":horse_name,"dry_time":dry_time,"medicine_cd":medicine_cd,"stone_cd":stone_cd,"mine":shift,"spartan":spartan,"id": id, "n": vname, "age": age, "hp": hp, "hu": hunger, "th": thirst, "en": energy, "wa": warmth, "fatigue": fatigue,
		"pr": prof, "locked": job_locked, "job_wait": job_wait, "mounted": mounted,"saddle_distance":saddle_distance,"saddle_rest":saddle_rest, "sk": skills, "x": pos.x, "y": pos.y, "hair": hair, "carry": carry, "tools": tools,"pocket":pocket.duplicate(), "armor": armor, "arrows": arrows, "home": home, "fem": female, "vo": voice, "vp": vpitch}


static func from_dict(d: Dictionary, world) -> Villager:
	var v := Villager.new()
	v.w = world
	v.spartan=d.get("spartan",false)
	v.id = int(d.id)
	v.vname = str(d.n)
	v.age = int(d.age)
	v.hp = float(d.hp)
	v.hunger = float(d.hu)
	v.thirst = float(d.th)
	v.energy = float(d.en)
	v.warmth = float(d.wa)
	v.fatigue = clampf(float(d.get("fatigue", 0)), 0, 100)
	v.prof = str(d.pr)
	v.job_locked = bool(d.get("locked", false))
	v.job_wait = float(d.get("job_wait", 0.0))
	v.saddle_distance=float(d.get("saddle_distance",0))
	v.saddle_rest=float(d.get("saddle_rest",0))
	v.mounted = v.prof == "spearman" and bool(d.get("mounted", false))
	v.skills = d.sk.duplicate()
	if v.prof=="gatherer": v.prof="miner"
	if v.skills.has("gatherer"):
		v.skills.miner=maxf(v.skills.get("miner",0),v.skills.gatherer)
		v.skills.erase("gatherer")
	v.pos = Vector2(float(d.x), float(d.y))
	v.swim=clampf(float(d.get("swim",100)),0,100)
	v.drowning=v.swim==0 and world.in_water_px(v.pos)
	if v.drowning:
		v.drown_clock=clampf(float(d.get("drown_clock",0)),0,1)
		v.act="Тонет"
	v.hair = int(d.hair)
	v.carry = {}
	for k in d.carry:
		v.carry[k] = int(d.carry[k])
	v.tools = d.tools
	v.horse_name=str(d.get("horse_name",HORSES[v.id%HORSES.size()] if v.mounted else ""))
	v.dry_time=clampf(float(d.get("dry_time",0)),0,2)
	v.medicine_cd=clampf(float(d.get("medicine_cd",0)),0,3)
	v.stone_cd=clampf(float(d.get("stone_cd",0)),0,1.5)
	v.pocket=d.get("pocket",{}).duplicate()
	if int(v.pocket.get("medicine",0))>5:
		v.carry.medicine=int(v.carry.get("medicine",0))+int(v.pocket.medicine)-5
		v.pocket.medicine=5
	for item in v.pocket: v.pocket[item]=int(v.pocket[item])
	v.home = int(d.home)
	v.armor = clampf(float(d.get("armor", ARMOR_MAX)), 0.0, ARMOR_MAX)
	v.arrows = clampi(int(d.get("arrows", ARROW_MAX)), 0, ARROW_MAX)
	v.female = bool(d.get("fem", G.NAMES_F.has(v.vname)))
	v.voice = int(d.get("vo", 1))
	v.vpitch = float(d.get("vp", 1.0))
	if d.get("asleep_home",false):
		var house=world.get_building(v.home)
		if house!=null and house.type=="house" and house.done:
			var door:Vector2i=world.entrance(house)
			if world.in_map(door) and world.walkable_px(world.center_of(door)):
				v.pos=world.center_of(door)
				v.inside=true
				v.state="sleep"
				v.goal="sleep_home"
				v.act="Спит дома"
	var shift:Dictionary=d.get("mine",{})
	if not shift.is_empty():
		v.state="work"
		v.work_kind="mine"
		v.goal="mine"
		v.claim_b=int(shift.bid)
		v.gdata={"bid":v.claim_b,"res":str(shift.res)}
		v.timer=float(shift.left)
		v.work_tot=float(shift.tot)
		v.inside=true
		v.act="Работает в шахте"
	return v

var flinch:=0.0
var recoil:=1.0

var swing:=0.0
var aim:=Vector2.RIGHT
