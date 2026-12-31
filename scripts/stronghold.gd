extends RefCounted
const R := 15
var w
var data := {"gate":0,"age":0.0}
var streets:Dictionary={}
func street_plan()->void:
	streets.clear()
	for i in range(-14,15):
		for x in [-7,0,7]:
			var v:Vector2i=w.spawn_cell+Vector2i(x,i)
			streets[v]=int(streets.get(v,0))|68
		for y in [-7,0,7]:
			var h:Vector2i=w.spawn_cell+Vector2i(i,y)
			streets[h]=int(streets.get(h,0))|17

func reserved(c:Vector2i,kind:String)->bool:
	if kind!="mine" and data.get("growth",false):
		var size:Array=G.BUILD[kind].size
		var lot:=Rect2i(w.spawn_cell+Vector2i(10,-11),Vector2i(2,2))
		if lot.intersects(Rect2i(c,Vector2i(size[0],size[1]))): return true
	for x in G.BUILD[kind].size[0]:
		for y in G.BUILD[kind].size[1]:
			if streets.has(c+Vector2i(x,y)): return true
	return false

func _init(world) -> void:
	w=world

func inside(c: Vector2i, margin:=0) -> bool:
	var d: Vector2i = c-w.spawn_cell
	return maxi(absi(d.x),absi(d.y))<R+margin

func territory(c:Vector2i,margin:=0)->bool:
	var d:Vector2i=c-w.spawn_cell
	return maxi(absi(d.x),absi(d.y))<int(data.get("radius",R))+margin

func expand_if_ready()->void:
	if w.raid_on or w.hall_level()<2 or w.free_beds()<1 or w.food_total()<3*w.villagers.size(): return
	if w.get_stock("wood")<30 or w.get_stock("stone")<10: return
	var radius:=int(data.get("radius",R))
	if radius>=maxi(w.map_w,w.map_h): return
	var available:=[]
	for side in SIDES:
		for lane in [0,-7,7]:
			var next:Vector2i=w.spawn_cell+side*(radius+1)+Vector2i(-side.y,side.x)*lane
			if w.in_map(next) and w.tiles[next.y*w.map_w+next.x]>G.T_SHALLOW and w.walkable_px(w.center_of(next)):
				available.append(next)
	if not available.is_empty() and w.path_any(w.center_of(w.spawn_cell),available)!=null:
		data.radius=radius+1

func gate() -> Vector2i:
	return w.spawn_cell+Vector2i(0,R)

func foundation() -> void:
	w.revealed.fill(1)
	for y in range(-R-2,R+3):
		for x in range(-R-2,R+3):
			var c: Vector2i=w.spawn_cell+Vector2i(x,y)
			var i: int=c.y*w.map_w+c.x
			var dist:=maxi(absi(x),absi(y))
			if dist>R and dist>R+1+sin(x*0.57+y*0.46): continue
			w.objs[i]=null
			w.solid[i]=0
			if w.tiles[i] not in [G.T_DARK,G.T_GRASS,G.T_DIRT]:
				w.tiles[i]=G.T_DARK if sin(x*0.5)+cos(y*0.75)>1.05 else G.T_GRASS
			if maxi(abs(x),abs(y))<=R+1: w.revealed[i]=1
	data.quarters=true
	street_plan()

func ready_build(kind: String,c: Vector2i):
	var b = w.place_building(kind,c,true)
	b.done=true
	b.prog=1.0
	w._make_light(b)
	return b

func start() -> void:
	w.raid_cd=180.0
	w.time_s=G.DAY_LEN/3.0
	w.stock={"wood":98,"stone":78,"iron":19,"plank":26,"berries":45,"grain":38,"bread":24,"medicine":6,"coal":9,"mushrooms":12}
	for i in range(-R,R+1):
		for sign_x in [-1,1]:
			var b=ready_build("gate" if i==0 and sign_x==1 else "wall",w.spawn_cell+Vector2i(i,R*sign_x))
			if i==0 and sign_x==1: data.gate=b.id
			if absi(i)<R: ready_build("wall",w.spawn_cell+Vector2i(R*sign_x,i))
	for side in [-1,1]: ready_build("tower",gate()+Vector2i(side*3,-1))
	for side in [Vector2i.UP,Vector2i.LEFT,Vector2i.RIGHT]:
		for offset in [-6,6]: ready_build("tower",w.spawn_cell+side*(R-1)+Vector2i(-side.y,side.x)*offset)
	ready_build("campfire",w.spawn_cell)
	ready_build("well",w.spawn_cell+Vector2i(-2,0))
	for x in [-12,-5,4,10]:
		ready_build("house",w.spawn_cell+Vector2i(x,4))
	for x in [-12,10]: ready_build("house",w.spawn_cell+Vector2i(x,10))
	var layout:={"townhall":[3,9],"storage":[-5,-4],"barracks":[-5,10],"sawmill":[-12,-11],"mine":[10,-11]}
	for kind in layout:
		var cell:Vector2i=w.spawn_cell+Vector2i(layout[kind][0],layout[kind][1])
		var b=ready_build(kind,cell)
		if kind=="mine":
			for fc in w.footprint_cells(b): w.tiles[fc.y*w.map_w+fc.x]=G.T_STONE
	for x in [-5,3]:
		for y in [-12,-4]:
			if x==-5 and y==-4: continue
			var field=ready_build("farm",w.spawn_cell+Vector2i(x,y))
			if y==-12:
				field.stage=1
				field.grow=w.rng.randf_range(22,54)
	for x in [-13,13]:
		for y in [-13,13]: ready_build("tower",w.spawn_cell+Vector2i(x,y))
	for x in [-9,9]: ready_build("campfire",w.spawn_cell+Vector2i(x,1))
	_scatter([])
	var jobs := ["builder","miner","farmer","miner","builder","farmer","archer","archer","spearman","swordsman"]
	for i in jobs.size():
		var v=w.add_villager(w.spawn_cell+Vector2i(i-5,1),jobs[i])
		v.job_wait=180
	w.assign_homes()
	w.msg("Гарнизон готов. До первого штурма три минуты.")

# Природа внутри будущих стен. keep - клетки будущих построек, их не занимаем.
func _scatter(keep: Array) -> void:
	var counts:={"tree":40,"bush":14,"rock":12,"iron":6,"coal":5,"mush":8,"crystal":3}
	for item in counts:
		for i in int(counts[item]):
			for attempt in 80:
				var c: Vector2i=w.spawn_cell+Vector2i(w.rng.randi_range(-13,13),w.rng.randi_range(-13,13))
				if streets.has(c) or absi(c.x-w.spawn_cell.x)<2 or absi(c.y-w.spawn_cell.y)<2 or not w._cell_free(c.x,c.y): continue
				if keep.any(func(r):return r.has_point(c)): continue
				if G.OBJ[item].solid and (c.x%2!=0 or c.y%2!=0): continue
				w._put(c.x,c.y,item)
				if G.OBJ[item].solid: w._set_blocked(c,true)
				break

# ---------------- Постепенная застройка новых миров ----------------
# Ориентир планировки: площадь с костром, кварталы, поля, склад, казарма, стены с воротами и вышками.
const SLOTS := {
	"well":[[-2,0]],
	"house":[[-5,4],[4,4],[-12,4],[10,4],[-12,10],[10,10]],
	"farm":[[-5,-12],[3,-12],[3,-4]],
	"pen":[[8,-5],[8,12]],
	"campfire":[[-9,1],[9,1]],
	"storage":[[-5,-4]],
	"sawmill":[[-12,-11]],
	"mine":[[10,-11]],
	"townhall":[[3,9]],
	"barracks":[[-5,10]],
	"workshop":[[-12,-4]],
	"tower":[[-3,14],[3,14],[-13,-13],[13,-13],[-13,13],[13,13],[-6,-14],[6,-14],[-14,6],[-14,-6],[14,6],[14,-6]],
}
# этапы: [постройка, сколько должно быть]
const PLAN := [
	["well",1],["house",2],["farm",1],["house",3],["farm",2],["storage",1],
	["mine",1],["campfire",2],["sawmill",1],["house",4],["depot",1],["pen",1],["farm",3],["barracks",1],
	["house",6],["tower",2],["townhall",1],["campfire",3],["workshop",1],["wall",120],["tower",4],
	["house",8],["tower",12],["house",14],["pen",2],["farm",6]]

func found_village() -> void:
	data.growth=true
	data.road=1
	data.palisade=0
	data.gate=0
	w.auto_build=true
	w.raid_cd=240.0
	w.time_s=G.DAY_LEN/3.0
	w.stock={"wood":60,"stone":30,"berries":30,"bread":12,"grain":12,"mushrooms":6}
	# выход горной породы под будущую шахту
	for y in range(-12,-8):
		for x in range(9,13):
			var c: Vector2i=w.spawn_cell+Vector2i(x,y)
			w.tiles[c.y*w.map_w+c.x]=G.T_STONE
	var keep: Array=[]
	for kind in SLOTS:
		var size: Array=G.BUILD[kind].size
		for at in SLOTS[kind]: keep.append(Rect2i(w.spawn_cell+Vector2i(at[0],at[1]),Vector2i(size[0],size[1])))
	_scatter(keep)
	var fire=ready_build("campfire",w.spawn_cell)
	fire.fuel=100.0
	var jobs := ["builder","builder","miner","farmer","miner","miner"]
	for i in jobs.size():
		var v=w.add_villager(w.spawn_cell+Vector2i(i-3,1),jobs[i])
		if v.prof=="miner": v.tools={"axe":true,"pickaxe":true}
		v.job_wait=60
	w.msg("Здесь будет поселение. Жители сами соберут ресурсы и постепенно всё отстроят.")

func paved(c: Vector2i) -> bool:
	if not data.get("growth",false): return true
	var d: Vector2i=c-w.spawn_cell
	var reach:=int(data.get("road",1))
	return reach>1 and d.length_squared()<=reach*reach

# Стартовый частокол растёт небольшими группами. Сохранённый курсор
# не позволяет застроить снесённую игроком секцию повторно.
var border: Array=[]
func raise_fence()->void:
	if not data.has("palisade") or w.raid_on: return
	var cursor:=int(data.palisade)
	if cursor>=8*R: return
	if border.is_empty(): border=ring()
	# Process walls before crossings even when the first cell is the south gate.
	var batch:=border.slice(cursor,mini(cursor+4,border.size()))
	data.palisade=cursor+batch.size()
	var ordered:=[]
	for c in batch:
		if c.x!=w.spawn_cell.x and c.y!=w.spawn_cell.y: ordered.append(c)
	for c in batch:
		if c.x==w.spawn_cell.x or c.y==w.spawn_cell.y: ordered.append(c)
	for c in ordered:
		if not w.can_place("wall",c) or data.get("gaps",[]).any(func(g):return Vector2i(g[1],g[2])==c): continue
		if w.villagers.any(func(v):return v.cell()==c): continue
		var crossroad:bool=c.x==w.spawn_cell.x or c.y==w.spawn_cell.y
		if crossroad and not _beside_fence(c): continue
		var b=ready_build("gate" if crossroad else "wall",c)
		b.starter=true
		if c==gate(): data.gate=b.id

# Секции периметра: сначала ворота, дальше по кругу от них.
func ring() -> Array:
	var out: Array=[gate()]
	for i in range(1,R+1):
		for side in [-1,1]: out.append(w.spawn_cell+Vector2i(i*side,R))
	for i in range(R-1,-R,-1):
		for side in [-1,1]: out.append(w.spawn_cell+Vector2i(R*side,i))
	for i in range(R,-1,-1):
		out.append(w.spawn_cell+Vector2i(i,-R))
		if i>0: out.append(w.spawn_cell+Vector2i(-i,-R))
	return out

func _beside_fence(c:Vector2i)->bool:
	for side in SIDES:
		var n:Vector2i=c+side
		if not w.in_map(n): continue
		var b=w.buildings.get(w.bgrid[n.y*w.map_w+n.x])
		if b!=null and b.type=="wall" and b.done: return true
	return false

func _perimeter_site() -> bool:
	var open:=0
	for b in w.buildings.values():
		if b.type in ["wall","gate"] and not b.done: open+=1
	for c in ring():
		if open>=4: break
		if w.bgrid[c.y*w.map_w+c.x]!=0 or data.get("gaps",[]).any(func(g):return Vector2i(g[1],g[2])==c): continue
		var offset:Vector2i=c-w.spawn_cell
		var crossing:=offset.x==0 or offset.y==0
		if crossing and not _beside_fence(c): continue
		var kind: String="gate" if crossing else "wall"
		if not w.can_afford(kind): break
		var site=w.place_building(kind,c)
		if site==null: continue
		if kind=="gate" and c==gate(): data.gate=site.id
		open+=1
		return true
	return open>0

func perimeter_left() -> int:
	return ring().filter(func(c):return w.bgrid[c.y*w.map_w+c.x]==0 and w.can_place("wall",c)).size()

func _place_planned(kind: String) -> bool:
	for at in SLOTS.get(kind,[]):
		var c: Vector2i=w.spawn_cell+Vector2i(at[0],at[1])
		if not w.can_place(kind,c): continue
		var site=w.place_building(kind,c)
		if site!=null:
			w.msg("Совет начал стройку — "+G.BUILD[kind].name)
			return true
	if kind=="mine":
		# Старое поселение могло занять угол участка фермой. Проверяем весь выход породы.
		for y in range(-12,-8):
			for x in range(8,13):
				var spot:Vector2i=w.spawn_cell+Vector2i(x,y)
				if not w.can_place(kind,spot) or reserved(spot,kind): continue
				if w.place_building(kind,spot)!=null: return true
	return worksite(kind)

# Что строить следующим. Этапы идут по порядку; если на текущий долго не хватает
# ресурсов, берём следующий доступный, чтобы поселение не застывало.
func _recover_quarry()->void:
	# Старый мир мог исчерпать камень до первой шахты. Обнажаем жилу, которую ещё надо добыть.
	var missing:int=G.build_cost("mine").stone-w.get_stock("stone")
	if missing<=0 or total("mine")>0 or data.get("quarry",false): return
	for y in range(-R+1,R):
		for x in range(-R+1,R):
			var cell:Vector2i=w.spawn_cell+Vector2i(x,y)
			var obj=w.objs[cell.y*w.map_w+cell.x]
			if obj!=null and obj.t=="rock" and obj.amt>0: return
	for offset in [Vector2i(12,-12),Vector2i(9,-12),Vector2i(12,-9),Vector2i(9,-9)]:
		var c:Vector2i=w.spawn_cell+offset
		if w.mined_cells.has(c.y*w.map_w+c.x): continue
		if not w._cell_free(c.x,c.y) or w.villagers.any(func(v):return v.cell()==c): continue
		if w.path_any(w.center_of(w.spawn_cell),w.target_cells(c))==null: continue
		w._put(c.x,c.y,"rock",0)
		w._set_blocked(c,true)
		data.quarry=true
		w.msg("У будущей шахты нашли камень. Добытчики могут забрать его.")
		return

func grow() -> void:
	var ready:=0
	var sites:=0
	for b in w.buildings.values():
		if b.done and not b.get("starter",false): ready+=1
		elif not b.type in ["wall","gate"] and not w.is_stalled(b): sites+=1
	data.road=mini(R-1,maxi(int(data.get("road",1)),1+ready))
	if has_done("barracks") and not data.get("armed",false):
		data.armed=true
		w.raid_cd=2.0*G.DAY_LEN
		w.msg("До первого штурма 16 минут. Укрепите ворота и постройте башни.")
	if sites>0 or stalled_sites()>=STALL_LIMIT: return
	if ready>=5 and data.age>=float(data.get("quarry_check",0)):
		data.quarry_check=data.age+60.0
		_recover_quarry()
	var stuck: bool=data.age-float(data.get("moved",0.0))>150.0
	# разрушенный дом или склад важнее новых построек: копим на его восстановление
	if not stuck and data.get("gaps",[]).any(func(g):return not g[0] in ["wall","gate"]): return
	for step in PLAN:
		var kind: String=step[0]
		if kind=="wall":
			if perimeter_left()==0: continue
			if _perimeter_site():
				data.moved=data.age
				return
			if not stuck: return
			continue
		# разрушенное вернут ремонтом, второй раз то же самое не закладываем
		var lost: int=data.get("gaps",[]).filter(func(g):return g[0]==kind).size()
		if total(kind)+lost>=int(step[1]): continue
		if w.can_afford(kind) and _place_planned(kind):
			data.moved=data.age
			return
		if not stuck: return

const STALL_LIMIT:=3

func stalled_sites() -> int:
	return w.buildings.values().filter(func(b):return w.is_stalled(b)).size()

func has_done(kind: String) -> bool:
	return w.buildings.values().any(func(b):return b.type==kind and b.done)

func restore(saved: Dictionary) -> void:
	data.merge(saved,true)
	if data.get("growth",false) and not data.has("palisade") and not data.get("gaps",[]).size() and total("wall")+total("gate")==0 and not data.get("held",0):
		data.palisade=0
	if data.get("quarters",false): street_plan()
	data.gate=int(data.gate)
	w.revealed.fill(1)
	var old=w.buildings.get(int(data.gate))
	if old!=null and old.type=="wall" and Vector2i(old.x,old.y)==gate(): old.type="gate"
	for gap in data.get("gaps",[]):
		if gap[0]=="wall" and Vector2i(gap[1],gap[2])==gate(): gap[0]="gate"
	if data.has("gaps"): data.gaps=data.gaps.filter(func(slot):return slot[0]!="market")

func total(kind:String) -> int:
	var n:=0
	for b in w.buildings.values():
		if b.type==kind: n+=1
	return n

func worksite(kind:String) -> bool:
	if not w.can_afford(kind): return false
	if kind=="tower":
		for offset in [-7,7,-11,11,0,-4,4]:
			for normal in SIDES:
				var along:=Vector2i(-normal.y,normal.x)
				var cell:Vector2i=w.spawn_cell+normal*(R-1)+along*offset
				if not w.can_place(kind,cell) or not w.walkable_px(w.center_of(cell-normal)): continue
				if w.buildings.values().any(func(b):return b.type=="tower" and Vector2i(b.x,b.y).distance_to(cell)<3): continue
				return w.place_building(kind,cell)!=null
		return false
	for attempt in (642 if kind=="workshop" else 90):
		var c: Vector2i=w.spawn_cell+Vector2i(w.rng.randi_range(-13,10),w.rng.randi_range(-12,10))
		if attempt>=90: c=w.spawn_cell+Vector2i((attempt-90)%24-13,(attempt-90)/24-12)
		if kind=="house":
			if attempt>=36: break
			c=w.spawn_cell+Vector2i([-13,-10,-5,3,9,12][attempt%6],[9,12,3,5,-5,-11][attempt/6])
		if reserved(c,kind) or absi(c.x-w.spawn_cell.x)<3 or not w.can_place(kind,c): continue
		var clear:=true
		for y in range(-1,G.BUILD[kind].size[1]+1):
			for x in range(-1,G.BUILD[kind].size[0]+1):
				if w.bgrid[(c.y+y)*w.map_w+c.x+x]!=0: clear=false
		if clear:
			var site=w.place_building(kind,c)
			if site!=null:
				w.msg("Совет начал стройку — "+G.BUILD[kind].name)
				return true
	# Застраиваем доступную полосу за первой оградой только после освоения центра.
	var radius:=int(data.get("radius",R))
	if radius>R+2 and not w.raid_on and w.hall_level()>=2:
		for i in 32:
			var normal:Vector2i=SIDES[i%4]
			var pos:Vector2i=w.spawn_cell+normal*w.rng.randi_range(R+2,radius)+Vector2i(-normal.y,normal.x)*w.rng.randi_range(-radius,radius)
			if not w.can_place(kind,pos) or reserved(pos,kind): continue
			var door:Vector2i=pos+Vector2i(int(G.BUILD[kind].size[0])/2,G.BUILD[kind].size[1])
			if w.path_any(w.center_of(w.spawn_cell),[door])!=null:
				return w.place_building(kind,pos)!=null
	return false

func economy(seconds:float) -> void:
	data.age+=seconds
	data.celebrate=maxf(0,data.get("celebrate",0)-seconds)
	data.audit=float(data.get("audit",0))-seconds
	if data.audit<=0 and w.ghost.is_empty():
		data.audit=1
		raise_fence()
		medals()
		if data.age>=float(data.get("expansion_at",60)):
			data.expansion_at=data.age+60
			expand_if_ready()
	for k in ["plan","birth","trade"]: data[k]=float(data.get(k,{"plan":12,"birth":125,"trade":80}[k]))-seconds
	if w.raid_on: return
	if data.birth<=0 and w.free_beds()>0 and w.villagers.size()>=2 and w.villagers.size()<40 and w.food_total()>3*w.villagers.size():
		var beds=w.nearest_building_of(w.center_of(w.spawn_cell),["house"])
		if beds!=null:
			var road=w.path_any(w.center_of(w.spawn_cell),w.access_cells(beds))
			if road!=null and road.size()>0:
				var family:Array=w.villagers.filter(func(v):return v.home!=0 and v.age>=18 and v.alive)
				if family.size()<2: data.birth=10
				for food in (G.FOOD_ORDER if family.size()>=2 else []):
					if w.take_stock(food,4):
						var child=w.add_villager(w.cell_of(road[-1]),"none")
						w.assign_homes()
						child.age=18
						if not data.has("families"): data.families={}
						var parent=family.pop_at(w.rng.randi_range(0,family.size()-1))
						data.families[str(child.id)]=[parent.id,family[0].id]
						w.msg("В семье "+parent.vname+" вырос новый житель — "+child.vname)
						data.birth=155
						break
	if data.trade<=0:
		data.trade=95
		var surplus: String="stone" if w.get_stock("stone")>w.get_stock("wood") else "wood"
		var want: String="bread" if w.food_total()<40 else "iron"
		if w.get_stock(surplus)>60 and w.get_stock(want)<w.stock_cap()-4:
			w.take_stock(surplus,10)
			w.add_stock(want,4)
			w.msg("Обменяли 10 ед. "+G.RES_NAME[surplus]+" на 4 ед. "+G.RES_NAME[want])
	if data.plan>0: return
	# пока игрок выбирает место, совет ничего не закладывает и не тратит
	if not w.ghost.is_empty(): return
	# растущее поселение не останавливает стройку из-за ремонта, на который пока не хватает
	if not data.get("growth",false) and w.auto_build and not data.get("gaps",[]).is_empty() or w.auto_build and w.buildings.values().any(func(b):return b.get("wounds",0)>0 or (not b.done and b.get("restoring",false))):
		data.plan=2
		return
	if w.auto_build and not data.get("growth",false) and reinforce():
		data.plan=4
		return
	data.plan=15
	var growing: bool=data.get("growth",false)
	if w.craft_queue.size()<3:
		if w.get_stock("grain")>=8: w.start_craft("bread")
		if w.get_stock("wood")>(130 if growing else 30) and w.get_stock("plank")<45: w.start_craft("plank")
	if growing:
		data.plan=4
		if w.auto_build: grow()
		return
	if not w.auto_build or stalled_sites()>=STALL_LIMIT or w.buildings.values().any(func(b):return not b.done and not w.is_stalled(b)): return
	for k in ["well","campfire","storage","barracks","sawmill","workshop","farm","house","pen","tower"]:
		var needed:=1
		if k=="house": needed=ceili((w.villagers.size()+2)/2.0)
		if k=="farm": needed=ceili(w.villagers.size()/5.0)
		if k=="tower": needed=mini(16,9+w.raid_wave/2)
		if total(k)<needed and worksite(k): return

func roles() -> Dictionary:
	var n:int=w.villagers.size()
	var armed:bool=w.has_station("barracks")
	return {"hunter":1 if n>=11 else 0,"builder":maxi(2,n/5),"farmer":maxi(1,n/5),"miner":maxi(2 if data.get("growth",false) else 1,n/6)+maxi(1,n/6),
		"archer":maxi(2,n/5) if armed else 0,"spearman":maxi(1,n/6) if armed else 0,"swordsman":maxi(1,n/7) if armed else 0}

const NAMES:={"bow":"Вражеский лучник","pike":"Вражеский копейщик","rider":"Чёрный всадник","giant":"Гном-разрушитель"}
const HEALTH:={"bow":43,"pike":68,"rider":108,"giant":410}
const SPEED:={"bow":35,"pike":41,"rider":65,"giant":27}
const DAMAGE:={"bow":6,"pike":10,"rider":18,"giant":38}

const SIDES:=[Vector2i.DOWN,Vector2i.RIGHT,Vector2i.UP,Vector2i.LEFT]
func flank(origin:Vector2)->Vector2i:
	var d:Vector2=origin-w.center_of(w.spawn_cell)
	if absf(d.x)>absf(d.y): return Vector2i(signi(int(d.x)),0)
	return Vector2i.UP if d.y<0 else Vector2i.DOWN

func launch() -> void:
	var groups:=[]
	var view:=Rect2(Vector2.ZERO,w.get_viewport_rect().size).grow(70)
	for side in SIDES:
		var candidates:=[]
		var tangent:=Vector2i(-side.y,side.x)
		for depth in range(32,51,3):
			for offset in range(-18,19,3):
				var c:Vector2i=w.spawn_cell+side*depth+tangent*offset
				if not w._raid_cell_ok(c): continue
				if w.camera!=null and view.has_point(w.get_canvas_transform()*w.center_of(c)): continue
				candidates.append(c)
		if not candidates.is_empty(): groups.append(candidates)
	if groups.is_empty():
		w.raid_cd=5
		return
	w.raid_wave+=1
	data.defended=w.buildings.has(int(data.gate)) and w.buildings[int(data.gate)].done
	w.raid_on=true
	w.sync_gates()
	w.raid_t=0.0
	var wave:int=w.raid_wave
	var n:int=w.wave_size()
	var pools:=groups.duplicate(true)
	for j in n:
		var side_index:=j%groups.size()
		var candidates:Array=pools[side_index]
		if candidates.is_empty(): candidates.assign(groups[side_index])
		var p:Vector2=w.center_of(candidates.pop_at(w.rng.randi_range(0,candidates.size()-1)))+Vector2(w.rng.randf_range(-8,8),w.rng.randf_range(-8,8))
		var a=w.spawn_animal("wolf",p)
		a.raider=true
		a.enemy=["pike","bow","rider","pike","bow"][j%5]
		if wave%10==0 and j%54==0: a.enemy="giant"
		a.rhome=p
		a.march_delay=0.0
		a.maxhp=HEALTH[a.enemy]*(1.0+0.065*minf(25,wave-1))
		a.hp=a.maxhp
	w.banner.emit(w.wave_title(),"danger")
	w.msg("Начался штурм №%d"%wave)

func waves(dt:float) -> void:
	data.charge=minf(100,float(data.get("charge",0))+dt*100/(120-10*int(data.get("quiver",0))))
	arrows(dt)
	if not w.raid_on:
		# пока нет казармы, защищаться нечем: штурмы растущему поселению не назначаются
		if data.get("growth",false) and not data.get("armed",false):
			w.raid_cd=240.0
			return
		w.raid_cd-=dt
		if w.raid_cd<=0 and not w.villagers.is_empty(): launch()
		return
	w.raid_t+=dt
	if w.raiders_alive()==0:
		if data.get("defended",false) and w.buildings.has(int(data.gate)): data.held=int(data.get("held",0))+1
		data.wins=int(data.get("wins",0))+1
		if int(data.wins)%2==0:
			data.gems=int(data.get("gems",0))+1
			w.gem_until=w.anim_t+2.4
			w.msg("Два отражённых штурма · +1 алмаз")
		w.victory_show()
		w.raid_on=false
		w.raid_cd=maxf(90,165-w.raid_wave*3)
		data.celebrate=19.0
		w.banner.emit("ВРАГИ ПОБЕЖДЕНЫ!","win")
		w._raid_cleanup(true)
		w.msg("Отбит штурм №%d"%w.raid_wave)
	elif w.raid_t>235:
		for a in w.animals:
			if a.raider: a.alive=false
		w.raid_on=false
		w.raid_cd=125
		w._raid_cleanup(false)
		w.msg("Противник отступил")

func enemy_tick(a:Animal,dt:float) -> void:
	if a.march_delay>0:
		a.march_delay=maxf(0,a.march_delay-dt)
		return
	a.atk_cd=maxf(0,a.atk_cd-dt)
	a.state="chase"
	var distant:=not inside(w.cell_of(a.pos),14)
	# During the approach the destination is fixed. Preserve the same path
	# timer and all movement substeps without rebuilding the formation.
	if distant and a.rpath_t>dt and a.rpath_i<a.rpath.size():
		a.rpath_t-=dt
		a._follow_raid_path(Vector2.ZERO,SPEED[a.enemy],dt)
		return
	var normal:=flank(a.rhome)
	var tangent:=Vector2i(-normal.y,normal.x)
	var lane:=0 if normal==Vector2i.DOWN else (7 if Vector2(tangent).dot(a.rhome-w.center_of(w.spawn_cell))>0 else -7)
	var middle_cell:Vector2i=w.spawn_cell+normal*R
	var passage=w.buildings.get(w.bgrid[middle_cell.y*w.map_w+middle_cell.x])
	if passage==null or (passage.type=="gate" and not w.gate_alarm): lane=0
	var breach:Vector2i=middle_cell+tangent*lane
	var target=null
	var best:=INF
	var ranged:bool=a.enemy=="bow"
	var reach:=160.0 if ranged else 33.0
	# у каждого врага своё место в строю перед стеной
	var spread:=Vector2(tangent)*float(int(a.get_instance_id()%5)-2)*13.0
	if distant:
		a._raid_walk(w.center_of(breach)+Vector2(normal)*32+spread,SPEED[a.enemy],dt)
		return
	var b=w.buildings.get(w.bgrid[breach.y*w.map_w+breach.x])
	a.focus_t-=dt
	target=w.victim(a,INF,reach,true)
	if target!=null: best=a.pos.distance_to(target.pos)
	var entry:Vector2=w.center_of(breach)
	var outside:bool=(a.pos-entry).dot(Vector2(normal))> -14
	var engaged:bool=target!=null and best<=reach and (ranged or not inside(w.cell_of(target.pos)) or w.walkable_px(a.pos.lerp(target.pos,0.5)))
	var assault:bool=outside and b!=null and not engaged
	var dest:Vector2=entry+Vector2(normal)*32 if outside else (target.pos if target!=null else entry)
	if outside and (b==null or (b.type=="gate" and not w.gate_alarm)):
		assault=false
		dest=entry-Vector2(normal)*32
	if outside and b!=null and assault: dest+=spread
	if assault and not ranged and a.pos.distance_to(dest)>13:
		a._raid_walk(dest,SPEED[a.enemy],dt)
		return
	if assault and ranged and a.pos.distance_to(entry)>reach:
		a._raid_walk(dest,SPEED[a.enemy],dt)
		return
	if not assault and (target==null or best>reach or (outside and not engaged)):
		a._raid_walk(dest,SPEED[a.enemy],dt)
		return
	if a.atk_cd>0: return
	a.attack_pose=0.2
	a.atk_cd=1.6 if ranged else 1.25
	var harm:float=DAMAGE[a.enemy]*(1+minf(w.raid_wave-1,30)*0.023)
	if ranged:
		var end:Vector2=entry if assault else target.pos
		w.sfx_at(a.pos,"bow")
		w.shots.append({"a":a.pos-Vector2(0,14),"b":end,"duration":clampf(a.pos.distance_to(end)/390.0,0.2,0.55),"elapsed":0.0,"hostile":true,"target":null if assault else target,"building":b if assault else null,"damage":harm})
	elif assault: strike(b,harm)
	else: w.hurt_villager(target,harm,NAMES[a.enemy],a)

const EnemyArt:=preload("res://scripts/enemy_art.gd")
func draw_enemy(a) -> void:
	var p:Vector2=a.pos
	w._shadow(p,17.0 if a.enemy=="rider" else (14.0 if a.enemy=="giant" else 10.0))
	EnemyArt.draw(w,a.enemy,a)
	w.health_strip(p+Vector2(0,-49 if a.enemy in ["giant","rider"] else -39),a.hp,a.maxhp,true,true,a)

func durability(b)->float:
	return (480.0 if b.type=="gate" else (300.0 if b.type=="tower" else 160.0))*b.lvl

func strike(b,amount:float)->void:
	b.wounds=float(b.get("wounds",0))+amount
	if b.wounds<durability(b): return
	if b.id==int(data.gate): data.exposed=true
	if not data.has("gaps"): data.gaps=[]
	data.gaps.append([b.type,b.x,b.y,b.rot,b.lvl])
	for v in w.villagers:
		if v.post==b.id: v.post=0
	w.demolish(b,true)

func mend()->bool:
	return w.province.repair_one(data.get("gaps",[]))

func threat(pos:Vector2):
	var closest=null
	var best:=INF
	for foe in w.animals:
		if not foe.alive or not foe.raider or not inside(w.cell_of(foe.pos),7): continue
		var d:float=pos.distance_squared_to(foe.pos)
		if d<best:
			best=d
			closest=foe
	return closest

func intercept(v)->bool:
	if not G.is_fighter(v.prof): return false
	var foe=w.spread_foe(v,true)
	return foe!=null and v._start_hunt(foe)

# Melee guards take the first places. Archers without a tower fill the gaps.
func gate_rank(v)->int:
	var rank:=0
	var before:=true
	for other in w.villagers:
		if other==v:
			if v.prof!="archer": break
			before=false
			continue
		if not other.alive or not G.is_fighter(other.prof): continue
		if other.prof!="archer":
			rank+=1
		elif before and v.prof=="archer" and other.post==0 and not (other.goal=="post" and int(other.gdata.get("tower",0))!=0):
			rank+=1
	return rank

func gate_position(gates:Array,rank:int)->Vector2i:
	var site:Vector2i=gates[rank%gates.size()]
	var normal:=flank(w.center_of(site))
	var across:=Vector2i(-normal.y,normal.x)
	var side:=-1 if (rank/gates.size())%2==0 else 1
	var depth:=1+rank/(2*gates.size())
	for shift in [normal*depth,normal,normal*2]:
		var cell:Vector2i=site-shift+across*side
		if territory(cell) and w.walkable_px(w.center_of(cell)): return cell
	return site-normal

func station(v)->bool:
	v.post=0
	var c:=gate()+Vector2i(-1 if v.prof=="spearman" else 1,-1)
	var id:=0
	if v.prof=="archer":
		for b in w.buildings.values():
			if b.type!="tower" or not b.done: continue
			if w.villagers.any(func(g):return g!=v and (g.post==b.id or (g.goal=="post" and g.gdata.get("tower")==b.id))): continue
			var perch:=Vector2i(b.x,b.y)-flank(w.center_of(Vector2i(b.x,b.y)))
			if not w.walkable_px(w.center_of(perch)): continue
			c=perch
			id=b.id
			break
	if id==0:
		var gates:=[]
		for b in w.buildings.values():
			if b.done and b.type=="gate": gates.append(Vector2i(b.x,b.y))
		if not gates.is_empty(): c=gate_position(gates,gate_rank(v))
		elif v.prof=="archer": c=gate()+Vector2i(0,-2)
	if w.cell_of(v.pos)==c:
		v.post=id
		v.act="На вышке" if id else "Охраняет ворота"
		v._idle(0.6)
		return true
	v.act="Идёт на пост"
	return v._go(w.path_any(v.pos,[c]),"post",{"tower":id})

func staffed(b)->bool:
	return w.villagers.any(func(v):return v.alive and v.post==b.id and v.prof=="archer" and v.state=="idle")

func draw_post(b,p:Vector2)->void:
	if b.type=="tower":
		var top:Vector2=w.tower_center(b)
		# вымпел различает тяжёлые (запад) и скорострельные (восток) вышки
		var deck:Dictionary=w.tower_deck(b)
		var pole:Vector2=top+Vector2(9,-24)
		if deck.has("level"): pole=deck.base+Vector2(-deck.dims.x*0.29,-deck.dims.y*0.78)   # на левом зубце, в стороне от флага на картинке
		w.draw_line(pole+Vector2(0,4),pole+Vector2(0,-9),Color("3b2a22"),1.5)
		var sway:float=sin(w.anim_t*3.0+b.id)*1.0
		w.draw_colored_polygon(PackedVector2Array([pole+Vector2(1,-9),pole+Vector2(10,-6+sway),pole+Vector2(1,-3)]),Color("e29c47" if b.x<w.spawn_cell.x else "53b9ce"))
		for v in w.villagers:
			if v.post!=b.id or not v.alive or v.state!="idle": continue
			w.draw_set_transform(deck.feet,0.0,Vector2.ONE*float(deck.scale))
			if G.ultra!=null:
				G.ultra.person(w,v.prof,Vector2.ZERO,0,0,false,false,w.province.skin(v,true))
			else:
				w._spr(w.province.skin(v),Rect2(0,0,16,24),Vector2.ZERO,false,G.WARRIOR.archer.tint)
			w.draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)
			w.tower_deck_front(b,deck)
			w.health_strip(top-Vector2(0,28),v.hp,v.hp_limit(),w.raid_on,false,v)
			if v.heal_time>0: w.healing_glow(top-Vector2(0,34),v.heal_time)
			break

func recruit()->bool:
	if data.get("gems",0)<10 or w.free_beds()<1: return false
	var barracks=w.nearest_building_of(w.center_of(gate()),["barracks"])
	if barracks==null: return false
	var cells:Array=w.access_cells(barracks)
	if cells.is_empty(): return false
	var v=w.add_villager(cells[0],"swordsman")
	data.gems-=10
	v.spartan=true
	v.job_locked=true
	v.vname="Спартанец"
	v.hp=v.hp_limit()
	w.assign_homes()
	w.msg("Из казармы вышел Спартанец!")
	return true

const Flight=preload("res://scripts/flight.gd")
var rain:=[]
var release_time:=0.0
var volley_landed:=false
func volley()->bool:
	if data.get("charge",0)<100 or w.raiders_alive()==0: return false
	var origins: Array[Vector2]=[]
	for b in w.buildings.values():
		if b.type=="tower" and b.done: origins.append(w.tower_center(b))
	if origins.is_empty(): origins.append(w.center_of(gate())-Vector2(0,28))
	for a in w.animals:
		if not a.raider or not a.alive: continue
		var start:=origins[0]
		for point in origins:
			if point.distance_squared_to(a.pos)<start.distance_squared_to(a.pos): start=point
		var delay:=0.034*(rain.size()%6)
		var duration:=clampf(0.73+start.distance_to(a.pos)/1750.0,0.74,1.30)
		rain.append({"unit":a,"a":start,"elapsed":-delay,"duration":duration,"hit":false})
	volley_landed=false
	release_time=0.65
	G.firework("s_volley",0.95)
	data.charge=0.0
	return true

func arrows(dt:float)->void:
	release_time=maxf(0,release_time-dt)
	for i in range(rain.size()-1,-1,-1):
		var drop:Dictionary=rain[i]
		var a=drop.unit
		drop.elapsed+=dt
		if drop.elapsed<0: continue
		if not drop.has("b"):
			# Прицел фиксируется при выпуске. Скорость цели задана в игровых секундах.
			var velocity:Vector2=a.velocity*maxf(1,w.speed)
			drop.b=a.pos-Vector2(0,8)+velocity.limit_length(145)*drop.duration
		var after:float=drop.elapsed-drop.duration
		if after<0: continue
		if after<dt and a.alive:
			var impact:Vector2=a.pos-Vector2(0,8)-a.velocity*maxf(1,w.speed)*after
			if impact.distance_squared_to(drop.b)<=32*32:
				drop.hit=true
				w.hit_animal(a,a.hp*0.2,null,true)
				if not volley_landed:
					volley_landed=true
					G.firework("s_arrival",0.78)
		if after>=0.25: rain.remove_at(i)

func draw_rain()->void:
	for drop in rain:
		if drop.elapsed<0: continue
		var after:float=drop.elapsed-drop.duration
		if after<0:
			Flight.draw(w,drop.a,drop.b,drop.elapsed,drop.duration,true)
		else:
			var tint:=Color("ffe593") if drop.hit else Color("ae987b")
			tint.a=1-after*4
			w.draw_arc(drop.b,4+after*65,0,TAU,12,tint,2.2)

const TITLES:=["Первая сотня","Пять штурмов","Гроза великанов","Застройщик","Шумный город","Несломанные ворота"]
const TERMS:=["Победить 100 врагов","Отразить 5 волн","Победить разрушителя","Завершить 4 стройки","Вырастить до 16 жителей","Удержать ворота в 3 боях"]
const GOALS:=[100,5,1,4,16,3]
func progress()->Array:
	return [data.get("kills",0),data.get("wins",0),data.get("giants",0),data.get("built",0),w.villagers.size(),data.get("held",0)]

func medals()->void:
	if not data.has("earned"): data.earned=[]
	var flags:=progress()
	for i in flags.size():
		if flags[i]<GOALS[i] or TITLES[i] in data.earned: continue
		data.earned.append(TITLES[i])
		data.gems=int(data.get("gems",0))+1
		if i==0:
			data.reward=20
			data.rock_reward=20
		w.msg(TITLES[i]+"  ·  +1 алмаз"+("  +20 камня и дерева" if i==0 else ""))
	if data.get("reward",0)>0: data.reward-=w.add_stock("wood",int(data.reward))
	if data.get("rock_reward",0)>0: data.rock_reward-=w.add_stock("stone",int(data.rock_reward))

const PRICES:={"health":2,"armor":2,"potion":1,"quiver":1}
func buy(k:String)->bool:
	if not PRICES.has(k) or data.get("gems",0)<PRICES[k]: return false
	if k=="potion":
		if not w.villagers.any(func(v):return not v.drowning and v.hp<v.hp_limit()): return false
		for v in w.villagers: v.heal(65)
	else:
		if data.get(k,0)>=3: return false
		data[k]=int(data.get(k,0))+1
		if k=="health":
			for v in w.villagers: v.hp+=10
	data.gems-=PRICES[k]
	return true

# After a breach, move a distant reserve tower into the entrance line.
func reinforce()->bool:
	if not data.get("exposed",false) or not w.has_station("barracks"): return false
	if not w.villagers.any(func(v):return v.prof=="builder" and v.alive): return false
	if w.get_stock("wood")<4: return false
	for b in w.buildings.values():
		if b.type!="tower" or not b.done or b.upg>0 or staffed(b) or b.y!=gate().y-1: continue
		if Vector2i(b.x,b.y).distance_to(gate())<6: continue
		for offset in [2,-2,4,-4,5,-5]:
			var c:=gate()+Vector2i(offset,-1)
			if not w.can_place("tower",c) or not w.walkable_px(w.center_of(c+Vector2i.UP)): continue
			if w.move_building(b,c):
				w.take_stock("wood",4)
				data.exposed=false
				w.msg("После прорыва строители перенесли резервную вышку к воротам.")
				return true
	return false
