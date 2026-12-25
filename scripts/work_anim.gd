extends RefCounted
# Работа инструментом: замах, удар, возврат, пауза. Только рисунок —
# ход работы и добыча считаются по прежним таймерам.

const Items := preload("res://scripts/items.gd")


# 0 — замах вверху, 1 — удар; phase 0..1
static func swing(phase: float) -> float:
	if phase < 0.36:
		return 0.55 * (1.0 - smoothstep(0.0, 0.36, phase))
	if phase < 0.50:
		var k := (phase - 0.36) / 0.14
		return k * k
	if phase < 0.76:
		return lerpf(1.0, 0.55, smoothstep(0.50, 0.76, phase))
	return 0.55


static func draw(w, v, contact: Vector2, tool_kind: String, chips: Color) -> void:
	var phase := fposmod(v.frame / 6.0 + float(v.id % 7) * 0.13, 1.0)
	if G.settings.motion == 0:
		phase = floorf(phase * 3.0) / 3.0
	var s := swing(phase)
	var side := -1.0 if contact.x < v.pos.x - 2.0 else 1.0
	if absf(contact.x - v.pos.x) <= 2.0:
		side = -1.0 if v.dir == 2 else 1.0
	var delta: Vector2 = contact - v.pos
	var face := 2 if absf(delta.x) >= absf(delta.y + 8.0) else (1 if delta.y < -8.0 else 0)
	var shoulder: Vector2 = v.pos + Vector2(side * 2.0, -12.0)
	var reach: Vector2 = contact - shoulder
	var hit_angle := reach.angle() + PI / 2.0
	var angle := hit_angle - side * 2.3 * (1.0 - s)
	var hand := shoulder + Vector2(sin(angle), -cos(angle)) * 5.0
	var behind := face == 1
	if behind:
		_arm(w, shoulder, hand)
		Items.draw(w, tool_kind, hand, angle, 14.0)
	_body(w, v, face, side, (s - 0.45) * 0.13 * side)
	if not behind:
		_arm(w, shoulder, hand)
		Items.draw(w, tool_kind, hand, angle, 14.0)
	w.draw_circle(hand, 1.5, Color("e9b684"))
	if phase >= 0.49 and phase < 0.68 and (w.camera == null or w.camera.zoom.x >= 0.85):
		var k := (phase - 0.49) / 0.19
		for i in 4:
			var out := Vector2(-side * (2.0 + i * 1.7), -3.0 - (i % 2) * 3.0) * k * 2.2 + Vector2(0, 9.0 * k * k)
			w.draw_rect(Rect2(contact + out, Vector2(1.6, 1.6)), Color(chips, 1.0 - k))


static func _arm(w, shoulder: Vector2, hand: Vector2) -> void:
	w.draw_line(shoulder, hand, Color("68412e"), 2.8)


# фигура стоит на месте: только лёгкий наклон вокруг ступней, размер не меняется
static func _body(w, v, face: int, side: float, lean: float) -> void:
	w.draw_set_transform(v.pos, lean, Vector2.ONE)
	if G.ultra != null:
		var action := 3 if face == 0 else (4 if face == 1 else 0)
		G.ultra.person(w, v.prof, Vector2(0, 2), action, 0, face == 2 and side < 0, false, w.province.skin(v, true))
	else:
		var tint: Color = G.WARRIOR[v.prof].tint if G.is_warrior(v.prof) else Color.WHITE
		var row := 0 if face == 0 else (24 if face == 1 else 48)
		var width := -16 if face == 2 and side > 0 else 16
		w.draw_texture_rect_region(w.province.skin(v), Rect2(-8, -21, width, 24), Rect2(0, row, 16, 24), tint)
	w.draw_set_transform(Vector2.ZERO)
