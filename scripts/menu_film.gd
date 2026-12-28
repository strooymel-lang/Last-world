extends RefCounted
# Небольшая постановка на игровых спрайтах, без запуска симуляции и чтения сохранения.
const TITLES := ["Стройка у леса", "Ночная стража", "Байки рыбака", "Тропа к руинам", "Легенда у костра", "Ответ руин"]
const Flight = preload("res://scripts/flight.gd")
const SHOT := 9.0
const DRAGON:=preload("res://assets/wyvern.webp")
const LEGENDS:=preload("res://assets/legends.webp")
const FIRST_SHOT:=2.35
const INTERVAL:=1.35
const BOW_TIP:=Vector2(-31,-4)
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
	var backdrop:Texture2D=SEASONS
	if shot>=4:
		backdrop=LEGENDS
		tile=LEGENDS.get_size()*Vector2(0.59,0.5)
		src=Rect2(Vector2(LEGENDS.get_width()*0.31,(shot-4)*tile.y+4),tile-Vector2(0,8))
	var width:=maxf(s.x,s.y*tile.aspect())*(1.015+0.035*u)
	var size:=Vector2(width,width/tile.aspect())
	var road:=0.812 if shot<2 else 0.72
	if shot>=4: road=0.81
	var anchor:=Vector2(0.71,road)
	var offset:=(s-size)*Vector2(0.7,road)
	if shot==0: offset.y=0.0
	origin=offset+size*anchor
	scale=width/675.0
	c.draw_texture_rect_region(backdrop,Rect2(offset,size),src,Color("aebbe2") if shot==1 else Color.WHITE)
	c.draw_set_transform(origin,0,Vector2.ONE*scale)
	if shot==1:
		_light(70,-132,43+sin(9*t)*4,Color(1,0.59,0.24,0.6))
	for i in 36:
		var f:=fposmod(t*(0.09+i%5*0.017)+i*0.618,1)
		var x:=float(i*137%680)-470+sin(t+i)*12
		var tint:Color=[Color("ffdbde"),Color.WHITE,Color("fff69b"),Color("ff9d39"),Color("ffc960"),Color("78daff")][shot]
		tint.a=sin(f*PI)*0.82
		c.draw_circle(Vector2(x,60-(f if shot>=4 else 1-f)*370),0.9+i%3*0.4,tint)

func _build() -> void:
	# Timber frame, path and dock measured in the same coordinates as _land.
	var site:=Vector2(-16,-146)
	var arrival:=smoothstep(0.3,3.7,t)
	var carrier:=Vector2(-43,-68).lerp(Vector2(20,-153),arrival)+Vector2(-10*sin(PI*arrival),0)
	var progress:=smoothstep(1.1,7.3,t)
	if progress>0:
		var roof:=preload("res://assets/hamlet.webp")
		var fraction:=ceilf(progress*24)/24
		c.draw_texture_rect_region(roof,Rect2(site.x-68,site.y-132*fraction,136,132*fraction),Rect2(0,192*(1-fraction),192,192*fraction))
	for j in 2:
		var feet:=Vector2(-35,-142) if j==0 else carrier
		var walking:=j==1 and arrival<1
		var working:=not walking and progress<1
		var cycle:=fposmod(t*1.55+j*0.47,1)
		var frame:=int(cycle*4) if working else (int(t*8)%4 if walking and t>0.3 else 0)
		c.draw_circle(feet,5,Color(0,0,0,0.3))
		cast.person(c,"builder",feet,2 if walking else (1 if working else 0),frame,j==1)
		if working and cycle>0.51:
			var f:=(cycle-0.51)/0.49
			for i in 4:
				var chip:=feet+Vector2((12 if j==0 else -12)+(i-1.5)*7*f,-11-9*sin(f*PI)+i*3*f)
				c.draw_circle(chip,1.4,Color(1,0.77,0.38,1-f))
	if progress==1:
		_light(-16,-185,34,Color(1,0.72,0.25,smoothstep(7.3,8.1,t)*0.6))


func _raid() -> void:
	# Wind-up, release and flight all share one clock and the bow's position.
	var release:=FIRST_SHOT+INTERVAL*clampi(ceili((t-FIRST_SHOT-0.42)/INTERVAL),0,3)
	var age:=t-release
	c.draw_circle(Vector2(-44,8),5,Color(0,0,0,0.28))
	if age>=-0.86 and age<0.42:
		var phase:=clampi(int((age+0.86)*5),0,3) if age<0 else 2
		cast.person(c,"archer",Vector2(-44,10),1 if age<0 else 2,phase,false)
	else:
		cast.person(c,"archer",Vector2(-44,10),1,0,false)
	_person("guard_0", -72, 12, 2, false, true)
	_light(-70, -66, 55, Color(1,0.49,0.12,0.5))
	for i in 4:
		var elapsed := t - i * INTERVAL
		if elapsed < 0.0:
			continue
		var x := 181.0 - minf(3.0, elapsed) * 51 + maxf(0, elapsed - 3.0) * 75
		var y := 1.0 + (i % 3) * 8.0
		_sprite("a_wolf", x, y, 32, 22, int(t*10)%4, 0, Color.WHITE, elapsed < 3.0)
		var u:=(elapsed-FIRST_SHOT)/(3.0-FIRST_SHOT)
		if u>=0 and u<=1:
			Flight.draw(c,BOW_TIP,Vector2(28,y-9),u*0.27,0.27)
		elif elapsed >= 3.0 and elapsed < 3.22:
			c.draw_circle(Vector2(28,y-9), 6.0, Color(1,0.8,0.4,0.6))


func _joke() -> void:
	var cast_out:=smoothstep(0.65,1.42,t)
	var pull:=smoothstep(6.3,7.4,t)
	var reach:=cast_out-pull
	_person("farmer",47,-12,0,false,true)
	_person("fisher",83,-8,0,false,true)
	var grip:=Vector2(90,-20)
	var tip:=grip+Vector2.from_angle(lerpf(-1.86,-0.34,reach)+0.05*sin(4*t))*36
	var bob:=tip.lerp(Vector2(143,26+sin(5*t)*1.5),reach)+Vector2(0,(1-reach)*19-sin(PI*reach)*19)
	c.draw_line(grip,tip,Color("522e19"),2.6)
	c.draw_line(grip,tip,Color("ffc16e"),1)
	c.draw_line(tip,bob,Color("faf7df"),0.8)
	c.draw_circle(bob,2,Color("ea3725"))
	if reach==1:
		var k:=fposmod(t-1.42,1.18)/1.18
		c.draw_set_transform(origin+scale*bob,0,Vector2(scale,scale*0.32))
		c.draw_arc(Vector2.ZERO,3+15*k,0,TAU,20,Color(0.7,1,1,1-k),1.6)
		c.draw_set_transform(origin,0,Vector2.ONE*scale)
	if pull>0:
		var fish:=bob+Vector2(0,5)
		c.draw_line(fish,fish+Vector2(3*sin(24*t),8),Color("324963"),5)
		c.draw_line(fish,fish+Vector2(3*sin(24*t),8),Color("9fe4ee"),3)
		for i in 5:
			c.draw_circle(Vector2(143+(i-2)*8*pull,26-20*sin(PI*pull)+i*pull),1.5,Color(0.7,1,1,1-pull))


func _explore() -> void:
	var k:=smoothstep(0.1,6.2,t)
	var x:=lerpf(-100,11,k)
	var y:=-80*smoothstep(0.29,1,k)
	_person("explorer_2",x,y,2,t<6.2,true)
	_person("hunter_1",x-20,y+16,2,t<6.2,true)
	_light(x+6,y-10,37,Color(1,0.68,0.29,0.45))
	_light(38,-125,25+40*smoothstep(5,7,t),Color(0.25,1,0.93,0.55))
	for i in 13:
		var phase := fmod(t * 0.45 + i * 0.31, 1.0)
		c.draw_circle(Vector2(38+sin(i*13.0+t)*16,-111-phase*46), 0.85, Color(0.6,1,1,sin(phase*PI)))


func _legend()->void:
	var ember:=Vector2(4,-12)
	cast.sprite(c,8,ember,Vector2(29,27+sin(t*11)*2))
	_light(4,-22,78+4*sin(9*t),Color(1,0.51,0.16,0.74))
	for i in 12:
		var f:=fposmod(t*0.65+i*0.37,1.0)
		var p:=ember+Vector2(7*sin(i+t*2+f*2),-9-46*f)
		c.draw_line(p,p+Vector2(0,2),Color(1,0.76,0.25,1-f),1.1)
	_person("farmer", -29,1+sin(t*3)*0.55,2,false,true)
	_person("explorer",lerpf(79,31,smoothstep(0,1.7,t)),3,2,t<1.7,false)
	for i in 3:
		var r:=t-5.3-i*0.86
		if r>0 and r<0.84:
			c.draw_arc(ember,8+r*38,0,TAU,32,Color(0.45,0.88,1,0.7*(1-r/0.84)),1.15)


func _answer()->void:
	var x:=lerpf(-109,22,smoothstep(0.1,4.0,t))
	var gate:=Vector2(76,-54)
	_person("explorer",x,4,2,t<4,true)
	_person("guard",x-25,15,2,t<4,true)
	var source:=Vector2(x+9,-10)
	_light(source.x,source.y,29,Color(1,0.7,0.35,0.7))
	for i in 3:
		var phase:=clampf((t-3.8-i*0.86)/0.72,0,1)
		if phase>0 and phase<1:
			var spark:=source.lerp(gate,phase)+Vector2.UP*16*sin(PI*phase)
			c.draw_circle(spark,2,Color("ddffff"))
			_light(spark.x,spark.y,22,Color(0.1,0.8,1,0.95))
		var hit:=smoothstep(0.85,1.0,phase)
		var rune:=gate+Vector2((i-1)*13,-10 if i==1 else 0)
		if hit>0:
			c.draw_polyline(PackedVector2Array([rune+Vector2.UP*6,rune+Vector2.RIGHT*3,rune+Vector2.DOWN*6,rune+Vector2.LEFT*3,rune+Vector2.UP*6]),Color(0.65,1,1,hit),1.5)
			_light(rune.x,rune.y,29,Color(0.1,0.8,1,hit*0.65))
	var wake:=smoothstep(6.2,7.6,t)
	_light(gate.x,gate.y,115*wake+1,Color(0.1,0.72,1,0.75*wake))
	for i in 3:
		var f:=clampf((t-6.3-i*0.5)/1.6,0,1)
		if f>0 and f<1:
			c.draw_arc(gate,f*85,0,TAU,48,Color(0.4,0.9,1,0.78*(1-f)),1.2)


func paint(canvas: Control, clock: float) -> void:
	c = canvas
	font = ThemeDB.fallback_font
	shot = int(clock / SHOT) % TITLES.size()
	t = fmod(clock, SHOT)
	var s := c.size
	var u := t / SHOT
	_land(s,u)
	if shot<4: _dragon(clock)
	match shot:
		0: _build()
		1: _raid()
		2: _joke()
		3: _explore()
		4: _legend()
		5: _answer()
	c.draw_set_transform(Vector2.ZERO)
	if (shot==2 and t>0.5 and t<8.5) or (shot==4 and t>1.8 and t<7.8):
		var n := int((t-0.5)/2.0)
		var line: String = ["Рыбина была вот такая!", "А вчера была поменьше.", "Так она же растёт!", "Даже после ужина?"][n]
		if shot==4:
			n=int((t-1.8)/2)
			line=["Слышал о спящих вратах?", "Как их разбудить?", "Позови свет трижды."][n]
		var speaker:=Vector2(-30 if n%2==0 else 30,-28) if shot==4 else Vector2(83 if n%2==0 else 47,-39)
		var tip:=origin+speaker*scale
		var w := font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x + 38
		var off := 6.0 * (1.0-smoothstep(0.0,0.23,fmod(t-(1.8 if shot==4 else 0.5),2.0)))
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
	for i in TITLES.size():
		var p := Vector2(start+50+i*34,s.y-30)
		c.draw_line(p,p+Vector2(29,0),Color("6c5b46"),3)
		if i == shot:
			c.draw_line(p,p+Vector2(29*u,0),Color("ffcc76"),3)
	c = null

# Pure menu scenery, no gameplay nodes or timers.
func _dragon(clock:float)->void:
	var phase:=fposmod(clock,18.0)/18.0
	var p:=Vector2(260-810*phase,-176+9*sin(TAU*phase*2))
	var frame:int=[0,1,2,3,4,5,2,1][int(clock*10)%8]
	var line:int=[63,63,49,49,39,39][frame]
	c.draw_texture_rect_region(DRAGON,Rect2(p-Vector2(96,line)*0.77,Vector2(192,85)*0.77),Rect2(frame%2*192,frame/2*85,192,85))
