extends RefCounted

# Negotiations are transient. Only a completed exchange changes saved inventories.
var w
var buyer
var seller
var item:=""
var price:={}
var phase:=""
var left:=0.0
var cooldown:=0.0
var last_offer:=""

func setup(world)->void:
	w=world
	buyer=null
	seller=null
	phase=""
	cooldown=0

func _available(v)->bool:
	return v.alive and not v.inside and not v.mounted and v.post==0 and v.order.is_empty() and v.order_q.is_empty() and v.thirst>18 and v.hunger>12 and v.hp>0 and v.energy>12 and not w.in_water_px(v.pos) and w.time_s>=v.trade_after and v.say_t<=0

func _missing_iron(v)->bool:
	if not w.has_station("workshop") or not w.craft_queue.is_empty(): return false
	for tool in v.WANT_TOOLS.get(v.prof,[]):
		if v.tools.has(tool) or w.get_stock(tool)>0: continue
		for recipe in G.RECIPES:
			if recipe.id==tool and recipe["in"].get("iron",0)==w.get_stock("iron")+1 and w.get_stock("wood")>=recipe["in"].get("wood",0):
				return true
	return false

func need(v)->String:
	if v.hp<120 and v.pocket.get("medicine",0)<1: return "medicine"
	if v.hunger<55 and v.pocket.get("bread",0)<1: return "bread"
	if v.pocket.get("iron",0)<1 and _missing_iron(v): return "iron"
	return ""

func offer(v,goods:String)->Dictionary:
	if goods=="bread" and v.pocket.get("gold",0)>=3 and v.pocket.get("grain",0)>=2:
		return {"gold":3,"grain":2}
	if v.pocket.get("emerald",0)>0: return {"emerald":1}
	var amount:=3 if goods=="medicine" else 2
	if v.pocket.get("gold",0)>=amount: return {"gold":amount}
	return {}

func _owns(v,cost:Dictionary)->bool:
	for key in cost:
		if v.pocket.get(key,0)<cost[key]: return false
	return true

func _reason()->String:
	if item=="medicine" and (buyer.pocket.get(item,0)>=5 or (price.is_empty() and seller.pocket.get(item,0)<2)): return "Пока не могу поделиться."
	if seller.pocket.get(item,0)<1: return "Уже отдал последнее. Спроси у других."
	if item=="bread" and seller.hunger<62 and seller.pocket.bread<2: return "Иди в жопу, у меня самого живот урчит!"
	if item=="medicine" and seller.hp<135 and seller.pocket.medicine<2: return "Нет, мне ещё рану лечить."
	if item=="iron" and _missing_iron(seller) and seller.pocket.iron<2: return "Не отдам. Без железа мой инструмент не починить."
	if price.has("gold") and seller.pocket.get("gold",0)>=6 and not price.has("grain"): return "Золота хватает. Принеси изумруд."
	if price.has("emerald") and seller.pocket.get("emerald",0)>=4 and seller.pocket.get("gold",0)==0: return "Изумрудов хватает. Мне бы золота."
	return ""

func _request()->String:
	if price.is_empty(): return "Поделишься лекарством?"
	var coins:="изумруд" if price.has("emerald") else ("%d золотых"%price.gold)
	if price.has("grain"): coins+=" и 2 зерна"
	match item:
		"medicine": return "Рана болит. Продашь лекарство за %s?"%coins
		"iron": return "Для ковки не хватает железа. Дашь кусок за %s?"%coins
		_: return "С утра во рту ни крошки. Куплю хлеб за %s?"%coins

func ask(v)->bool:
	if w.raid_on or buyer!=null or cooldown>0 or v.state!="idle" or not _available(v): return false
	var wanted:=need(v)
	if wanted=="": return false
	var payment:=offer(v,wanted)
	if payment.is_empty() and wanted!="medicine": return false
	v.trade_after=w.time_s+5
	var candidates:=[]
	for other in w.villagers:
		if payment.is_empty() and (other.pocket.get("medicine",0)<2 or other.hp<120): continue
		if other==v or (G.is_fighter(other.prof) and other.state=="walk") or other.pocket.get(wanted,0)<1 or not _available(other): continue
		if other.state not in ["idle","rest"] and not (other.state=="walk" and other.goal in ["gather","patrol","explore"]): continue
		if v.pos.distance_to(other.pos)>360 or w.nearest_hostile(other.pos,150)!=null: continue
		candidates.append(other)
	candidates.sort_custom(func(a,b):return v.pos.distance_squared_to(a.pos)<v.pos.distance_squared_to(b.pos))
	for other in candidates:
		var cells=w.target_cells(other.cell()).filter(func(c):return c!=other.cell() and w.in_map(c) and w.walkable_px(w.center_of(c)) and not w.in_water_px(w.center_of(c)) and w.center_of(c).distance_to(other.pos)<=42)
		var path=w.path_any(v.pos,cells)
		if path==null or path.size()>15 or not v._go(path,"trade",{}): continue
		buyer=v
		seller=other
		price=payment
		item=wanted
		phase="walk"
		left=12
		seller.interrupt()
		seller.state="deal"
		seller.goal="trade"
		seller.act="Ждёт покупателя"
		buyer.act="Идёт к "+seller.vname+" · "+G.RES_NAME[item]
		return true
	return false

func _near()->bool:
	if buyer.pos.distance_to(seller.pos)>43: return false
	for i in range(1,7):
		var p:Vector2=buyer.pos.lerp(seller.pos,i/7.0)
		if not w.walkable_px(p) or w.in_water_px(p): return false
	return true

func arrive(v)->void:
	if v!=buyer:
		v._idle(0.2)
		return
	if not _near():
		cancel()
		return
	buyer.state="deal"
	w._face_pair(buyer,seller)
	buyer.act="Предлагает обмен"
	seller.act="Обдумывает предложение"
	last_offer=_request()
	buyer.bubble(last_offer,3.5)
	phase="ask"
	left=3.6

func cancel()->void:
	for actor in [buyer,seller]:
		if actor==null: continue
		actor.trade_after=w.time_s+24
		if actor.goal=="trade":
			actor._idle(0.25)
			actor.act="Ожидает"
			actor.say_t=0
	buyer=null
	seller=null
	phase=""
	cooldown=4.0

func _transfer(src,dst,key:String,n:int)->void:
	src.pocket[key]-=n
	dst.pocket[key]=int(dst.pocket.get(key,0))+n

func tick(dt:float)->void:
	cooldown=maxf(0,cooldown-dt)
	if buyer==null: return
	if w.raid_on or not buyer.alive or not seller.alive or buyer.goal!="trade" or seller.goal!="trade" or buyer.thirst<10 or seller.thirst<10 or w.nearest_hostile(buyer.pos,120)!=null:
		cancel()
		return
	if phase!="walk" and not _near():
		cancel()
		return
	left-=dt
	if left>0: return
	match phase:
		"ask":
			var reason:=_reason()
			if not _owns(buyer,price) or need(buyer)!=item:
				buyer.bubble("Отбой, уже не нужно.",2.3)
				phase="end"
				left=2.4
			elif not reason.is_empty():
				seller.bubble(reason,2.7)
				phase="end"
				left=2.8
			else:
				seller.bubble("По рукам! Держи.",1.65)
				phase="handoff"
				left=1.8
		"handoff":
			if not _owns(buyer,price) or not _reason().is_empty() or need(buyer)!=item:
				cancel()
				return
			for key in price: _transfer(buyer,seller,key,price[key])
			_transfer(seller,buyer,item,1)
			if not price.is_empty(): w.province.data.trades+=1
			var gesture:=randf()
			if gesture<0.08:
				var middle:Vector2=buyer.pos.lerp(seller.pos,0.5)
				for actor in [buyer,seller]:
					actor.hug_offset=actor.pos.direction_to(middle)*maxf(0,actor.pos.distance_to(middle)-4.0)
					actor.hug_t=1.2
			elif gesture<0.24:
				buyer.joy_t=0.7
				seller.joy_t=0.7
				if randf()<0.4: buyer.flip_t=0.7
			if item=="iron" and w.add_stock("iron",1)==1:
				buyer.pocket.iron-=1
				w.province.equip(buyer)
			buyer.bubble("Спасибо, выручаешь!",1.9)
			phase="thanks"
			left=2
		"thanks":
			seller.bubble("И тебе спасибо. Удачи!",2.2)
			phase="end"
			left=2.3
		_: cancel()

func draw()->void:
	if phase!="handoff": return
	var u:=smoothstep(0,1,1.0-left/1.8)
	var start:Vector2=buyer.pos+Vector2(0,-12)
	var finish:Vector2=seller.pos+Vector2(0,-12)
	var arc:=sin(PI*u)
	_icon(item,finish.lerp(start,u)+Vector2.UP*arc*20)
	var i:=0
	for key in price:
		_icon(key,start.lerp(finish,u)+Vector2(0,arc*4-12*i))
		i+=1

func _icon(key:String,point:Vector2)->void:
	w.draw_circle(point,7,Color("36251ddb"))
	w.draw_arc(point,7,0,TAU,16,Color("f6c676"),0.8)
	w.draw_texture_rect(G.tex("i_"+key),Rect2(point-Vector2(6,6),Vector2(12,12)),false)
