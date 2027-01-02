extends RefCounted

const ART=[preload("res://assets/regions/sites_48.png"),preload("res://assets/regions/sites_96.png"),preload("res://assets/regions/sites_192.png")]
const BUGS=preload("res://assets/regions/insects.png")
const TUFTS=preload("res://assets/regions/tufts.png")
const NAMES=["Ведьмина топь","Белая застава","Янтарные пески","Пепельная кузня","Речная мельница","Берег обломков","Каменный круг","Караванный двор"]
const PINS=[Vector2(1052,691),Vector2(251,170),Vector2(1324,386),Vector2(1430,172),Vector2(668,522),Vector2(264,699),Vector2(882,381),Vector2(1464,524)]
const CENTRES=[Vector2i(86,87),Vector2i(33,26),Vector2i(97,55),Vector2i(88,26),Vector2i(48,48),Vector2i(24,85),Vector2i(65,32),Vector2i(74,65)]
const COLORS=["0b3e22","addbed","efad56","782d24","79ba54","549cab","548548","d7a045"]
var renewed:=[]
var sites:Array[Vector2i]=[]
var decor:Dictionary={}
var colors:Dictionary={}
var corners:Dictionary={}
var old_art=preload("res://scripts/old_sites.gd").new()
var zones:Dictionary={}
var dunes=preload("res://scripts/dunes.gd").new()
var hp:=400.0
var team:Dictionary={}
var poison:Dictionary={}
var brew:=0.0
var meal:=0.0
var pose:=0.0
var hurt:=0.0
var flight:=[]
var cols:=120
var rows:=120
var bottle:={}
var puddle:=Vector2.ZERO
var splash:=0.0
var voice:=0.0
var potion_player:AudioStreamPlayer2D
var voice_player:AudioStreamPlayer2D
var potion_sound=preload("res://assets/regions/potion.ogg")
var home:=Vector2i.ZERO

func free_site(w,c:Vector2i)->bool:
	return w._cell_free(c.x,c.y) and not decor.has(c) and not sites.has(c)

func setup(w,d:Dictionary)->void:
	renewed=[]
	if d.get("renewed") is Array:
		for j in d.renewed:
			if int(j) in [1,3]: renewed.append(int(j))
	cols=w.map_w
	rows=w.map_h
	bottle={}
	splash=0
	voice=0
	hurt=0
	pose=0
	home=w.spawn_cell
	hp=clampf(float(d.get("hp",400)),0,400)
	team.clear()
	dunes.setup(d.get("dunes",{}))
	poison.clear()
	sites.clear()
	decor.clear()
	colors.clear()
	corners.clear()
	zones.clear()
	flight.clear()
	brew=clampf(float(d.get("brew",0)),0,8)
	meal=clampf(float(d.get("meal",0)),0,16)
	var gen:=RandomNumberGenerator.new()
	gen.seed=int(w.seed_val)^17764
	for j in CENTRES.size():
		var at:=Vector2i(Vector2(PINS[j])*Vector2(cols,rows)/Vector2(1672,941)) if cols==225 else Vector2i(CENTRES[j])
		var fixed:bool=d.get("sites",[]) is Array and d.get("sites",[]).size()==8
		if fixed:
			var idx:=clampi(int(d.sites[j]),0,cols*rows-1)
			at=Vector2i(idx%cols,idx/cols)
			fixed=w.in_map(at) and w.tiles[idx]>G.T_SHALLOW and (w.bgrid[idx]==0 or j in renewed)
		if not fixed:
			var best:=INF
			var ref:=at
			for r in [6,14,30,58]:
				for trial in 46:
					var v:=ref+Vector2i(gen.randi_range(-r,r),gen.randi_range(-r,r))
					if not free_site(w,v) or v.distance_to(home)<(21 if w.stronghold!=null else 11): continue
					var score:=v.distance_to(ref)
					if score>=best: continue
					if j in [0,2] and w.guard_path(w.center_of(home),v)==null: continue
					at=v
					best=score
				if best<INF: break
			if best==INF:
				for v in w.target_cells(home):
					if free_site(w,v):
						at=v
						break
		sites.append(at)
		decor[at]=j+4
		for n in 19:
			var a:=at+Vector2i(gen.randi_range(-8,8),gen.randi_range(-8,8))
			if not free_site(w,a) or a.distance_to(at)<2: continue
			if j==0 and n%2==0 and n!=2:
				if not d.has("sites") and w.tiles[a.y*cols+a.x]!=G.T_STONE: w._put(a.x,a.y,"mush",n%4)
				continue
			if n<6: decor[a]=[12,13,14 if j==0 else 12,15,12,13][n]
		for y in range(maxi(0,at.y-15),mini(rows,at.y+16)):
			for x in range(maxi(0,at.x-15),mini(cols,at.x+16)):
				var i:=y*cols+x
				if w.tiles[i]<=G.T_SHALLOW: continue
				var distance:=Vector2i(x,y).distance_to(at)+sin(0.7*x)*0.84+cos(0.61*y)*0.64
				var alpha:=(1-smoothstep(4,14,distance))*(0.78 if j in [0,2] else 0.57)
				if alpha>0.015 and (not colors.has(i) or colors[i].a<alpha):
					colors[i]=Color(Color(COLORS[j]),alpha)
					zones[i]=j
	if d.get("details") is Array:
		decor.clear()
		for value in d.details:
			if not value is Array or value.size()!=2: continue
			var index:=int(value[0])
			if index>=0 and index<rows*cols and int(value[1]) in [12,13,14,15]:
				decor[Vector2i(index%cols,index/cols)]=int(value[1])
		for j in sites.size(): decor[sites[j]]=j+4
	for v in w.villagers:
		var key:=str(v.id)
		if d.get("poison",{}) is Dictionary and d.get("poison",{}).has(key):
			var dose=d.poison[key]
			if dose is Array and dose.size()==2: poison[key]=[clampi(int(dose[0]),1,10),clampf(float(dose[1]),0,1)]
		if hp>0 and d.get("team",[]) is Array and key in d.get("team",[]) and eligible(v):
			_send(w,v,team.size())
		elif dunes.hp>0 and key in dunes.roster and eligible(v):
			_send(w,v,dunes.team.size(),true)
	for j in renewed: decor.erase(sites[j])
	w.terrain_key.clear()

func save()->Dictionary:
	var ids:=[]
	for p in sites: ids.append(p.y*cols+p.x)
	var details:=[]
	for a in decor:
		if decor[a]>=12: details.append([a.y*cols+a.x,decor[a]])
	return {"renewed":renewed.duplicate(),"dunes":dunes.save(),"details":details,"sites":ids,"hp":hp,"team":team.keys(),"poison":poison.duplicate(true),"brew":brew,"meal":meal}

func eligible(v)->bool:
	return v.alive and v.hp>0 and G.is_fighter(v.prof) and not v.inside and not v.drowning and v.order.is_empty() and not team.has(str(v.id)) and not dunes.team.has(str(v.id))

func available(w)->int:
	var count:=0
	for v in w.villagers:
		if eligible(v): count+=1
	return count

func _send(w,v,n:int,sand:=false)->bool:
	var route=null
	for k in 9:
		var cell:Vector2i=sites[2 if sand else 0]+Vector2i([Vector2i.LEFT,Vector2i.DOWN,Vector2i.RIGHT,Vector2i.UP,Vector2i(-1,1),Vector2i(1,1),Vector2i(-1,-1),Vector2i(1,-1),Vector2i.ZERO][(n+k)%9])
		if not w.in_map(cell) or w.tiles[cell.y*cols+cell.x]<=G.T_SHALLOW: continue
		route=w.guard_path(v.pos,cell)
		if route!=null: break
	if route==null: return false
	v.interrupt()
	v.post=0
	v.path=route
	v.path_i=0
	v.goal="queen" if sand else "witch"
	v.state="walk"
	v.act="Идёт в Янтарные пески" if sand else "Идёт в Ведьмину топь"
	if sand:
		dunes.team[str(v.id)]=true
		return true
	team[str(v.id)]=true
	return true

func dispatch(w,n:int,sand:=false)->int:
	if (dunes.hp if sand else hp)<=0 or n<1 or n>available(w) or sites.is_empty(): return 0
	var sent:=0
	for v in w.villagers:
		if eligible(v) and _send(w,v,dunes.team.size() if sand else team.size(),sand): sent+=1
		if sent==n: break
	return sent

func release_guard(w,v)->void:
	team.erase(str(v.id))
	dunes.team.erase(str(v.id))
	if not v.alive or v.hp<=0 or v.drowning: return
	v.interrupt()
	var back=w.guard_path(v.pos,home)
	if back==null: back=w.path_any(v.pos,w.target_cells(home))
	if back!=null:
		v._go(back,"return_guard",{})
		v.act="Возвращается из похода"

func recall(w,sand:=false)->void:
	var squad:Dictionary=dunes.team if sand else team
	for v in w.villagers:
		if squad.has(str(v.id)): release_guard(w,v)
	squad.clear()

func take_turn(w,v,dt:float)->bool:
	if dunes.team.has(str(v.id)): return dunes.turn(w,self,v,dt)
	if team.is_empty(): return false
	var key:=str(v.id)
	if not team.has(key): return false
	if not v.alive or v.hp<=0 or v.drowning or not G.is_fighter(v.prof) or not v.order.is_empty():
		team.erase(key)
		return false
	var at:Vector2=w.center_of(sites[0])
	if v.goal!="witch":
		if not _send(w,v,team.size()):
			release_guard(w,v)
			return false
	var bow:bool=v.prof=="archer" and v.arrows>0
	if v.pos.distance_to(at)>(145 if bow else 48):
		if v._move(dt) and v.pos.distance_to(at)>48: release_guard(w,v)
		return true
	v.state="idle"
	v.act="Атакует ведьму"
	v.aim=v.pos.direction_to(at)
	v.dir=3 if v.aim.x>=0 else 2
	v.facing=1 if v.dir==3 else -1
	if v.atk_cd<=0:
		v.atk_cd=1.35 if bow else 1.1
		v.swing=0.28
		var amount:float=v.fighter_damage(16.0 if bow else (21.0 if v.mounted else 14.0))
		if bow:
			v.arrows-=1
			flight.append([v.pos,at,0.0,amount])
			w.sfx_at(v.pos,"bow")
		else: strike(w,amount)
	return true

func strike(w,amount:float)->void:
	if hp<=0: return
	hp=maxf(0,hp-amount)
	hurt=0.17
	if hp<=0:
		w.msg("Ведьма повержена. Отряд возвращается домой.")
		recall(w)

func infect(v)->void:
	var key:=str(v.id)
	if not poison.has(key):
		poison[key]=[10,0.0]
		v.bubble("Яд! −10 в секунду")

func tick(w,dt:float)->void:
	if sites.size()>2: dunes.tick(w,self,dt)
	hurt=maxf(0,hurt-dt)
	pose=maxf(0,pose-dt)
	for shot in flight.duplicate():
		shot[2]+=dt
		if shot[2]>=0.36:
			flight.erase(shot)
			strike(w,shot[3])
	brew=maxf(0,brew-dt)
	meal=maxf(0,meal-dt)
	if hp>0 and hp<400 and meal<=0 and not sites.is_empty():
		meal=16
		var ate:=false
		for y in range(maxi(0,sites[0].y-8),mini(rows,sites[0].y+9)):
			for x in range(maxi(0,sites[0].x-8),mini(cols,sites[0].x+9)):
				var i:=cols*y+x
				var food=w.objs[i]
				if food!=null and food.t=="mush" and food.amt>0:
					food.amt-=1
					food.rg=0.0
					w._trees_changed(i)
					hp=minf(400,hp+12)
					ate=true
					break
			if ate: break
	voice=maxf(0,voice-dt)
	splash=maxf(0,splash-dt)
	if not bottle.is_empty():
		bottle.t+=dt
		if bottle.t>=1.15:
			puddle=bottle.end
			splash=0.65
			if is_instance_valid(potion_player):
				potion_player.position=puddle
				potion_player.volume_db=linear_to_db(maxf(0.00001,float(G.settings.sfx)))
				potion_player.play()
			for victim in w.villagers:
				if team.has(str(victim.id)) and victim.alive and victim.hp>0 and victim.pos.distance_to(puddle)<49: infect(victim)
			bottle={}
	if sites.is_empty() or (poison.is_empty() and team.is_empty()): return
	var at:Vector2=w.center_of(sites[0])
	for v in w.villagers:
		var key:=str(v.id)
		if not v.alive or v.hp<=0:
			team.erase(key)
			poison.erase(key)
			continue
		if poison.has(key):
			var dose=poison[key]
			dose[1]+=dt
			while dose[1]>=0.999999 and dose[0]>0 and v.hp>0:
				dose[1]-=1
				dose[0]-=1
				w.hurt_villager(v,10.0,"Яд ведьмы")
			if dose[0]<=0 or v.hp<=0: poison.erase(key)
			if v.hp<=0: _vocal(w,"laugh",at)
		if v.hp<=0:
			team.erase(key)
			continue
		if hp>0 and team.has(key) and brew<=0 and bottle.is_empty() and v.pos.distance_to(at)<=150 and not poison.has(key):
			bottle={"t":0.0,"start":at+Vector2(-12,-34),"end":v.pos}
			pose=1.15
			voice=2.2
			_vocal(w,"spell",at)
			brew=6.0
			if not is_instance_valid(potion_player):
				potion_player=AudioStreamPlayer2D.new()
				w.add_child(potion_player)
				potion_player.stream=potion_sound
				potion_player.max_distance=680
			v.bubble("Берегись зелья!")

func _vocal(w,cue:String,at:Vector2)->void:
	var path:="res://assets/regions/witch_"+cue+".ogg"
	if not ResourceLoader.exists(path) or G.settings.voice<=0: return
	if not is_instance_valid(voice_player):
		voice_player=AudioStreamPlayer2D.new()
		w.add_child(voice_player)
		voice_player.max_distance=680
	voice_player.position=at
	voice_player.stream=load(path)
	voice_player.volume_db=linear_to_db(G.settings.voice)
	voice_player.play()

func tint_at(x:int,y:int)->Color:
	var key:=y*(cols+1)+x
	if corners.has(key): return corners[key]
	var result:=Color(0,0,0,0)
	var total:=0.0
	for dy in [-1,0]:
		for dx in [-1,0]:
			if x+dx<0 or y+dy<0 or x+dx>=cols or y+dy>=rows: continue
			var idx:int=(y+dy)*cols+x+dx
			if colors.has(idx):
				var color:Color=colors[idx]
				total+=color.a
				result+=color*color.a
	if total>0:
		result=result/total
		result.a=total*0.21
	corners[key]=result
	return result

func ground(canvas,x:int,y:int,tier:int,green:bool)->void:
	var i:=y*cols+x
	if colors.has(i):
		var origin:=Vector2(x*32,y*32)
		canvas.draw_polygon(PackedVector2Array([origin,origin+Vector2(32,0),origin+Vector2(32,32),origin+Vector2(0,32)]),PackedColorArray([tint_at(x,y),tint_at(x+1,y),tint_at(x+1,y+1),tint_at(x,y+1)]))
	var h:=(x*137+y*41+x*y*3)%113
	if colors.has(i) and colors[i].a>0.23:
		var p:=Vector2(x*32+7+h%15,y*32+8+h%16)
		match zones[i]:
			2,7:
				# Sand tint already comes from the interpolated terrain corners.
				return
			0,5:
				if h<35:
					canvas.draw_line(p-Vector2(4,0),p+Vector2(4,0),Color("a9f3d366"),1)
					for side in [-1,1]:
						canvas.draw_line(p,p+Vector2(2*side,-6-side),Color("456339"),1.4)
						canvas.draw_line(p+Vector2(2*side,-6-side),p+Vector2(2*side,-4-side),Color("e4b468"),1.5)
				return
			1,3:
				if h<30:
					var light:=Color("e9ffffac") if zones[i]==1 else Color("f991448c")
					canvas.draw_polyline(PackedVector2Array([p+Vector2(-5,-4),p,p+Vector2(4,-2),p+Vector2(6,3)]),light,1.1)
				return
			4,6:
				if h<20:
					canvas.draw_circle(p,1.6,Color("ffdb86") if zones[i]==4 else Color("b589df"))
					canvas.draw_circle(p+Vector2(4,2),1.1,Color("fff1cb"))
	if green and h<10+tier*5:
		canvas.draw_texture_rect_region(TUFTS,Rect2(x*32,y*32,32,32),Rect2((h%8)*32,tier*32,32,32))

func garden(w,b)->void:
	if w.season()==3 or w.far_view(): return
	var t:=G.texture_slot()
	for j in 2:
		var x:float=b.x*32+4 if j==0 else (b.x+b.sx)*32-25
		var y:float=(b.y+b.sy)*32-14
		w.draw_texture_rect_region(TUFTS,Rect2(x,y,22,17),Rect2((b.id+j)%8*32,t*32,32,32))

func insect(w,layer:Node2D,p:Vector2,key:int)->void:
	var row:int=4 if w.night_f>0.5 else [0,1,2,3,5][key%5]
	var size:=7.0 if row==3 else 10.0
	if row==4:
		var pulse:=0.5+0.5*sin(float(w.anim_t)*3.3+key)
		var r:=10.0+5.0*pulse
		var bulb:=p+Vector2(0,1.7)
		layer.draw_texture_rect(G.tex("glow"),Rect2(bulb-Vector2.ONE*r,Vector2.ONE*r*2),false,Color(0.94,1.0,0.23,0.38+0.44*pulse))
	layer.draw_texture_rect_region(BUGS,Rect2(p-Vector2.ONE*size/2,Vector2.ONE*size),Rect2((int(w.anim_t*13)+key)%4*16,row*16,16,16))
	if row==4:
		layer.draw_rect(Rect2(p+Vector2(-1.15,0.6),Vector2(2.3,2.4)),Color(1,1,0.6,1))

func queue_sites(w,buckets:Array,x0:int,y0:int,x1:int,y1:int)->void:
	for a in decor:
		if a.x<x0-2 or a.x>x1+2 or a.y<y0 or a.y>y1: continue
		var i:int=a.y*cols+a.x
		if not w.revealed[i] or w.bgrid[i]!=0 or (w.objs[i]!=null and decor[a]>=12): continue
		buckets[a.y-y0].append([a.y*32+15,5,a])

func sprite(w,index:int,at:Vector2,size:float)->void:
	var tex:Texture2D=ART[G.texture_slot()]
	var n:=tex.get_width()/4
	w.draw_texture_rect_region(tex,Rect2(at-Vector2(size/2,size),Vector2.ONE*size),Rect2((index%4)*n,(index/4)*n,n,n))

func landmark(w,cell:Vector2i)->void:
	var index:int=decor[cell]
	var at:Vector2=w.center_of(cell)
	var size:=31.0 if index>=12 else 68.0
	if index in old_art.TYPES:
		var width:=size
		var shift:=0.0
		if size>32:
			for side in [-1,1]:
				var beside:=cell+Vector2i(side,0)
				if not w.in_map(beside) or w.in_water_px(w.center_of(beside)):
					width=36
					shift-=side*3.0
		old_art.paint(w,index,at+Vector2(shift,7),width)
		return
	var foot:=at+Vector2(0,8)
	if index==4: foot+=Vector2(25,-12)
	w._shadow(foot-Vector2(0,size*0.105),size*0.35)
	sprite(w,index,foot,size)
	if index==6: dunes.draw(w,at)
	if index!=4 or hp<=0: return
	var t:float=w.anim_t
	var windup:=sin(PI*clampf((1.15-pose)/0.38,0,1))
	var recoil:=sin(hurt/0.17*PI)
	var base:=at+Vector2(-6+recoil*4,5+sin(t*3)*0.9-2*windup)
	w._shadow(at,13)
	w.draw_set_transform(base,-windup*0.13+0.15*recoil,Vector2.ONE)
	sprite(w,3 if hurt>0 else (1 if pose>0.77 else (2 if pose>0.28 else 0)),Vector2.ZERO,44)
	w.draw_set_transform(Vector2.ZERO,0)
	w.draw_rect(Rect2(at+Vector2(-25,-48),Vector2(50,5)),Color("230e24"))
	w.draw_rect(Rect2(at+Vector2(-24,-47),Vector2(48*hp/400,3)),Color("df414a"))
	if voice>0:
		var phrase:String=["ϟ Ψ ◆ Ж","Δ Ш Ξ ϟ","Ж ◇ Э Ψ"][int(t*4)%3]
		w.draw_string(ThemeDB.fallback_font,at+Vector2(-30,-55),phrase,HORIZONTAL_ALIGNMENT_CENTER,64,13,Color("d4ff91"))

func effects(w)->void:
	for shot in flight:
		var u:float=shot[2]/0.36
		var p:Vector2=shot[0].lerp(shot[1],u)-Vector2(0,13+80*u*(1-u))
		var d:Vector2=(shot[1]-shot[0]+Vector2(0,80*(2*u-1))).normalized()
		w.draw_line(p-d*15,p,Color("eac082"),1.8)
		w.draw_circle(p,1.9,Color.WHITE)
	if not bottle.is_empty() and bottle.t>0.38:
		var u:float=clampf((bottle.t-0.38)/0.77,0,1)
		var p:Vector2=bottle.start.lerp(bottle.end,u)-Vector2(0,220*u*(1-u))
		w.draw_set_transform(p,u*12.566)
		w.draw_rect(Rect2(-1.6,-7,3.2,5),Color("def9ac"))
		w.draw_circle(Vector2.ZERO,4.7,Color("224334"))
		w.draw_circle(Vector2.ZERO,3.7,Color("9af13e"))
		w.draw_circle(Vector2(-1,-1),1.2,Color.WHITE)
		w.draw_set_transform(Vector2.ZERO,0)
	if splash>0:
		var u:=1.0-splash/0.65
		w.draw_arc(puddle,49.0*u,0,TAU,24,Color(0.62,1,0.16,1-u),2)
		for i in 12:
			var p:=puddle+Vector2.RIGHT.rotated(i*2.39)*u*44-Vector2(0,85*u*(1-u))
			w.draw_circle(p,2*(1-u),Color("a7ff49"))
	if not poison.is_empty():
		for v in w.villagers:
			if poison.has(str(v.id)):
				w.draw_circle(v.pos+Vector2(5*sin(w.anim_t*5),-28-fposmod(w.anim_t*8,9)),2.3,Color("b8f34d"))

func sky_visible(w)->bool:
	return G.settings.quality==3 and G.texture_slot()==2 and w.season()==3 and w.night_f>=0.25

func aurora(w,canvas,area:Vector2,to_map:Transform2D)->void:
	if not sky_visible(w): return
	var t:float=w.anim_t*0.4 if G.settings.motion>0 else 0.0
	var segments:=80
	for k in segments:
		var step:=48.0/segments
		var j:=k*step
		var x:=area.x*j/48.0
		var p:=Vector2(x,area.y*(0.08+sin(j*0.13+t)*0.055+sin(j*0.33-t)*0.022))
		var q:=Vector2(area.x*(j+step)/48.0,area.y*(0.08+sin((j+step)*0.13+t)*0.055+sin((j+step)*0.33-t)*0.022))
		var quad:=PackedVector2Array([p,q,q+Vector2(-17,area.y*(0.22+0.05*sin((j+step)*0.27+t))),p+Vector2(-17,area.y*(0.22+0.05*sin(j*0.27+t)))])
		var safe:=true
		for point in quad:
			var cell:Vector2i=Vector2i(((to_map*point)/32).floor())
			if not w.in_map(cell) or not w.revealed[cell.y*cols+cell.x]:
				safe=false
				break
		if safe:
			var bounds:=Rect2(to_map*quad[0],Vector2.ZERO)
			for point in quad: bounds=bounds.expand(to_map*point)
			for yy in range(floori(bounds.position.y/32),floori(bounds.end.y/32)+1):
				for xx in range(floori(bounds.position.x/32),floori(bounds.end.x/32)+1):
					if not w.revealed[yy*cols+xx]:
						safe=false
						break
				if not safe: break
		if safe:
			var a:float=0.31*smoothstep(0.25,1.0,w.night_f)*(0.72+0.17*sin(j*2.1+t)+0.11*cos(j*4.5-t))
			var sky:=Color("e95099").lerp(Color("ac7aff"),0.5+0.5*sin(j*0.19+t))
			var mint:=Color("69ffd4").lerp(Color("a2ff7b"),0.45+0.32*sin(j*0.24-t))
			var left:=p.lerp(quad[3],0.74)
			var right:=q.lerp(quad[2],0.74)
			canvas.draw_polygon(PackedVector2Array([p,q,right,left]),PackedColorArray([Color(sky,0),Color(sky,0),Color(sky,a),Color(sky,a)]))
			canvas.draw_polygon(PackedVector2Array([left,right,quad[2],quad[3]]),PackedColorArray([Color(sky,a),Color(sky,a),Color(mint,a*1.35),Color(mint,a*1.35)]))
			canvas.draw_line(quad[3],quad[2],Color(mint,a),1.6,true)

# Apply the illustrated coast, northern hills, dune belt and marsh before object placement.
func shape_land(w)->void:
	var size:=Vector2(w.map_w,w.map_h)
	for y in range(3,w.map_h-3):
		for x in range(3,w.map_w-3):
			var cell:=Vector2i(x,y)
			if cell.distance_to(w.spawn_cell)<15: continue
			var uv:=Vector2(cell)/size
			var noise:=0.012*sin(x*0.43+y*0.28)+0.018*cos(x*0.24-y*0.13)
			var i:int=y*w.map_w+x
			var coast:=uv.x+noise-0.18-(uv.y-0.70)*0.43
			if uv.y>0.49+noise and coast<0.043:
				w.tiles[i]=G.T_DEEP if coast< -0.024 else (G.T_SHALLOW if coast<0 else G.T_SAND)
			elif uv.y<0.26+noise and uv.x>0.68+noise:
				w.tiles[i]=G.T_STONE if sin(x/3.0+y/4.0)>0 else G.T_DIRT
			elif uv.x>0.71+noise and uv.y>0.36+noise and uv.y<0.62+noise:
				var lake:=Vector2((uv.x-0.887)*2,uv.y-0.505).length()
				w.tiles[i]=G.T_SHALLOW if lake<0.025 else (G.T_GRASS if lake<0.055 else G.T_SAND)
			elif uv.y>0.69+noise and uv.x>0.55 and uv.x<0.84:
				w.tiles[i]=G.T_SHALLOW if sin(x*0.37+y*0.44)>0.94 else G.T_DARK
			elif uv.x<0.35 and uv.y<0.23+noise and w.tiles[i]>G.T_SHALLOW:
				w.tiles[i]=G.T_STONE if (x+y)%11==0 else G.T_GRASS
	# Keep the settlement connected to the marsh by a walkable ford.
	var start:=Vector2(w.spawn_cell)
	var end:=Vector2(PINS[0])*size/Vector2(1672,941)
	for i in 121:
		var u:=i/120.0
		var cell:=Vector2i(start.lerp(end,u)+Vector2(0,4*sin(u*TAU)))
		for off in [0,1,-1]:
			var index:int=(cell.y+off)*w.map_w+cell.x
			if w.tiles[index]<=G.T_SHALLOW: w.tiles[index]=G.T_DIRT
