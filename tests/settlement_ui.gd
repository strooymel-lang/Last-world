extends RefCounted

static func gesture(vp:Viewport,point:Vector2,delta:Vector2)->void:
	var dn:=InputEventMouseButton.new()
	dn.button_index=MOUSE_BUTTON_LEFT
	dn.pressed=true
	dn.position=point
	dn.button_mask=MOUSE_BUTTON_MASK_LEFT
	vp.push_input(dn,true)
	if delta!=Vector2.ZERO:
		var mv:=InputEventMouseMotion.new()
		mv.position=point+delta
		mv.relative=delta
		mv.button_mask=MOUSE_BUTTON_MASK_LEFT
		vp.push_input(mv,true)
	var up:=InputEventMouseButton.new()
	up.button_index=MOUSE_BUTTON_LEFT
	up.position=point+delta
	vp.push_input(up,true)

static func run(root,gs)->void:
	var vp:Viewport=gs.get_viewport()
	var old_size:Vector2=gs.root.size
	gs.root.size=Vector2(1280,576)
	var w:World=gs.world
	var frozen:=w.frozen
	w.frozen=true
	var stock:=w.stock.duplicate()
	var queue:=w.craft_queue.duplicate(true)
	w.stock.grain=21
	w.craft_queue=[]
	gs._show_inventory(1)
	for i in 5: await root.get_tree().process_frame
	var sc:ScrollContainer=gs.pscroll
	var batch:Button=gs.craft_rows.bread.batch
	sc.scroll_vertical=9000
	for i in 2: await root.get_tree().process_frame
	var offset:=sc.scroll_vertical
	root.check("Крафт доступен внизу списка",offset>0 and batch.text=="×5" and sc.get_global_rect().has_point(batch.get_global_rect().get_center()))
	gesture(vp,batch.get_global_rect().get_center(),Vector2(0,56))
	await root.get_tree().process_frame
	root.check("Вертикальный свайп не заказывает крафт",w.craft_queue.is_empty() and sc.scroll_vertical==offset-56)
	sc.scroll_vertical=offset
	for i in 2: await root.get_tree().process_frame
	gesture(vp,batch.get_global_rect().get_center(),Vector2.ZERO)
	for i in 3: await root.get_tree().process_frame
	root.check("Пять хлебов в очереди без сброса позиции",w.craft_queue.size()==5 and gs.pscroll==sc and sc.scroll_vertical==offset and batch.text=="×2",str([w.craft_queue.size(),offset,sc.scroll_vertical,batch.text]))
	w.stock=stock
	w.craft_queue=queue
	gs._show_menu()
	for i in 4: await root.get_tree().process_frame
	var slider:HSlider=gs.pscroll.find_child("detail",true,false)
	var menu:ScrollContainer=gs.pscroll
	var bar:=menu.get_v_scroll_bar()
	var max_scroll:=maxi(0,roundi(bar.max_value-bar.page))
	menu.scroll_vertical=roundi(slider.get_global_rect().get_center().y-menu.get_global_rect().get_center().y)
	for i in 3: await root.get_tree().process_frame
	var old:=slider.value
	var start:=menu.scroll_vertical
	var dy:float=-60 if max_scroll-start>=60 else 60
	var finger:=slider.get_global_rect().get_center()
	var visible_slider:=menu.get_global_rect().has_point(finger)
	gesture(vp,finger,Vector2(3,dy))
	await root.get_tree().process_frame
	var expected:=clampi(start-roundi(dy),0,max_scroll)
	root.check("Свайп по ползунку прокручивает меню",visible_slider and start!=expected and menu.scroll_vertical==expected and slider.value==old,str([menu.get_global_rect(),finger,start,expected,menu.scroll_vertical,old,slider.value]))
	gs._start_build("house")
	for i in 3: await root.get_tree().process_frame
	var c:Vector2i=w.ghost.cell
	gesture(vp,gs.site_pad.keys[1].get_global_rect().get_center(),Vector2.ZERO)
	root.check("Кнопка вправо сдвигает на одну клетку",w.ghost.get("cell")==c+Vector2i.RIGHT)
	var nav:Button=gs.bottom_bar.get_child(0).get_child(1)
	gesture(vp,nav.get_global_rect().get_center(),Vector2.ZERO)
	await root.get_tree().process_frame
	root.check("Переход со стройки к жителям одним касанием",gs.panel_kind=="villagers" and w.ghost.is_empty())
	gs._close_panel()
	w.frozen=frozen
	gs.root.size=old_size
	var loaded:=true
	for kind in w.tiers.TYPES:
		for level in range(1,4):
			loaded=loaded and w.tiers.tex(kind,level)!=null
	root.check("Рисованные здания всех уровней загружаются",loaded and w.tiers.cache.size()==30)

static func hazards(root)->void:
	for endless in [false,true]:
		var w:=World.new()
		root.add_child(w)
		w.new_world(118,endless, true)
		w.animals.clear()
		var p=w.province
		var v=w.villagers[0]
		var horse:=w.horse_pos
		w.horse_walk=230
		w.horse_goal=Vector2.ZERO
		w._walk_horse(0.1)
		root.check("Привал и выбор белого коня",w.horse_rest>0 and w.pick(horse).kind=="horse")
		v.prof="spearman"
		v.mounted=true
		v.saddle_distance=405
		v.interrupt()
		v.tick(0.1)
		root.check("Совместный привал",v.saddle_rest>0)
		w.raid_on=true
		v.tick(0.1)
		root.check("Тревога поднимает всадника",v.saddle_rest==0 and v.mounted)
		w.raid_on=false
		w.weather="storm"
		p.data.thunder=0
		p.weather_tick(0.1)
		root.check("Гроза даёт разряд",p.lightning>0)
		# Удар по зданию снимает HP без пожара. Проверяем огонь отдельно на открытой земле.
		if p.data.fires.is_empty():
			for i in w.tiles.size():
				if w.revealed[i] and w.tiles[i]>G.T_SHALLOW and w.bgrid[i]==0:
					p.ignite(Vector2i(i%w.map_w,i/w.map_w))
					break
		root.check("Гроза зажигает огонь",p.lightning>0 and p.data.fires.size()==1)
		v.pos=p.impact
		var hp:float=v.hp
		p.weather_tick(0.6)
		root.check("Огонь обжигает и гаснет",v.hp<hp)
		p.weather_tick(10)
		root.check("Огонь не остаётся навсегда",p.data.fires.is_empty())
		var wall=w.place_building("wall",w.spawn_cell+Vector2i(18,0),true)
		wall.done=true
		v.pos=p.middle(wall)+Vector2(20,0)
		var a=w.spawn_animal("bandit",v.pos+Vector2(25,0))
		hp=v.hp
		p.blast(v.pos,a)
		root.check("Петарда задевает бойца и стену",v.hp<hp and wall.get("wounds",0)>0)
		w.free()
