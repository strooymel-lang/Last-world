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
	var beat:=phase
	if G.settings.motion == 0:
		phase = floorf(phase * 4.0) / 4.0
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
	if beat>=0.49 and beat<0.83 and (w.camera==null or w.camera.zoom.x>=0.85):
		var k:=(beat-0.49)/0.34
		var wood:=tool_kind=="axe"
		if k<0.28:
			w.draw_circle(contact,3.6-8*k,Color(chips.lightened(0.52),0.9))
		for i in (3 if G.settings.motion==0 else 5):
			var p:=contact+Vector2(side*(i*6-14)*k,6*k-(6+i%3*3)*4*k*(1-k))
			var d:=Vector2.from_angle(i*2.5+k*5)*(2.5 if wood else 1.1)
			var ink:=Color(chips if i%2==0 else chips.lightened(0.25),1-k*k)
			w.draw_line(p-d,p+d,ink,1.45 if wood else 2.7)
