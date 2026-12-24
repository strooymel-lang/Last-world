extends RefCounted
# Семь рядов профессий, по пять действий и четыре фазы каждого.
const ROLES := {"archer":0,"hunter":5,"farmer":1,"fisher":1,"builder":2,"miner":3,"explorer":4,"gatherer":5,"none":5,"swordsman":6,"guard":6,"spearman":6}
const ART := {"house":0,"townhall":3,"barracks":4,"tower":5,"well":6,"mine":7,"campfire":8}
const WIDTH := [150,190,180,190,190,48,80,190,76,52,62,106]
const HEIGHT := [108,118,134,134,118,134,110,120,98,114,82,86]
var people: Texture2D = load("res://assets/ultra_people.png")
var village: Texture2D = load("res://assets/ultra_village.png")

func region(index: int) -> Rect2:
	return Rect2(192*(index%3)+(192-WIDTH[index])/2,136*(index/3)+135-HEIGHT[index],WIDTH[index],HEIGHT[index])


func sprite(canvas: CanvasItem, index: int, feet: Vector2, size: Vector2, flip := false, tint := Color.WHITE, progress:=1.0) -> void:
	var src:=region(index)
	var fraction:=clampf(progress,0.02,1.0)
	src.position.y+=src.size.y*(1.0-fraction)
	src.size.y*=fraction
	size.y*=fraction
	var dest := Rect2((feet-Vector2(size.x/2,size.y)).round(),size)
	if flip:
		dest.size.x *= -1
	canvas.draw_texture_rect_region(village,dest,src,tint)


func person(canvas: CanvasItem, job: String, feet: Vector2, action: int, phase: int, left: bool, wet := false, sheet:Texture2D=null, tint:=Color.WHITE) -> void:
	var row := int(ROLES.get(job,5))*5+action
	var dest := Rect2(feet.round()+Vector2(-14,-28),Vector2(-35 if left else 35,28))
	if left:
		dest.position.x -= 7
	var src := Rect2(phase*80,row*64,80,64)
	canvas.draw_texture_rect_region(sheet if sheet!=null else people,dest,src,Color("bfe2ff") if wet else tint)
	if job=="spearman" and not wet and tint.a>0.99:
		var side := -1 if left else 1
		var base := feet+Vector2(4*side,-10)
		var tip := base+Vector2(15*side,-4) if action==2 else base+Vector2(3*side,-18)
		canvas.draw_line(base-(tip-base)*0.4,tip,Color("b4824d"),1.7)
		canvas.draw_line(tip,tip+(tip-base).normalized()*4,Color("dfedff"),2.5)
