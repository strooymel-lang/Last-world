extends RefCounted
# Небольшая постановка на игровых спрайтах, без запуска симуляции и чтения сохранения.
const TITLES := ["Стройка у леса", "Ночная стража", "Байки рыбака", "Тропа к руинам"]
const Flight = preload("res://scripts/flight.gd")
const SHOT := 9.0
const DRAGON:=preload("res://assets/lobby_red.webp")
const SEASONS:=preload("res://assets/seasons_film.webp")
var cast:=preload("res://scripts/ultra.gd").new()
var c: Control
var t := 0.0
var shot := 0
var origin := Vector2.ZERO
var scale := 1.0
var font: Font
var bubble := StyleBoxFlat.new()


func _init() -> void:
	bubble.bg_color = Color("151620f5")
	bubble.border_color = Color("d1a359")
	bubble.set_border_width_all(2)
	bubble.set_corner_radius_all(12)


func _sprite(name: String, x: float, y: float, w := 0, h := 0, frame := 0, row := 0, tint := Color.WHITE, flip := false) -> void:
	var tex: Texture2D = G.tex(name)
	if w == 0:
		w = tex.get_width()
		h = tex.get_height()
	c.draw_texture_rect_region(tex, Rect2(round(x - w * 0.5), round(y - h), -w if flip else w, h), Rect2(frame * w, row * h, w, h), tint)


func _person(job: String, x: float, y: float, row: int, moving := true, right := false) -> void:
	c.draw_circle(Vector2(x, y), 5, Color(0, 0, 0, 0.28))
	var frame := int(t * 8) % 4 if moving else 0
	cast.person(c,job.get_slice("_",0),Vector2(x,y+2),1 if row==3 and moving else 0,frame,not right)


func _light(x: float, y: float, radius: float, tint: Color) -> void:
	c.draw_texture_rect(G.tex("glow"), Rect2(x - radius, y - radius, radius * 2, radius * 2), false, tint)


# Keep the road and the actors in one coordinate system even on wide phones.
func _land(s:Vector2,u:float)->void:
	var tile:=SEASONS.get_size()/2
	var src:=Rect2(Vector2(shot%2,shot/2)*tile+Vector2.ONE*4,tile-Vector2.ONE*8)
	var width:=maxf(s.x,s.y*tile.aspect())*(1.015+0.035*u)
	var size:=Vector2(width,width/tile.aspect())
	var road:=0.812 if shot<2 else 0.72
	var anchor:=Vector2(0.71,road)
	var offset:=(s-size)*Vector2(0.7,road)
	origin=offset+size*anchor
	scale=width/675.0
	c.draw_texture_rect_region(SEASONS,Rect2(offset,size),src,Color("aebbe2") if shot==1 else Color.WHITE)
	c.draw_set_transform(origin,0,Vector2.ONE*scale)
	if shot==1:
		_light(70,-132,43+sin(9*t)*4,Color(1,0.59,0.24,0.6))
	for i in 36:
		var f:=fposmod(t*(0.09+i%5*0.017)+i*0.618,1)
		var x:=float(i*137%680)-470+sin(t+i)*12
		var tint:Color=[Color("ffdbde"),Color.WHITE,Color("fff69b"),Color("ff9d39")][shot]
		tint.a=sin(f*PI)*0.82
		c.draw_circle(Vector2(x,60-(1-f)*370),0.9+i%3*0.4,tint)

func _build() -> void:
	var p:=smoothstep(0.4,6.6,t)
	cast.sprite(c,6,Vector2(0,6),Vector2(49,45),false,Color.WHITE,p)
	if t<6.7:
		for i in 4:
			var ph := fmod(t * 1.8 + i * 0.25, 1.0)
			c.draw_circle(Vector2(-35 + ph * 13, 10 - 10 * sin(ph * PI)), 1.2, Color(1,0.75,0.39,1.0-ph))
	_person("builder_0", -26, 10, 3 if p < 1 else 0, p < 1, true)
	_person("builder_1", 26, 10, 3 if p < 1 else 0, p < 1, false)
	var x := lerpf(-135, -6, smoothstep(0.0, 5.7, t))
	_person("miner_1", x, 38, 2, t < 5.7, true)
	if t < 5.7:
		c.draw_texture_rect_region(World.GATHER_ART,Rect2(x-2,21+sin(t*12),17,16),Rect2(400,400,200,200))
	if t > 6.5:
		var age := t - 6.5
		for i in 22:
			var v := Vector2.from_angle(i * TAU / 22) * (42 + i % 3 * 11)
			var at := Vector2(0,-66) + v * age * 0.65 + Vector2.DOWN * 14 * age * age
			c.draw_line(at, at - v * 0.06, Color(1,0.81,0.33,1.0-smoothstep(0.45,1.7,age)),1.5)


func _raid() -> void:
	_person("archer_1", -44, 8, 2, false, true)
	_person("guard_0", -72, 12, 2, false, true)
	_light(-70, -66, 55, Color(1,0.49,0.12,0.5))
	for i in 4:
		var elapsed := t - i * 1.35
		if elapsed < 0.0:
			continue
		var x := 181.0 - minf(3.0, elapsed) * 51 + maxf(0, elapsed - 3.0) * 75
		var y := 1.0 + (i % 3) * 8.0
		_sprite("a_wolf", x, y, 32, 22, int(t*10)%4, 0, Color.WHITE, elapsed < 3.0)
		var u := (elapsed - 2.35) / 0.65
		if u >= 0 and u <= 1:
			var a := Vector2(-70, -69) if i%2 == 0 else Vector2(-39, 7)
			var b := Vector2(28, y-9)
			var tip:=Flight.point(a,b,u*0.43,0.43)
			var prev:=Flight.point(a,b,maxf(0,u*0.43-0.04),0.43)
			c.draw_line(prev,tip,Color("eed39b"),1.4)
		elif elapsed >= 3.0 and elapsed < 3.22:
			c.draw_circle(Vector2(28,y-9), 6.0, Color(1,0.8,0.4,0.6))


func _joke() -> void:
	cast.sprite(c,8,Vector2(0,32),Vector2(30,29+sin(t*9)*1.4))
	_light(0, 25, 70 + sin(t*9)*4, Color(1,0.51,0.18,0.48))
	for i in 2:
		var x := -30 if i == 0 else 30
		var jump := absf(sin(t * 10)) * 4 if t > 6.6 else sin(t*4+i)*0.8
		_person("fisher_1" if i == 0 else "farmer_0", x, 22 - jump, 2, false, i == 0)
	_person("gatherer_2", -130 + t*13, 12, 2, true, true)


func _explore() -> void:
	var x := lerpf(-110, 24, smoothstep(0.1, 6.2, t))
	_person("explorer_2", x, 22, 2, t < 6.2, true)
	_person("hunter_1", x-28, 39, 2, t < 6.2, true)
	_light(x + 6, 8, 40, Color(1,0.68,0.29,0.45))
	_light(52, -12, 25 + 40*smoothstep(5,7,t), Color(0.25,1,0.93,0.55))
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
	_land(s,u)
	_dragon(clock)
	match shot:
		0: _build()
		1: _raid()
		2: _joke()
		3: _explore()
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
	var p:=Vector2(260-810*phase,-176+9*sin(TAU*phase*2))
	var beat:=sin(clock*4.3)
	var shoulder:=p+Vector2(-13,0)
	for far in [true,false]:
		if not far:
			c.draw_texture_rect_region(DRAGON,Rect2(p-Vector2(30,6),Vector2(82,17)),Rect2(0,299,768,170))
		var h:float=18+beat*11+(5 if far else 0)
		var x:float=shoulder.x+(5 if far else 0)
		c.draw_texture_rect_region(DRAGON,Rect2(x,shoulder.y-h,54,h+2),Rect2(0,0,768,285),Color("ad797d") if far else Color.WHITE)
