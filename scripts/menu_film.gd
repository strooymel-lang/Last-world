extends RefCounted
# Небольшая постановка на игровых спрайтах, без запуска симуляции и чтения сохранения.
const TITLES := ["Стройка у леса", "Ночная стража", "Байки рыбака", "Тропа к руинам"]
const Flight = preload("res://scripts/flight.gd")
const SHOT := 9.0
var c: Control
var t := 0.0
var shot := 0
var origin := Vector2.ZERO
var scale := 1.0
var font: Font
var tiers:=preload("res://scripts/facades.gd").new()
var nature:=preload("res://scripts/frontier.gd").new()
var bubble := StyleBoxFlat.new()


func _init() -> void:
	bubble.bg_color = Color("151620f5")
	bubble.border_color = Color("d1a359")
	bubble.set_border_width_all(2)
	bubble.set_corner_radius_all(12)


func _sprite(name: String, x: float, y: float, w := 0, h := 0, frame := 0, row := 0, tint := Color.WHITE, flip := false) -> void:
	if name.begins_with("b_") and G.painted(name.get_slice("_",1)):
		var kind:=name.get_slice("_",1)
		var image:=tiers.tex(kind,2 if name.ends_with("_2") else 1)
		var dims:=image.get_size()*0.5
		c.draw_texture_rect(image,Rect2(Vector2(x-dims.x*0.5,y-dims.y),dims),false,tint)
		return
	if G.ultra!=null and name in ["o_pine","o_oak"]:
		var tree:=nature.plant(frame+(3 if name=="o_oak" else 0),false)
		c.draw_texture(tree,Vector2(x-32,y-80),tint)
		return
	if G.classic_rich() and name.begins_with("b_"):
		var kind := name.get_slice("_",1)
		if G.Ultra.ART.has(kind):
			var index: int = 1 if name=="b_house_2" else G.Ultra.ART[kind]
			var dim := G.tex(name).get_size()
			if kind=="house":
				dim.y = 50
			elif kind=="campfire":
				dim = Vector2(32,39)
			G.ultra.sprite(c,index,Vector2(x,y),dim,flip,tint)
			return
	var tex: Texture2D = G.tex(name)
	if w == 0:
		w = tex.get_width()
		h = tex.get_height()
	c.draw_texture_rect_region(tex, Rect2(round(x - w * 0.5), round(y - h), -w if flip else w, h), Rect2(frame * w, row * h, w, h), tint)


func _person(job: String, x: float, y: float, row: int, moving := true, right := false) -> void:
	c.draw_circle(Vector2(x, y), 5, Color(0, 0, 0, 0.28))
	var frame := int(t * 8) % 4 if moving else 0
	if G.ultra != null:
		var role := job.get_slice("_",0)
		if shot==1 and job=="guard_1":
			role = "archer"
		var action := 1 if row==3 else (0 if row==2 else 3)
		G.ultra.person(c,role,Vector2(x,y+2),2 if role=="archer" else action,int(t*6)%4 if role=="archer" else frame,not right)
		return
	_sprite("ch_" + job, x, y + 1, 16, 24, frame, row, Color.WHITE, right)


func _light(x: float, y: float, radius: float, tint: Color) -> void:
	c.draw_texture_rect(G.tex("glow"), Rect2(x - radius, y - radius, radius * 2, radius * 2), false, tint)


func _land() -> void:
	var tone: Color = [Color("ffdfa9"), Color("606ba0"), Color("d29878"), Color("82b5aa")][shot]
	var grass := nature.meadow(false) if G.ultra!=null else G.tex("t_grass")
	var dirt := G.tex("t_dirt")
	for j in range(-5, 5):
		for i in range(-15, 10):
			if origin.x + (i+1)*32*scale < 0 or origin.x + i*32*scale > c.size.x:
				continue
			var path := absf(j - sin(i * 0.55)) < 0.9
			c.draw_texture_rect_region(dirt if path else grass, Rect2(i * 32, j * 32, 32, 32), Rect2(posmod(i * 13 + j * 3, 4) * 32, 0, 32, 32), tone)
	for i in range(-13, 9):
		var px := i * 33
		_sprite("o_pine", px, -54 + 11 * sin(i * 1.8), 40, 64, posmod(i, 3), 0, tone)
		if i % 3 == 0:
			_sprite("o_oak", px + 15, -38, 48, 64, posmod(i + 1, 3), 0, tone)
	for i in range(-7, 6):
		_sprite("d_flowers", i * 36, 50 + 14 * sin(i), 16, 16, posmod(i, 4), 0, tone)


func _build() -> void:
	_sprite("b_house", -122, -9)
	_sprite("b_tower", 120, -14)
	_sprite("b_farm", -100, 85)
	var p := smoothstep(0.4, 6.6, t)
	var h := 72.0 * p
	if G.painted("storage"):
		tiers.paint(c,"storage",1,Vector2(0,8),false,false,p)
	else:
		c.draw_texture_rect_region(G.tex("b_storage"), Rect2(-48, 8 - h, 96, h), Rect2(0, 72 - h, 96, h))
	if t < 6.7:
		c.draw_texture_rect(G.tex("b_scaffold"), Rect2(-50, -52, 100, 60), false, Color(1,1,1,1.0 - smoothstep(6.2,6.7,t)))
		for i in 4:
			var ph := fmod(t * 1.8 + i * 0.25, 1.0)
			c.draw_circle(Vector2(-35 + ph * 13, 10 - 10 * sin(ph * PI)), 1.2, Color(1,0.75,0.39,1.0-ph))
	_person("builder_0", -39, 20, 3 if p < 1 else 0, p < 1)
	_person("builder_1", 37, 18, 3 if p < 1 else 0, p < 1)
	var x := lerpf(-135, -6, smoothstep(0.0, 5.7, t))
	_person("miner_1", x, 38, 2, t < 5.7, true)
	if t < 5.7:
		c.draw_rect(Rect2(x - 12, 22, 24, 5), Color("bc8349"))
	if t > 6.5:
		var age := t - 6.5
		for i in 22:
			var v := Vector2.from_angle(i * TAU / 22) * (42 + i % 3 * 11)
			var at := Vector2(0,-66) + v * age * 0.65 + Vector2.DOWN * 14 * age * age
			c.draw_line(at, at - v * 0.06, Color(1,0.81,0.33,1.0-smoothstep(0.45,1.7,age)),1.5)


func _raid() -> void:
	_sprite("b_house_2", -129, -12, 0, 0, 0, 0, Color("b1a2bc"))
	_sprite("b_tower_2", -75, 0)
	for i in range(-6, 0):
		_sprite("b_wall_m10", i * 32 - 5, 55)
	_person("guard_1", -44, 22, 2, false, true)
	_person("guard_0", -72, 12, 2, false, true)
	_light(-70, -66, 55, Color(1,0.49,0.12,0.5))
	for i in 4:
		var elapsed := t - i * 1.35
		if elapsed < 0.0:
			continue
		var x := 181.0 - minf(3.0, elapsed) * 51 + maxf(0, elapsed - 3.0) * 75
		var y := 10.0 + (i % 3) * 17.0
		_sprite("a_wolf", x, y, 32, 22, int(t*10)%4, 0, Color.WHITE, elapsed < 3.0)
		var u := (elapsed - 2.35) / 0.65
		if u >= 0 and u <= 1:
			var a := Vector2(-70, -69) if i%2 == 0 else Vector2(-39, 7)
			var b := Vector2(28, y-9)
			Flight.draw(c,a,b,u*0.43,0.43)
		elif elapsed >= 3.0 and elapsed < 3.22:
			c.draw_circle(Vector2(28,y-9), 6.0, Color(1,0.8,0.4,0.6))


func _joke() -> void:
	_sprite("b_house_2", -89, -17)
	_sprite("b_well", 85, -22)
	_sprite("b_storage", 145, 25)
	_sprite("b_campfire", 0, 39, 32, 32, int(t*8)%3)
	_light(0, 25, 70 + sin(t*9)*4, Color(1,0.51,0.18,0.48))
	for i in 2:
		var x := -30 if i == 0 else 30
		var jump := absf(sin(t * 10)) * 4 if t > 6.6 else sin(t*4+i)*0.8
		_person("fisher_1" if i == 0 else "farmer_0", x, 22 - jump, 2, false, i == 0)
	_person("gatherer_2", -130 + t*13, 72, 2, true, true)


func _explore() -> void:
	_sprite("o_ruin", 75, -6, 64, 56, 0)
	_sprite("o_cave", 126, 26)
	_sprite("o_crystal", 52, 18, 32, 32, 1)
	var x := lerpf(-110, 24, smoothstep(0.1, 6.2, t))
	_person("explorer_2", x, 22, 2, t < 6.2, true)
	_person("hunter_1", x-28, 39, 2, t < 6.2, true)
	_light(x + 6, 8, 40, Color(1,0.68,0.29,0.45))
	_light(52, 3, 25 + 40*smoothstep(5,7,t), Color(0.25,1,0.93,0.55))
	for i in 13:
		var phase := fmod(t * 0.45 + i * 0.31, 1.0)
		c.draw_circle(Vector2(52+sin(i*13.0+t)*16, 4-phase*46), 0.85, Color(0.6,1,1,sin(phase*PI)))


func paint(canvas: Control, clock: float) -> void:
	c = canvas
	font = ThemeDB.fallback_font
	shot = int(clock / SHOT) % 4
	t = fmod(clock, SHOT)
	var s := c.size
	var u := t / SHOT
	scale = maxf(s.y / 222, s.x / 550) * (1.0 + 0.09 * u)
	origin = Vector2(s.x * 0.715, s.y * 0.54) + Vector2((0.5-u) * (160 if shot == 3 else 60), 9*sin(u*PI))
	c.draw_set_transform(origin,0,Vector2.ONE*scale)
	_land()
	_dragon(clock)
	match shot:
		0: _build()
		1: _raid()
		2: _joke()
		3: _explore()
	for i in range(-12, 8):
		if i < -2 or i > 2:
			_sprite("o_pine", i*32 + (0.5-u)*16, 128+sin(i)*16,40,64,posmod(i,3),0,Color("535668"))
	c.draw_set_transform(Vector2.ZERO)
	if shot == 2 and t > 0.5 and t < 8.5:
		var n := int((t-0.5)/2.0)
		var line: String = ["Рыбина была вот такая!", "А вчера была поменьше.", "Так она же растёт!", "Даже после ужина?"][n]
		var tip := origin + Vector2(-30 if n%2==0 else 30,-9)*scale
		var w := font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x + 38
		var off := 6.0 * (1.0-smoothstep(0.0,0.23,fmod(t-0.5,2.0)))
		c.draw_style_box(bubble, Rect2(tip.x-w*0.5,tip.y-72+off,w,50))
		c.draw_colored_polygon(PackedVector2Array([tip+Vector2(-9,-24),tip+Vector2(9,-24),tip]),bubble.bg_color)
		c.draw_string(font,tip+Vector2(-w*0.5,-39+off),line,HORIZONTAL_ALIGNMENT_CENTER,w,22,Color("fff4d5"))
	var dark := Color("0b0e17f9")
	var clear := Color("0b0e1700")
	c.draw_polygon(PackedVector2Array([Vector2.ZERO,Vector2(s.x*0.6,0),Vector2(s.x*0.6,s.y),Vector2(0,s.y)]),PackedColorArray([dark,clear,clear,dark]))
	c.draw_polygon(PackedVector2Array([Vector2(0,s.y*0.71),Vector2(s.x,s.y*0.71),s,Vector2(0,s.y)]),PackedColorArray([clear,clear,dark,dark]))
	c.draw_rect(Rect2(Vector2.ZERO,s), Color(0.03,0.04,0.07,1.0-smoothstep(0.0,0.55,minf(t,SHOT-t))))
	var start := s.x - 300
	c.draw_string(font,Vector2(start,s.y-51),TITLES[shot],HORIZONTAL_ALIGNMENT_RIGHT,250,19,Color("ffe2a6"))
	for i in 4:
		var p := Vector2(start+50+i*52,s.y-30)
		c.draw_line(p,p+Vector2(44,0),Color("6c5b46"),3)
		if i == shot:
			c.draw_line(p,p+Vector2(44*u,0),Color("ffcc76"),3)
	c = null

# Pure menu scenery, no gameplay nodes or timers.
func _dragon(clock:float)->void:
	var phase:=fposmod(clock,18.0)/18.0
	var p:=Vector2(240-500*phase,-66+9*sin(TAU*phase*2))
	var wing:=sin(clock*4.3)
	var dark:=Color("302739")
	var back:=Color("584155")
	var tail:=p+Vector2(10,0)
	for j in 9:
		var tip:=p+Vector2(13+j*3,2+sin(j*0.55+clock*2)*j*0.7)
		c.draw_line(tail,tip,dark,4-j*0.4,true)
		tail=tip
	for sign_x in [1,-1]:
		var a:=p+Vector2(-2,0)
		var elbow:=p+Vector2(4+sign_x*5,-9-10*wing)
		var top:=p+Vector2(27+sign_x*6,-11-22*wing)
		var shade:=back if sign_x==1 else dark
		c.draw_colored_polygon(PackedVector2Array([a,elbow,top]),shade)
		for k in 3:
			var point:=p+Vector2(17-4*k,1+k*2-wing*6)
			c.draw_colored_polygon(PackedVector2Array([elbow,top,point]),shade)
			c.draw_line(elbow,point,shade.lightened(0.12),0.65,true)
			top=point
	c.draw_colored_polygon(PackedVector2Array([p+Vector2(-24,-3),p+Vector2(-17,-7),p+Vector2(-13,-11),p+Vector2(-14,-5),p+Vector2(1,-4),p+Vector2(15,0),p+Vector2(3,5),p+Vector2(-7,3),p+Vector2(-15,-2),p+Vector2(-24,0)]),dark)
	c.draw_circle(p+Vector2(-19,-4),0.9,Color("ffc870"))
