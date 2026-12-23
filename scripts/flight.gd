extends RefCounted

const GRAVITY := 880.0

static func point(start: Vector2, finish: Vector2, time: float, duration: float) -> Vector2:
	return start.lerp(finish,time/duration) + Vector2.UP*(GRAVITY*0.5*time*(duration-time))


static func draw(c: CanvasItem, start: Vector2, finish: Vector2, time: float, duration: float, volley:=false) -> void:
	var tip := point(start,finish,time,duration)
	var tangent := ((finish-start)/duration + Vector2.DOWN*GRAVITY*(time-duration*0.5)).normalized()
	var side := tangent.orthogonal()
	var tail := tip-tangent*(30 if volley else 22)
	var behind:=point(start,finish,maxf(0,time-(0.10 if volley else 0.045)),duration)
	c.draw_line(behind,tip,Color(1,0.79,0.33,0.42 if volley else 0.23),4 if volley else 2)
	if volley:
		c.draw_line(tail,tip,Color("965113"),6)
		c.draw_line(tail,tip,Color("ffe299"),4)
		c.draw_circle(tip,3,Color("fffce0"))
	c.draw_line(tail,tip,Color("341d14"),2.6)
	c.draw_line(tail,tip,Color("f5c776"),1.2)
	for signum in [-1,1]:
		var wing: Vector2 = side*signum
		c.draw_line(tail+wing*2.2,tail+tangent*5,Color("ffefe1"),1.5)
		c.draw_line(tip-tangent*5+wing*2,tip,Color("cfebff"),1.6)
