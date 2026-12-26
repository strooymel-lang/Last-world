class_name Ambient
extends Node
# Окружающие звуки: дождь, ветер, листва, вода, сверчки, костры, птицы, вой.

const LOOPS := ["rain", "storm", "wind", "leaves", "water", "cricket", "fire"]

var world: World
var loops := {}
var vols := {}
var animal_t:=5.0
var bird_t := 3.0
var owl_t := 25.0
var howl_t := 70.0
var water_k := 0.0
var water_t := 0.0
var fire_k := 0.0
var fire_t := 0.0


func _ready() -> void:
	for n in LOOPS:
		var st = load("res://assets/s_%s.wav" % n)
		var p := AudioStreamPlayer.new()
		p.volume_db = -80.0
		add_child(p)
		if st is AudioStreamWAV:
			st.loop_mode = AudioStreamWAV.LOOP_FORWARD
			st.loop_begin = 0
			st.loop_end = int(st.data.size() / 2)
			p.stream = st
			p.play()
		loops[n] = p
		vols[n] = 0.0


func _water_near() -> float:
	var c: Vector2i = world.cell_of(world.camera.get_screen_center_position())
	var best := 99.0
	for dy in range(-12, 13, 2):
		for dx in range(-12, 13, 2):
			var x: int = c.x + dx
			var y: int = c.y + dy
			if x < 0 or y < 0 or x >= world.W or y >= world.H:
				continue
			var t: int = world.tiles[y * world.W + x]
			if t == G.T_SHALLOW or t == G.T_DEEP:
				best = minf(best, sqrt(float(dx * dx + dy * dy)))
	return clampf(1.0 - best / 12.0, 0.0, 1.0)


func _fire_near() -> float:
	var cp: Vector2 = world.camera.get_screen_center_position()
	var nearest_sq := 520.0 * 520.0
	for b in world.buildings.values():
		if b.type == "campfire" and bool(b.done) and world.campfire_lit(b):
			var pos := Vector2((int(b.x) + 0.5) * 32.0, (int(b.y) + 0.5) * 32.0)
			nearest_sq = minf(nearest_sq, cp.distance_squared_to(pos))
	return clampf(1.0 - sqrt(nearest_sq) / 520.0, 0.0, 1.0)


func _process(delta: float) -> void:
	if world == null or world.camera == null:
		return
	var lvl: float = float(G.settings.amb)
	var wth: String = world.weather
	var night: float = world.night_f
	var wet: bool = wth == "rain" or wth == "storm"
	var tg := {"rain": 0.0, "storm": 0.0, "wind": 0.25, "leaves": 0.0, "water": 0.0, "cricket": 0.0, "fire": 0.0}
	if wth == "rain":
		tg["rain"] = 0.8
		tg["wind"] = 0.35
	elif wth == "storm":
		tg["storm"] = 1.0
		tg["wind"] = 0.7
	elif wth == "snow":
		tg["wind"] = 0.5
	tg["leaves"] = (1.0 - night) * 0.5
	if not wet:
		tg["cricket"] = night * 0.8
	water_t -= delta
	if water_t <= 0.0:
		water_t = 1.0
		water_k = _water_near()
	tg["water"] = water_k * 0.7
	# Костры ищем 5 раз в секунду, а не каждый кадр.
	fire_t -= delta
	if fire_t <= 0.0:
		fire_t = 0.2
		fire_k = _fire_near()
	tg["fire"] = fire_k
	for n in LOOPS:
		var cur: float = move_toward(float(vols[n]), float(tg[n]), delta * 0.5)
		vols[n] = cur
		var p: AudioStreamPlayer = loops[n]
		if cur * lvl < 0.003:
			p.volume_db = -80.0
		else:
			p.volume_db = linear_to_db(cur * lvl)
	# птицы днём, сова и волки ночью
	animal_t-=delta
	if animal_t<=0 and world.camera!=null:
		animal_t=randf_range(6.0,12.0)
		var center:=world.camera.get_screen_center_position()
		var local:=world.animals_near(center,460)
		var closest:=460.0*460.0
		var voice:=""
		for creature in local:
			if not creature.alive or creature.kind not in ["fish","shark","dolphin","hen","rooster","goat","bird","sheep","ram"]: continue
			var distance:=center.distance_squared_to(creature.pos)
			if distance<closest:
				closest=distance
				voice=creature.kind
		if voice!="":
			var volume:=0.55*(1.0-sqrt(closest)/460.0)
			if voice=="bird": voice="bird4"
			if voice=="ram": voice="sheep"
			var pitch:=1.0
			# у козы и петуха своих слышимых записей нет: берём овцу пониже и птицу повыше
			if voice=="goat":
				voice="sheep"
				pitch=0.84
			elif voice=="rooster":
				voice="bird4"
				pitch=1.12
			G.sfx(voice,volume,pitch,true)
	bird_t -= delta
	if bird_t <= 0.0:
		bird_t = randf_range(5.0, 14.0)
		if night < 0.3 and not wet and wth != "snow":
			G.sfx("bird%d" % randi_range(1, 4), randf_range(0.35, 0.7), randf_range(0.85, 1.25), true)
	owl_t -= delta
	if owl_t <= 0.0:
		owl_t = randf_range(25.0, 60.0)
		if night > 0.7 and not wet:
			G.sfx("owl", 0.5, randf_range(0.9, 1.1), true)
	howl_t -= delta
	if howl_t <= 0.0:
		howl_t = randf_range(50.0, 120.0)
		if night > 0.7:
			G.sfx("howl", 0.4, randf_range(0.9, 1.05), true)
