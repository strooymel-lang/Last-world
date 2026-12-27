extends RefCounted

static func run(root)->void:
	var w:=World.new()
	root.add_child(w)
	w.new_world(784)
	var v:Villager=w.villagers[0]
	v.interrupt()
	v.prof="miner"
	var c:=w.spawn_cell+Vector2i(3,3)
	w.remove_obj(c)
	w._put(c.x,c.y,"tree")
	w.revealed[c.y*World.W+c.x]=1
	v.pos=w.center_of(c)+Vector2(13,15)
	v.carry={}
	w.stock.wood=0
	w.request_goods("wood",150)
	root.check("Первая метка на ближайшем дереве",w.wood_plan.front()==c.y*World.W+c.x)
	var total:=0
	for i in w.wood_plan: total+=World.wood_yield(w.objs[i])
	root.check("Достаточно деревьев без лишнего",total>=100 and total-World.wood_yield(w.objs[w.wood_plan.back()])<100)
	root.check("Заказ ограничен сотней",w.request_left==100)
	root.check("Приоритет заказанного дерева",v._do_job() and v.goal=="gather" and v.gdata.cell==c)
	w.request_goods("wood",10)
	root.check("Второй шахтёр не начинает лишнее дерево",not w.request_needs_worker())
	w.request_goods("wood",100)
	v._begin_gather()
	for i in 4:
		if v.state!="work": break
		v._work(15)
	root.check("Рубит до пня и несёт 15 дров",w.obj_at(c)==null and v.carry.get("wood",0)==15 and w.request_left==100)
	root.check("Срубленное дерево без метки",not w.wood_plan.has(c.y*World.W+c.x))
	w.stock.wood=w.stock_cap()-3
	v._do_deliver()
	root.check("Зачтена только сданная часть груза",w.request_left==97 and v.carry.get("wood",0)==12)
	var snapshot:=w.to_dict()
	w.request_goods("iron",2)
	root.check("Метки сняты",w.wood_plan.is_empty())
	w.stock.wood=0
	v._do_deliver()
	root.check("Дрова не засчитаны за руду",w.request_left==2)
	v.carry={"iron":3}
	w.stock.iron=0
	v._do_deliver()
	root.check("Заказ завершён, излишек сохранён",w.request_left==0 and w.request_res=="" and w.get_stock("iron")==3)
	root.check("Остаток после загрузки",w.load_dict(snapshot) and w.request_left==97 and w.request_res=="wood")
	snapshot.erase("request_left")
	snapshot.erase("request_res")
	root.check("Старый мир без заказа",w.load_dict(snapshot) and w.request_left==0)
	for ore in World.DEPOSITS:
		root.check("Запас жилы "+ore,G.OBJ[ore].amt==50)
	w.free()
