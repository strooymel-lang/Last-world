extends Node2D
var menu:=false
var clock:=0.0
var world
func _process(dt:float)->void:
	if world!=null and (world.frozen or world.speed<=0): return
	clock+=dt
	var period:=26.0 if menu else 178.0
	var t:=fmod(clock,period)
	visible=t<16
	if not visible: return
	var screen:=get_viewport_rect().size
	var u:=t/16
	var near:=sin(PI*u)
	position=screen*Vector2(1.26-1.52*u,0.22+near*0.12+sin(u*TAU)*0.06)
	scale=Vector2.ONE*screen.x/1280*(0.52+near*(0.95 if menu else 1.34))
	modulate=Color(1,1,1,smoothstep(0,0.16,near)*(0.92 if menu else 0.79))
	rotation=0.06*cos(u*TAU)
	queue_redraw()

func patch(points:Array,c:String)->void:
	draw_colored_polygon(PackedVector2Array(points),Color(c))

func wing(far:bool)->void:
	var lift:=sin(clock*3.6+(0.23 if far else 0.0))
	var root:=Vector2(1,-6)
	var elbow:=Vector2(-18,-53-34*lift)
	var tip:=Vector2(22,-86-68*lift)
	var last:=elbow
	for i in range(5):
		var rib:=tip+Vector2(i*22,i*(12+6*lift))
		var web:=(last+rib)*0.5+Vector2(-8,12)
		patch([root,last,web],"5a1e30" if far else "b43123")
		patch([root,web,rib],"6c2632" if far else "e46828")
		draw_line(root,rib,Color("592029"),2)
		last=rib
	draw_polyline(PackedVector2Array([root,elbow,tip]),Color("621925"),6)
	draw_polyline(PackedVector2Array([root,elbow,tip]),Color("ee8734"),2)

func _draw()->void:
	wing(true)
	var prev:=Vector2(17,1)
	for i in range(1,19):
		var next:=Vector2(17+i*7,1+sin(clock*2-i*0.31)*i*0.94)
		draw_line(prev,next,Color("81232a"),18-i*0.9)
		draw_line(prev+Vector2(0,4),next+Vector2(0,4),Color("e88338"),5-i*0.23)
		if i%2: patch([prev,next,prev+Vector2(6,-15+i*0.6)],"507c52")
		prev=next
	for x in [-25,16]:
		var ankle:=Vector2(x+10,22+sin(clock*3.6)*3)
		draw_line(Vector2(x,0),ankle,Color("641924"),8)
		draw_line(ankle,ankle+Vector2(-11,2),Color("cf7635"),3)
	patch([Vector2(-70,-14),Vector2(-33,-8),Vector2(4,-20),Vector2(41,1),Vector2(-9,17),Vector2(-47,6)],"8c2326")
	patch([Vector2(-69,-7),Vector2(-17,8),Vector2(38,1),Vector2(-9,17),Vector2(-48,6)],"ed8737")
	for x in range(-65,-17,8):
		patch([Vector2(x,-6),Vector2(x+10,-5),Vector2(x+12,-23)],"386f50")
	patch([Vector2(-98,-12),Vector2(-85,-14),Vector2(-74,-26),Vector2(-50,-14),Vector2(-70,-2),Vector2(-95,-4)],"b43724")
	patch([Vector2(-78,-21),Vector2(-47,-34),Vector2(-68,-16)],"edb966")
	draw_line(Vector2(-94,-7),Vector2(-72,-8),Color("380f22"),2)
	draw_circle(Vector2(-79,-15),2.8,Color("b4fc61"))
	wing(false)
