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

func _forest(index: int, snowy: bool) -> void:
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

func plant(index: int, snowy: bool) -> Texture2D:
	var key := index + (100 if snowy else 0)
	if textures.has(key):
		return textures[key]
	rng.seed = 78223+index*139
	img = Image.create(64,80,false,Image.FORMAT_RGBA8)
	if index < 6:
		_forest(index,snowy)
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

func neck_xform(p: Vector2,side: float,bob: float,graze: float) -> Transform2D:
	# сначала поворот шеи вокруг её основания, потом отражение коня: иначе голова отрывается, когда он смотрит влево
	var pivot := Vector2(8,-17)
	var base := Transform2D(Vector2(side,0),Vector2(0,1),p-Vector2(0,bob))
	return base*Transform2D(0.0,pivot)*Transform2D(graze,Vector2.ZERO)*Transform2D(0.0,-pivot)

func horse(c: CanvasItem,p: Vector2,side: float,phase: float,rider: bool,attack: float,rest: float = 0.0) -> void:
	c.draw_set_transform(p,0,Vector2(side,1))
	var bob := absf(sin(phase))*1.6
	var graze := smoothstep(0.0,0.7,rest)*0.88
	var coat := Color("f5f3eb")
	var shade := Color("9faec1")
	var ink := Color("312942")
	var violet := Color("502782")
	var gold := Color("ebb865")
	for i in 4:
		var front := i%2==1
		var angle := phase + (PI if i>=2 else 0.0) + (PI*0.52 if front else 0.0)
		var x := (10 if front else -10) + (1 if i>=2 else -1)
		var hip := Vector2(x,-14-bob)
		var foot := Vector2(x+cos(angle)*5,-1-maxf(0,sin(angle))*5) if phase!=0 else Vector2(x+(2 if i>=2 else -2),-1)
		var knee := hip.lerp(foot,0.53)+Vector2((2 if front else -2),0)
		var color := coat if i>=2 else shade
		c.draw_line(hip,knee,color,4)
		c.draw_line(knee,foot,color,2.5)
		c.draw_rect(Rect2(foot-Vector2(1.5,1),Vector2(4,2.5)),ink)
	c.draw_set_transform(p-Vector2(0,bob),0,Vector2(side,1))
	c.draw_polyline(PackedVector2Array([Vector2(-10,-19),Vector2(-18,-17),Vector2(-20,-9),Vector2(-23,-6+sin(phase+rest*3)*2)]),shade,4)
	c.draw_circle(Vector2(-9,-17),7,coat)
	c.draw_circle(Vector2(9,-17),7,coat)
	c.draw_rect(Rect2(-10,-23,20,12),coat)
	c.draw_line(Vector2(-8,-12),Vector2(7,-12),shade,2)
	c.draw_line(Vector2(-12,-20),Vector2(-8,-22),Color.WHITE,2)
	c.draw_line(Vector2(11,-21),Vector2(13,-16),Color.WHITE,2)
	c.draw_line(Vector2(-16,-17),Vector2(-19,-13),Color("e3e5ec"),2)
	c.draw_set_transform_matrix(neck_xform(p,side,bob,graze))
	c.draw_line(Vector2(8,-17),Vector2(15,-30),coat,9)
	c.draw_line(Vector2(7,-21),Vector2(13,-31),shade,3)
	for j in 4:
		c.draw_line(Vector2(14-j,-32+j*2),Vector2(9-j,-28+j*2),Color("c3cbd9"),2)
	c.draw_line(Vector2(15,-31),Vector2(9,-21),Color("e0e7f0"),1.5)
	c.draw_line(Vector2(14,-29),Vector2(12,-35),coat,2)
	c.draw_line(Vector2(17,-30),Vector2(18,-35),coat,2)
	c.draw_circle(Vector2(16,-29),4.7,coat)
	c.draw_line(Vector2(17,-29),Vector2(23,-24),coat,6)
	c.draw_circle(Vector2(23,-24),2.6,shade)
	c.draw_circle(Vector2(18,-30),1.1,ink)
	if rider:
		c.draw_line(Vector2(21,-27),Vector2(18,-23),ink,1.5)
		c.draw_line(Vector2(19,-24),Vector2(5,-27),ink,1)
		c.draw_rect(Rect2(-9,-24,16,11),gold)
		c.draw_rect(Rect2(-9,-24,16,10),violet)
		c.draw_colored_polygon(PackedVector2Array([Vector2(-3,-36),Vector2(-19,-24+sin(phase)*2),Vector2(-10,-21),Vector2(1,-26)]),Color("331456"))
		c.draw_rect(Rect2(-6,-36,12,14),ink)
		c.draw_rect(Rect2(-5,-36,9,11),violet)
		c.draw_line(Vector2(-4,-29),Vector2(5,-29),gold,1.3)
		c.draw_line(Vector2(4,-35),Vector2(4,-31),Color("c8b2ed"),1.7)
		c.draw_line(Vector2(-17,-24+sin(phase)*2),Vector2(-6,-30),Color("7938a1"),1.5)
		c.draw_circle(Vector2(0,-40),6,ink)
		c.draw_circle(Vector2(-1,-41),5,Color("653ba1"))
		c.draw_line(Vector2(-1,-46),Vector2(-9,-48),violet,3)
		c.draw_rect(Rect2(-1,-42,7,6),ink)
		c.draw_line(Vector2(0,-41),Vector2(5,-41),gold,1)
		c.draw_line(Vector2(-1,-24),Vector2(3,-15),ink,4)
		c.draw_circle(Vector2(-3,-32),4,ink)
		c.draw_circle(Vector2(-3,-33),3,Color("673491"))
		c.draw_line(Vector2(-5,-34),Vector2(-2,-35),Color("bc9ce6"),1)
		c.draw_line(Vector2(2,-18),Vector2(4,-17),gold,1.5)
		c.draw_line(Vector2(-3,-32),Vector2(7,-27),ink,3)
		var hand := Vector2(7+attack*5,-27)
		var shaft := Vector2.RIGHT.rotated(-0.68+attack*0.68)
		c.draw_line(hand-shaft*15,hand+shaft*27,Color("966132"),2)
		c.draw_line(hand+shaft*24,hand+shaft*31,Color("d6ecff"),3)
		c.draw_circle(hand,2,gold)
	c.draw_set_transform(Vector2.ZERO)

func walker(c: CanvasItem,v,tex: Texture2D,src: Rect2,flip: bool,tint: Color,hd: bool) -> void:
	var a: float = v.gait*TAU
	var lateral: bool = v.dir>=2
	var lift := 1.3*absf(sin(a))
	c.draw_set_transform(v.pos,0,Vector2(v.facing if lateral else 1.0,1))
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
	if lateral:
		var elbow := Vector2(-4-2*cos(a),-12-lift)
		var wrist := elbow+Vector2(1-3*cos(a),3-absf(cos(a)))
		c.draw_line(Vector2(-4,-15-lift),elbow,Color("644536"),3.6)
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
