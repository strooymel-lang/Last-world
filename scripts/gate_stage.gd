extends RefCounted
const SKY=preload("res://assets/dusk.webp")
const FACES=preload("res://assets/ultra_people.png")
const HALO=preload("res://assets/glow.png")
const FIRE=preload("res://assets/b_campfire.png")
const Rig=preload("res://scripts/resident_rig.gd")
var rig=Rig.new()
var c
var time:=0.0
var zoom:=1.0
var offset:=Vector2.ZERO
var unit:=1.0
var anchor:=Vector2.ZERO
var hand:=Vector2.ZERO
var camp:=false
const LINES=[
	[0.1,2.0,"ГОЛОС ЗА ВРАТАМИ","Эйден… Иди сюда."],
	[2.05,3.8,"ЭЙДЕН","Рейнар? Ты где?"],
	[3.85,6.17,"ГОЛОС ЗА ВРАТАМИ","Я здесь. За воротами."],
	[6.22,7.89,"ЭЙДЕН","Это же его плащ…"],
	[8.12,9.43,"ЭЙДЕН","Ещё тёплый."],
	[10.34,13.47,"ЭЙДЕН","Рейнар! Ты зачем звал меня к вратам?"],
	[13.66,17.42,"РЕЙНАР","Погоди. Я весь вечер у костра."],
	[17.61,18.48,"ЭЙДЕН","Тогда…"],
	[18.56,21.65,"ГОЛОС ЗА ВРАТАМИ","Эйден… Открой."]]
func line(t:float)->int:
	for i in LINES.size():
		if t>=LINES[i][0] and t<LINES[i][1]: return i
	return -1
func place_at(p:=Vector2.ZERO,r:=0.0,s:=Vector2.ONE)->void:
	c.draw_set_transform(offset+p*zoom,r,s*zoom)
func draw_set_transform(p:Vector2,r:float,s:=Vector2.ONE)->void:
	place_at(anchor+p*unit,r,s*unit)
func draw_texture_rect_region(tex,dst,src,col:=Color.WHITE)->void:
	c.draw_texture_rect_region(tex,dst,src,col)
func glow(p:Vector2,w:float,h:float,col:Color)->void:
	place_at(p)
	c.draw_texture_rect_region(HALO,Rect2(-w,-h,2*w,2*h),Rect2(0,0,96,96),col)
func dot(p:Vector2,r:float,col:Color)->void:
	place_at(p)
	c.draw_circle(Vector2.ZERO,r,col)
func seg(a:Vector2,b:Vector2,w:float,col:Color)->void:
	place_at()
	c.draw_line(a,b,col,w)
func ramp_at(a:float,b:float)->float:
	return smoothstep(a,b,time)
func cloth(p:Vector2,side:float,length:float,width:float,drag:float)->void:
	var last:=p
	for j in 9:
		var u:float=(j+1)/9.0
		var point:=p+Vector2(side*(sin(time*5.2-u*3)*6+drag)*u,length*u)
		seg(last,point,width*(1.0-0.42*u),Color("63172c"))
		seg(last+Vector2(3,0),point+Vector2(3,0),width*0.57,Color("be3637"))
		if j==6: seg(point-Vector2(width*0.29,0),point+Vector2(width*0.29,0),3,Color("ffbf52"))
		last=point
func actor(p:Vector2,dir:float,scout:bool,distance:float,speed:float,kneel:float,reach:float,speak:float,look:float)->void:
	anchor=p
	unit=9.0 if scout else 8.5
	rig.row=5 if scout else 4
	rig.side=dir
	rig.origin=Vector2.ZERO
	var phase:=fposmod(distance/(unit*16.0),1.0)
	var beat:=cos(phase*TAU)*speed
	var phrase:=Rig.emphasis(time,dir)
	var gesture:=phrase*(1.0-speed)*(1.0-kneel)
	var tilt:=0.073*speed+0.65*kneel+0.034*gesture
	var hip:=Vector2(-1.3*kneel,-7.6-pow(sin(phase*TAU),2)*speed*0.54+4.4*kneel)
	var shoulder:=hip+Vector2(0,-6.1+sin(time*3+dir)*0.23).rotated(tilt)
	var neck:=shoulder+Vector2(0,-1.7).rotated(tilt)
	var wrist:=shoulder+Vector2(-1.5+beat*3.1,6.3-absf(beat))
	var offer:=reach if time<9.8 and not camp else reach*(0.24+0.76*phrase)
	wrist=wrist.lerp(shoulder+Vector2(5.4,1.75+0.7*cos(time*2.8)),offer)
	if camp: wrist=wrist.lerp(shoulder+Vector2(4.6,2.5),gesture*0.56)
	wrist=wrist.lerp(Vector2(7.5,-4.8),kneel)
	hand=p+rig.at(wrist)*unit
	glow(p+Vector2(0,10),137,31,Color(0,0,0,0.84))
	if scout: cloth(p+rig.at(neck)*unit,-dir,109,54,51)
	rig.arm(self,shoulder+Vector2(2.5,0),shoulder+Vector2(2.5-beat*3.1,6.7-absf(beat)-1.5*gesture),0.85,0.7)
	for i in 2:
		var ph:=fposmod(phase+i*0.5,1.0)
		var side:=1.0 if i==0 else -1.0
		var foot:Vector2=Rig.foot(ph,Vector2.RIGHT,16,0)*speed+Vector2(side*(1.8*(1-speed)+kneel),0)
		rig.leg(self,hip+Vector2(side,0),foot,1,0.26*maxf(0,-sin(ph*TAU))*speed,0.73 if i==0 else 1.0)
	rig.part(self,0,(hip+shoulder)*0.5,tilt,Vector2(13.5,12.2))
	var angle:=0.55*tilt+look+0.045*gesture*sin(time*4)
	draw_set_transform(rig.at(neck),angle*dir,Vector2(dir,1))
	c.draw_texture_rect_region(FACES,Rect2(-7.44,-10.81,14.88,11.81),Rect2(17,1607 if scout else 1287,34,27))
	if speak>0.22:
		c.draw_circle(Vector2(3.35 if scout else 2.45,-1.83),0.36+speak*0.3,Color("642721"))
	rig.arm(self,shoulder+Vector2(-1.8,0),wrist,1,1)
func sparks(pos:Vector2,hot:bool)->void:
	for i in 33:
		var u:=fposmod(time*(0.24+0.013*(i%9))+i*0.618,1.0)
		var drift:=sin(i*4.3+u*5.0)*u*55+i%11*6-30
		var v:=pos+Vector2(drift,-u*(145+i%8*18))
		var ink:=Color("ffb448") if hot else Color("81fcff")
		ink.a=sin(PI*u)
		dot(v,1+i%3,ink)
func paint(canvas,t:float,view:Vector2)->void:
	c=canvas
	time=t
	camp=t>=9.8 and t<20.0
	var z:=1.0+ramp_at(2,5)*0.31+ramp_at(5.4,7)*0.42
	var focus:=Vector2(673+ramp_at(2,6)*166,330+ramp_at(2,6)*88)
	if camp:
		z=1.07+0.48*ramp_at(11,14)+0.1*ramp_at(15,18)
		focus=Vector2(644,390)
	if t>=20:
		z=1.85+0.42*ramp_at(20,22)
		focus=Vector2(1060,248)
	zoom=minf(view.x/1280,view.y/720)*z
	offset=view*0.5-focus*zoom
	place_at()
	c.draw_texture_rect_region(SKY,Rect2(-815,-60,2270,817),Rect2(10,4 if camp else 448,1754,432),Color("d4b8af") if camp else Color.WHITE)
	if camp:
		c.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
		c.draw_rect(Rect2(Vector2.ZERO,view),Color("10163742"))
	var wave:=0.5+0.5*sin(t*9)
	if not camp:
		var center:=Vector2(1072,185)
		glow(center,216,259,Color(0.1,0.84,1,0.14+wave*0.12))
		for j in 3:
			var pt:=center+Vector2((j-1)*76,abs(j-1)*34-55)
			var strength:=ramp_at(0.38+j*3.93,0.79+j*3.93) if j!=2 else 0.0
			dot(pt,12,Color("12223c"))
			if strength>0:
				glow(pt,85,90,Color(1,0.52,0.09,strength))
				dot(pt,7+2*wave,Color(1,0.89,0.55,strength))
		sparks(Vector2(1068,441),false)
		if t>=20:
			var a:=ramp_at(20.24,21.6)
			seg(Vector2(1072,188),Vector2(1072,188+a*270),a*6+0.1,Color("eaffff"))
			glow(Vector2(1072,304),85,295,Color(0.32,0.87,1,a))
		else:
			var x:=197+286*ramp_at(0,2.14)+317*ramp_at(3.14,5.63)
			var speed:=minf(1.0,((ramp_at(0,0.35)-ramp_at(1.82,2.14))+(ramp_at(3.14,3.5)-ramp_at(5.25,5.63))))
			var k:=ramp_at(5.55,6.25)-ramp_at(6.4,7.15)
			var talking:=float(line(t) in [1,3,4])*(0.5+0.5*sin(t*24))
			actor(Vector2(x,508),1,false,x-197,speed,k,ramp_at(6.3,6.9),talking,0.27*ramp_at(4.5,5.5)-0.25*ramp_at(8.7,9.3))
			cloth(Vector2(864,467) if t<6.25 else hand,1,47,24,7)
	else:
		var x:=87+411*ramp_at(9.8,12.17)
		var talk:=float(line(t) in [5,7])*(0.5+0.5*sin(t*24))
		var reply:=float(line(t)==6)*(0.5+0.5*sin(t*20))
		var jump:=ramp_at(18.64,18.98)-ramp_at(19.05,19.5)
		actor(Vector2(796+44*ramp_at(18.64,19.17),517-21*jump),-1,true,0,0,0,ramp_at(13.8,14.3)-ramp_at(16.7,17.25),reply,0.15*sin(t*3)*reply-0.26*jump)
		actor(Vector2(x,517),1,false,x-87,ramp_at(9.8,10.15)-ramp_at(11.82,12.17),0,ramp_at(11.63,12.2),talk,-0.23*jump)
		var fall:=clampf((t-18.87)*2.3,0,1)
		cloth(hand+Vector2(34*fall,94*fall*fall),1,47-29*fall,24,9)
		var f:=Vector2(650,532)
		glow(f,340,237,Color(1,0.46,0.08,0.46+wave*0.15))
		place_at(f)
		c.draw_texture_rect_region(FIRE,Rect2(-90,-134,180,180),Rect2(int(t*9)%3*32,0,32,32))
		for j in 17:
			var u:=fposmod(t*(1.9+j%3*0.19)+j*0.381,1)
			var dx:=(j%7-3)*7*(1-u)+sin(t*7+j)*6
			var flame:=f+Vector2(dx,-24-u*(42+j%4*10))
			var tint:=Color("ffe994").lerp(Color("f96514"),u)
			tint.a=1-u*u
			dot(flame,11*(1-u)+1,tint)
		sparks(f-Vector2(0,34),true)
	for i in 39:
		var v:=Vector2(fposmod(i*113.4+t*(9+i%9),1440),fposmod(i*331.9-t*10,660))
		dot(v,1.5,Color(1,0.87,0.49,0.5+0.45*sin(i+t*2)))
	c.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	c.draw_rect(Rect2(Vector2.ZERO,view),Color(0,0,0,maxf(1-ramp_at(0,0.35),maxf(1-smoothstep(0,0.32,absf(t-9.8)),ramp_at(21.54,22)))))
	c=null
