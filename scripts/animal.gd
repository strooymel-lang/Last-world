class_name Animal
extends RefCounted
# Дикие животные: олень и кролик убегают, волк и медведь нападают на жителей.

const STATS := {
	"deer": {"name": "Олень", "hp": 30.0, "speed": 40.0, "hostile": false, "meat": 6, "tex": "a_deer", "fw": 32, "fh": 28},
	"rabbit": {"name": "Кролик", "hp": 8.0, "speed": 34.0, "hostile": false, "meat": 2, "tex": "a_rabbit", "fw": 16, "fh": 12},
	"wolf": {"name": "Волк", "hp": 45.0, "speed": 60.0, "hostile": true, "meat": 3, "dmg": 7.0, "cd": 1.0, "aggro": 130.0, "tex": "a_wolf", "fw": 32, "fh": 22},
	"bear": {"name": "Медведь", "hp": 110.0, "speed": 48.0, "hostile": true, "meat": 10, "dmg": 16.0, "cd": 1.5, "aggro": 105.0, "tex": "a_bear", "fw": 40, "fh": 30},
}

var kind := "deer"
var pos := Vector2.ZERO
var hp := 30.0
var maxhp := 30.0
var face := 1
var frame := 0.0
var home := Vector2.ZERO
var target := Vector2.ZERO
var timer := 0.0
var state := "wander"
var atk_cd := 0.0
var alive := true
var moving := false
var w


func setup(k: String, p: Vector2, world) -> void:
	kind = k
	pos = p
	home = p
	target = p
	w = world
	maxhp = float(STATS[k].hp)
	hp = maxhp
	timer = randf_range(0.5, 3.0)


func hostile() -> bool:
	return bool(STATS[kind].hostile)


func tick(dt: float) -> void:
	var st: Dictionary = STATS[kind]
	atk_cd = maxf(0.0, atk_cd - dt)
	moving = false
	var spd: float = float(st.speed)
	if hostile():
		var night_mul: float = 1.5 if w.night_f > 0.5 else 1.0
		var v = w.nearest_villager(pos, float(st.aggro) * night_mul)
		if v != null and hp > maxhp * 0.3:
			state = "chase"
			var d: Vector2 = v.pos - pos
			var dist := d.length()
			if dist > 17.0:
				_step(d / maxf(dist, 0.01), spd * 1.1, dt)
			elif atk_cd <= 0.0:
				atk_cd = float(st.cd)
				w.hurt_villager(v, float(st.dmg), st.name)
			frame += dt * 9.0
			return
		elif v != null:
			var away: Vector2 = pos - v.pos
			_step(away.normalized(), spd, dt)
			frame += dt * 9.0
			return
	else:
		var v2 = w.nearest_villager(pos, 80.0)
		if v2 != null:
			var away2: Vector2 = pos - v2.pos
			_step(away2.normalized(), spd * 1.9, dt)
			frame += dt * 12.0
			state = "flee"
			return
	# блуждание
	timer -= dt
	if timer <= 0.0:
		if randf() < 0.55:
			target = home + Vector2(randf_range(-90, 90), randf_range(-90, 90))
			timer = randf_range(2.0, 5.0)
		else:
			target = pos
			timer = randf_range(1.5, 4.0)
	var dd: Vector2 = target - pos
	if dd.length() > 3.0:
		_step(dd.normalized(), spd * 0.45, dt)
		frame += dt * 5.0
	state = "wander"


func _step(dirv: Vector2, speed: float, dt: float) -> void:
	if dirv.length() < 0.01:
		return
	var np := pos + dirv * speed * dt
	if w.walkable_px(np):
		pos = np
	elif w.walkable_px(Vector2(np.x, pos.y)):
		pos.x = np.x
	elif w.walkable_px(Vector2(pos.x, np.y)):
		pos.y = np.y
	else:
		timer = 0.0
	if absf(dirv.x) > 0.1:
		face = 1 if dirv.x > 0.0 else -1
	moving = true


func hurt(dmg: float, by) -> void:
	hp -= dmg
	if hp <= 0.0:
		alive = false
	elif not hostile():
		timer = 3.0


func to_dict() -> Dictionary:
	return {"k": kind, "x": pos.x, "y": pos.y, "hp": hp, "hx": home.x, "hy": home.y}


static func from_dict(d: Dictionary, world) -> Animal:
	var a := Animal.new()
	a.setup(str(d.k), Vector2(float(d.x), float(d.y)), world)
	a.hp = float(d.hp)
	a.home = Vector2(float(d.hx), float(d.hy))
	return a
