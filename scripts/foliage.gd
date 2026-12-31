class_name Foliage
extends Node2D
# Листопад с лиственных деревьев и снег, осыпающийся с веток. Только картинка: в сохранение не идёт.
# Без узла на каждый лист: общий список с жёстким пределом по режиму графики.

const COLORS := [Color("d99a3a"), Color("c4782c"), Color("b9542b"), Color("d6b24a"), Color("8f6a2e")]

var world: World
var bits: Array = []          # частицы: {snow, pos, ground, t, rest, vx, phase, spin, size, color}
var leaf_sources: Array[Vector2] = []
var snow_sources: Array[Vector2] = []
var scan_t := 0.0
var leaf_due := 0.0
var puff_t := 1.0
var rng := RandomNumberGenerator.new()

static var _leaf: ImageTexture
static var _dot: ImageTexture


static func budget() -> int:
	var q := int(G.settings.quality)
	if q <= 0: return 24
	return 128 if q >= 3 else 64


static func leaf_texture() -> ImageTexture:
	if _leaf == null:
		var img := Image.create(10, 6, false, Image.FORMAT_RGBA8)
		for y in 6:
			for x in 10:
				var u := (x - 4.5) / 4.8
				var v := (y - 2.5) / 2.8
				if u * u + absf(v) * absf(v) < 1.0 - 0.25 * absf(u):
					img.set_pixel(x, y, Color(0.72, 0.72, 0.72) if y == 3 else Color.WHITE)
		_leaf = ImageTexture.create_from_image(img)
	return _leaf


static func dot_texture() -> ImageTexture:
	if _dot == null:
		var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
		for y in 16:
			for x in 16:
				var d := Vector2(x - 7.5, y - 7.5).length() / 7.5
				img.set_pixel(x, y, Color(1, 1, 1, clampf((1.0 - d) * 2.2, 0.0, 1.0)))
		_dot = ImageTexture.create_from_image(img)
	return _dot


func scan() -> void:
	leaf_sources.clear()
	snow_sources.clear()
	var cam := world.camera
	var half := get_viewport_rect().size / cam.zoom * 0.5 + Vector2(64, 96)
	var cp := cam.get_screen_center_position()
	var a := Vector2i(((cp - half) / World.T).floor()).clamp(Vector2i.ZERO, Vector2i(world.map_w - 1, world.map_h - 1))
	var b := Vector2i(((cp + half) / World.T).floor()).clamp(Vector2i.ZERO, Vector2i(world.map_w - 1, world.map_h - 1))
	var autumn := world.season() == 2
	var snowy := world.snow_cover > 0.35
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			var i := y * world.map_w + x
			var o = world.objs[i]
			if o == null or o.t != "tree" or not world.revealed[i]:
				continue
			var feet := Vector2(x * World.T + World.T * 0.5, y * World.T + 30)
			if autumn and World.deciduous(int(o.v)): leaf_sources.append(feet)
			if snowy: snow_sources.append(feet)


func tick(delta: float) -> void:
	if world == null or world.camera == null:
		return
	var dt := 0.0 if world.frozen else minf(delta, 0.1) * minf(world.speed, 2.0)
	if dt <= 0.0:
		return
	var autumn := world.season() == 2
	var snowy := world.snow_cover > 0.35
	scan_t -= delta
	if scan_t <= 0.0:
		scan_t = 0.6
		if autumn or snowy:
			scan()
		else:
			leaf_sources.clear()
			snow_sources.clear()
	var had := not bits.is_empty()
	var cap := budget()
	var wind := 26.0 if world.weather == "storm" else (14.0 if world.weather == "rain" else 7.0)
	if autumn and not leaf_sources.is_empty():
		leaf_due = minf(leaf_due + dt * cap / 5.0 * minf(1.0, leaf_sources.size() / 10.0), 4.0)
		while leaf_due >= 1.0 and bits.size() < cap:
			leaf_due -= 1.0
			_add_leaf(leaf_sources[rng.randi() % leaf_sources.size()], wind)
	if snowy and not snow_sources.is_empty():
		puff_t -= dt
		if puff_t <= 0.0:
			puff_t = rng.randf_range(0.8, 2.6)
			var tree := snow_sources[rng.randi() % snow_sources.size()]
			var branch := tree + Vector2(rng.randf_range(-13, 13), rng.randf_range(-52, -26))
			for k in mini(rng.randi_range(5, 10), cap - bits.size()):
				bits.append({"snow": true, "pos": branch + Vector2(rng.randf_range(-5, 5), rng.randf_range(-3, 3)),
					"ground": tree.y + rng.randf_range(-3, 3), "t": 0.0, "rest": 0.3, "vx": rng.randf_range(-6, 6) + wind * 0.3,
					"phase": rng.randf() * TAU, "spin": 0.0, "size": rng.randf_range(1.6, 3.8), "color": Color("edf5ff")})
	var i := bits.size() - 1
	while i >= 0:
		var p: Dictionary = bits[i]
		var pos: Vector2 = p.pos
		if pos.y < float(p.ground):
			p.t += dt
			var t: float = p.t
			if p.snow:
				pos += Vector2(p.vx, 22.0 + 46.0 * t) * dt
			else:
				pos += Vector2(float(p.vx) + sin(t * 2.6 + float(p.phase)) * 17.0, 17.0 + sin(t * 4.1 + float(p.phase)) * 6.0) * dt
			p.pos = pos
		else:
			p.rest -= dt
		if float(p.rest) <= 0.0:
			bits[i] = bits[bits.size() - 1]
			bits.pop_back()
		i -= 1
	if had or not bits.is_empty():
		queue_redraw()


func _add_leaf(tree: Vector2, wind: float) -> void:
	bits.append({"snow": false, "pos": tree + Vector2(rng.randf_range(-16, 16), rng.randf_range(-54, -24)),
		"ground": tree.y + rng.randf_range(-5, 7), "t": 0.0, "rest": 1.4, "vx": rng.randf_range(-4, 4) + wind,
		"phase": rng.randf() * TAU, "spin": rng.randf_range(-2.8, 2.8), "size": rng.randf_range(0.5, 0.8),
		"color": COLORS[rng.randi() % COLORS.size()]})


func _draw() -> void:
	var leaf := leaf_texture()
	var dot := dot_texture()
	for p in bits:
		var color: Color = p.color
		color.a = clampf(float(p.rest) * 1.6, 0.0, 1.0) * minf(1.0, float(p.t) * 4.0 + 0.2)
		var size: float = p.size
		if p.snow:
			draw_texture_rect(dot, Rect2((p.pos as Vector2) - Vector2(size, size), Vector2(size, size) * 2.0), false, color)
		else:
			var fall := minf(float(p.t), 8.0)
			var turn: float = float(p.phase) + float(p.spin) * fall
			# лист переворачивается в воздухе: ширина то сжимается, то раскрывается
			draw_set_transform(p.pos, turn, Vector2(size, size * (0.45 + 0.55 * absf(cos(turn * 1.7)))))
			draw_texture(leaf, Vector2(-5, -3), color)
			draw_set_transform(Vector2.ZERO)


static func release() -> void:
	_leaf = null
	_dot = null
