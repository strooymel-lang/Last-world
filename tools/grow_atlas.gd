extends SceneTree
# Run with godot --headless -s tools/grow_atlas.gd. Each row is one season/detail pair.
var sheet:=Image.create(768,768,false,Image.FORMAT_RGBA8)
var origin:=Vector2i.ZERO
var detail:=0
var season:=0
var rng:=RandomNumberGenerator.new()

func dot(x:int,y:int,r:int,col:Color)->void:
	for j in range(-r,r+1):
		var half:=int(sqrt(r*r-j*j))
		var rect:=Rect2i(origin+Vector2i(x-half,y+j),Vector2i(half*2+1,1))
		sheet.fill_rect(rect.intersection(Rect2i(origin+Vector2i(-32,-62),Vector2i(64,64))),col)

func branch(x:int,y:int,u:int,v:int,r:int)->void:
	var steps:=maxi(absi(x-u),absi(y-v))
	for i in steps+1:
		var p:=Vector2(x,y).lerp(Vector2(u,v),i/float(maxi(1,steps))).round()
		dot(p.x,p.y,r,Color("563828"))
		if detail: dot(p.x,p.y,0,Color("996744"))

func foliage(x:int,y:int,r:int,evergreen:bool)->void:
	if season==3 and not evergreen:
		dot(x,y,1,Color("c7d9e1"))
		return
	var col:Color=([Color("70a34a"),Color("397339"),Color("c76322"),Color("476651")])[season]
	if evergreen: col=Color("346449") if season!=0 else Color("56935a")
	dot(x,y,r,col.darkened(0.38))
	dot(x,y-1,r-1,col)
	for i in range(3+detail*7):
		var offset:=Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(0,r*0.92)
		var shade:=col.lightened(rng.randf_range(0.03,0.27)) if offset.y<0 else col.darkened(rng.randf_range(0,0.34))
		if season==3 and offset.y<0: shade=Color("d2e0ea")
		if season==2 and not evergreen and i%3==0: shade=Color("efa532")
		dot(x+roundi(offset.x),y+roundi(offset.y),maxi(1,r/3-detail/2),shade)

func plant(kind:int,s:int)->void:
	if kind==3:
		for i in s+1:
			var x:int=[0,-6,6][i]
			var y:int=-3-s*2+i
			branch(x,0,x,y,1)
			dot(x,y,2+s,Color("843a20"))
			dot(x-1,y-1,s+1,Color("d08944"))
			if detail: dot(x-1,y-2,0,Color("f4d799"))
		return
	var h:int=([7,13,20] if kind==2 else [12,26,44])[s]
	branch(0,0,0,-h,s/2)
	for i in 2*(s+1):
		var dir:=1 if i%2 else -1
		var x:=dir*(4+s*4-i/2)
		var y:=-int(h*(0.38+0.09*i))
		var tip:=y-3-i%2
		if kind==2:
			y=-1
			tip=-h+absi(x)/2+i%3
		branch(0,y,x,tip,0)
		if kind==0:
			for j in 4: foliage(x*j/4,tip-j,3+s,true)
		else: foliage(x,tip,3+2*s,false)
	foliage(0,-h,3+2*s,kind==0)

func _init()->void:
	rng.seed=621
	for tier in 3:
		detail=tier
		for q in 4:
			season=q
			for kind in 4:
				for s in 3:
					origin=Vector2i((kind*3+s)*64+32,(tier*4+q)*64+62)
					plant(kind,s)
	quit(sheet.save_png("res://assets/growth_stages.png"))
