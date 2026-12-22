extends RefCounted

var atlas:Texture2D=load("res://assets/kingdom.webp")
const ORES=["rock","iron","coal","gold","copper","emerald"]
const MONEY=["copper","gold","emerald"]
const GOODS=["medicine","bread"]
const EXTRA=["bird","fish","dolphin","shark","bandit"]
var w
var data:Dictionary={}
var roads:Array=[]
var route_key:=""
var interval:=0.0
var heights:Dictionary={}
var skins:Dictionary={}
var market=null

func setup(world,saved:Dictionary)->void:
	w=world
	data=saved.duplicate(true)
	heights.clear()
	roads.clear()
	route_key=""
	interval=0
	market=null
	if not data.has("peaks"):
		data={"peaks":[],"progress":0.0,"danger":215.0,"rebuild":[],"trades":0}
		var gen:=RandomNumberGenerator.new()
		gen.seed=w.seed_val^9325
		for i in 800:
			var c:Vector2i=w.spawn_cell+Vector2i(gen.randi_range(-43,43),gen.randi_range(-43,43))
			if not w._cell_free(c.x,c.y) or c.distance_to(w.spawn_cell)<8: continue
			if w.buildings.values().any(func(b):return c.distance_to(Vector2i(b.x,b.y))<5): continue
			if w.target_cells(c).any(func(n):return w.in_water_px(w.center_of(n))): continue
			if data.peaks.any(func(p):return c.distance_to(Vector2i(p[0],p[1]))<6): continue
			data.peaks.append([c.x,c.y,i%2])
			if data.peaks.size()==33: break
		for i in 42:
			for j in 60:
				var r:=10 if i<9 else (13 if w.stronghold!=null else 39)
				var c:Vector2i=w.spawn_cell+Vector2i(gen.randi_range(-r,r),gen.randi_range(-r,r))
				if c.distance_to(w.spawn_cell)<6 or not w._cell_free(c.x,c.y): continue
				if w.villagers.any(func(v):return v.cell()==c) or w.buildings.values().any(func(b):return w.entrance(b)==c): continue
				if w.target_cells(c).filter(func(n):return w.walkable_px(w.center_of(n))).size()<5: continue
				w._put(c.x,c.y,MONEY[i%3],0)
				w._set_blocked(c,true)
				break
	if not data.has("fauna"):
		restock()
		data.fauna=true
	for peak in data.peaks:
		var c:=Vector2i(peak[0],peak[1])
		for y in range(-3,4):
			for x in range(-3,4): heights[c+Vector2i(x,y)]=peak
	routes()

func height_at(p:Vector2)->float:
	if heights.is_empty(): return 0
	var peak=heights.get(w.cell_of(p))
	if peak==null or w.in_water_px(p): return 0
	var d:Vector2=(p-w.center_of(Vector2i(peak[0],peak[1])))/Vector2(78,61)
	return (1-smoothstep(0.0,1.0,d.length()))*(40 if peak[2]==0 else 23)

func climb(p:Vector2,target:Vector2)->float:
	return clampf(1.0-(height_at(p.move_toward(target,6))-height_at(p))*0.11,0.42,1.08)

func sprite(index:int,feet:Vector2,size:Vector2,flip:=false,tint:=Color.WHITE)->void:
	var rect:=Rect2(feet-Vector2(size.x/2,size.y),size)
	if flip: rect.size.x*=-1
	var src:=Rect2((index%4)*313.5,(index/4)*313.5,313,313)
	if index==14: src=Rect2(627,936,310,300)
	if index==13: src=Rect2(320,948,285,292)
	if index==8: src=Rect2(0,627,305,290)
	w.draw_texture_rect_region(atlas,rect,src,tint)

func foundation(p:Vector2,width:float)->void:
	var x:=width*0.46
	var edge:=PackedVector2Array([p+Vector2(-x,-3),p+Vector2(x,-3),p+Vector2(x+8,3),p+Vector2(-x+7,3)])
	w.draw_colored_polygon(edge,Color(0.09,0.05,0.025,0.44))
	w.draw_rect(Rect2(p.x-x,p.y-6,x*2,8),Color("503932"))
	for i in range(0,int(x*2)-6,8):
		w.draw_rect(Rect2(p.x-x+i,p.y-3,7,4),Color("887263") if i%16==0 else Color("745e53"))

func routes()->void:
	var sites:Array=[]
	var key:=""
	for b in w.buildings.values():
		if not b.done or b.type in ["wall","farm"]: continue
		sites.append(b)
		key+="%s/%s/%s;"%[b.id,b.x,b.y]
	if key==route_key: return
	roads.clear()
	route_key=key
	if sites.size()<2: return
	var connected:Array=[sites.pop_front()]
	for b in sites:
		var cells:Array=w.access_cells(b).filter(func(cell):return w.walkable_px(w.center_of(cell)) and not w.in_water_px(w.center_of(cell)))
		if w.walkable_px(w.center_of(w.entrance(b))): cells.push_front(w.entrance(b))
		if cells.is_empty(): continue
		var c:Vector2i=cells[0]
		var nearest=connected[0]
		for other in connected:
			if c.distance_squared_to(Vector2i(other.x,other.y))<c.distance_squared_to(Vector2i(nearest.x,nearest.y)): nearest=other
		var path=w.path_any(w.center_of(c),w.access_cells(nearest))
		if path==null: continue
		var a:Vector2=w.center_of(c)
		for point in path:
			if not w.in_water_px(point) and not w.in_water_px(a) and a.distance_to(point)>1: roads.append([a,point])
			a=point
		connected.append(b)

func ground(view:Rect2i)->void:
	if w==null: return
	for peak in data.peaks:
		var c:=Vector2i(peak[0],peak[1])
		if not view.grow(3).has_point(c) or w.revealed[c.y*w.W+c.x]==0: continue
		sprite(6+int(peak[2]),w.center_of(c)+Vector2(0,48),Vector2(166,142 if peak[2]==0 else 112),false,Color.WHITE.lerp(Color("c9dafa"),w.snow_cover))
	var alpha:float=0.74-w.snow_cover*0.49
	for i in mini(roads.size(),int(data.progress)):
		var edge:Array=roads[i]
		var c:Vector2i=w.cell_of(edge[0])
		if not view.has_point(c) or w.solid[c.y*w.W+c.x]!=0: continue
		w.draw_line(edge[0],edge[1],Color(0.26,0.18,0.11,alpha),10)
		w.draw_line(edge[0],edge[1],Color(0.68,0.53,0.34,alpha),7)
		w.draw_circle(edge[0],3.6,Color(0.68,0.53,0.34,alpha))

# Separate, cached sprite sheets with the same frame layout and equipment.
func skin(v,hd:=false)->Texture2D:
	var name:String="ch_%s_%d"%[G.prof_sprite(v.prof),v.hair]
	var original:Texture2D=G.ultra.people if hd else G.tex(name)
	if not v.female: return original
	var key:String="ultra" if hd else name
	if skins.has(key): return skins[key]
	var img:=original.get_image()
	if img.is_compressed(): img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var hair:Color=Color("75351f") if hd else [Color("67321e"),Color("a75a27"),Color("442739"),Color("c68538")][v.hair%4]
	var fw:=80 if hd else 16
	var fh:=64 if hd else 24
	for row in img.get_height()/fh:
		for col in img.get_width()/fw:
			var x:=col*fw
			var y:=row*fh
			var back:=row%5==4 if hd else row==1
			var side:=row%5<3 if hd else row>=2
			var anchor:=x+((31 if back else 25) if hd else (8 if back else (11 if side else 4)))
			var top:=y+(26 if hd else 4)
			for j in (17 if hd else 8):
				var dx:=roundi(sin(j*0.6+col*0.4)*(1.4 if hd else 0.7))
				var wide:=3 if hd and j<14 else 1
				for k in range(-wide,wide+1):
					var shade:=hair.lightened(0.28) if k==0 else hair.darkened(0.38) if abs(k)==wide else hair
					if j==(13 if hd else 6): shade=Color("e6bd5e")
					img.set_pixel(anchor+dx+k,top+j,shade)
			if not hd:
				for j in range(2,7):
					img.set_pixel(x+4,y+j,hair)
					if not side: img.set_pixel(x+11,y+j,hair)
				for j in range(5,11): img.set_pixel(x+j,y+2,hair)
				for j in range(4,12): img.set_pixel(x+j,y+14,Color("804131"))
	skins[key]=ImageTexture.create_from_image(img)
	return skins[key]

func needs_ore()->bool:
	return market!=null and w.get_stock("wood")>=4 and w.get_stock("gold")+w.get_stock("copper")+w.get_stock("emerald")<10

func tick(dt:float)->void:
	if w==null or w.villagers.is_empty(): return
	if not w.raid_on: data.danger-=dt
	interval-=dt
	if not w.raid_on and data.progress<roads.size() and w.villagers.any(func(v):return v.alive and not v.inside and v.travelling):
		data.progress=minf(roads.size(),data.progress+dt*0.42)
	if interval>0: return
	interval=6
	routes()
	market=w.nearest_building_of(w.center_of(w.spawn_cell),["market"])
	if w.raid_on: return
	if data.danger<=0: raid()
	if w.villagers.any(func(v):return v.alive and v.prof=="builder"):
		if w.stronghold==null and threat(w.center_of(w.spawn_cell))==null: mend()
		if market==null and data.rebuild.is_empty() and w.get_stock("wood")>=44 and w.get_stock("stone")>=16 and not w.buildings.values().any(func(b):return b.type=="market"):
			for i in 80:
				var c:Vector2i=w.spawn_cell+Vector2i(w.rng.randi_range(-8,7),w.rng.randi_range(-8,7))
				if c.distance_to(w.spawn_cell)>3 and not w.villagers.any(func(v): return Rect2i(c,Vector2i(2,2)).has_point(v.cell())) and w.place_building("market",c)!=null:
					w.msg("Жители заложили рынок")
					break
	tools()
	if market!=null: distribute()

func tools()->void:
	for v in w.villagers:
		for item in v.WANT_TOOLS.get(v.prof,[]):
			if v.tools.has(item): continue
			if w.take_stock(item,1):
				v.tools[item]=true
			elif w.craft_queue.is_empty() and w.has_station("workshop") and w.start_craft(item)=="":
				w.msg("Заказ в мастерской · "+G.RES_NAME[item])
				return

func distribute()->void:
	for v in w.villagers:
		if currency(v)=="":
			for coin in MONEY:
				if w.take_stock(coin,1):
					v.pocket[coin]=1
					break
	for item in GOODS:
		if w.get_stock(item)<4 or w.villagers.any(func(v):return v.pocket.get(item,0)>1): continue
		var seller=w.villagers[w.rng.randi()%w.villagers.size()]
		if w.take_stock(item,2): seller.pocket[item]=int(seller.pocket.get(item,0))+2

func currency(v)->String:
	for coin in MONEY:
		if v.pocket.get(coin,0)>0: return coin
	return ""

func seller_for(v,item):
	for other in w.villagers:
		if other!=v and other.alive and other.pocket.get(item,0)>1: return other
	return null

func shop(v)->bool:
	if market==null or not w.buildings.has(market.id) or w.raid_on or w.time_s<v.trade_after or currency(v)=="": return false
	v.trade_after=w.time_s+16
	for item in GOODS:
		if v.pocket.get(item,0)>0 or seller_for(v,item)==null: continue
		if v._go(v._visit(market),"trade",{"bid":market.id,"item":item}):
			v.act="На рынок · "+G.RES_NAME[item]
			return true
	return false

func exchange(v)->void:
	var b=w.get_building(v.gdata.bid)
	if b==null or not v.cell() in w.access_cells(b): return
	var item:String=v.gdata.item
	var coin:=currency(v)
	var other=seller_for(v,item)
	if coin=="" or other==null: return
	v.pocket[coin]-=1
	other.pocket[coin]=int(other.pocket.get(coin,0))+1
	other.pocket[item]-=1
	v.pocket[item]=int(v.pocket.get(item,0))+1
	data.trades+=1
	w.add_chat(v.vname,"Покупка у %s · %s ×1 за %s ×1"%[other.vname,G.RES_NAME[item],G.RES_NAME[coin]])

func restock()->void:
	if w==null: return
	var targets:={"bird":9,"fish":22,"dolphin":4,"shark":5}
	for a in w.animals:
		if a.alive and targets.has(a.kind): targets[a.kind]-=1
	for kind in targets:
		for j in maxi(targets[kind],0):
			for attempt in 180:
				var c:=Vector2i(w.rng.randi_range(3,w.W-4),w.rng.randi_range(3,w.H-4))
				if kind=="bird" and j<3: c=w.spawn_cell+Vector2i(w.rng.randi_range(-6,6),w.rng.randi_range(-6,6))
				var p:Vector2=w.center_of(c)
				if kind!="bird" and not w.in_deep_px(p): continue
				if kind=="bird" and w.in_water_px(p): continue
				w.spawn_animal(kind,p)
				break

func behave(a,dt:float)->void:
	a.atk_cd=maxf(0,a.atk_cd-dt)
	if a.kind=="bandit":
		a.step_requested=false
		rob(a,dt)
		if not a.step_requested: a.gait_velocity=Vector2.ZERO
		a.moving=a.gait_velocity.length()>1
		return
	a.timer-=dt
	a.frame+=dt*4
	if a.timer<=0 or a.pos.distance_to(a.target)<4:
		a.target=a.home+Vector2.from_angle(w.rng.randf()*TAU)*w.rng.randf_range(48,180)
		a.timer=w.rng.randf_range(1.6,4.5)
	if a.kind=="shark":
		for v in w.villagers:
			if not v.alive or v.swim>0 or not w.in_water_px(v.pos): continue
			var dist:float=a.pos.distance_to(v.pos)
			if dist>220: continue
			a.target=v.pos
			if dist<26 and a.atk_cd<=0:
				w.hurt_villager(v,14,"акулы",a)
				a.atk_cd=2.5
				a.attack_pose=0.18
			break
	var next:Vector2=a.pos.move_toward(a.target,a.STATS[a.kind].speed*dt)
	if next.x<16 or next.y<16 or next.x>=w.W*32-16 or next.y>=w.H*32-16 or (a.kind!="bird" and not w.in_water_px(next)):
		a.timer=0
		return
	if absf(next.x-a.pos.x)>0.01: a.face=1 if next.x>a.pos.x else -1
	a.pos=next
	a.moving=true

func threat(p:Vector2):
	for a in w.animals:
		if a.alive and a.kind=="bandit" and a.pos.distance_to(p)<650: return a
	return null

func raid()->void:
	data.danger=35
	var p:Vector2=w.center_of(w.spawn_cell)
	var depot=w.nearest_building_of(p,["storage"])
	if depot==null or threat(p)!=null: return
	var doors:Array=w.access_cells(depot)
	if doors.is_empty(): return
	for attempt in 60:
		var c:Vector2i=w.spawn_cell+Vector2i(Vector2.from_angle(w.rng.randf()*TAU)*(12 if w.stronghold!=null else 17))
		if not w._cell_free(c.x,c.y): continue
		var path=w.path_any(w.center_of(c),doors)
		if path==null: continue
		var a=w.spawn_animal("bandit",w.center_of(c))
		var target:Vector2=path[path.size()-1]
		a.robbery={"id":depot.id,"x":target.x,"y":target.y,"life":55.0,"loot":{}}
		data.danger=w.rng.randf_range(245,365)
		w.msg("Разбойник идёт к складу!")
		for guard in w.villagers:
			if guard.alive and G.is_fighter(guard.prof) and guard.state!="sleep": guard.interrupt()
		return

func rob(a,dt:float)->void:
	var job:Dictionary=a.robbery
	if job.is_empty():
		a.alive=false
		return
	job.life-=dt
	if job.life<0:
		a.alive=false
		return
	var b=w.get_building(int(job.id))
	var door:=Vector2(job.x,job.y)
	if job.has("fuse"):
		job.fuse-=dt
		if job.fuse<=0:
			job.erase("fuse")
			if b!=null:
				strike(b,60)
				a.attack_pose=0.18
				w.sfx_at(door,"hit")
				w.fx_text(door,"−60",Color.ORANGE)
		return
	if b==null or job.get("leave",false):
		a._raid_walk(a.home,54,dt)
		if a.pos.distance_to(a.home)<16: a.alive=false
		return
	if not w.cell_of(door) in w.access_cells(b) or not w.walkable_px(door):
		var path=w.path_any(a.pos,w.access_cells(b))
		if path==null:
			job.leave=true
			return
		door=path[path.size()-1]
		job.x=door.x
		job.y=door.y
	var dist:float=a.pos.distance_to(door)
	if dist<88 and a.atk_cd<=0 and job.get("throws",0)<3:
		job.throws=int(job.get("throws",0))+1
		job.fuse=0.85
		a.atk_cd=3.2
	elif dist>13:
		a._raid_walk(door,45,dt)
	else:
		if not job.get("stolen",false):
			job.stolen=true
			for item in ["gold","medicine","bread","iron","wood"]:
				var n:=mini(w.get_stock(item),3)
				if n>0 and w.take_stock(item,n):
					job.loot[item]=n
					w.msg("Украдено · %s ×%d"%[G.RES_NAME[item],n])
					break
		if job.get("throws",0)>=3: job.leave=true

func recover(a)->void:
	for k in a.robbery.get("loot",{}):
		var n:int=w.add_stock(k,int(a.robbery.loot[k]))
		w.msg("Возвращено · %s ×%d"%[G.RES_NAME[k],n])
	a.robbery.clear()

func strike(b,damage:float)->void:
	if w.stronghold!=null:
		w.stronghold.strike(b,damage)
		return
	b.wounds=float(b.get("wounds",0))+damage
	if b.wounds>=160*b.lvl:
		data.rebuild.append([b.type,b.x,b.y,b.rot])
		w.demolish(b,true)
		w.msg("Разрушено · "+G.BUILD[b.type].name)

func mend()->void:
	for slot in data.rebuild:
		var c:=Vector2i(slot[1],slot[2])
		if w.bgrid[c.y*w.W+c.x]!=0 or w.place_building(slot[0],c,false,int(slot[3]))!=null:
			data.rebuild.erase(slot)
			return
	for b in w.buildings.values():
		if b.get("wounds",0)>0 and w.take_stock("wood",1):
			b.wounds=maxf(0,b.wounds-40)
			return

func draw_creature(a)->void:
	var p:Vector2=a.pos
	var idx:=8+EXTRA.find(a.kind)
	var width:float=a.STATS[a.kind].fw
	var phase:=sin(float(a.frame))
	if a.kind=="bandit":
		w._shadow(p,9)
		if a.moving and phase>0: idx=13
		sprite(idx,p+Vector2(0,-absf(phase)),Vector2(29,32),a.face>0)
		if a.robbery.has("fuse"):
			var u:=1-float(a.robbery.fuse)/0.85
			var end:=Vector2(a.robbery.x,a.robbery.y)
			var b=w.get_building(int(a.robbery.id))
			if b!=null: end=Vector2(b.x+b.sx*0.5,b.y+b.sy*0.5)*32
			var spark:Vector2=(p+Vector2(0,-21)).lerp(end,u)-Vector2(0,sin(PI*u)*40)
			w.draw_circle(spark,4,Color("cd3e1a"))
			w.draw_circle(spark+Vector2(1,-3),2,Color("ffed90"))
			w.draw_arc(end,15*u,0,TAU,18,Color.ORANGE,1.4)
	elif a.kind=="bird":
		w._shadow(p+Vector2(4,10),7)
		sprite(idx,p+Vector2(0,-3+phase*2),Vector2(width,22+phase*6),a.face>0)
	else:
		var lift:=5*maxf(0,sin(a.frame*0.34)) if a.kind=="dolphin" else 0.0
		sprite(idx,p+Vector2(a.face*a.attack_pose*20,6+phase*1.6-lift),Vector2(width,width*0.74),a.face>0,Color(0.78,0.93,1,0.79+lift*0.04))
	if a.hp<a.maxhp:
		w.draw_rect(Rect2(p.x-10,p.y-34,20*a.hp/a.maxhp,2),Color.TOMATO)
	if w.selected.get("kind","")=="animal" and w.selected.ref==a:
		w.draw_arc(p+Vector2.UP*9,16,0,TAU,16,Color.GOLD,1.5)
