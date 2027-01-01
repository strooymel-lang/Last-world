extends RefCounted

# Local coordinates in a 64-unit footprint. Zero is the ground under the supports.
const INK:=Color("2a2221")
const WOOD:=Color("846048")
const STONE:=Color("857b70")
const MOSS:=Color("778044")
const TYPES:=[5,7,8,11,12,13,15]

func beam(w,a:Vector2,b:Vector2,width:float,tone:=WOOD)->void:
	w.draw_line(a,b,INK,width+1.6)
	w.draw_line(a,b,tone,width)
	w.draw_line(a+Vector2.UP,b+Vector2.UP,tone.lightened(0.23),0.8)

func brick(w,x:float,y:float,width:float,tone:Color)->void:
	w.draw_rect(Rect2(x,y,width,5),INK)
	w.draw_rect(Rect2(x+0.6,y+0.5,width-1,4),tone)
	w.draw_line(Vector2(x+1,y+1),Vector2(x+width-1,y+1),tone.lightened(0.28),0.75)

func masonry(w,x:int,y:int,rows:int,count:int)->void:
	for row in rows:
		for col in count:
			if row==rows-1 and col%3==1: continue
			var stone:=STONE.darkened(0.08*((row*7+col*3)%5))
			brick(w,x+col*9+(row%2)*2,y-row*5-5,9,stone)

func wheel(w,p:Vector2,r:float)->void:
	for j in 7:
		var ray:=Vector2.from_angle(0.45+j*TAU/8)
		beam(w,p,p+ray*r,1.4)
	w.draw_arc(p,r,0.18,5.46,18,INK,5)
	w.draw_arc(p,r,0.18,5.46,18,WOOD,2.7)
	w.draw_arc(p,r+1,0.2,5.4,18,Color("968977"),1)
	w.draw_circle(p,3,INK)
	w.draw_circle(p,1.8,Color("b38c5c"))

func roof(w,start:Vector2,cloth:bool)->void:
	for j in 10:
		if j==7 or j==2: continue
		var p:=start+Vector2(j*5,2*sin(j*0.68))
		var end:=p+Vector2(-5,10+(j*7)%6)
		var hue:=Color("925034") if cloth and j%2==0 else (Color("baa477") if cloth else WOOD.darkened(0.1*(j%3)))
		w.draw_colored_polygon(PackedVector2Array([p,p+Vector2(5,0),end+Vector2(5,-2),end+Vector2(2,2),end]),hue)
		w.draw_line(p,end,INK,0.85)
	beam(w,start,start+Vector2(48,-1),2.3)

func paint(w,index:int,at:Vector2,width:float)->void:
	w.draw_set_transform(at,0,Vector2(width/64,width/275))
	w.draw_circle(Vector2.ZERO,28,Color("231e1891"))
	w.draw_set_transform(at,0,Vector2.ONE*width/64)
	match index:
		5:
			masonry(w,-18,0,9,4)
			for j in 3:
				w.draw_rect(Rect2(-4,-30+j*4,5,4),INK)
			beam(w,Vector2(-17,-39),Vector2(-19,-56),4)
			beam(w,Vector2(14,-40),Vector2(16,-47),4)
			beam(w,Vector2(-21,-55),Vector2(9,-43),3)
			beam(w,Vector2(-20,-40),Vector2(21,-40),3)
			for j in 4: brick(w,-22+j*11,-43,9,Color("dedbd2"))
		7,8:
			masonry(w,-21,0,4,4)
			masonry(w,6,-14,8,2)
			beam(w,Vector2(-21,0),Vector2(-23,-32),4)
			beam(w,Vector2(-27,-27),Vector2(13,-44),4)
			beam(w,Vector2(-22,-29),Vector2(-6,-18),2)
			w.draw_rect(Rect2(-13,-12,13,12),INK)
			w.draw_circle(Vector2(-6.5,-12),6.5,INK)
			if index==8: wheel(w,Vector2(14,-13),13)
			else:
				for i in 4: brick(w,1+i*5,-4-i%2*4,8,STONE)
		11:
			for side in [-1,1]:
				beam(w,Vector2(20*side,-1),Vector2(22*side,-40+side*2),3.7)
			beam(w,Vector2(-23,-1),Vector2(22,-24),2.8)
			roof(w,Vector2(-21,-42),true)
			beam(w,Vector2(-25,-14),Vector2(23,-10),5)
			beam(w,Vector2(10,-1),Vector2(25,-19),3)
		12:
			for j in 6:
				var p:=Vector2(-22+j*4,0)
				beam(w,p,p+Vector2(2,-23-(j*5)%8),3.7,WOOD.darkened(0.08*(j%3)))
			for y in [-20,-6]: beam(w,Vector2(-22,y),Vector2(0,y+1),2.3,STONE)
			masonry(w,-1,0,3,3)
		13:
			beam(w,Vector2(-29,0),Vector2(21,-19),3)
			for j in 6:
				var p:=Vector2(-15+6*j,-6-2*j)
				beam(w,p,p+Vector2(-4,-8-(j*7)%9),5)
			beam(w,Vector2(-19,-12),Vector2(19,-24),2)
			wheel(w,Vector2(10,-12),12)
		15:
			for side in [-1,1]:
				beam(w,Vector2(18*side,-5),Vector2(19*side,-44),3.6)
			w.draw_rect(Rect2(-17,-19,35,12),INK)
			masonry(w,-21,0,3,5)
			roof(w,Vector2(-21,-48),false)
			beam(w,Vector2(-21,-29),Vector2(24,-29),2.6)
			for j in 5: w.draw_line(Vector2(j*2-5,-32),Vector2(j*2-4,-26),Color("c69b62"),1.4)
			w.draw_line(Vector2(2,-27),Vector2(3,-17),Color("c69b62"),1.3)
			beam(w,Vector2(24,-30),Vector2(24,-21),2.1)
	for i in 10:
		var p:=Vector2((i*17+index)%51-25,-(i%3)*1.3)
		w.draw_circle(p,1.5+i%2,STONE.darkened(0.33))
		if i%2==0:
			w.draw_line(p,p+Vector2(-2,-5-i%4),MOSS,1.6)
			w.draw_line(p,p+Vector2(3,-4),MOSS.lightened(0.13),1.2)
	for j in 7:
		var pt:=Vector2(-19+sin(j*1.6)*2,-j*2)
		w.draw_circle(pt,2.3,MOSS.darkened(0.11*(j%3)))
	w.draw_set_transform(Vector2.ZERO)
