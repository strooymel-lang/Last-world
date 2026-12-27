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


static func tool_size(kind:String)->float:
	match kind:
		"hammer": return 13.0
		"axe": return 15.0
		_: return 16.0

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
	# Shared grip for the wrist, fingers and tool throughout the swing.
	var lean:float=(s-0.45)*0.29
	# The tool is rigid. Move the wrist towards the contact instead of resizing the handle.
	var length:=tool_size(tool_kind)
	var edge:=Vector2(0.36*side,-0.52) if tool_kind=="axe" else Vector2(0.32*side,-0.55)
	var shoulder:Vector2=v.pos+Vector2(-side,-13.0)
	var aim:=contact-shoulder
	var strike:=contact-aim.normalized()*length*edge.length()
	strike=shoulder+(strike-shoulder).limit_length(7.6)
	var hand:Vector2=(v.pos+Vector2(side*0.6,-17.5)).lerp(strike,s)
	var angle:float=(contact-strike).angle()-edge.angle()-side*1.95*(1-s)
	if face==1: Items.draw(w,tool_kind,hand,angle,length,Color.WHITE,side<0)
	w.resident_rig.draw(w,v,hand,side,lean)
	if face!=1: Items.draw(w,tool_kind,hand,angle,length,Color.WHITE,side<0)
	if phase >= 0.49 and phase < 0.68 and (w.camera == null or w.camera.zoom.x >= 0.85):
		var k := (phase - 0.49) / 0.19
		for i in 4:
			var out := Vector2(-side * (2.0 + i * 1.7), -3.0 - (i % 2) * 3.0) * k * 2.2 + Vector2(0, 9.0 * k * k)
			w.draw_rect(Rect2(hand+(edge*length).rotated(angle) + out, Vector2(1.6, 1.6)), Color(chips, 1.0 - k))
