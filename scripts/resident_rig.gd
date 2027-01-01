extends RefCounted

# Local coordinates are in world pixels relative to the feet, facing right.
# One renderer per world. Only locomotion state lives on the actor.
const PARTS:=preload("res://assets/npc_parts.png")
const Items:=preload("res://scripts/items.gd")
const TRADE:={"builder":0,"miner":1,"farmer":2,"fisher":3,"explorer":4,"hunter":5,"archer":6,"swordsman":7,"guard":7,"spearman":8}
const HEAD_X:=[34,33,35,35,34,34,35]
var origin:Vector2
var side:float
var row:int
var tier:int
var small:bool
var front_boot:=false
var cinema:=false
var beam_load:=false   # в заставке строитель несёт балку, а не ящик
var second_grip:=Vector2.INF

# The planted foot travels exactly opposite to the body. The free foot starts
# and lands with the same ground velocity and clears the floor between contacts.
static func foot(phase:float, heading:Vector2, span:float, run:float)->Vector2:
	var swing:=maxf(0.0,phase*2.0-1.0)
	var advance:=span*(0.25-phase+smoothstep(0.0,1.0,swing))
	var lift:=sin(PI*swing)*lerpf(0.61,1.0,absf(heading.x))*(1.12-0.24*swing)
	return heading*advance-Vector2(0,(2.15+run*1.3)*lift*lift)

# Two equal links. Clamp at full extension so near-collinear poses stay finite.
static func emphasis(clock:float,seed_value:float)->float:
	var f:=fposmod(clock+seed_value*0.71,3.8)
	var open:=smoothstep(0.0,0.42,f)*(1.0-smoothstep(0.92,1.61,f))
	var reply:=smoothstep(2.22,2.52,f)*(1.0-smoothstep(2.68,3.22,f))
	return open+0.58*reply

static func joint(start:Vector2,end:Vector2,length:float,bend:float)->Vector2:
	var d:=end-start
	var half:=d.length_squared()*0.25
	var offset:=sqrt(maxf(0.0,length*length-half))
	return (start+end)*0.5+d.orthogonal().normalized()*offset*bend

func at(p:Vector2)->Vector2:
	return origin+Vector2(p.x*side,p.y)

func part(c,col:int,p:Vector2,angle:float,size:Vector2,light:=1.0)->void:
	c.draw_set_transform(at(p),angle*side,Vector2(side,1))
	c.draw_texture_rect_region(PARTS,Rect2(-size/2,size),Rect2(col*32,row*32,32,32),Color(light,light,light))

func link(c,col:int,a:Vector2,b:Vector2,width:float,light:float)->void:
	var d:=b-a
	part(c,col,(a+b)*0.5,d.angle()-PI/2,Vector2(width,(d.length()+2.3)*1.34),light)

func leg(c,hip:Vector2,ankle:Vector2,bend:float,toe:float,light:float)->void:
	if small:   # на отдалении колено не различить: одна деталь вместо двух
		link(c,1,hip,ankle,11.4,light)
		part(c,10 if front_boot else 3,ankle,toe,Vector2(9,6.4),light)
		return
	var knee:=joint(hip,ankle,4.55,bend)
	link(c,1,hip,knee,11.8,light)
	link(c,2,knee,ankle,11.1,light)
	part(c,10 if front_boot else 3,ankle,toe,Vector2(9,6.4),light)

func arm(c,shoulder:Vector2,hand:Vector2,bend:float,light:float)->void:
	if small:
		link(c,4,shoulder,hand,9.8,light)
		return
	var elbow:=joint(shoulder,hand,3.85,bend)
	link(c,4,shoulder,elbow,10.4,light)
	link(c,5,elbow,hand,9.0,light)
	part(c,6,hand,0,Vector2(8,8),light)

func head(c,v,neck:Vector2,angle:float,back:bool,front:bool)->void:
	if back and tier>0:
		part(c,9,neck-Vector2(0,5),angle,Vector2(15,14))
	else:
		var hd:=tier>0
		var role:int=G.Ultra.ROLES.get(v.prof,5)
		var tex:Texture2D=c.province.skin(v) if not hd else (G.ultra.people if G.ultra!=null else preload("res://assets/ultra_people.png"))
		var area:=Rect2(HEAD_X[role]-17,role*320+7,34,27) if hd else Rect2(0,24 if back else (0 if front else 48),16,10)
		var size:=Vector2(14.875,11.81) if hd else Vector2(16,10)
		var flip:float=-side if not hd and not front and not back else side
		c.draw_set_transform(at(neck),angle*side,Vector2(flip,1))
		c.draw_texture_rect_region(tex,Rect2(Vector2(-size.x*0.5,-size.y+1),size),area)
	if v.female and tier>0:
		part(c,8,neck+Vector2(-0.5 if back else -4.7,1.9),0.15+angle*1.7,Vector2(9,9))

static func attack_grip(v)->Vector2:
	var distance:=5.0
	var phase:float=1.0-v.swing/0.28
	if v.prof=="spearman" or v.tools.has("spear"):
		distance+=4.2*sin(PI*phase)
	elif v.prof=="hunter":
		distance+=2.5*sin(PI*phase)
	return Vector2(0,-11)+v.aim*distance

func task(c,v)->void:
	var beat:=sin(float(v.frame)*TAU/6.0+v.id)*0.5+0.5
	var direction:= -1.0 if v.dir==2 else 1.0
	var contact:Vector2
	var tilt:=0.0
	match v.work_kind:
		"farm_harvest","farm_plant","fire","loot","lane":
			tilt=0.12+beat*0.42
			contact=Vector2(4.0+beat*3,-7.0+beat*3)
		"drink","eat":
			contact=Vector2(4.0-beat,-10.0-beat*5.0)
			tilt=0.07*beat
		"warm":
			contact=Vector2(5.4,-10.0-beat*1.6)
		"repair","tame","fish":
			contact=Vector2(4.5,-9.0-beat*2)
			tilt=0.12*beat
		_:
			draw(c,v)
			return
	contact.x*=direction
	draw(c,v,v.pos+contact,direction,tilt)

func draw(c,v,grip:=Vector2.INF,work_side:=1.0,lean:=0.0)->void:
	origin=v.pos
	row=TRADE.get(v.prof,9)
	tier=2 if cinema else G.texture_slot()
	small=c.far_view()
	var working:=grip!=Vector2.INF
	var attacking:bool=v.swing>0 and not working
	var walking:bool=v.travelling and v.state in ["walk","hunt"] and not working
	var weight:float=1.0 if walking else (v.step_weight if v.state=="idle" else 0.0)
	var heading:Vector2=v.step_dir if weight>0 else [Vector2.DOWN,Vector2.UP,Vector2.LEFT,Vector2.RIGHT][v.dir]
	side=work_side if working else (signf(heading.x) if absf(heading.x)>0.1 else float(v.facing))
	if side==0: side=1
	heading.x*=side
	var back:=heading.y < -0.68
	var front:=absf(heading.x)<0.45
	front_boot=front
	var profile:=absf(heading.x)
	var run:float=clampf((v.pace-54.0)/28.0,0,1)
	var phase:float=fposmod(v.gait-(1.0-c.blend)*v.phase_delta,1.0) if walking else v.gait
	var a:=phase*TAU
	var beat:=cos(a)*weight
	var bob:=sin(a)*sin(a)*weight*(0.59+0.58*run)*lerpf(0.5,1.0,profile)
	var amount:=0.6 if not cinema and G.settings.motion==0 else 1.0
	var breath:float=sin(c.time_s*(2.5+(v.id%5)*0.09)+v.id*2.73)*0.28*(1-weight)*amount
	var carrying:bool=v.goal=="build" and v.state=="walk" and v.gdata.get("cargo",false)
	var talk:bool=v.state=="talk" and v.say_t>0
	var gesture:float=emphasis(c.time_s,v.id)*amount*minf(1,v.say_t*5) if talk else 0
	if attacking: lean+=0.2*sin(PI*(1.0-v.swing/0.28))
	var tilt:=lean+amount*(weight*profile*(0.07+run*0.15)+0.035*beat+gesture*0.06)
	if carrying: tilt-=0.1
	var pelvis:=Vector2(0.35*sin(a)*weight*(1-profile),-7.45-bob)
	var shoulders:=pelvis+Vector2(0,-6.1-breath).rotated(tilt)
	var neck:=shoulders+Vector2(0,-1.65).rotated(tilt)
	var spread:=lerpf(2.45,1.65,profile)
	var near_side:float=-1 if back else 1
	var far_hand:=shoulders+Vector2(4.8-profile*3.2-beat*(3.2+run)*profile,6.0-absf(beat)*1.0+beat*(1-profile)*1.1)
	var hand:=shoulders+Vector2(-4.8+profile*3.5+beat*(3.25+run)*profile,6.1-absf(beat)*1.0-run*1.5-beat*(1-profile)*1.1)
	var box:=pelvis+Vector2(4.4*profile,-2.4)
	if working:
		hand=Vector2((grip.x-origin.x)*side,grip.y-origin.y)
		far_hand=hand+Vector2(0.8,-1.1) if second_grip==Vector2.INF else Vector2((second_grip.x-origin.x)*side,second_grip.y-origin.y)
	elif attacking:
		var reach:=attack_grip(v)
		hand=Vector2(reach.x*side,reach.y)
		far_hand=hand+Vector2(0,1.6) if v.prof!="archer" else Vector2(0,-13)
	elif carrying:
		hand=box+Vector2(-4.8,2.4)
		far_hand=box+Vector2(4.8,2.4)
	elif talk:
		hand=hand.lerp(shoulders+Vector2(4.35*profile-1.6*(1-profile),1.25+0.56*cos(c.time_s*4)),gesture)
		far_hand+=Vector2(0.8,-1.45)*gesture
	elif v.prof in ["archer","spearman"]:
		hand=shoulders+Vector2(3+beat*0.7,3.5)
	if not small or front or carrying: arm(c,shoulders+Vector2(2.75,0),far_hand,0.85,0.74)
	for i in 2:
		var sign_x:float=(1 if i==0 else -1)*near_side
		var p:=fposmod(phase+i*0.5,1.0)
		var foot_pos:=foot(p,heading,v.step_span,run)*weight
		# Keep the planted step at full speed through mid-stance, rolling the
		# heel and toe at the limits so a vertical stride cannot stretch the shin.
		var depth:=absf(foot_pos.y)
		if depth>2.4:
			foot_pos.y=signf(foot_pos.y)*(2.4+1.05*tanh((depth-2.4)/1.05))
		var ankle:=Vector2(sign_x*spread*(1.0-profile*weight),0.45)+foot_pos
		var toe:=maxf(0,-sin(p*TAU))*sin(p*TAU+PI/2)*0.32*weight*profile
		leg(c,pelvis+Vector2(sign_x*spread*0.65,0),ankle,lerpf(sign_x*0.25,1.0,profile),toe,0.75 if i==0 else 1.0)
	part(c,7 if back else 0,(pelvis+shoulders)*0.5,tilt,Vector2(13.5,12.2))
	head(c,v,neck,tilt*0.43+gesture*0.07,back,front)
	if carrying:
		c.draw_set_transform(at(box),tilt*side*0.5)
		if beam_load:
			c.draw_rect(Rect2(-19,-1,38,6),Color("3b211d"))
			c.draw_rect(Rect2(-18,0,36,4),Color("a96635"))
			c.draw_rect(Rect2(-18,0,36,1.2),Color("d5955d"))
		else:
			c.draw_rect(Rect2(-5.5,-3.5,11,7),Color("482a20"))
			for j in 3: c.draw_rect(Rect2(-5,-3+j*2,10,1.65),Color("c1864e"))
			for x in [-4,3]: c.draw_rect(Rect2(x,-3,1.3,6),Color("6d432b"))
		part(c,6,far_hand,0,Vector2(8,8))
	arm(c,shoulders-Vector2(1.2 if working or attacking else 2.95,0),hand,-0.93,1.0)
	c.draw_set_transform(Vector2.ZERO)
	if not cinema and not working and not carrying and not attacking and v.prof in ["spearman","archer"]:
		var spear:bool=v.prof=="spearman"
		Items.draw(c,"spear" if spear else "bow",at(hand),side*(0.19+beat*0.09),26 if spear else 15,Color.WHITE,side<0)
