class_name Animal
extends RefCounted
# Дикие животные и экосистема. Хищники охотятся на добычу, мирные звери убегают
# (но устают), опасные звери нападают редко, с отдыхом и с учётом численности стаи.

const STATS := {
	"hen":{"name":"Курица","hp":6.0,"speed":25.0,"dmg":0.0,"aggr":"Мирная","meat":1,"hostile":false,"fw":14,"fh":14,"snd":"bird4","prey":[]},
	"rooster":{"name":"Петух","hp":9.0,"speed":28.0,"dmg":0.0,"aggr":"Мирный","meat":1,"hostile":false,"fw":16,"fh":16,"snd":"bird4","prey":[]},
	"goat":{"name":"Козёл","hp":25.0,"speed":32.0,"dmg":0.0,"aggr":"Мирный","meat":4,"hostile":false,"fw":24,"fh":24,"snd":"yelp","prey":[]},
	"bird":{"name":"Ястреб","hp":8.0,"speed":44.0,"dmg":0.0,"aggr":"Добыча лучника","meat":2,"hostile":false,"fw":28,"fh":30,"cd":1.7,"snd":"hit","prey":[]},
	"fish":{"name":"Форель","hp":6.0,"speed":28.0,"dmg":0.0,"aggr":"Речная рыба","meat":0,"hostile":false,"fw":21,"fh":30,"cd":1.7,"snd":"hit","prey":[]},
	"dolphin":{"name":"Дельфин","hp":65.0,"speed":52.0,"dmg":0.0,"aggr":"Мирный","meat":0,"hostile":false,"fw":43,"fh":30,"cd":1.7,"snd":"hit","prey":[]},
	"shark":{"name":"Акула","hp":90.0,"speed":58.0,"dmg":14.0,"aggr":"Опасна для пловцов без воздуха","meat":0,"hostile":false,"fw":56,"fh":30,"cd":1.7,"snd":"hit","prey":[]},
	"bandit":{"name":"Разбойник","hp":158.0,"speed":45.0,"dmg":8.0,"aggr":"Грабит склады","meat":0,"hostile":true,"fw":24,"fh":30,"cd":1.7,"snd":"hit","prey":[]},
	"dwarf": {"name": "Гном с дубинкой", "hp": 75.0, "speed": 34.0, "hostile": true, "man": true, "meat": 0, "tex": "a_dwarf", "fw": 26, "fh": 30,
		"dmg": 16.0, "cd": 1.9, "aggro": 120.0, "aggr": "Разбивает броню дубинкой", "snd": "hit", "prey": []},
	"elf": {"name": "Эльф-лучник", "hp": 42.0, "speed": 44.0, "hostile": true, "man": true, "meat": 0, "tex": "a_elf", "fw": 26, "fh": 30,
		"dmg": 10.0, "cd": 2.6, "aggro": 200.0, "aggr": "Стреляет из лука издалека", "snd": "hit", "prey": []},
	"deer": {"name": "Олень", "hp": 30.0, "speed": 40.0, "hostile": false, "meat": 6, "tex": "a_deer", "fw": 32, "fh": 28,
		"dmg": 0.0, "aggr": "Пугливый", "snd": "yelp", "hurt_snd": "yelp", "death_snd": "yelp", "hurt_pitch": 0.82, "death_pitch": 0.72, "prey": []},
	"rabbit": {"name": "Заяц", "hp": 8.0, "speed": 34.0, "hostile": false, "meat": 2, "tex": "a_rabbit", "fw": 16, "fh": 12,
		"dmg": 0.0, "aggr": "Пугливый", "snd": "yelp", "hurt_snd": "yelp", "death_snd": "yelp", "hurt_pitch": 1.42, "death_pitch": 1.28, "prey": []},
	"fox": {"name": "Лиса", "hp": 16.0, "speed": 50.0, "hostile": false, "meat": 2, "tex": "a_fox", "fw": 28, "fh": 16,
		"dmg": 5.0, "cd": 1.2, "aggr": "Осторожная, охотится на зайцев", "snd": "yelp", "hurt_snd": "yelp", "death_snd": "yelp", "hurt_pitch": 1.12, "death_pitch": 0.96, "prey": ["rabbit"]},
	"sheep": {"name": "Овца", "hp": 22.0, "speed": 26.0, "hostile": false, "meat": 5, "tex": "a_sheep", "fw": 24, "fh": 20,
		"dmg": 0.0, "aggr": "Мирная", "snd": "sheep", "hurt_snd": "sheep", "death_snd": "sheep", "hurt_pitch": 1, "death_pitch": 0.88, "prey": [], "tame": true},
	"ram": {"name": "Баран", "hp": 40.0, "speed": 30.0, "hostile": false, "meat": 6, "tex": "a_ram", "fw": 28, "fh": 22,
		"dmg": 6.0, "cd": 1.8, "aggr": "Бодается, если напасть", "snd": "sheep", "hurt_snd": "sheep", "death_snd": "sheep", "hurt_pitch": 0.78, "death_pitch": 0.72, "prey": [], "retal": true, "tame": true},
	"boar": {"name": "Кабан", "hp": 65.0, "speed": 44.0, "hostile": false, "meat": 7, "tex": "a_boar", "fw": 32, "fh": 22,
		"dmg": 9.0, "cd": 1.6, "aggr": "Опасен, если напасть", "snd": "grunt", "hurt_snd": "grunt", "death_snd": "grunt", "hurt_pitch": 0.92, "death_pitch": 0.78, "prey": [], "retal": true},
	"wolf": {"name": "Волк", "hp": 45.0, "speed": 46.0, "hostile": true, "meat": 3, "tex": "a_wolf", "fw": 32, "fh": 22,
		"dmg": 5.0, "cd": 1.6, "aggro": 95.0, "aggr": "Хищник, стайный", "snd": "growl", "hurt_snd": "growl", "death_snd": "", "hurt_pitch": 0.88, "death_pitch": 0.92, "prey": ["deer", "rabbit", "sheep"], "limit": 16.0},
	"polar": {"name":"Белый медведь","hp":220.0,"speed":43.0,"hostile":true,"meat":14,"tex":"a_polar","fw":40,"fh":30,
		"dmg":19.0,"cd":1.65,"aggro":320.0,"aggr":"Зимний хищник, атакует людей","snd":"growl","hurt_snd":"growl","death_snd":"growl","hurt_pitch":0.56,"death_pitch":0.52,"prey":[],"limit":95.0},
	"bear": {"name": "Медведь", "hp": 110.0, "speed": 38.0, "hostile": true, "meat": 10, "tex": "a_bear", "fw": 40, "fh": 30,
		"dmg": 12.0, "cd": 1.9, "aggro": 80.0, "aggr": "Хищник, одиночка", "snd": "growl", "hurt_snd": "growl", "death_snd": "growl", "hurt_pitch": 0.68, "death_pitch": 0.62, "prey": ["ram", "sheep", "deer"], "limit": 30.0},
}

var kind := "deer"
var lod_dt:=0.0
var lod_span:=0.0
var lod_start:=Vector2.ZERO
var turn_distance:=0.0
var march_delay:=0.0
var clear_t:=0.0   # пока больше нуля, людей поблизости нет и искать незачем
var pen:=0          # id загона; отрицательный - пока ведут к нему
var leader:=0       # id жителя, который ведёт
var focus:=0
var focus_t:=0.0
var render_prev:=Vector2.ZERO
var pos := Vector2.ZERO
var gait_velocity := Vector2.ZERO
var velocity := Vector2.ZERO
var loss:=preload("res://scripts/hp_loss.gd").new()
var hp := 30.0
var maxhp := 30.0
var perch:=0.0
var flight_sector:=-1
var flight_goal:=Vector2.ZERO
var flight_left:=0.0
var face := 1
var frame := 0.0
var home := Vector2.ZERO
var target := Vector2.ZERO
var timer := 0.0
var state := "wander"
var atk_cd := 0.0
var alive := true
var moving := false
var step_requested := false
var attack_pose := 0.0
const BEAST_MULT := 2.0
const ACCEL := 95.0
const BRAKE := 150.0
const WALK_FRAMES := 8
var w
var stam_rate:=0.0
var stam := 100.0
var rest_t := 0.0
var angry_t := 0.0
var dealt := 0.0
var scan_t := 0.0
var foe = null
var prey_ref = null
var threat_t := 0.0
var threat = null
var panic_t := 0.0
var panic_source = null
var robbery:Dictionary={}
var commander:=false
var enemy := ""
var raider := false
var rhome := Vector2.ZERO
var rpath := PackedVector2Array()
var rpath_i := 0
var rpath_t := 0.0
var route_revision:=-1
var route_step:=-1
var swim := 100.0
var spath := PackedVector2Array()
var spath_i := 0
var spath_t := 0.0
var swim_stuck := 0.0


func setup(k: String, p: Vector2, world) -> void:
	kind = k
	pos = p
	home = p
	target = p
	w = world
	maxhp = float(STATS[k].hp)
	hp = maxhp
	timer = randf_range(0.5, 3.0)
	scan_t = randf_range(0.0, 2.0)


func livestock() -> bool:
	return kind in ["sheep","ram","goat","hen","rooster"] and not hostile() and enemy==""

func hostile() -> bool:
	return raider or bool(STATS[kind].hostile)


func state_text() -> String:
	if kind=="bandit": return "Уходит с добычей" if robbery.get("leave",false) else "Налёт"
	if kind=="bird": return "Парит"
	if kind in ["fish","dolphin","shark"]: return "Плывёт"
	match state:
		"chase":
			return "Нападает (волна)" if raider else "Нападает"
		"stalk":
			return "Выслеживает добычу"
		"flee":
			return "Убегает"
		"rest":
			return "Отдыхает"
		"tired":
			return "Выбился из сил"
		_:
			return "Бродит"


func _pack() -> int:
	var n := 0
	for a in w.animals_near(pos, 130.0):
		if a.alive and a.kind == kind and a.pos.distance_to(pos) < 130.0:
			n += 1
	return n


func tick(dt: float) -> void:
	if not alive:
		return
	# X3 still accelerates the economy, but creatures move at most 1.5x normal speed.
	var motion_dt := dt / maxf(1.0, w.speed / 1.5)
	step_requested = false
	attack_pose = maxf(0.0, attack_pose - motion_dt)
	if enemy!="" and w.stronghold!=null:
		w.stronghold.enemy_tick(self,motion_dt)
	elif kind in w.province.EXTRA:
		w.province.behave(self,motion_dt)
		return
	else:
		_tick_ai(motion_dt)
	if not step_requested and alive:
		_move_towards(Vector2.ZERO, motion_dt)
	moving = gait_velocity.length() > 1.0


var winter_path:=PackedVector2Array()
var winter_step:=0

func _polar_tick(st:Dictionary,spd:float,dt:float)->void:
	if rest_t>0 or w.raid_on:
		state="rest"
		return
	var victim=w.nearest_villager(pos,st.aggro)
	var gate=w.get_building(int(w.stronghold.data.gate)) if w.stronghold!=null else null
	var outside:bool=w.stronghold!=null and not w.stronghold.inside(w.cell_of(pos))
	if victim!=null and pos.distance_to(victim.pos)<19:
		_fight(victim,st,spd,dt)
		return
	var destination:Vector2=w.settlement_center() if victim==null else victim.pos
	if outside:
		destination=w.center_of(w.stronghold.gate()+Vector2i.DOWN) if gate!=null else w.center_of(w.stronghold.gate()+Vector2i.UP)
		if gate!=null and pos.distance_to(destination)<13:
			state="chase"
			if atk_cd<=0:
				attack_pose=0.18
				atk_cd=2.2
				w.stronghold.strike(gate,16.0)
				w.sfx_at(pos,"growl")
			return
	if scan_t<=0:
		scan_t=0.65
		var route=w.path_any(pos,[w.cell_of(destination)])
		winter_path=route if route!=null else PackedVector2Array()
		winter_step=0
	while winter_step<winter_path.size() and pos.distance_to(winter_path[winter_step])<6:
		winter_step+=1
	var next:=winter_path[winter_step] if winter_step<winter_path.size() else destination
	state="chase"
	if pos.distance_to(next)>2: _step(pos.direction_to(next),spd,dt)

# Скот в загоне и на поводу: не убегает и не выходит за ограду.
func _herd_tick(dt: float) -> bool:
	panic_t = 0.0
	panic_source = null
	if pen < 0:
		var guide = null
		for v in w.villagers:
			if v.id == leader and v.alive and v.goal == "herd_bring":
				guide = v
				break
		if guide == null:
			pen = 0
			leader = 0
			home = pos
			return false
		if pos.distance_to(guide.pos) > 20.0:
			if kind=="sheep":
				_step(pos.direction_to(guide.pos),62.0,dt)
			else: _glide(guide.pos, 62.0, dt)
		return true
	var b = w.get_building(pen)
	if b == null or not b.done:
		pen = 0
		home = pos
		return false
	var room := Rect2(b.x * w.T + 14, b.y * w.T + 34, b.sx * w.T - 28, b.sy * w.T - 46)
	if not room.has_point(pos):
		pos = pos.clamp(room.position, room.end - Vector2.ONE)
	timer -= dt
	if timer <= 0.0:
		timer = randf_range(2.0, 6.0)
		var clearance:=-1.0
		var pen_mates:=[]
		for other in w.animals:
			if other!=self and other.pen==pen and other.alive: pen_mates.append(other.pos)
		for j in 7:
			var candidate:=room.position+Vector2(randf()*room.size.x,randf()*room.size.y)
			var nearest:=INF
			for pt in pen_mates:
				var gap:Vector2=(pt-candidate)*Vector2(0.7,1.3)
				nearest=minf(nearest,gap.length_squared())
			if nearest>clearance:
				clearance=nearest
				target=candidate
			if nearest>360: break
	if pos.distance_to(target) > 3.0 and room.has_point(target):
		_glide(target, minf(14.0,pos.distance_to(target)*2.5), dt)
	else:
		state = "idle"
	return true

func _glide(to: Vector2, speed: float, dt: float) -> void:
	var next := pos.move_toward(to, speed * dt)
	if absf(next.x - pos.x) > 0.01: face = 1 if next.x > pos.x else -1
	pos = next
	moving = true
	step_requested = true
	gait_velocity = (to - pos).normalized() * speed
	frame = fmod(frame + dt * speed * WALK_FRAMES / (18.0 if kind=="goat" else 21.0),float(WALK_FRAMES))
	state = "wander"


# Большинству зверей рядом никого нет: не перебираем всех жителей на каждом шаге.
func _villager_within(r: float) -> Variant:
	if clear_t > 0.0:
		return null
	var v = w.nearest_villager(pos, maxf(r, 240.0))
	if v == null:
		clear_t = randf_range(0.35, 0.55)
		return null
	return v if pos.distance_to(v.pos) * (0.45 if v.spartan else 1.0) < r else null


func _tick_ai(dt: float) -> void:
	var st: Dictionary = STATS[kind]
	atk_cd = maxf(0.0, atk_cd - dt)
	rest_t = maxf(0.0, rest_t - dt)
	angry_t = maxf(0.0, angry_t - dt)
	scan_t -= dt
	threat_t -= dt
	clear_t -= dt
	moving = false
	var spd: float = float(st.speed)
	stam = minf(100.0, stam + dt * (3.0 if state == "flee" else 12.0))
	if pen != 0 and _herd_tick(dt):
		return
	if _swim_tick(spd, dt):
		return
	if kind=="sheep" and not w.in_water_px(pos) and not pasture_clear(pos):
		# A legacy save or the first step out of water can leave the feet on the bank.
		var inland:Vector2=w.center_of(w.cell_of(pos))
		_step(pos.direction_to(inland),spd*0.55,dt)
		target=inland
		timer=0.5
		state="wander"
		return
	# После первого контакта зверь коротко остаётся на месте в боевой фазе,
	# затем мирные виды могут отступить. Это не даёт мгновенно убегать при сближении.
	if panic_t > 0.0:
		panic_t = maxf(0.0, panic_t - dt)
		state = "chase"
		attack_pose = minf(0.18, panic_t)
		if panic_t > 0.0:
			return
	if raider:
		_raid_ai(st, spd, dt)
		return
	if kind=="polar":
		_polar_tick(st,spd,dt)
		return
	if kind=="wolf" and rest_t<=0 and hp>maxhp*0.35:
		var close=_villager_within(62.0)
		if close!=null and _fight(close,st,spd,dt):
			return
	# --- опасные хищники против жителей (редко и с отдыхом)
	if hostile() and rest_t <= 0.0 and hp > maxhp * 0.35 and w.can_wild_attack(self):
		var night_mul: float = 1.25 if w.night_f > 0.5 else 1.0
		var v = _villager_within(float(st.aggro) * night_mul)
		if v != null:
			var crowd: int = w.count_villagers_near(v.pos, 70.0)
			if kind == "bear" or _pack() >= crowd or v.hp < 50.0:
				if _fight(v, st, spd, dt):
					return
			else:
				var away0: Vector2 = pos - v.pos
				if away0.length() < 85.0:
					_step(away0.normalized(), spd * 0.7, dt)
				state = "stalk"
				return
	elif hostile() and hp <= maxhp * 0.35:
		var vv = _villager_within(110.0)
		if vv != null:
			var run_k := 0.8 if stam > 0.0 else 0.45
			stam = maxf(-20.0, stam - dt * 14.0)
			_step((pos - vv.pos).normalized(), spd * run_k, dt)
			state = "flee"
			return
	# --- звери, которые дают сдачи
	if bool(st.get("retal", false)) and angry_t > 0.0 and foe != null and foe.alive and rest_t <= 0.0:
		if _fight(foe, st, spd, dt):
			return
	# --- мирные звери убегают от жителей и хищников
	if not hostile():
		var flee_r := 80.0
		if bool(st.get("tame", false)):
			flee_r = 40.0
		var source = null
		if panic_source != null and is_instance_valid(panic_source) and panic_source.alive:
			source = panic_source
		var v2 = _villager_within(flee_r)
		if v2 != null and not (bool(st.get("retal", false)) and angry_t > 0.0):
			source = v2
		if source == null and threat_t <= 0.0:
			threat_t = 0.6
			threat = _find_threat(70.0)
		if source == null and threat != null and threat.alive and threat.pos.distance_to(pos) < 75.0:
			source = threat
		if source != null:
			var tp: Vector2 = source.pos
			if panic_source != source:
				panic_source = source
				panic_t = 0.8
				state = "chase"
				attack_pose = minf(0.18, panic_t)
				return
			var away: Vector2 = pos - tp
			var run := 1.22 if stam > 0.0 else 0.55
			stam = maxf(-20.0, stam - dt * 22.0)
			_step(away.normalized(), spd * run, dt)
			state = "flee" if stam > 0.0 else "tired"
			return
	# --- хищник охотится на подходящую добычу
	var prey: Array = st.prey
	if not prey.is_empty() and rest_t <= 0.0:
		if (prey_ref == null or not prey_ref.alive or prey_ref.pos.distance_to(home) >= 260.0) and scan_t <= 0.0:
			scan_t = randf_range(1.5, 2.5)
			prey_ref = _find_prey(prey, 150.0)
		if prey_ref != null and prey_ref.alive and prey_ref.pos.distance_to(home) < 260.0:
			var dd0: Vector2 = prey_ref.pos - pos
			var dist0 := dd0.length()
			if dist0 > 13.0:
				_step(dd0 / maxf(dist0, 0.01), spd * 1.1, dt)
				state = "stalk"
				return
			elif atk_cd <= 0.0:
				atk_cd = float(st.get("cd", 1.5))
				prey_ref.hurt(float(st.dmg), null)
				w.sfx_at(pos, "hit")
				if not prey_ref.alive:
					w.fx_text(prey_ref.pos, "добыча", Color(1, 0.6, 0.5))
					prey_ref = null
					rest_t = 45.0
				return
			state = "stalk"
			return
	# --- блуждание, отдых
	if rest_t > 0.0 and state != "wander":
		state = "rest"
	timer -= dt
	if timer <= 0.0:
		if randf() < 0.55:
			target = home + Vector2(randf_range(-90, 90), randf_range(-90, 90))
			if kind=="sheep":
				if not pasture_route(target):
					target=pos
					for j in 6:
						var candidate:=pos+Vector2.from_angle(randf()*TAU)*randf_range(24,72)
						if candidate.distance_to(home)<125 and pasture_route(candidate):
							target=candidate
							break
			elif w.in_water_px(target):
				target = pos
			timer = randf_range(2.0, 5.0)
		else:
			target = pos
			timer = randf_range(1.5, 4.0)
	var dd: Vector2 = target - pos
	if dd.length() > 3.0:
		_step(dd.normalized(), minf(spd * 0.45, dd.length() * 2.0), dt)
		state = "wander"
	else:
		state = "rest"


func _swim_tick(spd: float, dt: float) -> bool:
	# шкала дыхания: глубина съедает её, на суше она восстанавливается. Устав, зверь плывёт к берегу.
	var deep: bool = w.in_deep_px(pos)
	if w.in_water_px(pos):
		swim = maxf(0.0, swim - 20.0 * dt)
	else:
		swim = minf(100.0, swim + 40.0 * dt)
	if swim <= 0.0 and deep:
		loss.note(w.time_s,hp,5.0*dt)
		hp -= 5.0 * dt
		if hp <= 0.0:
			alive = false
			return true
	if w.in_water_px(pos) and (livestock() or swim < 35.0):
		if _swim_to_shore(spd, dt):
			state = "flee"
			return true
	else:
		swim_stuck = 0.0
		spath = PackedVector2Array()
		spath_t=0.0
	return false


func _swim_to_shore(spd: float, dt: float) -> bool:
	# путь до берега по A* (обходит постройки и камни); если пути нет, плывём напрямую.
	# Если два секунды не двигаемся, отдаём управление обычному ИИ, чтобы зверь не завис.
	spath_t -= dt
	if spath_t <= 0.0 or (not spath.is_empty() and spath_i >= spath.size()):
		spath_t = 1.5
		spath = PackedVector2Array()
		spath_i = 0
		var p = w.path_any(pos, w.land_cells_near(pos, 10, 8))
		if p != null and p.size() > 0:
			spath = p
		else:
			spath_t=0.4
	var dirv := Vector2.ZERO
	if spath_i < spath.size():
		var tg: Vector2 = spath[spath_i]
		if tg.distance_to(pos) < 6.0:
			spath_i += 1
		else:
			dirv = (tg - pos).normalized()
	if dirv == Vector2.ZERO:
		var land = w.nearest_land_px(pos)
		if land == null:
			return false
		dirv = (land - pos).normalized()
		if swim_stuck > 0.5:
			# напрямую не пройти: пробуем боком
			dirv = dirv.rotated(PI * 0.5 * (1.0 if int(swim_stuck * 2.0) % 2 == 0 else -1.0))
	var moved := _step(dirv, spd * 0.9, dt)
	if moved:
		swim_stuck = 0.0
	else:
		swim_stuck += dt
	return swim_stuck < 2.0


func _raid_walk(dest: Vector2, speed: float, dt: float) -> void:
	rpath_t -= dt
	# Keep an exact, progressing route to a fixed destination. Retry stalled
	# units and invalidate on changes to gates, buildings and obstacles.
	if rpath_t<=0 and enemy!="" and rpath_i>route_step and rpath_i<rpath.size() and route_revision==w.terrain_revision and w.cell_of(rpath[rpath.size()-1])==w.cell_of(dest):
		route_step=rpath_i
		rpath_t=2.5
	if rpath_t <= 0.0 or (rpath_i >= rpath.size() and not rpath.is_empty() and pos.distance_to(dest)>32):
		rpath_t = 1.2 if enemy=="" else 2.5
		route_step=0
		route_revision=w.terrain_revision
		# A diagonal neighbour can still be outside melee range.
		var target_cell: Vector2i = w.cell_of(dest)
		var p = w.path_any(pos, [target_cell])
		if p == null:
			var nearby: Array = w.target_cells(target_cell)
			nearby.erase(w.cell_of(pos))
			p = w.path_any(pos, nearby)
		if p != null and p.size() > 0:
			rpath = p
			rpath_i = 0
		else:
			rpath = PackedVector2Array()
			rpath_i = 0
	_follow_raid_path(dest,speed,dt)


func _follow_raid_path(dest:Vector2,speed:float,dt:float)->void:
	if rpath_i < rpath.size():
		var tg: Vector2 = rpath[rpath_i]
		var dd: Vector2 = tg - pos
		if dd.length_squared() < 36.0:
			rpath_i += 1
		else:
			_step(dd, speed, dt)
	else:
		_step(dest - pos, speed, dt)


func _raid_ai(st: Dictionary, spd: float, dt: float) -> void:
	if not w.alarm_gates.is_empty() and w.nearest_villager(pos,34)==null:
		var door=null
		var best:=INF
		for b in w.alarm_gates:
			var distance:float=pos.distance_squared_to(w.center_of(Vector2i(b.x,b.y)))
			if distance<best:
				best=distance
				door=b
		if door!=null:
			var point:Vector2=w.center_of(Vector2i(door.x,door.y))
			if pos.distance_to(point)<=44:
				if atk_cd<=0:
					atk_cd=st.cd
					attack_pose=0.18
					w.province.strike(door,st.dmg*(1.0 if st.get("man", false) else BEAST_MULT))
				return
			if pos.distance_to(w.settlement_center())>point.distance_to(w.settlement_center()):
				_raid_walk(point,spd,dt)
				return
	focus_t -= dt
	var v = w.victim(self, 150.0)
	if v == null:
		v = w.victim(self, 99999.0)
	if v == null:
		state = "stalk"
		_raid_walk(w.settlement_center(), spd, dt)
		return
	var dist: float = pos.distance_to(v.pos)
	if kind == "elf" and dist <= 190.0 and dist > 40.0:
		state = "chase"
		face = 1 if v.pos.x > pos.x else -1
		if atk_cd <= 0.0:
			atk_cd = float(st.cd)
			attack_pose = 0.18
			w.enemy_arrow(self, v, float(st.dmg))
		return
	if dist > 34.0:
		state = "chase"
		_raid_walk(v.pos, spd * 1.1, dt)
		return
	_fight(v, st, spd, dt)


func _fight(v, st: Dictionary, spd: float, dt: float) -> bool:
	state = "chase"
	var d: Vector2 = v.pos - pos
	var dist := d.length()
	if dist > 17.0:
		_step(d / maxf(dist, 0.01), minf(spd * 0.9, (dist - 12.0) * 3.0), dt)
	elif atk_cd <= 0.0 and (raider or w.wild_attack_cd <= 0.0):
		atk_cd = float(st.cd) * (1.0 if kind=="polar" else (1.2 if raider else 1.7))
		attack_pose = 0.18
		var dm := float(st.dmg) * (1.0 if st.get("man", false) else BEAST_MULT)
		if commander and hp<=maxhp*0.5: atk_cd*=0.68
		w.hurt_villager(v, dm, "Крейгард" if commander else st.name, self)
		w.sfx_at(pos, str(st.snd))
		dealt += dm
		if dealt >= float(st.get("limit", 20.0)) * BEAST_MULT and not raider:
			dealt = 0.0
			rest_t = 12.0 if kind=="polar" else 110.0
			foe = null
			angry_t = 0.0
			target = home + Vector2(randf_range(-120, 120), randf_range(-120, 120))
			timer = 4.0
	return true


func _find_prey(kinds: Array, r: float) -> Variant:
	var best = null
	var bd := r
	for a in w.animals_near(pos, r):
		if a != self and a.alive and a.pen <= 0 and kinds.has(a.kind):
			var d: float = a.pos.distance_to(pos)
			if d < bd:
				bd = d
				best = a
	return best


func _find_threat(r: float) -> Variant:
	var best = null
	var bd := r
	for a in w.animals_near(pos, r):
		if a != self and a.alive:
			var pr: Array = STATS[a.kind].prey
			if pr.has(kind):
				var d: float = a.pos.distance_to(pos)
				if d < bd:
					bd = d
					best = a
	return best


func _step(dirv: Vector2, speed: float, dt: float) -> bool:
	step_requested = true
	var tile:int=w.motion_tile(pos)
	if tile==G.T_DEEP:
		speed *= 0.55
	elif tile==G.T_SHALLOW:
		speed *= 0.8
	speed *= lerpf(1.0, 0.8, float(w.snow_cover))
	return _move_towards(dirv.normalized() * speed, dt)


func pasture_clear(p:Vector2)->bool:
	for offset in [Vector2(-13,-12),Vector2(13,-12),Vector2(-13,6),Vector2(13,6)]:
		var c:=Vector2i(((p+Vector2(offset))/32).floor())
		if not w.in_map(c) or w.tiles[c.y*w.map_w+c.x]<=G.T_SHALLOW: return false
	return true

func pasture_route(to:Vector2)->bool:
	var n:=maxi(1,ceili(pos.distance_to(to)/7))
	for j in range(1,n+1):
		var p:=pos.lerp(to,float(j)/n)
		if not pasture_clear(p) or not w.walkable_px(p): return false
	return true

func _can_step(p: Vector2) -> bool:
	if kind=="sheep" and not pasture_clear(p) and pasture_clear(pos): return false
	return w.animal_step_allowed(pos,p,livestock())


func _move_towards(desired: Vector2, dt: float) -> bool:
	var before := pos
	var remaining := dt
	while remaining > 0.00001:
		var h := minf(remaining, 0.04)
		remaining -= h
		gait_velocity = gait_velocity.move_toward(desired, (BRAKE if desired.length_squared() < gait_velocity.length_squared() else ACCEL) * h)
		if gait_velocity==Vector2.ZERO and desired==Vector2.ZERO:
			# Still validate a stationary animal when a building covers it.
			if not _can_step(pos):
				target=home
				timer=0.0
			break
		var np := pos + gait_velocity * h
		if _can_step(np):
			pos = np
		elif _can_step(Vector2(np.x, pos.y)):
			pos.x = np.x
			gait_velocity.y = 0.0
		elif _can_step(Vector2(pos.x, np.y)):
			pos.y = np.y
			gait_velocity.x = 0.0
		else:
			gait_velocity = Vector2.ZERO
			target = home
			timer = 0.0
			break
	var travel := pos - before
	if absf(travel.x)>absf(travel.y)*0.35 and travel.x*face<0:
		turn_distance+=absf(travel.x)
		if turn_distance>=1.4:
			face=-face
			turn_distance=0
	else:
		turn_distance=0
	# A gait cycle covers a fixed distance. Idle/blocked animals never "walk" in place.
	var stride := 24.0 if kind=="bandit" else maxf(7.0, float(STATS[kind].fw) * 0.48)
	if enemy=="rider": stride=42.0
	elif enemy=="giant": stride=31.0
	elif enemy!="" or kind in ["bandit","elf","dwarf"]: stride=24.0
	elif kind=="goat": stride=19
	elif kind in ["rooster","hen"]: stride=12
	frame = fmod(frame + travel.length() * WALK_FRAMES / stride, float(WALK_FRAMES))
	moving = travel.length_squared() > 0.00001
	return moving


# Звери и жители ссылаются друг на друга, а это RefCounted: взаимная пара
# не освободится никогда. Ушедший из мира обязан отпустить свои ссылки.
func unlink() -> void:
	foe = null
	prey_ref = null
	threat = null
	panic_source = null


func hurt(dmg: float, by) -> void:
	if w!=null: loss.note(w.time_s,hp,dmg)
	hp -= dmg
	if hp <= 0.0:
		alive = false
		return
	var st: Dictionary = STATS[kind]
	if by != null and bool(st.get("retal", false)):
		foe = by
		angry_t = 10.0
	elif not hostile():
		panic_source = by
		panic_t = 0.8
		timer = 3.0


func to_dict() -> Dictionary:
	return {"commander":commander,"march_delay":march_delay,"robbery":robbery.duplicate(true),"enemy":enemy,"maxhp":maxhp,"atk":atk_cd,"k": kind, "x": pos.x, "y": pos.y, "hp": hp, "hx": home.x, "hy": home.y, "rd": raider, "rx": rhome.x, "ry": rhome.y, "rest": rest_t, "dealt": dealt, "pen": maxi(0, pen)}


static func from_dict(d: Dictionary, world) -> Animal:
	var a := Animal.new()
	a.setup(str(d.k), Vector2(float(d.x), float(d.y)), world)
	a.hp = float(d.hp)
	a.robbery=d.get("robbery",{}).duplicate(true)
	a.enemy=str(d.get("enemy",""))
	a.march_delay=float(d.get("march_delay",0))
	a.maxhp=float(d.get("maxhp",a.maxhp))
	if a.kind=="bandit" and a.maxhp==58: a.maxhp=158
	a.atk_cd=float(d.get("atk",0))
	a.pen=int(d.get("pen",0))
	a.home = Vector2(float(d.hx), float(d.hy))
	a.raider = bool(d.get("rd", false))
	a.commander=a.raider and bool(d.get("commander",false)) and a.kind=="dwarf"
	a.rest_t = maxf(0.0, float(d.get("rest", 0.0)))
	a.dealt = maxf(0.0, float(d.get("dealt", 0.0)))
	a.rhome = Vector2(float(d.get("rx", d.hx)), float(d.get("ry", d.hy)))
	return a

var flinch:=0.0
var recoil:=1.0
