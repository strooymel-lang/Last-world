extends "res://scripts/gate_stage.gd"

const DRAGON=preload("res://assets/wyvern.webp")
const CUES=[
	[[0,"У костра Морвен рассказал о пяти хранителях."],[3.5,"Они заперли Ноктара за каменными вратами."],[8.3,"Первый огонь вспыхнет, если за вратами назовут твоё имя."],[14.4,"Из леса Эйден слышит голос Рейнара."],[18.5,"На вратах уже два огня."]],
	[[0,"Рейнар искал Эйдена у старой дороги."],[3.9,"«У врат я впервые. Как ты мог слышать мой голос?»"],[8.8,"До заката нужно укрыть людей и приготовить еду."],[12.6,"Морвен остаётся у огня и рисует карту."]],
	[[0,"Шахтёр принёс запечатанный ларец."],[5.5,"Морвен шепчет, чтобы пятый камень оставили в земле."],[9.4,"Рейнар ломает печать. Внутри пять пустых гнёзд."],[12.8,"Откуда Морвен знал их число?"]],
	[[0,"Рейнар доверил Морвену карту."],[3.5,"Морвен украл ключ от храма и ушёл за пятым камнем."],[7.3,"Рейнар догнал его у разлома."],[9.5,"Ключ падает в щель."],[13,"«Ты бы тоже открыл, если бы услышал тех, кого потерял»."]],
	[[0,"В дневнике Морвен описал путь по следам собственной тени."],[2.8,"Под поселением скрыт второй город."],[5.1,"Все его окна темны."],[7.7,"Ноктар вернул Морвену силу."],[12.1,"Теперь руки Морвена сами открывают двери."]],
	[[0,"От Морвена остался дневник."],[3.9,"Тёмные жилы подбираются к стенам."],[6.4,"Только вокруг камней земля чиста."],[9.9,"В храме указан порядок активации."],[13,"Корни. Годы. Волна. Огонь. Равновесие."]],
	[[0,"Третий огонь поднимается в небо."],[2.7,"Над поселением расправляет крылья Игнар."],[7.2,"Он обещал вернуться, когда загорятся все три огня."],[10.5,"«Поставьте дозор. Я держу небо. Земля за вами»."]],
	[[0,"Крейгард выходит из разлома."],[2.8,"За ним движется кристаллическое войско."],[5.5,"«Ваши хранители заперли дверь с нашей стороны»."],[11.2,"«Сегодня Ноктар войдёт через ваши ворота»."],[14.4,"Рейнар бьёт в колокол."]],
	[[0,"Крейгард отступил."],[2,"В расколотом небе появилась рука Ноктара."],[4.3,"Игнар склоняется к Эйдену."],[8.3,"«Сохрани их имена»."],[10.4,"«Я удержу разлом, пока ты найдёшь дорогу»."]],
	[[0,"На стене храма остался отпечаток крыла."],[2.9,"Камни гаснут один за другим."],[5.5,"Свет возвращается в ладони Эйдена."],[8.1,"Рейнар узнаёт знак последнего хранителя."],[12.1,"«Ты знал?»"],[13.8,"«Нет. Я думал, кто-нибудь придёт нас спасать»."]],
	[[0,"За спиной Эйдена смолкают шаги."],[2.8,"В кольце врат ещё виден дом."],[5.3,"В замке осталось одно пустое гнездо."],[7.9,"Эйден вступает в Безмолвие."]],
	[[0,"Эйден вставляет пятый камень в последнюю печать."],[3.3,"Разлом смыкается."],[5.3,"Каждый вечер Рейнар зажигает на стене фонарь."],[9.2,"Однажды ему отвечают три огонька."]]
]
const STONES=["93ffac","f0c05e","60d9ff","ff7948","d797ff"]

func cue(id:int,t:float)->int:
	var n:=0
	while n+1<CUES[id].size() and CUES[id][n+1][0]<=t: n+=1
	return n

func gem(p:Vector2,r:float,hue:Color)->void:
	glow(p,4*r,5*r,Color(hue,0.65))
	place_at(p)
	c.draw_colored_polygon(PackedVector2Array([Vector2(0,-r*1.6),Vector2(r,0),Vector2(0,r*1.6),Vector2(-r,0)]),hue)
	c.draw_colored_polygon(PackedVector2Array([Vector2(0,-r*1.6),Vector2(r,0),Vector2(0,r)]),hue.darkened(0.35))
	seg(p+Vector2(-r,0),p-Vector2(0,r*1.6),2,Color.WHITE)

func slab(p:Vector2,sz:Vector2,col:Color)->void:
	place_at(p)
	c.draw_rect(Rect2(-sz/2,sz),col)

func tablet(id:int,t:float)->void:
	var p:=Vector2(637,421)
	var chest:=id==2
	var paper:=id in [1,3,4]
	glow(p,365,180,Color("141225"))
	slab(p,Vector2(380,153),Color("322134"))
	slab(p,Vector2(366,139),Color("b9824b") if paper else Color("705047"))
	slab(p,Vector2(348,125),Color("efce8d") if paper else Color("20192b"))
	if paper:
		var progress:=clampf((t-12.6)/4,0,1) if id==1 else 1.0
		for i in 28:
			var a:=p+Vector2(-140+i*10,sin(i*0.52)*27)
			if i<progress*28:
				dot(a,2.4,Color("933727"))
				if i%7==0: dot(a,6,Color("603423"))
		if id==3:
			var key:=p+Vector2(0,-28+295*pow(smoothstep(9.5,12,t),2))
			dot(key,22,Color("ffcc63"))
			dot(key,13,Color("522434"))
			seg(key+Vector2(0,20),key+Vector2(0,84),11,Color("f7c365"))
			seg(key+Vector2(0,74),key+Vector2(21,74),10,Color("ffc360"))
		return
	var open:=smoothstep(8.9,10,t) if chest else 1.0
	for j in 5:
		var q:=p+Vector2((j-2)*65,0)
		dot(q,28,Color("b79364"))
		dot(q,24,Color("0c1421"))
		if chest or (id==10 and j==4): continue
		if id==5 and t<12.5+j*0.8: continue
		if id==9 and t>2.9+j*0.48: continue
		if id==11 and j==4: q.y-=195*(1-smoothstep(0,3,t))
		gem(q,13,Color(STONES[j]))
	if chest:
		var cover:=p-Vector2(0,110*open)
		slab(cover,Vector2(375,148-99*open),Color("512c28"))
		for k in [-1,1]: slab(cover+Vector2(132*k,0),Vector2(21,146-99*open),Color("ca8a3c"))
		dot(cover,22,Color("a02d2e"))
		dot(cover,13,Color("ea6145"))

func rift(t:float,amount:float)->void:
	if amount<=0: return
	var origin:=Vector2(690,0)
	for j in 17:
		var end:=Vector2(690+amount*(56*sin(j*4.25)+12*cos(t*5+j)),(j+1)*29)
		seg(origin,end,27*amount,Color("491f65"))
		seg(origin,end,5*amount,Color("ffaaff"))
		glow(end,120*amount,55,Color("b541ff62"))
		origin=end

func scene(canvas,id:int,t:float,view:Vector2)->void:
	c=canvas
	time=t
	camp=true
	var shot:=cue(id,t)
	var local:float=t-CUES[id][shot][0]
	var village:bool=(id==0 and t<8.3) or id in [1,2,6] or (id==11 and t>=5.3)
	var insert:bool=(id==1 and t>=12.6) or id==2 or (id==3 and (t<3.5 or t>=9.5 and t<13)) or (id==4 and t<2.8) or (id==5 and t>=9.9) or (id==9 and t<5.5) or (id==10 and t>=5.3) or (id==11 and t<3.3)
	var focus:=Vector2(670,330)
	if insert: focus=Vector2(640,388)
	elif id==0 and not village: focus=Vector2(980,275)
	elif id in [6,8]: focus=Vector2(706,289)
	elif shot%2==1: focus=Vector2(617,353)
	zoom=minf(view.x/1280,view.y/720)*(1.55 if insert else (1.19 if shot%2 else 1.0))*(1+0.013*minf(4,local))
	offset=view*0.5-focus*zoom
	place_at()
	c.draw_texture_rect_region(SKY,Rect2(-815,-60,2270,817),Rect2(10,4 if village else 448,1754,432),Color("fff0d6") if village else Color.WHITE)
	var wave:=0.5+0.5*sin(t*9)
	if village:
		var fire:=Vector2(657,530)
		glow(fire,285,237,Color(1,0.47,0.09,0.53+wave*0.13))
		place_at(fire)
		c.draw_texture_rect_region(FIRE,Rect2(-83,-121,166,166),Rect2(int(t*9)%3*32,0,32,32))
		sparks(fire-Vector2(0,43),true)
	else:
		sparks(Vector2(1060,437),false)
		if id in [0,10]:
			for i in 3:
				var p:=Vector2(1072+(i-1)*76,130+abs(i-1)*34)
				dot(p,13,Color("12223c"))
				if id==10 or i==0 or (i==1 and t>18.3):
					glow(p,98,98,Color("ffa74d"))
					dot(p,9+wave,Color("fff7a1"))
	if id in [3,7,8,11]:
		rift(t,1.0-smoothstep(3.3,5.25,t) if id==11 else smoothstep(0,1,t))
	if id==4 and not insert:
		for j in 8:
			var pos:=Vector2(110+j*152,428)
			place_at(pos)
			c.draw_texture_rect(G.tex("b_house"),Rect2(-77,-178,154,178),false,Color("373355"))
	if id==5:
		for j in 7:
			var tip:=Vector2(0,401+j*18)
			for k in 20:
				var end:=tip+Vector2(32,sin(j+k*8)*14)
				if k<minf(17,t*3): seg(tip,end,5,Color("381645"))
				tip=end
	if id==7:
		for j in 7:
			var x:=720+j*75-minf(310,t*32)
			var pos:=Vector2(x,436+j%2*37+absf(sin(t*4+j))*5)
			gem(pos,34 if j==0 else 21,Color("bc65ff"))
			for side in [-1,1]:
				seg(pos+Vector2(side*6,20),pos+Vector2(side*12+sin(t*5+j)*side*13,55),9,Color("291b43"))
				dot(pos+Vector2(6*side,-8),3,Color.WHITE)
	if id==8 and t>1.3:
		var palm:=Vector2(667,lerpf(-110,119,smoothstep(1.3,4.2,t)))
		glow(palm,210,177,Color("c359ff"))
		seg(palm-Vector2(0,200),palm,88,Color("20132e"))
		dot(palm,67,Color("251631"))
		for j in 5:
			var root_pos:=palm+Vector2((j-2)*23,27)
			var knuckle:=root_pos+Vector2((j-2)*17,53-absf(j-2)*11)
			var claw:=knuckle+Vector2((2-j)*17,43+sin(t*3+j)*12)
			seg(root_pos,knuckle,22,Color("271838"))
			seg(knuckle,claw,13,Color("322142"))
			seg(claw,claw+Vector2((2-j)*5,16),5,Color("efaaff"))
	if id in [6,8]:
		var f:int=[0,1,2,3,4,5,2,1][int(t*8)%8]
		var dragon:=Vector2(1500-695*smoothstep(1,6,t),161+67*smoothstep(4,9,t)+sin(t*3)*11)
		if id==6:
			var light:=Vector2(773,464-364*smoothstep(0,2.7,t))
			glow(light,97,135,Color("ffbe37"))
			dot(light,11,Color.WHITE)
		place_at(dragon)
		c.draw_texture_rect_region(DRAGON,Rect2(-344,-180,688,305),Rect2(f%2*192,f/2*85,192,85))
	var walk:=smoothstep(0,3.8,t)
	var distance:=317*walk
	var pace:=smoothstep(0,0.5,t)-smoothstep(3.3,3.8,t)
	var talk:float=(0.5+0.5*sin(t*17))*smoothstep(0.15,0.36,local) if id in [0,1,2,3,6,7,8,9] else 0.0
	if id in [0,1,2,3,9]:
		actor(Vector2(886,512),-1,true,0,0,0,0.74,talk if shot%2==0 else 0.0,0.042*sin(t*2))
	actor(Vector2(153+distance,526),1,id in [7,11],distance,pace,0.25 if insert else 0.0,smoothstep(2.6,4.2,t),talk if shot%2==1 else 0.0,-0.18 if id in [6,8] else -0.035*sin(t*1.4))
	if id==7 and t>=14.4:
		var mount:=Vector2(551,240)
		var swing:=sin((t-14.4)*7)*0.46
		seg(mount-Vector2(0,170),mount,9,Color("563932"))
		place_at(mount,swing)
		c.draw_colored_polygon(PackedVector2Array([Vector2(-58,87),Vector2(-39,65),Vector2(-33,23),Vector2(-17,5),Vector2(17,5),Vector2(33,23),Vector2(39,65),Vector2(58,87)]),Color("ad6b30"))
		c.draw_line(Vector2(-53,82),Vector2(53,82),Color("ffdf80"),8)
		var clapper:=mount+Vector2(0,99).rotated(swing*1.72)
		dot(clapper,12,Color("e2943e"))
		seg(clapper,hand,4,Color("deb980"))
	if id==9 and t>=5.5:
		for j in 5:
			gem(hand+Vector2.from_angle(j*TAU/5+t)*36,9,Color(STONES[j]))
	if id==10 and t<5.3:
		var portal:=Vector2(1072,313)
		glow(portal,175,215,Color("a7ffff"))
		place_at(portal)
		c.draw_texture_rect(G.tex("b_house"),Rect2(-68,-67,136,135),false)
		c.draw_arc(Vector2.ZERO,99,0,TAU,52,Color("fcdf8b"),4)
	if id==11 and t>5.3:
		glow(hand,130,140,Color("ffb442"))
		dot(hand,10,Color("fff8be"))
		for j in 3:
			if t>=9.2+j*0.73:
				var pt:=Vector2(807+85*j,264-j*19)
				glow(pt,93,110,Color("ffbc50"))
				dot(pt,7+wave,Color.WHITE)
	if insert: tablet(id,t)
	c.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	c.draw_rect(Rect2(Vector2.ZERO,view),Color(0,0,0,0.7*(1-smoothstep(0,0.23,local))))
