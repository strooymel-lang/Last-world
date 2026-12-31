extends RefCounted

var atlas:Texture2D=load("res://assets/kingdom.webp")
const ORES=["rock","iron","coal","gold","copper","emerald"]
const MONEY=["copper","gold","emerald"]
var barter:=preload("res://scripts/barter.gd").new()
const EXTRA=["bird","fish","dolphin","shark","bandit"]
var w
var data:Dictionary={}
var roads:Array=[]
var plans:={}
var junctions:={}
var trail_tiles:={}
const DIRECTIONS:=[Vector2i.RIGHT,Vector2i(1,1),Vector2i.DOWN,Vector2i(-1,1),Vector2i.LEFT,Vector2i(-1,-1),Vector2i.UP,Vector2i(1,-1)]
var route_key:=""
var interval:=0.0
var skins:Dictionary={}
const Skins:=preload("res://scripts/skins.gd")
var lightning:=0.0
var repair_clock:=0.0
var impact:=Vector2.ZERO
var bursts:Array=[]


func setup(world,saved:Dictionary)->void:
	w=world
	map_open_water()
	lightning=0
	bursts.clear()
	data=saved.duplicate(true)
	roads.clear()
	route_key="reset"
	interval=0
	barter.setup(w)
	if not data.has("progress"):
		data={"progress":0.0,"danger":215.0,"rebuild":[],"trades":0}
		var gen:=RandomNumberGenerator.new()
		gen.seed=w.seed_val^9325
		for i in 42:
			for j in 60:
				var r:=10 if i<9 else (13 if w.stronghold!=null else 39)
				var c:Vector2i=w.spawn_cell+Vector2i(gen.randi_range(-r,r),gen.randi_range(-r,r))
				if c.distance_to(w.spawn_cell)<6 or not w._cell_free(c.x,c.y) or w.mined_cells.has(c.y*w.map_w+c.x): continue
				if w.stronghold!=null and w.stronghold.streets.has(c): continue
				if w.villagers.any(func(v):return v.cell()==c) or w.buildings.values().any(func(b):return w.entrance(b)==c): continue
				if w.target_cells(c).filter(func(n):return w.walkable_px(w.center_of(n))).size()<5: continue
				w._put(c.x,c.y,MONEY[i%3],0)
				w._set_blocked(c,true)
				break
	if not data.has("crows"): data.crows=[]
	if not data.has("next_flock"): data.next_flock=12.0
	if not data.has("losses"): data.losses={}
	if not data.has("fires"): data.fires=[]
	if not data.has("thunder"): data.thunder=6.0
	if not data.has("fauna"):
		restock()
		data.fauna=true
	# холмы и горы убраны; в старых сохранениях их список просто стирается
	data.erase("peaks")
	data.rebuild=data.get("rebuild",[]).filter(func(entry):return entry[0]!="market")
	if not data.has("trades"): data.trades=0
	routes()

func sprite_src(index:int)->Rect2:
	if index==14: return Rect2(627,936,310,300)
	if index==13: return Rect2(320,948,285,292)
	if index==8: return Rect2(0,627,305,290)
	return Rect2((index%4)*313.5,(index/4)*313.5,313,313)

func sprite(index:int,feet:Vector2,size:Vector2,flip:=false,tint:=Color.WHITE)->void:
	var rect:=Rect2(feet-Vector2(size.x/2,size.y),size)
	if flip: rect.size.x*=-1
	w.draw_texture_rect_region(atlas,rect,sprite_src(index),tint)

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
		if b.type in ["wall","gate"]:
			key+="w%d/%d/%d;"%[b.id,b.x,b.y]
			continue
		if b.type in ["farm","pen"]:
			key+="f%d/%d/%d/%d;"%[b.id,b.x,b.y,b.sx]
			continue
		if b.type=="campfire":
			continue
		if not b.done:
			key+="b%d/%d/%d;"%[b.id,b.x,b.y]
			continue
		sites.append(b)
		key+="%s/%s/%s/%s;"%[b.id,b.x,b.y,b.get("rot",0)]
	if key==route_key: return
	roads.clear()
	route_key=key
	plans.clear()
	junctions.clear()
	if sites.size()<2:
		data.lanes={}
		data.progress=0
		return
	# Use a separate grid so ordinary navigation can still cross fields and swim.
	# Only rebuild when the settlement layout changes.
	var bounds:=Rect2i(w.spawn_cell,Vector2i.ONE)
	for site in sites:
		bounds=bounds.merge(Rect2i(site.x,site.y,site.sx,site.sy))
	bounds=bounds.grow(4).intersection(Rect2i(0,0,w.map_w,w.map_h))
	var grid:=AStarGrid2D.new()
	grid.region=bounds
	grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for y in range(bounds.position.y,bounds.end.y):
		for x in range(bounds.position.x,bounds.end.x):
			var coord:=Vector2i(x,y)
			if not _clear_lane(coord): grid.set_point_solid(coord)
	var connected:Array[Vector2i]=[]
	for b in sites:
		var cells:Array=w.access_cells(b).filter(func(cell):return bounds.has_point(cell) and not grid.is_point_solid(cell))
		if w.entrance(b) in cells: cells.push_front(w.entrance(b))
		if cells.is_empty(): continue
		var c:Vector2i=cells[0]
		if connected.is_empty():
			connected.append(c)
			continue
		# Join each door to the existing network, including alternative doors
		# when a wall or tree blocks the normal entrance.
		var nearest:Vector2i=connected[0]
		for other in connected:
			if c.distance_squared_to(other)<c.distance_squared_to(nearest): nearest=other
		var steps:=grid.get_id_path(c,nearest)
		if steps.is_empty():
			for alternate in cells:
				steps=grid.get_id_path(alternate,nearest)
				if not steps.is_empty():
					c=alternate
					break
		if steps.is_empty(): continue
		var path:=PackedVector2Array()
		for step in steps:
			path.append(w.center_of(step))
			if not connected.has(step): connected.append(step)
		var a:Vector2=w.center_of(c)
		for point in path:
			if not w.in_water_px(point) and not w.in_water_px(a) and a.distance_to(point)>1:
				var src:Vector2i=w.cell_of(a)
				var dst:Vector2i=w.cell_of(point)
				var pair:=Vector2i(src.y*w.map_w+src.x,dst.y*w.map_w+dst.x)
				if pair.x>pair.y: pair=Vector2i(pair.y,pair.x)
				var id:="%d-%d"%[pair.x,pair.y]
				if not plans.has(id):
					plans[id]=[src,dst]
					roads.append(id)
			a=point
	# Legacy saves counted completed segments. Convert the prefix once.
	var old:Dictionary=data.get("lanes",{})
	var migrate:=not data.has("lanes")
	var count:=int(data.progress)
	data.lanes={}
	data.progress=0
	for i in roads.size():
		var id:String=roads[i]
		if old.has(id) or (migrate and i<count): _complete(id)

func _complete(id:String)->void:
	var edge:Array=plans[id]
	data.lanes[id]=true
	data.progress=data.lanes.size()
	for i in 2:
		var cell:Vector2i=edge[i]
		var bit:=DIRECTIONS.find(edge[1-i]-cell)
		junctions[cell]=int(junctions.get(cell,0)) | (1<<bit)

func _clear_lane(cell:Vector2i)->bool:
	var p:Vector2=w.center_of(cell)
	return w.walkable_px(p) and not w.in_water_px(p) and w.bgrid[cell.y*w.map_w+cell.x]==0 and w.settlement_area_contains(cell)

func offer_lane(v)->bool:
	if v.prof!="farmer" or w.raid_on or data.lanes.size()>=roads.size(): return false
	var busy:={}
	for other in w.villagers:
		if other.alive and other.goal=="lane": busy[other.gdata.lane]=true
	var best:=""
	var distance:=INF
	var start:=Vector2i.ZERO
	for id in roads:
		if data.lanes.has(id) or busy.has(id): continue
		var edge:Array=plans[id]
		if not _clear_lane(edge[0]) or not _clear_lane(edge[1]): continue
		for cell in edge:
			var d:float=v.pos.distance_squared_to(w.center_of(cell))
			if d<distance:
				distance=d
				start=cell
				best=id
	if best=="": return false
	var route=w.path_any(v.pos,[start])
	if route==null: return false
	if not v._go(route,"lane",{"lane":best,"start":start}): return false
	v.act="Идёт прокладывать тропу"
	return true

func lane_valid(v)->bool:
	if v.prof!="farmer" or v.goal!="lane" or w.raid_on: return false
	var id:String=v.gdata.lane
	if not plans.has(id) or data.lanes.has(id): return false
	var edge:Array=plans[id]
	return _clear_lane(edge[0]) and _clear_lane(edge[1])

func lane_end(v)->Vector2i:
	var edge:Array=plans[v.gdata.lane]
	return edge[1] if edge[0]==v.gdata.start else edge[0]

func finish_lane(v)->void:
	if not lane_valid(v) or v.pos.distance_to(w.center_of(lane_end(v)))>4: return
	_complete(v.gdata.lane)
	v.add_skill("farmer",0.035)

# Each junction shares its boundary points with adjacent cells. Bend through
# corners and bake soft dirt, gravel and scattered moss only once per shape.
func _trail_tile(mask:int,variant:int)->Texture2D:
	var tier:=G.texture_slot()
	var key:=(tier*256+mask)*3+variant
	if trail_tiles.has(key): return trail_tiles[key]
	var ends:=PackedVector2Array()
	for i in 8:
		if mask & (1<<i): ends.append(Vector2(DIRECTIONS[i])*16.0)
	var center:=Vector2(variant-1,sin(mask*3+variant)*2.0)
	var lines:=[]
	if ends.size()==2:
		var prev:=ends[0]
		# Tangents at cell edges must match the adjacent tile.
		var steps:=6+3*tier
		var bend:=center*0.28
		for j in range(1,steps+1):
			var t:=float(j)/steps
			var point:=ends[0].bezier_interpolate(Vector2.ZERO,Vector2.ZERO,ends[1],t)
			point+=bend*16.0*t*t*(1.0-t)*(1.0-t)
			lines.append([prev,point])
			prev=point
	else:
		for point in ends: lines.append([center,point])
	var scale_px:=2 if tier==2 else 1
	var image:=Image.create(48*scale_px,48*scale_px,false,Image.FORMAT_RGBA8)
	var gen:=RandomNumberGenerator.new()
	gen.seed=key*513
	for y in 48:
		for x in 48:
			var p:=Vector2(x-23.5,y-23.5)
			var d:=0.0 if mask==255 and maxf(absf(p.x),absf(p.y))<16.0 else INF
			for line in lines:
				d=minf(d,p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,line[0],line[1])))
			if tier>0:
				if d>121: continue
				var dist:=sqrt(d)
				for j in scale_px:
					for i in scale_px:
						var u:=x*scale_px+i
						var v:=y*scale_px+j
						image.set_pixel(u,v,_paving(u,v,dist,tier,gen.randf()))
				continue
			if d>64: continue
			var grit:=gen.randf()
			var r:=sqrt(d)+0.65*sin(x*0.49+y*0.27)+grit*1.7
			var alpha:=1.0-smoothstep(2.7,7.6,r)
			var soil:=Color("c99659").lerp(Color("f2d099"),0.22+grit*0.55)
			soil=soil.lerp(Color("989451"),smoothstep(3.3,7.0,r)*0.68)
			if grit<0.046:
				soil=Color("fff0c3") if grit<0.021 else Color("987954")
			soil.a=alpha
			image.set_pixel(x,y,soil)
	trail_tiles[key]=ImageTexture.create_from_image(image)
	return trail_tiles[key]

# Anchor the courses to the grid. Adjacent tiles overlap by 16 world pixels.
func _paving(x:int,y:int,d:float,tier:int,grain:float)->Color:
	var k:=2.0 if tier==2 else 1.0
	var edge:=d+sin((x+y)*PI/(8*k))*0.55+grain*1.6
	var grass:=Color("777c3d").lerp(Color("c4b865"),grain)
	var c:=Color("ac774a").lerp(Color("f2d59f"),grain*0.45+0.42)
	if tier==1:
		c=c.darkened(0.14*exp(-pow(d-3.0,2)))
		if grain<0.11: c=Color("a18a70") if grain<0.05 else Color("ffe6b8")
		c=c.lerp(grass,smoothstep(5,9,edge))
	else:
		var row:=y>>3
		var col:=(x+row*8)>>4
		var h:=sin((row%8)*14.7+(col%4)*91.3)
		var a:=float((x+row*8)%16)-7.5
		var b:=float(y%8)-3.5
		var rim:=maxf(abs(a)-6.9,abs(b)-3.25)+maxf(0,abs(a)+abs(b)-8.0)*0.46+grain*0.65
		c=Color("b49b7c").lerp(Color("f2dcb5"),0.48+h*0.25+grain*0.23)
		if rim>0.8: c=grass.darkened(0.27) if grain<0.42 else Color("82664c")
		elif rim>0: c=c.lightened(0.35) if b< -2 or a< -6 else c.darkened(0.23)
		elif grain<0.05: c=c.darkened(0.14)
		c=c.lerp(Color("cda26b"),smoothstep(5.4,8.2,edge))
		if edge>6.3 and grain<0.33: c=grass
	c.a=1.0-smoothstep(6,10.3,edge)
	return c

func ground(canvas:Node2D,view:Rect2i)->void:
	if w==null: return
	var tone:=Color.WHITE.lerp(Color("c6daeb"),w.snow_cover)
	tone.a=0.88-w.snow_cover*0.56
	if w.stronghold!=null:
		for cell in w.stronghold.streets:
			if not view.has_point(cell) or w.bgrid[cell.y*w.map_w+cell.x]!=0 or not w.stronghold.paved(cell): continue
			var mask:int=w.stronghold.streets[cell]
			var size:=Vector2(48,48)
			canvas.draw_texture_rect(_trail_tile(mask,absi(cell.x+cell.y)%3),Rect2(w.center_of(cell)-size/2,size),false,tone)
	for cell in junctions:
		if not view.has_point(cell): continue
		var index:int=cell.y*w.map_w+cell.x
		if w.revealed[index]==0 or w.solid[index]!=0 or w.bgrid[index]!=0: continue
		var tile:=_trail_tile(junctions[cell],(cell.x+2*cell.y)%3)
		canvas.draw_texture_rect(tile,Rect2(w.center_of(cell)-Vector2(24,24),Vector2(48,48)),false,tone)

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
			var back:=false if hd else row==1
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
	return w.get_stock("wood")>=4 and w.get_stock("gold")+w.get_stock("emerald")<maxi(10,w.villagers.size())

func tick(dt:float)->void:
	if w==null or w.villagers.is_empty(): return
	weather_tick(w.real_dt(dt))
	flock_tick(w.real_dt(dt))
	barter.tick(w.real_dt(dt))
	if not w.raid_on: data.danger-=w.real_dt(dt)
	if w.raid_on: repair_clock=0
	else:
		repair_clock-=w.real_dt(dt)
		if repair_clock<=0:
			repair_clock=1.0
			if (w.auto_build or w.restore_order) and threat(w.center_of(w.spawn_cell))==null:
				if w.stronghold!=null: w.stronghold.mend()
				else: mend()
				if w.restore_queue().is_empty(): w.restore_order=false
	interval-=dt
	if interval>0: return
	interval=6
	routes()
	if w.raid_on: return
	# новые ночные налёты начинаются только в темноте
	if data.danger<=0 and w.is_night(): raid()
	tools()
	distribute()

func equip(v)->void:
	for item in v.WANT_TOOLS.get(v.prof,[]):
		if v.tools.has(item): continue
		if w.take_stock(item,1):
			v.tools[item]=true
			v.stock_notice({item:1})
		elif w.craft_queue.is_empty() and w.has_station("workshop") and w.start_craft(item)=="":
			w.msg("Заказ в мастерской · "+G.RES_NAME[item])
			return

func tools()->void:
	for v in w.villagers:
		if v.alive: equip(v)

func distribute()->void:
	# Personal reserves come out of actual stocks. Leave emergency supplies public.
	for v in w.villagers:
		if not v.alive or v.goal=="trade": continue
		if v.pocket.get("emerald",0)<1 and v.pocket.get("gold",0)<3:
			if w.take_stock("emerald",1): v.pocket.emerald=1
			elif w.take_stock("gold",1): v.pocket.gold=int(v.pocket.get("gold",0))+1
		if v.pocket.get("gold",0)>=3 and v.pocket.get("grain",0)<2 and w.get_stock("grain")>=10 and w.take_stock("grain",2):
			v.pocket.grain=int(v.pocket.get("grain",0))+2
	for item in ["medicine","bread","iron"]:
		if w.get_stock(item)<(6 if item=="iron" else 4): continue
		if w.villagers.any(func(v):return v.alive and v.pocket.get(item,0)>=2): continue
		var owners=w.villagers.filter(func(v):return v.alive and v.goal!="trade" and not G.is_fighter(v.prof) and v.pocket.get(item,0)==0)
		if owners.is_empty(): continue
		var owner=owners[w.rng.randi()%owners.size()]
		if w.take_stock(item,2): owner.pocket[item]=2

var offshore:=PackedByteArray()
var sea_cells:Array[Vector2i]=[]
func map_open_water()->void:
	offshore.resize(w.map_w*w.map_h)
	offshore.fill(0)
	sea_cells.clear()
	for y in range(2,w.map_h-2):
		for x in range(2,w.map_w-2):
			var i:int=y*w.map_w+x
			if w.tiles[i]!=G.T_DEEP: continue
			var clear:=true
			for dy in range(-2,3):
				for dx in range(-2,3):
					if w.tiles[i+dy*w.map_w+dx]>G.T_SHALLOW:
						clear=false
						break
				if not clear: break
			if clear:
				offshore[i]=1
				sea_cells.append(Vector2i(x,y))
	for a in w.animals:
		if a.kind not in ["fish","dolphin","shark"] or sea_cells.is_empty(): continue
		if not open_water(a.pos):
			var nearest:Vector2=w.center_of(sea_cells[0])
			for c in sea_cells:
				var point:Vector2=w.center_of(c)
				if point.distance_squared_to(a.pos)<nearest.distance_squared_to(a.pos): nearest=point
			a.pos=nearest
		if not open_water(a.home): a.home=a.pos
		a.timer=0

func open_water(pos:Vector2)->bool:
	var c:Vector2i=w.cell_of(pos)
	return offshore[c.y*w.map_w+c.x]!=0

func restock()->void:
	if w==null: return
	var targets:={"bird":24,"fish":22,"dolphin":4,"shark":5}
	for a in w.animals:
		if a.alive and targets.has(a.kind): targets[a.kind]-=1
	for kind in targets:
		for j in maxi(targets[kind],0):
			if kind!="bird":
				if not sea_cells.is_empty():
					w.spawn_animal(kind,w.center_of(sea_cells[w.rng.randi_range(0,sea_cells.size()-1)]))
				continue
			for attempt in 180:
				var c:=Vector2i(w.rng.randi_range(3,w.map_w-4),w.rng.randi_range(3,w.map_h-4))
				if kind=="bird":
					if j<3: c=w.spawn_cell+Vector2i(w.rng.randi_range(-10,10),w.rng.randi_range(-10,10))
					elif c.distance_to(w.spawn_cell)<21: continue
				var p:Vector2=w.center_of(c)
				if kind!="bird" and not open_water(p): continue
				if kind=="bird" and (w.in_water_px(p) or not sky_clear(p)): continue
				w.spawn_animal(kind,p)
				break

# A coprime stride visits all 16 sectors. Avoidance changes only the short leg.
func _bird_route(a,dt:float)->void:
	a.flight_left-=dt
	if a.flight_left<=0 or a.pos.distance_squared_to(a.flight_goal)<64*64:
		if a.flight_sector<0:
			a.flight_sector=posmod(int(a.home.x/32)*7+int(a.home.y/32)*11,16)
		a.flight_sector=(a.flight_sector+5)%16
		var region:=Vector2(a.flight_sector%4,a.flight_sector/4)
		var extent:=Vector2(w.map_w*32,w.map_h*32)*0.25
		var offset:=Vector2(fposmod(a.home.x*0.43,0.76),fposmod(a.home.y*0.61,0.76))
		a.flight_goal=(region+Vector2(0.12,0.12)+offset)*extent
		a.flight_left=clampf(a.pos.distance_to(a.flight_goal)/44.0+8.0,18.0,90.0)
	if a.timer<=0 or a.pos.distance_squared_to(a.target)<16:
		a.target=a.flight_goal
		a.timer=3.0

func behave(a,dt:float)->void:
	a.atk_cd=maxf(0,a.atk_cd-dt)
	if a.kind=="bandit":
		var before:Vector2=a.pos
		a.step_requested=false
		rob(a,dt)
		if not a.step_requested: a.gait_velocity=Vector2.ZERO
		a.moving=before.distance_squared_to(a.pos)>0.00001
		return
	# Не выбираем случайный маршрут каждый тик на ветке.
	if a.kind=="bird" and a.perch>0:
		var branch:Vector2i=w.cell_of(a.pos)
		var obj=w.objs[branch.y*w.map_w+branch.x] if w.in_map(branch) else null
		a.timer=0
		if obj!=null and obj.t=="tree":
			a.perch=maxf(0,a.perch-dt)
			return
		a.perch=0.0
	a.timer-=dt
	a.frame+=dt*4
	if a.kind=="bird":
		_bird_route(a,dt)
	elif a.timer<=0 or a.pos.distance_to(a.target)<4:
		a.target=a.home+Vector2.from_angle(w.rng.randf()*TAU)*w.rng.randf_range(48,180)
		a.timer=w.rng.randf_range(1.6,4.5)
	if a.kind=="bird":
		var direction:Vector2=a.pos.direction_to(a.target)
		if not sky_clear(a.pos):
			for cell in w.land_cells_near(a.pos,5,50):
				if sky_clear(w.center_of(cell)):
					a.pos=w.center_of(cell)
					a.timer=0
					return
			return
		var lookup:Vector2i=w.cell_of(a.pos+direction*24)
		var tree=w.objs[lookup.y*w.map_w+lookup.x] if w.in_map(lookup) else null
		if tree!=null and tree.t=="tree" and w.rng.randf()<dt*0.25 and sky_clear(w.center_of(lookup)):
			a.target=w.center_of(lookup)
			if a.pos.distance_to(a.target)<28:
				a.pos=a.target
				a.perch=2.5
				return
		# Плавно меняем направление перед кроной или камнем, не меняя высоту спрайта скачком.
		if tree!=null and tree.t in ["tree","apple","rock","iron","coal","crystal"]:
			var side:=1.0 if a.home.x>w.center_of(lookup).x else -1.0
			for turn in [side,-side]:
				var avoid:=direction.rotated(0.76*turn)
				if sky_clear(a.pos+avoid*40):
					a.target=a.pos+avoid*62
					a.timer=1.4
					direction=avoid
					break
		if not sky_clear(a.pos+direction*20):
			for angle in [0.78,-0.78,1.57,-1.57,2.36,-2.36,PI]:
				var turn:=direction.rotated(angle)
				if sky_clear(a.pos+turn*20) and sky_clear(a.pos+turn*44):
					a.target=a.pos+turn*90
					a.timer=2
					break
		if not sky_clear(a.pos.move_toward(a.target,44*dt)):
			a.timer=0
			return
	if a.kind=="shark":
		for v in w.villagers:
			if not v.alive or v.swim>0 or not w.in_water_px(v.pos): continue
			var dist:float=a.pos.distance_to(v.pos)
			if dist>220 or not open_water(v.pos): continue
			a.target=v.pos
			if dist<26 and a.atk_cd<=0:
				w.hurt_villager(v,28,"акулы",a)
				a.atk_cd=2.5
				a.attack_pose=0.18
			break
	var next:Vector2=a.pos.move_toward(a.target,a.STATS[a.kind].speed*dt)
	if next.x<16 or next.y<16 or next.x>=w.map_w*32-16 or next.y>=w.map_h*32-16 or (a.kind!="bird" and not open_water(next)):
		if a.kind!="bird":
			a.timer=0.0
			a.moving=false
			var heading:Vector2=a.pos.direction_to(a.target)
			if heading==Vector2.ZERO: heading=Vector2.RIGHT
			for turn in [1.57,-1.57,2.36,-2.36,PI,0.78,-0.78]:
				var course:=heading.rotated(turn)
				if open_water(a.pos+course*8) and open_water(a.pos+course*26):
					a.target=a.pos+course*26
					a.timer=1.4
					break
			return
		a.timer=0
		return
	if absf(next.x-a.pos.x)>0.01: a.face=1 if next.x>a.pos.x else -1
	a.pos=next
	a.moving=true

# Check the body, wings and the roofs projecting above the footprint.
func sky_clear(p:Vector2)->bool:
	if p.x<22 or p.y<36 or p.x>w.map_w*32-22 or p.y>w.map_h*32-18: return false
	for y in range(maxi(0,int((p.y-30)/32)),mini(w.map_h,int((p.y+88)/32)+1)):
		for x in range(int((p.x-21)/32),int((p.x+21)/32)+1):
			var id:int=w.bgrid[y*w.map_w+x]
			if not id: continue
			var b=w.buildings[id]
			if b.type in ["farm","pen"]: continue
			var roof:=94 if b.type=="tower" else (52 if b.type in ["wall","gate","campfire"] else 80)
			if p.y+5>(b.y+b.sy)*32-roof: return false
	return true

func crows_here()->bool:
	return w.season()!=3 and not data.get("crows",[]).is_empty() and data.crows[0].phase!="flee"

func scatter()->void:
	if not crows_here(): return
	G.firework("s_crows",0.85)
	for bird in data.crows:
		bird.phase="flee"
		bird.time=0.0
	data.next_flock=65

func grain_yield(b)->int:
	return 8-clampi(int(data.losses.get(str(b.id),0)),0,2)

func harvest(b)->int:
	var key:=str(b.id)
	var total:=grain_yield(b)
	data.losses.erase(key)
	if crows_here() and int(data.crows[0].field)==b.id: scatter()
	return total

func flock_tick(dt:float)->void:
	if w.season()==3:
		if data.crows.is_empty(): return
		for bird in data.crows:
			if bird.phase!="flee":
				bird.phase="flee"
				bird.time=0.0
			bird.time+=dt
		if data.crows[0].time>=1.5:
			data.crows.clear()
			data.next_flock=12.0
		return
	if data.crows.is_empty():
		data.next_flock-=dt
		if data.next_flock>0 or w.raid_on: return
		data.next_flock=2
		for b in w.buildings.values():
			if b.type!="farm" or not b.done or b.stage!=2 or data.losses.get(str(b.id),0)>=2: continue
			var pos:=middle(b)
			for j in 3:
				data.crows.append({"field":b.id,"x":pos.x+(j-1)*16,"y":pos.y+(j%2)*13,"time":0.0,"phase":"land"})
			w.msg("Вороны на поле! Разгони их, пока зерно цело.")
			break
		return
	var lead=data.crows[0]
	var field=w.buildings.get(int(lead.field))
	if crows_here() and (field==null or field.stage!=2 or w.raid_on or middle(field).distance_to(Vector2(lead.x+16,lead.y))>8): scatter()
	if field==null: data.losses.erase(str(int(lead.field)))
	for bird in data.crows: bird.time+=dt
	if lead.phase=="flee":
		if lead.time>=1.5: data.crows.clear()
		return
	if lead.phase=="land" and lead.time>=1.5:
		for bird in data.crows:
			bird.phase="peck"
			bird.time=0
	elif lead.phase=="peck" and lead.time>=8:
		var key:=str(field.id)
		data.losses[key]=int(data.losses.get(key,0))+1
		w.fx_text(middle(field),"−1 зерно",Color.ORANGE)
		lead.time=0
		if data.losses[key]>=2: scatter()

func draw_flock()->void:
	if w.season()==3 and not data.crows.is_empty() and data.crows[0].phase!="flee": return
	for bird in data.crows:
		var t:float=bird.time
		var flying:bool=bird.phase!="peck"
		var z:=0.0
		if flying: z=1.0-t/1.5 if bird.phase=="land" else t/1.5
		z=clampf(z,0.0,1.0)
		var dir:=1 if int(bird.x/16)%2==0 else -1
		var p:=Vector2(bird.x+dir*z*25,bird.y-z*47)
		var frame:=int(t*14+bird.x)%8 if flying else 8+int(t*6+bird.x)%4
		w._shadow(Vector2(bird.x,bird.y+7),8.0*(1.0-z*0.6))
		var rect:=Rect2(p+Vector2(-20,-24),Vector2(40,32))
		if dir<0: rect.size.x*=-1
		w.draw_texture_rect_region(Skins.atlas("fauna"),rect,Skins.src("crow",frame),Color(1,1,1,clampf((1-z)*4,0,1)))

# середина стаи, над ней висит кнопка «Разогнать ворон»
func flock_point()->Vector2:
	var sum:=Vector2.ZERO
	for bird in data.crows: sum+=Vector2(bird.x,bird.y)
	return sum/maxi(1,data.crows.size())

func threat(p:Vector2):
	for a in w.animals:
		if a.alive and a.kind=="bandit" and a.pos.distance_to(p)<650: return a
	return null

func raid()->void:
	data.danger=35
	# растущему поселению без казармы отбиваться нечем - разбойник пока не приходит
	if w.stronghold!=null and w.stronghold.data.get("growth",false) and not w.stronghold.data.get("armed",false): return
	var p:Vector2=w.center_of(w.spawn_cell)
	var depot=w.nearest_building_of(p,["storage"])
	if w.is_night():
		var target_building=w.nearest_building_of(p,["house","tower"])
		if target_building!=null and w.path_any(p,w.access_cells(target_building))!=null: depot=target_building
	if depot==null: depot=w.nearest_building_of(p,["house","workshop","wall"])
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
		w.msg("Налёт! Разбойник в плаще у поселения.")
		for guard in w.villagers:
			if guard.alive and G.is_fighter(guard.prof) and guard.goal!="shore":
				guard.interrupt()
				if guard._can_hunt(a): guard._start_hunt(a)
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
			var target:=Vector2(job.tx,job.ty) if job.has("tx") else door
			blast(target,a)
			a.attack_pose=0.18
		return
	if b==null or job.get("leave",false):
		a._raid_walk(a.home,54,dt)
		if a.pos.distance_to(a.home)<16: a.alive=false
		return
	if not Rect2i(b.x-1,b.y-1,b.sx+2,b.sy+2).has_point(w.cell_of(door)) or not w.walkable_px(door):
		var path=w.path_any(a.pos,w.access_cells(b))
		if path==null:
			job.leave=true
			return
		door=path[path.size()-1]
		job.x=door.x
		job.y=door.y
	var dist:float=a.pos.distance_to(door)
	if a.atk_cd<=0 and job.get("throws",0)<3:
		var victim=w.nearest_villager(a.pos,118)
		var fence=w.nearest_building_of(a.pos,["wall"])
		var mark:=Vector2.ZERO
		if dist<88 and job.get("throws",0)==0:
			mark=middle(b)
		elif victim!=null and not victim.inside:
			mark=victim.pos
		elif fence!=null and a.pos.distance_to(middle(fence))<84 and not job.get("wall_hit",false):
			mark=middle(fence)
			job.wall_hit=true
		elif dist<88:
			mark=middle(b)
		if mark!=Vector2.ZERO:
			job.throws=int(job.get("throws",0))+1
			job.tx=mark.x
			job.ty=mark.y
			job.fuse=0.85
			a.atk_cd=3.2
			return
	if dist>13:
		a._raid_walk(door,45,dt)
	else:
		if b.type=="storage" and not job.get("stolen",false):
			job.stolen=true
			for item in ["gold","iron","wood"]:
				var n:=mini(w.get_stock(item),3)
				if n>0 and w.take_stock(item,n):
					job.loot[item]=int(job.loot.get(item,0))+n
					w.fx_text(a.pos,"−"+w.materials({item:n}),Color("ffb062"))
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
		data.rebuild.append([b.type,b.x,b.y,b.rot,b.lvl])
		w.demolish(b,true)
		w.msg("Разрушено · "+G.BUILD[b.type].name)

func mend()->void:
	repair_one(data.rebuild)

# Восстановление разрушенного. Повреждённые постройки чинят сами строители.
func repair_one(queue:Array)->bool:
	for perimeter in [true,false]:
		for slot in queue:
			if (slot[0] in ["gate","wall"])!=perimeter: continue
			var c:=Vector2i(int(slot[1]),int(slot[2]))
			var old=w.buildings.get(w.bgrid[c.y*w.map_w+c.x])
			if old!=null:
				if w.stronghold!=null and c==w.stronghold.gate() and old.type=="gate": w.stronghold.data.gate=old.id
				queue.erase(slot)
				return true
			var site=w.place_building(slot[0],c,false,int(slot[3]) if slot.size()>3 else 0,true)
			if site==null: continue
			site.restoring=true
			for worker in w.villagers:
				if worker.prof!="builder" or not worker.alive or not worker.order.is_empty(): continue
				if worker.goal=="build":
					var job=w.get_building(worker.gdata.get("bid",0))
					if job!=null and job.get("restoring",false) and job.type in ["wall","gate"]: continue
				if worker.goal in ["build","upgrade"] or worker.state=="idle": worker.interrupt()
			if slot.size()>4: site.lvl=int(slot[4])
			if w.stronghold!=null and c==w.stronghold.gate(): w.stronghold.data.gate=site.id
			queue.erase(slot)
			return true
	return false

# Разбойник в том же художественном стиле, что и жители выбранного набора: тёмный плащ, повязка, мешок.
const EnemyArt:=preload("res://scripts/enemy_art.gd")
func draw_bandit(a)->void:
	EnemyArt.draw(w,"bandit",a)

func draw_creature(a)->void:
	var p:Vector2=a.pos
	var idx:=8+EXTRA.find(a.kind)
	var width:float=a.STATS[a.kind].fw
	var phase:=sin(float(a.frame))
	if a.kind=="bandit":
		w._shadow(p,9)
		draw_bandit(a)
		if a.robbery.has("fuse"):
			var u:=1-float(a.robbery.fuse)/0.85
			var end:=Vector2(a.robbery.get("tx",a.robbery.x),a.robbery.get("ty",a.robbery.y))
			var spark:Vector2=(p+Vector2(0,-21)).lerp(end,u)-Vector2(0,sin(PI*u)*40)
			w.draw_circle(spark,4,Color("cd3e1a"))
			w.draw_circle(spark+Vector2(1,-3),2,Color("ffed90"))
			w.draw_arc(end,42,0,TAU,18,Color.ORANGE,1.4)
	elif a.kind=="bird":
		# взмахи сменяются планированием, тень живёт своей высотой
		var t:float=w.anim_t+a.home.x*0.01
		var glide:=fmod(t,5.0)>3.4
		var frame:=1 if glide or a.perch>0 else int(t*11)%8
		var lift:=-7.0 if a.perch>0 else sin(t*2.2)*4.0
		w._shadow(p+Vector2(4,12),9.0-lift*0.5)
		var rect:=Rect2(p+Vector2(-24,-36+lift),Vector2(48,40))
		if a.face<0: rect.size.x*=-1
		w.draw_texture_rect_region(Skins.atlas("fauna"),rect,Skins.src("eagle",frame))
	elif a.kind=="shark":
		var t:float=w.anim_t+a.home.y*0.01
		var frame:=int(t*9)%8
		if a.attack_pose>0: frame=9 if a.attack_pose<0.09 else 8
		var at:=p+Vector2(a.face*a.attack_pose*20,sin(t*2.6)*1.6)
		var s:=Skins.scale()
		var cell:Rect2=Skins.src("shark",frame)
		for i in (0 if w.far_view() else 3):
			var u:=fmod(t*0.8+i/3.0,1.0)
			w.draw_arc(at+Vector2(-a.face*(24+u*22),2),3+u*8,-1.2 if a.face<0 else PI-1.2,1.2 if a.face<0 else PI+1.2,8,Color(0.85,0.95,1,0.6*(1-u)),1.3)
			w.draw_circle(at+Vector2(a.face*(30+sin(t*3+i)*3),-4-u*14),1.0+i*0.4,Color(0.85,0.95,1,0.55*(1-u)))
		var side:=-1.0 if a.face<0 else 1.0
		# верх над водой, брюхо просвечивает сквозь воду
		for part in [[0,23,1.0],[23,13,0.45]]:
			var rect:=Rect2(at+Vector2(-32,-24+part[0]),Vector2(64*side,part[1]))
			w.draw_texture_rect_region(Skins.atlas("fauna"),rect,Rect2(cell.position.x,cell.position.y+part[0]*s,64*s,part[1]*s),Color(1,1,1,part[2]))
		if not w.far_view(): w.draw_line(at+Vector2(-22,-1),at+Vector2(24,-1),Color(0.85,0.95,1,0.45),1.2)
	else:
		# пиксельные спрайты в одном стиле с акулой и жителями (tools/make_sea.py)
		var dolphin:bool=a.kind=="dolphin"
		var t:float=w.anim_t*(3.1 if dolphin else 5.0)+a.home.x
		var leap:=maxf(0,sin(t*0.38)) if dolphin else 0.0
		var size:=Vector2(56,32) if dolphin else Vector2(28,18)
		var frame:=int(t*2.0)%8
		var at:=p+Vector2(0,sin(t)*1.3-7*leap)
		var side:=-1.0 if a.face<0 else 1.0
		var belly:=size.y*0.68
		for part in [[0.0,belly,1.0],[belly,size.y-belly,0.45+leap*0.55]]:
			var rect:=Rect2(at+Vector2(-size.x*0.5,-size.y*0.65+part[0]),Vector2(size.x*side,part[1]))
			var s:=Skins.scale()
			var cell:Rect2=Skins.src("dolphin" if dolphin else "fish",frame)
			w.draw_texture_rect_region(Skins.atlas("fauna"),rect,Rect2(cell.position.x,cell.position.y+part[0]*s,size.x*s,part[1]*s),Color(1,1,1,part[2]))
		if leap<0.2 and w.camera!=null and w.camera.zoom.x>=0.85:
			w.draw_line(at+Vector2(-size.x*0.4,-size.y*0.65+belly),at+Vector2(size.x*0.4,-size.y*0.65+belly),Color(0.84,0.97,1,0.45),1)
	w.health_strip(p+Vector2(0,-34),a.hp,a.maxhp,a.kind=="bandit" or (w.selected.get("kind","")=="animal" and w.selected.ref==a),a.hostile(),a)
	if w.selected.get("kind","")=="animal" and w.selected.ref==a:
		w.draw_arc(p+Vector2.UP*9,16,0,TAU,16,Color.GOLD,1.5)

func middle(b)->Vector2:
	return Vector2(b.x+b.sx*0.5,b.y+b.sy*0.5)*32

func distance_to_site(p:Vector2,b)->float:
	var r:=Rect2(b.x*32,b.y*32,b.sx*32,b.sy*32)
	return p.distance_to(p.clamp(r.position,r.end))

func blast(p:Vector2,attacker)->void:
	bursts.append({"p":p,"t":0.4})
	w.sfx_at(p,"hit",0.65)
	for v in w.villagers:
		if v.alive and not v.inside and v.pos.distance_to(p)<=42:
			w.hurt_villager(v,12,"петарды",attacker)
	for b in w.buildings.values():
		var d:=distance_to_site(p,b)
		if d>=38 or not b.done: continue
		var damage:=60 if d<1 else 22
		var robbery:bool=attacker is Animal and attacker.kind=="bandit" and b.type in ["house","tower"] and w.buildings.has(b.id)
		strike(b,damage)
		if robbery and not w.buildings.has(b.id):
			if not attacker.robbery.has("loot"): attacker.robbery.loot={}
			var lost:=0
			for item in G.RES_ORDER:
				if item in ["axe","pickaxe","spear","sword","bread","medicine"]: continue
				var n:=floori(w.get_stock(item)*7.0/100.0)
				if n>0 and w.take_stock(item,n):
					attacker.robbery.loot[item]=int(attacker.robbery.loot.get(item,0))+n
					lost+=n
			w.msg("Разбойник разрушил "+G.BUILD[b.type].name+". Потеряно ресурсов: "+str(lost))
		w.fx_text(middle(b),"−%d"%damage,Color.ORANGE)

const BOLT_DAMAGE:=45.0
const BOLT_BUILDING_CHANCE:=0.25

# Одна молния - одно событие: урон постройке снимается здесь один раз и не зависит от FPS и графики.
func ignite(c:Vector2i)->void:
	if not w.in_map(c): return
	var b=w.get_building(w.bgrid[c.y*w.map_w+c.x])
	if b!=null and (not b.done or b.type=="campfire"): b=null
	if b==null and w.in_water_px(w.center_of(c)): return
	impact=w.center_of(c)
	lightning=0.34
	w.sfx_at(impact,"hit",0.48)
	if b==null:
		data.fires.append({"x":c.x,"y":c.y,"life":9.0,"pulse":0.5})
		w.msg("Молния ударила в землю!")
		return
	# гроза сама по себе не сносит постройки: не ниже четверти прочности
	var full:float=w.max_hp(b)
	var damage:=minf(BOLT_DAMAGE,full-float(b.get("wounds",0))-full*0.25)
	w.msg("Молния ударила: "+G.BUILD[b.type].name)
	if damage>0:
		strike(b,damage)
		w.fx_text(middle(b),"−%d"%int(damage),Color.ORANGE)

# Случайная точка только из открытой территории; иногда - стоящая на ней постройка.
func strike_point()->Variant:
	if w.rng.randf()<BOLT_BUILDING_CHANCE:
		var sites:Array=[]
		for b in w.buildings.values():
			if b.done and b.type!="campfire" and w.revealed[int(b.y)*w.map_w+int(b.x)]: sites.append(Vector2i(b.x,b.y))
		if not sites.is_empty(): return sites[w.rng.randi_range(0,sites.size()-1)]
	var open:=PackedInt32Array()
	for i in w.revealed.size():
		if w.revealed[i] and w.tiles[i]>G.T_SHALLOW: open.append(i)
	if open.is_empty(): return null
	var i:int=open[w.rng.randi_range(0,open.size()-1)]
	return Vector2i(i%w.map_w,i/w.map_w)

func weather_tick(dt:float)->void:
	lightning=maxf(0,lightning-dt)
	for burst in bursts:
		burst.t-=dt
	while not bursts.is_empty() and bursts[0].t<=0: bursts.pop_front()
	if w.weather=="storm":
		data.thunder-=dt
		if data.thunder<=0:
			data.thunder=w.rng.randf_range(19,32)
			var spot=strike_point()
			if spot!=null: ignite(spot)
	else: data.thunder=6
	if data.fires.is_empty(): return
	for f in data.fires.duplicate():
		f.life-=dt*(1.6 if w.weather=="storm" else (1.3 if w.weather=="rain" else 1.0))
		if f.life<=0:
			data.fires.erase(f)
			continue
		if f.life<=2: continue
		f.pulse-=dt
		if f.pulse>0: continue
		f.pulse+=1.5
		var p:Vector2=w.center_of(Vector2i(f.x,f.y))
		for v in w.villagers:
			if v.alive and not v.inside and v.pos.distance_to(p)<22:
				w.hurt_villager(v,3,"огня")

func draw_events()->void:
	if w==null: return
	barter.draw()
	draw_flock()
	for f in data.fires:
		var p:Vector2=w.center_of(Vector2i(f.x,f.y))
		if not w.revealed[int(f.y)*w.map_w+int(f.x)]: continue
		if not w.get_viewport_rect().grow(64).has_point(w.get_canvas_transform()*p): continue
		var heat:=clampf((float(f.life)-2)/7,0,1)
		var fade:=minf(1,float(f.life))
		w.draw_set_transform(p,0,Vector2(1,0.53))
		w.draw_circle(Vector2.ZERO,11,Color(0.23,0.13,0.08,fade))
		w.draw_circle(Vector2.ZERO,8,Color(0.07,0.05,0.04,fade))
		for j in 7:
			var q:=Vector2.from_angle(j*TAU/7)*(6+j%3)
			w.draw_circle(q,1.8,Color(0.34+heat*0.6,0.17,0.05,fade))
		w.draw_set_transform(Vector2.ZERO)
		if heat>0:
			var r:=Vector2.ONE*(24+3*sin(w.anim_t*11))*heat
			w.draw_texture_rect(G.tex("glow"),Rect2(p-r,r*2),false,Color(1,0.37,0.08,heat))
			w._draw_flame(p,0.75*sqrt(heat),int(f.x),heat)
		w.smoke_at(p-Vector2(0,8*heat),Color("78716b"),fade)
	if lightning>0:
		var low:=G.texture_slot()==0
		var previous:=impact
		for i in range(1,7 if low else 19):
			var next:=impact+Vector2(i*5+sin(i*24.7)*15,-i*(84 if low else 42))
			# разряд не рисуется над неоткрытой территорией
			var c:Vector2i=w.cell_of(next)
			if not w.in_map(c) or not w.revealed[c.y*w.map_w+c.x]: break
			if not low: w.draw_line(previous,next,Color(0.47,0.64,1,lightning*0.8),7)
			w.draw_line(previous,next,Color(0.94,0.98,1,minf(1,lightning*5)),2.3)
			previous=next
	for burst in bursts:
		var u:=clampf(1-burst.t/0.4,0,1)
		w.draw_arc(burst.p,1+41*u,0,TAU,24,Color(1,0.6,0.23,1-u),2.0)
		for i in 9:
			var ray:=Vector2.from_angle(i*TAU/9)
			w.draw_line(burst.p+ray*17*u,burst.p+ray*34*u,Color(1,0.88,0.35,1-u),2)
