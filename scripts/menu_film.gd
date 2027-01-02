extends RefCounted
# Небольшая постановка на игровых спрайтах, без запуска симуляции и чтения сохранения.
const TITLES := ["Стройка у леса", "Ночная стража", "Байки рыбака", "Тропа к руинам", "Легенда у костра", "Ответ руин", "Праздник урожая"]
const Flight = preload("res://scripts/flight.gd")
const SHOT := 9.0
const DRAGON:=preload("res://assets/wyvern.webp")
const LEGENDS:=preload("res://assets/dusk.webp")
const FIRST_SHOT:=2.35
const INTERVAL:=1.35
const BOW_TIP:=Vector2(-31,-4)
const SEASONS:=preload("res://assets/horizons.webp")
const Gear:=preload("res://scripts/items.gd")
const Fauna:=preload("res://scripts/fauna_table.gd")
const Wolves:=preload("res://assets/fauna_2.png")
var rig:=preload("res://scripts/resident_rig.gd").new()
var actor:=Villager.new()
var time_s:=0.0
var blend:=1.0
var c: Control
var t := 0.0
var shot := 0
var origin := Vector2.ZERO
var scale := 1.0
var font: Font
var bubble := StyleBoxFlat.new()


func _init() -> void:
	rig.cinema=true
	bubble.bg_color = Color("151620f5")
	bubble.border_color = Color("d1a359")
	bubble.set_border_width_all(2)
	bubble.set_corner_radius_all(12)


# Preserve the camera while the gameplay rig positions individual limbs.
func far_view()->bool: return false

func draw_set_transform(p:Vector2,angle:=0.0,stretch:=Vector2.ONE)->void:
	c.draw_set_transform(origin+p*scale,angle,stretch*scale)

func draw_texture_rect_region(tex:Texture2D,dest:Rect2,src:Rect2,tint:=Color.WHITE)->void:
	c.draw_texture_rect_region(tex,dest,src,tint)

func draw_rect(r:Rect2,col:Color)->void:
	c.draw_rect(r,col)

func _person(job:String,x:float,y:float,row:int,moving:=true,right:=false,grip:=Vector2.INF,lean:=0.0,travel:=0.0,carry:=false)->void:
	actor.goal="build" if carry else ""
	actor.gdata={"cargo":carry}
	actor.prof=job.get_slice("_",0)
	actor.id=row
	actor.pos=Vector2(x,y)
	actor.facing=1 if right else -1
	actor.dir=3 if right else 2
	actor.step_dir=Vector2(actor.facing,0)
	actor.travelling=moving
	actor.gait=fposmod((travel if travel>0 else x*actor.facing)/actor.step_span,1)
	actor.state="walk" if moving else ("talk" if shot in [2,4] else "idle")
	actor.say_t=1
	actor.female=actor.prof=="farmer"
	c.draw_texture_rect(G.tex("glow"),Rect2(x-12,y-4,24,9),false,Color(0.08,0.04,0.02,0.75))
	rig.draw(self,actor,grip,actor.facing,lean)


func _light(x: float, y: float, radius: float, tint: Color) -> void:
	c.draw_texture_rect(G.tex("glow"), Rect2(x - radius, y - radius, radius * 2, radius * 2), false, tint)


# Keep the road and the actors in one coordinate system even on wide phones.
func _land(s:Vector2,u:float)->void:
	var backdrop:Texture2D=SEASONS if shot<4 else LEGENDS
	var tile:=backdrop.get_size()/Vector2(2 if shot<4 else 1,2)
	var grid:=Vector2(shot%2,shot/2) if shot<4 else Vector2(0,shot-4 if shot<6 else 0)
	var src:=Rect2(grid*tile,tile).grow(-5)
	var size:=s*(1.0+0.025*u)
	var offset:=(s-size)*Vector2(0.71,0.71)
	origin=offset+size*Vector2(0.71,0.74 if shot!=4 else 0.71)
	scale=minf(size.x/675.0,size.y/316.0)
	c.draw_texture_rect_region(backdrop,Rect2(offset,Vector2(-size.x,size.y) if shot==6 else size),src)
	# The only flight is over the open spring sky. Fade before the left village.
	if shot==0: _dragon(t)
	draw_set_transform(Vector2.ZERO)
	for i in 36:
		var f:=fposmod(t*(0.09+i%5*0.017)+i*0.618,1)
		var x:=float(i*137%680)-470+sin(t+i)*12
		var tint:Color=[Color("ffdbde"),Color.WHITE,Color("fff69b"),Color("ff9d39"),Color("ffc960"),Color("78daff"),Color("ffcf6b")][shot]
		if shot==6: tint=[Color("ff6f61"),Color("ffd766"),Color("7fd6ff"),Color("a5e26b")][i%4]
		tint.a=sin(f*PI)*0.82
		c.draw_circle(Vector2(x,60-(f if shot==4 or shot==5 else 1-f)*370),0.9+i%3*0.4,tint)

func _beam(a:Vector2,b:Vector2,width:float,ink:=Color("a96635"))->void:
	c.draw_line(a,b,Color("3b211d"),width+1.6)
	c.draw_line(a,b,ink,width)
	c.draw_line(a+Vector2.UP,b+Vector2.UP,ink.lightened(0.32),1.1)

func _build()->void:
	# Independent stones, posts, infill, rafters and overlapping courses of tiles.
	var site:=Vector2(14,3)
	c.draw_texture_rect(G.tex("glow"),Rect2(-68,-27,165,53),false,Color(0.1,0.06,0.02,0.64))
	for i in 10:
		var f:=smoothstep(0.05*i,0.05*i+0.25,t)
		var p:=site+Vector2(-50+i*10,-7-10*(1-f))
		if f>0:
			c.draw_rect(Rect2(p,Vector2(10,7)),Color("43342d"))
			c.draw_rect(Rect2(p+Vector2.ONE,Vector2(8,5)),Color("8e8070" if i%2 else "aaa08b"))
			c.draw_line(p+Vector2.ONE,p+Vector2(9,1),Color("dbcba4"),1)
	for i in 5:
		var f:=smoothstep(0.65+i*0.36,1.12+i*0.36,t)
		var a:=site+Vector2(-47+23.5*i,-7)
		if f>0: _beam(a,a+Vector2.from_angle(-PI*0.5*f)*42,5)
	for j in 4:
		for i in 7:
			if j==2 and i<5: continue
			var f:=smoothstep(2.5+i*0.24+j*0.08,2.85+i*0.24+j*0.08,t)
			if f<=0: continue
			var a:=site+Vector2(-44+23.5*j,-10-i*6-9*(1-f))
			_beam(a,a+Vector2(18,0),5,Color("d99956" if i%2 else "c68a4b"))
	if t>3.0:
		var h:=site+Vector2(0,-6-30*smoothstep(3,3.5,t))
		c.draw_rect(Rect2(h,Vector2(23,30)),Color("452720"))
		for j in 4: c.draw_rect(Rect2(h+Vector2(2+j*5,1),Vector2(4,28)),Color("905432"))
		c.draw_circle(h+Vector2(18,17),1.6,Color("ffd762"))
	if t>4.45:
		_beam(site+Vector2(-52,-49),site+Vector2(52,-49),6)
		for j in [-1,1]:
			var a:=site+Vector2(j*52,-50)
			_beam(a,a+Vector2(-j*52,-29*smoothstep(4.45,5.22,t)),4)
		for j in [-34,35]:
			var p:=site+Vector2(j,-29)
			c.draw_rect(Rect2(p-Vector2(8,9),Vector2(16,19)),Color("412320"))
			for k in 4:
				c.draw_rect(Rect2(p+Vector2(-6+k%2*7,-7+k/2*8),Vector2(5,7)),Color("ffdc79" if t>7.6 else "505764"))
				if t>7.6: _light(p.x,p.y,19,Color(1,0.6,0.15,0.18))
	for i in 6:
		var f:=smoothstep(5.25+i*0.34,5.6+i*0.34,t)
		if f==0: continue
		for j in 12-i*2:
			var a:=site+Vector2(-54+9*(j+i),-55-i*5-11*(1-f))
			c.draw_rect(Rect2(a,Vector2(9,8)),Color("612a1b"))
			c.draw_rect(Rect2(a,Vector2(8,6)),Color("c15428" if (i+j)%3 else "de7234"))
			c.draw_line(a+Vector2(1,4),a+Vector2(7,4),Color("f39751"),1)
	if t>7.45: _beam(site+Vector2(-9,-81),site+Vector2(9,-81),4,Color("b13f25"))
	for i in 2:
		var sign_x:=1 if i==0 else -1
		var arrival:=smoothstep(0.2,2.35,t) if i==1 else 1.0
		var feet:=site+Vector2(-sign_x*(60+76*(1-arrival)),2)
		if arrival<1:
			# балка лежит в руках, а не висит поверх тела
			rig.beam_load=true
			_person("builder",feet.x,feet.y,i,t>0.2,false,Vector2.INF,0,76*arrival,true)
			rig.beam_load=false
		elif t<7.65:
			var cycle:=fposmod(t*1.55+i*0.5,1)
			var hit:=preload("res://scripts/work_anim.gd").swing(cycle)
			var hand:=feet+Vector2(sign_x*(2+5*hit),-20+9*hit)
			_person("builder",feet.x,feet.y,i,false,i==0,hand,hit*0.28)
			Gear.draw(c,"hammer",hand,sign_x*(-0.8+2.2*hit),16,Color.WHITE,i==1)
			if cycle>0.5:
				var f:=(cycle-0.5)*2
				for k in 4:
					c.draw_circle(hand+Vector2(sign_x*(10-k*4*f),-7*sin(PI*f)+k*f),1.1,Color(1,0.75,0.27,1-f))
		else: _person("builder",feet.x,feet.y,i,false,i==0)


func _raid() -> void:
	# Wind-up, release and flight all share one clock and the bow's position.
	var release:=FIRST_SHOT+INTERVAL*clampi(ceili((t-FIRST_SHOT-0.42)/INTERVAL),0,3)
	var age:=t-release
	var pull:=smoothstep(-0.82,-0.08,age)*(1-smoothstep(0,0.14,age))
	var grip:=Vector2(-38,-4+5*(1-pull))
	var string:=grip-Vector2(2+8*pull,0)
	rig.second_grip=grip
	_person("archer",-44,10,1,false,true,string,-pull*0.13)
	rig.second_grip=Vector2.INF
	c.draw_arc(grip-Vector2(5,0),10,-1.1,1.1,12,Color("bd7135"),2)
	for side in [-1,1]: c.draw_line(grip+Vector2(0,9*side),string,Color("f1e2ba"),0.8)
	if age<0 and age>=-0.82:
		c.draw_line(string,grip+Vector2(7,0),Color("e2cca4"),1.5)
		c.draw_circle(string,1.9,Color("e8b484"))
	_person("guard_0", -72, 12, 2, false, true)
	_light(-70, -66, 55, Color(1,0.49,0.12,0.5))
	for i in 4:
		var elapsed := t - i * INTERVAL
		if elapsed < 0.0:
			continue
		var x := 181.0 - minf(3.0, elapsed) * 51 + maxf(0, elapsed - 3.0) * 75
		var y := 1.0 + (i % 3) * 8.0
		var src:=Rect2((1+int(elapsed*12)%8)*32,Fauna.ROWS.wolf[0],32,26)
		c.draw_texture_rect_region(Wolves,Rect2(x-16,y-22,-32 if elapsed<3 else 32,26),Rect2(src.position*Fauna.SCALE[2],src.size*Fauna.SCALE[2]))
		var u:=(elapsed-FIRST_SHOT)/(3.0-FIRST_SHOT)
		if u>=0 and u<=1:
			Flight.draw(c,BOW_TIP,Vector2(28,y-9),u*0.27,0.27)
		elif elapsed >= 3.0 and elapsed < 3.22:
			c.draw_circle(Vector2(28,y-9), 6.0, Color(1,0.8,0.4,0.6))


static func catch_frame(clock:float)->Rect2:
	var row:Array=Fauna.ROWS.fish
	var k:int=Fauna.SCALE[2]
	return Rect2(int(clock*11)%int(row[3])*row[1]*k,row[0]*k,row[1]*k,row[2]*k).grow(-0.5)

func _joke() -> void:
	var cast_out:=smoothstep(0.65,1.42,t)
	var pull:=smoothstep(6.3,7.4,t)
	var reach:=cast_out-pull
	for i in 10:
		var x:=96-i*62
		_beam(Vector2(x,-18),Vector2(x,19),5)
	for i in 70:
		var p:=Vector2(96-i*9,-19)
		_beam(p,p+Vector2(2,18),8,Color("995933" if i%2 else "b37842"))
	# после шутки все трое смеются и подпрыгивают
	var since:=_laugh_age()
	_person("miner",10,-9+_hop(2,since),3,false,true)
	_person("farmer",47,-12+_hop(0,since),0,false,true)
	var lift:=_hop(1,since)
	var grip:=Vector2(87+4*reach,-26+6*reach+lift)
	_person("fisher",83,-8+lift,0,false,true,grip,0.24*reach-0.09)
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
		var fish:=bob+Vector2(0,1.2)
		var src:=catch_frame(t)
		c.draw_set_transform(origin+scale*fish,-PI/2+0.29*sin(15*t)+0.1*sin(27*t),Vector2.ONE*scale)
		c.draw_texture_rect_region(Wolves,Rect2(-16,-5.7,17,11.4),src)
		c.draw_set_transform(origin,0,Vector2.ONE*scale)
		for i in 5:
			c.draw_circle(Vector2(143+(i-2)*8*pull,26-20*sin(PI*pull)+i*pull),1.5,Color(0.7,1,1,1-pull))
	if since>=0:
		var heads:=[Vector2(2,-34),Vector2(38,-34),Vector2(96,-34)]
		for i in 3: _cheer(heads[i],since,i)
		c.draw_set_transform(Vector2.ZERO)
		for i in 3:
			var age:=fposmod(since*1.2+i*0.37,1.0)
			var at:Vector2=origin+(Vector2(-44+i*9,-6-i*7-age*16))*scale
			c.draw_string_outline(font,at,"ха-ха!" if i%2==0 else "хи!",HORIZONTAL_ALIGNMENT_LEFT,-1,17,5,Color(0.08,0.05,0.04,sin(age*PI)))
			c.draw_string(font,at,"ха-ха!" if i%2==0 else "хи!",HORIZONTAL_ALIGNMENT_LEFT,-1,17,Color(1,0.9,0.55,sin(age*PI)))
		c.draw_set_transform(origin,0,Vector2.ONE*scale)


# сколько секунд длится текущий приступ смеха; -1, когда никто не смеётся
func _laugh_age()->float:
	for window in [[3.5,4.45],[7.5,8.9]]:
		if t>=window[0] and t<window[1]: return t-float(window[0])
	return -1.0

func _hop(i:int,since:float)->float:
	return 0.0 if since<0 else -absf(sin(since*PI*2.7+i*0.9))*7.0

# всплывающий смеющийся смайлик: рисуется фигурами, чтобы не зависеть от шрифта телефона
func _cheer(head:Vector2,since:float,i:int)->void:
	var age:=fposmod(since*1.1+i*0.31,1.0)
	var alpha:=sin(age*PI)
	var p:=head+Vector2(sin(i*2.1+since*4.0)*3.0,-age*9.0)
	var ink:=Color(0.23,0.11,0.05,alpha)
	c.draw_circle(p,6.2,ink)
	c.draw_circle(p,5.2,Color(1,0.83,0.22,alpha))
	for side in [-2.0,2.0]: c.draw_arc(p+Vector2(side,-0.9),1.3,PI,TAU,8,ink,0.9)
	var mouth:=PackedVector2Array()
	for k in 7: mouth.append(p+Vector2(cos(PI*k/6.0)*3.2,0.9+sin(PI*k/6.0)*2.8))
	c.draw_colored_polygon(mouth,ink)

# Седьмая сцена: урожай несут в общую кучу и празднуют.
func _harvest()->void:
	var pile:=Vector2(8,2)
	var placed:=0
	var party:=t-4.3
	for i in 3:
		var from_x:=170.0 if i%2==0 else -176.0
		var stop:=pile.x+(30.0 if i%2==0 else -30.0)+(i/2)*26.0*signf(from_x)
		var arrive:=2.2+i*0.75
		var k:=clampf((t-0.1)/(arrive-0.1),0,1)
		var x:=lerpf(from_x+i*14.0*signf(from_x),stop,k)
		var carrying:=k<1
		if not carrying: placed+=1
		var y:=3.0+i*3.0+(_hop(i,party) if party>=0 else 0.0)
		_person(["farmer","builder","miner"][i],x,y,i,carrying,from_x<0,Vector2.INF,0,absf(x-from_x),carrying)
	_person("fisher",58,-6+(_hop(3,party) if party>=0 else 0.0),3,false,false)
	for n in placed*2:
		var p:=pile+Vector2(-12+(n%3)*9+(n/3)*4.5,-6-(n/3)*6)
		c.draw_rect(Rect2(p,Vector2(9,7)),Color("482a20"))
		c.draw_rect(Rect2(p+Vector2.ONE,Vector2(7,5)),Color("c1864e"))
		c.draw_circle(p+Vector2(3,0),1.8,Color("e8b53c" if n%2 else "c9442e"))
		c.draw_circle(p+Vector2(6,0),1.8,Color("e8b53c" if n%2 else "c9442e"))
	if party>=0:
		var heads:=[Vector2(38,-38),Vector2(-22,-35),Vector2(64,-32),Vector2(58,-42)]
		for i in 4: _cheer(heads[i],party,i)
		for burst in 4:
			var age:=party-burst*0.9
			if age<=0 or age>1.1: continue
			var at:=Vector2([-90,70,-20,120][burst],[-128,-146,-168,-120][burst])
			var ink:Color=[Color("ff7a5c"),Color("ffd766"),Color("7fd6ff"),Color("b9f27c")][burst]
			ink.a=1.0-pow(age/1.1,2.0)
			_light(at.x,at.y,52,Color(ink,0.75*ink.a))
			for ray in 18:
				var dir:=Vector2.from_angle(TAU*ray/18.0)
				var tip:=at+dir*(10+44*sqrt(age)*(1.0 if ray%2==0 else 0.62))+Vector2(0,age*age*14)
				c.draw_line(tip-dir*9,tip,ink,2.4)
				c.draw_circle(tip,2.0,Color(1,0.97,0.85,ink.a))

func _explore() -> void:
	var k:=smoothstep(0.1,6.2,t)
	var x:=lerpf(-100,11,k)
	var y:=-22*smoothstep(0.29,1,k)
	_person("explorer_2",x,y,2,t<6.2,true)
	_person("hunter_1",x-20,y+16,2,t<6.2,true)
	_light(x+6,y-10,37,Color(1,0.68,0.29,0.45))
	var gem:=(Vector2(0.878,0.526)-Vector2(0.71,0.74))*c.size/scale
	_ignite(gem)

func _ignite(gem:Vector2)->void:
	var heat:=smoothstep(4.5,4.92,t)*(1-smoothstep(7.5,8.65,t))
	_light(gem.x,gem.y,45+heat*34,Color("9333ee"))
	var outline:=PackedVector2Array([gem+Vector2(0,-23),gem+Vector2(12,-6),gem+Vector2(8,12),gem+Vector2(0,21),gem+Vector2(-12,5),gem+Vector2(-10,-11)])
	c.draw_colored_polygon(outline,Color("291639"))
	c.draw_colored_polygon(PackedVector2Array([outline[0],outline[1],gem,outline[5]]),Color("823bc4"))
	c.draw_colored_polygon(PackedVector2Array([outline[1],outline[2],outline[3],gem]),Color("511f72"))
	c.draw_polyline(outline,Color("c27cff"),1.1)
	if t<0.7: return
	var approach:=smoothstep(0.7,4,t)
	var away:=smoothstep(7.1,9,t)
	var pos:=gem+Vector2(lerpf(-490,-133,approach)+236*away,-79+sin(t*3)*3-64*away)
	var frame:int=[0,1,2,3,4,5,2,1][int(t*10)%8]
	var line:int=[63,63,49,49,39,39][frame]
	var tilt:=0.44*smoothstep(2.9,4,t)-0.85*away
	# Local sprite pixels, mirrored into the common gem/dragon coordinate system.
	var jaw:=smoothstep(3.46,4,t)*(1.0-smoothstep(6.96,7.23,t))
	var tip:=Vector2(-67,0)
	var hinge:=Vector2(-51,-1)
	var lower:=hinge+(tip-hinge).rotated(-0.49*jaw)
	var tint:=Color(1,1,1,1-away)
	c.draw_set_transform(origin+pos*scale,tilt,Vector2(-scale,scale)*0.82)
	c.draw_texture_rect_region(DRAGON,Rect2(-96,-line,192,85),Rect2(frame%2*192,frame/2*85,192,85),tint)
	if jaw>0:
		c.draw_colored_polygon(PackedVector2Array([tip,hinge,lower]),Color("450f1b"))
		c.draw_line(hinge,lower,Color("510f1d"),4.0,true)
		c.draw_line(hinge,lower,Color("c74025"),2.1,true)
		c.draw_line(hinge,tip,Color("75182a"),1.4,true)
		if jaw>0.45:
			for n in 3:
				var tooth:=tip.lerp(hinge,0.2+n*0.17)
				c.draw_line(tooth,tooth+Vector2(0,1.35),Color("fff1bb"),1.0)
	var center:=tip.lerp(lower,0.48)
	var mouth:=pos+(center*Vector2(-0.82,0.82)).rotated(tilt)
	c.draw_set_transform(origin,0,Vector2.ONE*scale)
	if jaw>0: _light(mouth.x,mouth.y,15,Color(1,0.44,0.04,jaw*0.84))
	var power:=smoothstep(3.94,4.19,t)*(1.0-smoothstep(6.67,6.96,t))
	if power>0:
		var reach:=smoothstep(3.94,4.55,t)
		var side:=mouth.direction_to(gem).orthogonal()
		for layer in 3:
			var ribbon:=PackedVector2Array()
			for k in 2:
				for n in 20:
					var u:=float(n if k==0 else 19-n)/19.0*reach
					var p:=mouth.lerp(gem,u)+side*sin(PI*u)*(sin(14*u-t*18)*2-3)
					var r:=(1.65+u*6.4)*(1.0+0.15*sin(32*u-t*19))*power
					ribbon.append(p+side*r*(1.0-layer*0.33)*(1 if k==0 else -1))
			if reach>0.005 and power>0.015:
				c.draw_colored_polygon(ribbon,[Color("fa4205db"),Color("ff9812"),Color("fff9a8")][layer])
	if heat>0:
		_light(gem.x,gem.y,52,Color(1,0.36,0.01,heat))
		for j in 24:
			var u:=fposmod(t*1.6+j*0.618,1)
			var p:=gem+Vector2((j%9-4)*9*u,-u*(26+j%6*7)+33*u*u)
			c.draw_circle(p,0.6+1.6*(1-u),Color(1,0.73,0.18,heat*(1-u)))

func _legend()->void:
	var ember:=Vector2(4,-12)
	c.draw_texture_rect_region(World.FIRE_BASE,Rect2(ember-Vector2(20,18.5),Vector2(40,28)),Rect2(160,0,80,56))
	var phase:=t*14
	for j in 2:
		c.draw_texture_rect_region(World.FIRE_FLAME,Rect2(ember-Vector2(13,33),Vector2(26,39)),Rect2((int(phase)+j)%16*48,144,48,72),Color(1,1,1,1.0 if j==0 else fposmod(phase,1)))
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
	var gate:=Vector2(0.12,-0.32)*c.size/scale
	_person("explorer",x,4,2,t<4,true,Vector2(x+7,-11) if t>=4 else Vector2.INF)
	_person("guard",x-25,15,2,t<4,true)
	var source:=Vector2(x+7,-11)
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
	time_s=clock
	var s := c.size
	var u := t / SHOT
	_land(s,u)
	match shot:
		0: _build()
		1: _raid()
		2: _joke()
		3: _explore()
		4: _legend()
		5: _answer()
		6: _harvest()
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
	var phase:=clock/SHOT
	var p:=Vector2(c.size.x*lerpf(1.09,0.26,phase),c.size.y*(0.216+0.012*sin(TAU*phase*2)))
	var frame:int=[0,1,2,3,4,5,2,1][int(clock*10)%8]
	var line:int=[63,63,49,49,39,39][frame]
	var factor:=scale*lerpf(0.52,0.22,phase)
	var fade:=1.0-smoothstep(0.67,0.77,phase)
	if fade>0:
		c.draw_texture_rect_region(DRAGON,Rect2(p-Vector2(96,line)*factor,Vector2(192,85)*factor),Rect2(frame%2*192,frame/2*85,192,85),Color(1,1,1,fade))
