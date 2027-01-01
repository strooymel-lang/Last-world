extends RefCounted

const DAMAGE:=20.0
var hp:=1000.0
var guards:=[55.0,55.0,55.0,55.0]
var team:={}
var roster:=[]
var web:={}
var wood:=0
var stone:=0
var gems:=0
var bite:=0.0
var spit:=0.0
var rays:=[]
var delivery:=0.0

func setup(raw)->void:
	var d:Dictionary=raw if raw is Dictionary else {}
	hp=clampf(float(d.get("hp",1000)),0,1000)
	team.clear()
	rays.clear()
	roster=d.team if d.get("team") is Array else []
	web=d.web.duplicate() if d.get("web") is Dictionary else {}
	for i in 4:
		guards[i]=clampf(float(d.guards[i]),0,55) if d.get("guards") is Array and d.guards.size()==4 else 55.0
	wood=clampi(int(d.get("wood",0)),0,100)
	stone=clampi(int(d.get("stone",0)),0,100)
	gems=maxi(0,int(d.get("gems",0)))
	bite=float(d.get("bite",0))
	spit=float(d.get("spit",0))
	delivery=0

func save()->Dictionary:
	return {"hp":hp,"guards":guards.duplicate(),"team":team.keys(),"web":web.duplicate(),"wood":wood,"stone":stone,"gems":gems,"bite":bite,"spit":spit}

func living()->int:
	return guards.size()-guards.count(0.0)

func collect(w)->void:
	if wood>0: wood-=w.add_stock("wood",wood)
	if stone>0: stone-=w.add_stock("stone",stone)

func strike(w,region,damage:float)->void:
	if hp<=0: return
	for i in 4:
		if guards[i]>0:
			guards[i]=maxf(0,guards[i]-damage)
			return
	hp=maxf(0,hp-damage)
	if hp>0: return
	if w.stronghold!=null: w.stronghold.data.gems=w.build_gems()+10
	else: gems+=10
	wood=100
	stone=100
	collect(w)
	w.msg("Королева повержена! +10 алмазов, +100 дерева, +100 камня." + (" Остаток поступит, когда освободится склад." if wood+stone>0 else ""))
	region.recall(w,true)

func turn(w,region,v,dt:float)->bool:
	if not v.alive or v.hp<=0 or v.drowning or not G.is_fighter(v.prof) or not v.order.is_empty():
		team.erase(str(v.id))
		return false
	if v.goal!="queen" and not region._send(w,v,team.size(),true):
		region.release_guard(w,v)
		return false
	var at:Vector2=w.center_of(region.sites[2])
	var bow:bool=v.prof=="archer" and v.arrows>0
	if v.pos.distance_to(at)>(145 if bow else 48):
		if v._move(dt) and v.pos.distance_to(at)>48: region.release_guard(w,v)
		return true
	v.state="idle"
	v.act="Бьёт паучью стражу" if living()>0 else "Атакует королеву"
	var target:=at
	for i in 4:
		if guards[i]>0:
			target=guard_at(w,at,i)
			break
	v.aim=v.pos.direction_to(target)
	v.dir=3 if v.aim.x>=0 else 2
	v.facing=1 if v.dir==3 else -1
	if v.atk_cd<=0:
		v.atk_cd=1.35 if bow else 1.1
		v.swing=0.28
		if bow: v.arrows-=1
		w.sfx_at(v.pos,"bow" if bow else "hit")
		rays.append([v.pos-Vector2(0,10),target,0.17,Color("fff0b0")])
		strike(w,region,v.fighter_damage(16.0 if bow else (21.0 if v.mounted else 14.0)))
	return true

func tick(w,region,dt:float)->void:
	if wood+stone>0:
		delivery-=dt
		if delivery<=0:
			collect(w)
			delivery=1
	for key in web.keys():
		web[key]-=dt
		if web[key]<=0: web.erase(key)
	for i in range(rays.size()-1,-1,-1):
		rays[i][2]-=dt
		if rays[i][2]<=0: rays.remove_at(i)
	if hp<=0 or team.is_empty(): return
	bite-=dt
	spit-=dt
	if bite>0 and spit>0: return
	var at:Vector2=w.center_of(region.sites[2])
	var victim=null
	var nearest:=159.0
	for v in w.villagers:
		if not team.has(str(v.id)) or not v.alive or v.hp<=0: continue
		var distance:float=v.pos.distance_to(at)
		if distance<nearest:
			nearest=distance
			victim=v
	if victim==null: return
	if spit<=0 and living()>0:
		spit=2.4
		web[str(victim.id)]=3.0
		w.fx_text(victim.pos,"Паутина −50%",Color("ffeabc"))
		rays.append([at,victim.pos,0.28,Color.WHITE])
		w.hurt_villager(victim,5.0,"Песчаный паук")
	if bite<=0 and victim.hp>0:
		bite=1.6
		rays.append([at,victim.pos,0.22,Color("ee803a")])
		w.hurt_villager(victim,DAMAGE,"Королева пауков")

func guard_at(w,at:Vector2,i:int)->Vector2:
	var angle:float=i*PI/2+0.6+0.32*sin(w.anim_t*1.35+i)
	var spot:=at+Vector2(cos(angle)*33,sin(angle)*22+5)
	var c:Vector2i=w.cell_of(spot)
	if not w.walkable_px(spot) or w.in_water_px(spot) or not w.revealed[c.y*w.map_w+c.x]: return at+(spot-at)*0.33
	return spot

func draw(w,at:Vector2)->void:
	if hp<=0: return
	for ray in rays: w.draw_line(ray[0],ray[1],ray[3],1.3)
	for i in 5:
		if i<4 and guards[i]<=0: continue
		var boss:=i==4
		var p:=at if boss else guard_at(w,at,i)
		var k:=1.52 if boss else 0.69
		var ink:=Color("432c2a")
		w._shadow(p,10*k)
		w.draw_set_transform(p,0,Vector2.ONE*k)
		for side in [-1,1]:
			for j in 4:
				var lift:=sin(w.anim_t*6+i+j*PI+side)*1.5
				var a:=Vector2(side*3,j*2-6)
				var b:=Vector2(side*(10-absf(j-1.5)),j*4-12+lift)
				var c:=Vector2(side*(14-absf(j-1.5)*2),j*5-9+lift)
				for width in [2.4,1.1]:
					var col:=ink if width>2 else Color("f6dc93")
					w.draw_polyline(PackedVector2Array([a,b,c]),col,width)
		for y in [-7,0]:
			var r:=7 if y<0 else 5
			w.draw_circle(Vector2(0,y),r+1,ink)
			w.draw_circle(Vector2(0,y),r,Color("db9f46"))
			w.draw_circle(Vector2(-0.5,y-1),r-1,Color("fff0ba"))
		for side in [-1,1]:
			w.draw_circle(Vector2(2*side,0),1.45,ink)
			w.draw_circle(Vector2(2*side,0),0.7,Color("ff6437"))
			w.draw_line(Vector2(side,-6),Vector2(side*4,-9),Color("bc8140"),1.4)
		if boss:
			w.draw_colored_polygon(PackedVector2Array([Vector2(-5,-12),Vector2(-6,-18),Vector2(-2,-15),Vector2(0,-20),Vector2(2,-15),Vector2(6,-18),Vector2(5,-12)]),Color("ffcc36"))
			w.draw_circle(Vector2(0,-14),1.6,Color("c12d3a"))
		w.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
		var span:=52 if boss else 16
		var start:=p-Vector2(span*0.5,36 if boss else 14)
		w.draw_rect(Rect2(start-Vector2.ONE,Vector2(span+2,5)),ink)
		w.draw_rect(Rect2(start,Vector2(span*(hp/1000 if boss else guards[i]/55.0),3)),Color("ff5040"))
