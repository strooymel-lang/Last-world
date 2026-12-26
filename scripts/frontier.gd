extends RefCounted

# Small, deterministic texture cache shared across loads. No gameplay RNG.
static var textures := {}
var rng := RandomNumberGenerator.new()
var img: Image

func spot(x: float, y: float, rx: float, ry: float, color: Color) -> void:
	for j in range(maxi(0,ceili(y-ry)),mini(img.get_height(),floori(y+ry)+1)):
		var half := rx*sqrt(maxf(0.0,1.0-pow((j-y)/ry,2)))
		var start := maxi(0,roundi(x-half))
		var stop := mini(img.get_width(),roundi(x+half)+1)
		if stop > start:
			img.fill_rect(Rect2i(start,j,stop-start,1),color)

func branch(a: Vector2,b: Vector2,r: float,c: Color) -> void:
	var steps := maxi(1,ceili(a.distance_to(b)))
	for j in steps+1:
		var p := a.lerp(b,float(j)/steps)
		spot(p.x,p.y,r,r,c)

func leaves(x: float,y: float,r: float,c: Color,snow: bool) -> void:
	spot(x,y,r,r*0.74,c.darkened(0.34))
	for i in 19:
		var a := rng.randf()*TAU
		var px := x+cos(a)*r*rng.randf_range(0.3,0.95)
		var py := y+sin(a)*r*0.61
		var n := rng.randf_range(0.25,0.48)*r
		var tone := c.darkened(rng.randf_range(0,0.2))
		if py<y:
			tone = c.lerp(Color("dfdb70"),rng.randf_range(0.04,0.33))
		spot(px,py,n,n*0.78,tone)
		if py<y and snow:
			spot(px,py-1,n,n*0.55,Color("c8ddee"))
			spot(px-1,py-2,n*0.74,1,Color("f6fcff"))
		elif py<y:
			spot(px-1,py-1,1,0.65,tone.lightened(0.22))

# Silhouettes and bark share a seed with the snowy version. The upper-left
# edges catch cool light; the undersides stay in the shadow of the next bough.
func _wood(a: Vector2,b: Vector2,r: float,bark: Color) -> void:
	branch(a,b,r,bark.darkened(0.47))
	branch(a-Vector2(0.55,0),b-Vector2(0.55,0),maxf(0.35,r*0.63),bark)
	if r>1:
		branch(a-Vector2(r*0.61,0),b-Vector2(r*0.61,0),0.48,bark.lightened(0.22))

func _spray(p: Vector2,r: float,base: Color,needle: bool) -> void:
	for j in 42:
		var a := rng.randf()*TAU
		var d := sqrt(rng.randf())
		var off := Vector2(cos(a),sin(a)*0.74)*r*d
		var leaf := p+off
		var light := clampf(0.36-(off.y+off.x*0.28)/r*0.54+rng.randf_range(-0.23,0.23),0.0,1.0)
		var tint := base.darkened(0.65).lerp(base,light)
		if light>0.76:
			tint = tint.lerp(Color("d4ce96"),(light-0.76)*1.25)
		var radius := rng.randf_range(0.5,1.45)
		if needle:
			branch(leaf,leaf+Vector2(signf(p.x-32)*radius,2*radius),0.48,tint)
		else:
			spot(leaf.x,leaf.y,radius,radius*0.78,tint)

func _forest(index: int, snowy: bool, bare := false) -> void:
	var bark := Color("624637") if index!=4 else Color("b0a289")
	var crown: Color = [Color("30605b"),Color("435d54"),Color("516843"),Color("707341"),Color("758554"),Color("984731")][index]
	var bend := rng.randf_range(-3,3)
	var fork := Vector2(32+bend,58)
	var trunk := Vector2(32,76)
	for side in [-1,1]:
		for n in 3:
			_wood(Vector2(32+side,69+n*2),Vector2(32+side*rng.randi_range(4,10),rng.randi_range(76,79)),1.0,bark)
	_wood(trunk,fork,3.2,bark)
	var tip := Vector2(32-bend,6 if index<2 else 25)
	_wood(fork,tip,1.7,bark)
	for n in 28:
		var pt := trunk.lerp(fork,rng.randf())
		spot(pt.x+rng.randf_range(-2,2),pt.y,0.56,1.2,bark.darkened(rng.randf_range(0.2,0.75)))
	if index<2:
		for j in 10:
			var origin := fork.lerp(tip,j/10.0)
			for side in [-1,1]:
				var span := (23-j*1.95)*rng.randf_range(0.76,1.0)*(0.79 if index==1 else 1.0)
				var end := origin+Vector2(side*span,rng.randf_range(4,9)-j*0.28)
				_wood(origin,end,0.65,bark)
				for k in range(6,-1,-1):
					var pt := origin.lerp(end,k/6.0)-Vector2(0,3+sin(k*0.53)*2)
					_spray(pt,4.1-j*0.16,crown.lightened(j*0.014),true)
		_spray(tip,3.2,crown,true)
	else:
		var clusters: Array[Vector2] = []
		for i in 13:
			var s := -1 if i%2 else 1
			var root := fork.lerp(tip,i*0.066)
			var width := (13 if index==4 else 22)*(1-i*0.045)
			var elbow := root+Vector2(s*width*0.45,-rng.randf_range(2,10))
			var end := elbow+Vector2(s*width*rng.randf_range(0.22,0.6),-rng.randf_range(4,14))
			_wood(root,elbow,1.6,bark)
			_wood(elbow,end,0.8,bark)
			for k in 4:
				var twig := end+Vector2(rng.randf_range(-5,5),rng.randf_range(-5,5))
				branch(elbow,twig,0.46,bark.darkened(0.4))
				clusters.append(twig)
			clusters.append(elbow)
		if bare: clusters.clear()
		for p in clusters:
			var r := rng.randf_range(4.3,7.3)
			spot(p.x,p.y,r*0.77,r*0.59,crown.darkened(0.68))
			_spray(p,r,crown.lightened(maxf(0,40-p.y)*0.003),false)
	if snowy:
		for y in range(1,61):
			for x in range(1,63):
				if img.get_pixel(x,y).a>0 and img.get_pixel(x,y-1).a==0 and rng.randf()<0.76:
					spot(x,y,1.25,1,Color("98afc5"))
					spot(x,y-1,1,0.65,Color("e4eef3"))

func plant(index: int, snowy: bool, bare := false) -> Texture2D:
	var key := index + (100 if snowy else 0) + (200 if bare else 0)
	if textures.has(key):
		return textures[key]
	rng.seed = 78223+index*139
	img = Image.create(64,80,false,Image.FORMAT_RGBA8)
	if index < 6:
		_forest(index,snowy,bare)
	elif index<8:
		for j in 5:
			if index==6:
				leaves(16+j*8,72-sin(j*PI/4)*8,8,Color("41633e"),snowy)
			else:
				branch(Vector2(32,78),Vector2(18+j*7,72-j%2*3),0.8,Color("79553d"))
				leaves(18+j*7,74-j%2*3,3,Color("526040"),snowy)
		if index==6:
			for j in 14:
				var x := rng.randi_range(14,50)
				var y := rng.randi_range(66,74)
				spot(x,y,1.5,1.5,Color("982635"))
				spot(x,y-1,1,1,Color("ff8061"))
	elif index<10:
		if index==9:
			spot(32,77,7,2,Color("473925"))
			for j in 4:
				spot(27+3*j,76-j%2,1,1.5,Color("c6a36e"))
		if index==8:
			for p in [Vector2(26,74),Vector2(38,69),Vector2(33,76)]:
				branch(p,p+Vector2(0,4),1,Color("e2c792"))
				spot(p.x,p.y,4,2.6,Color("b64c25"))
				spot(p.x-1,p.y-1,2,1,Color("ffab50"))
	else:
		for j in 18:
			var x := rng.randi_range(22,42)
			var y := rng.randi_range(69,77)
			branch(Vector2(x,79),Vector2(x+rng.randi_range(-3,3),y),0.5,Color("89a84a") if j%2 else Color("547730"))
			if index>=14 and j%4==0:
				spot(x,y,1.5,1.5,Color("f0d692") if index%2 else Color("c6acf4"))
				spot(x,y,0.5,0.5,Color("faa338"))
	var size := Vector2i(64,80) if index<6 else (Vector2i(52,28) if index<8 else Vector2i(28,16))
	var region := img.get_region(Rect2i((64-size.x)/2,80-size.y,size.x,size.y))
	textures[key] = ImageTexture.create_from_image(region)
	return textures[key]

# Конь - пиксель-арт в одном стиле с жителями (assets/a_horse.png: кадр 36x30, смотрит вправо).
# Ряд 0 - шаг (4 кадра). Ряд 1 - стоит, опускает голову, щиплет траву (2 кадра).
func horse_cell(phase: float,rest: float) -> Vector2i:
	if phase != 0.0:
		return Vector2i(int(fposmod(phase,TAU)/TAU*4.0)%4,0)
	var graze := smoothstep(0.0,0.7,rest)
	if graze < 0.25:
		return Vector2i(0,1)
	if graze < 0.75:
		return Vector2i(1,1)
	return Vector2i(2+int(rest*2.5)%2,1)

# body/body_src/body_dest - верх фигуры самого жителя, он и сидит в седле
func horse(c: CanvasItem,p: Vector2,side: float,phase: float,rider: bool,attack: float,rest: float = 0.0,body: Texture2D = null,body_src := Rect2(),body_dest := Rect2(),body_tint := Color.WHITE,dark := false) -> void:
	var cell := horse_cell(phase,rest)
	c.draw_set_transform(p.round(),0,Vector2(side,1))
	var skins:=preload("res://scripts/skins.gd")
	c.draw_texture_rect_region(skins.atlas("fauna"),Rect2(-18,-28,36,30),skins.src("horse%d"%cell.y,cell.x),Color("4a394c") if dark else Color.WHITE)
	if rider:
		var bob := Vector2(0,1 if cell.y == 0 and cell.x%2 == 1 else 0)
		var ink := Color("1a1418")
		var cloth := Color("502782")
		var gold := Color("ebb865")
		var cloth_leg := Color("3a4152")
		var boot := Color("4a3020")
		c.draw_rect(Rect2(Vector2(-11,-18)+bob,Vector2(10,9)),gold)
		c.draw_rect(Rect2(Vector2(-10,-18)+bob,Vector2(8,8)),cloth)
		if body != null:
			c.draw_texture_rect_region(body,Rect2(body_dest.position+bob,body_dest.size),body_src,body_tint)
		# нога в стремени: сначала тёмный контур, потом штанина и сапог
		for part in [Rect2(-7,-18,8,5),Rect2(-3,-15,5,9),Rect2(-3,-9,7,4)]:
			c.draw_rect(Rect2(part.position+bob,part.size),ink)
		c.draw_rect(Rect2(Vector2(-6,-17)+bob,Vector2(6,3)),cloth_leg)
		c.draw_rect(Rect2(Vector2(-2,-15)+bob,Vector2(3,8)),cloth_leg)
		c.draw_rect(Rect2(Vector2(-2,-8)+bob,Vector2(5,2)),boot)
		c.draw_line(Vector2(-1,-20)+bob,Vector2(13,-18)+bob,Color("2b2430"),1)
		var hand := Vector2(attack*5,-20)+bob
		var shaft := Vector2.RIGHT.rotated(-0.68+attack*0.68)
		c.draw_line(hand-shaft*12,hand+shaft*22,Color("966132"),1.5)
		c.draw_line(hand+shaft*22,hand+shaft*27,Color("d6ecff"),2.5)
		c.draw_rect(Rect2(hand-Vector2(1,1),Vector2(3,3)),Color("e9b684"))
	c.draw_set_transform(Vector2.ZERO)

func walker(c: CanvasItem,v,tex: Texture2D,src: Rect2,flip: bool,tint: Color,hd: bool) -> void:
	var a: float = v.gait*TAU
	var lateral: bool = v.dir>=2
	var lift := 1.3*absf(sin(a))
	c.draw_set_transform(v.pos,0,Vector2(v.facing if lateral or hd else 1.0,1))
	for i in 2:
		var phase := fposmod(float(v.gait)+i*0.5,1.0)
		var step := 6.0-24*phase if phase<0.5 else -6.0*cos((phase-0.5)*TAU)
		var rise := maxf(0,-sin(phase*TAU))*3
		var x := 2.3 if i else -2.3
		var hip := Vector2(x*0.65,-8-lift)
		var foot := Vector2(step+x*0.45 if lateral else x,1-rise if lateral else 1-rise+step*0.34*(1 if v.dir==0 else -1))
		var knee := hip.lerp(foot,0.54)+Vector2(1.2+rise*0.45 if lateral else 0,0)
		c.draw_line(hip,knee,Color("56392e") if i else Color("382932"),4.2)
		c.draw_line(knee,foot,Color("34252a"),3.7)
		c.draw_line(foot-Vector2(1,0),foot+Vector2(2 if lateral else 1,0),Color("211d28"),2.4)
		c.draw_line(knee,knee+Vector2(0,1.3),Color("996641"),2.5)
	var size := Vector2(35,28) if hd else Vector2(16,24)
	var part := 0.72 if hd else 0.70
	src.size.y *= part
	var dest := Rect2(Vector2(-14 if hd else -8, -size.y+2-lift),Vector2(size.x,size.y*part))
	if flip:
		dest.size.x *= -1
	c.draw_texture_rect_region(tex,dest,src,tint)
	# в HD-кадре руки уже нарисованы, лишние палки поверх тела выглядели грязью
	if lateral and not hd:
		var elbow := Vector2(-3-2*cos(a),-10-lift)
		var wrist := elbow+Vector2(1-3*cos(a),3-absf(cos(a)))
		c.draw_line(Vector2(-3,-13-lift),elbow,Color("644536"),3.6)
		c.draw_line(elbow,wrist,Color("b47547"),2.7)
		c.draw_circle(wrist,1.6,Color("e7af77"))
	c.draw_set_transform(Vector2.ZERO)

func meadow(dark: bool) -> Texture2D:
	var key := 301 if dark else 300
	if textures.has(key):
		return textures[key]
	rng.seed = 422 + key
	img = Image.create(128,32,false,Image.FORMAT_RGBA8)
	var base := Color("426043") if dark else Color("738a48")
	img.fill(base)
	for i in 108:
		var x := rng.randi_range(0,127)
		var y := rng.randi_range(0,31)
		spot(x,y,rng.randi_range(2,6),rng.randi_range(1,3),base.darkened(rng.randf()*0.105))
	for j in 295:
		var x := rng.randi_range(0,127)
		var y := rng.randi_range(1,31)
		img.set_pixel(x,y,base.darkened(rng.randf()*0.25))
		if j%3==0:
			img.set_pixel(x,y-1,base.lerp(Color("cbd673"),rng.randf_range(0.1,0.38)))
	textures[key] = ImageTexture.create_from_image(img)
	return textures[key]


static func release() -> void:
	textures.clear()
