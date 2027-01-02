extends Control
# Locations in the coordinate system of the painted map, independent of resolution.
const BASE:=Vector2(1672,941)
const WORLD_POINTS:=[Vector2(541,591),Vector2(471,440),Vector2(290,147),Vector2(230,674),Vector2(1445,179),Vector2(1236,710),Vector2(888,377),Vector2(1310,428),Vector2(425,270)]
const WORLD_NAMES:=["Поселение","Забытый лес","Морозный предел","Затонувшее королевство","Пепельные земли","Долина Безмолвия","Храм хранителей","Оазис","Подземный ход"]
const DARK_POINTS:=[Vector2(218,432),Vector2(597,163),Vector2(628,664),Vector2(896,433),Vector2(1411,297)]
const DARK_NAMES:=["Врата","Ледяной замок","Роща огней","Круг памяти","Последняя печать"]
const INK:=Color("221627")
const HONEY:=Color("ffda8b")
const JADE:=Color("8ce6be")
const PAPER:=Color("f1e4ce")
const FONT:=preload("res://assets/type/CormorantBold.ttf")
var game
var w:World
var beyond:=false
var focus_id:=0
var map_rect:=Rect2()
var board:=Control.new()
var image:Texture2D
var pins:Array[Button]=[]
var sidebar:=VBoxContainer.new()
var actions:=VBoxContainer.new()
var title:=Label.new()
var desc:=Label.new()
var counter:=Label.new()

func setup(owner_game,other:bool)->void:
	game=owner_game
	w=game.world
	beyond=other and w.story.crossed
	name="CampaignAtlas"
	mouse_filter=MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	texture_filter=TEXTURE_FILTER_LINEAR
	add_child(board)
	board.mouse_filter=MOUSE_FILTER_IGNORE
	board.draw.connect(_paint)
	var bg:=PanelContainer.new()
	bg.name="Notes"
	bg.add_theme_stylebox_override("panel",G._btn_style(Color("191928"),Color("aa8658")))
	add_child(bg)
	bg.add_child(sidebar)
	sidebar.add_theme_constant_override("separation",7)
	var header:=HBoxContainer.new()
	sidebar.add_child(header)
	var heading:=Label.new()
	heading.name="Heading"
	heading.add_theme_font_override("font",FONT)
	heading.add_theme_font_size_override("font_size",26)
	heading.add_theme_color_override("font_color",HONEY)
	heading.size_flags_horizontal=SIZE_EXPAND_FILL
	heading.clip_text=true
	header.add_child(heading)
	header.add_child(_button("×",game._close_panel))
	sidebar.add_child(counter)
	counter.add_theme_color_override("font_color",JADE)
	counter.add_theme_font_size_override("font_size",16)
	sidebar.add_child(HSeparator.new())
	for label in [title,desc]:
		sidebar.add_child(label)
		label.size.x=244
		label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override("font_size",21 if label==title else 17)
		label.add_theme_color_override("font_color",HONEY if label==title else PAPER)
	desc.size_flags_vertical=SIZE_EXPAND_FILL
	sidebar.add_child(actions)
	sidebar.add_child(HSeparator.new())
	if w.story.crossed: sidebar.add_child(_button("Карта мира" if beyond else "Безмолвие",_switch))
	sidebar.add_child(_button("Биомы и походы",game._region_map))
	sidebar.add_child(_button("Дневник",game._story_page))
	sidebar.add_child(_button("Мини-карта поселения",game._local_map))
	heading.text="Безмолвие" if beyond else "Карта мира"
	image=load("res://assets/atlas_silence.webp" if beyond else "res://assets/atlas_world.webp")
	for i in locations().size():
		var b:=Button.new()
		b.flat=true
		b.name="Point%d"%i
		b.focus_mode=FOCUS_NONE
		b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
		b.pressed.connect(select_site.bind(i))
		add_child(b)
		pins.append(b)
	resized.connect(_layout)
	bg.minimum_size_changed.connect(_layout,CONNECT_DEFERRED)
	_layout()
	select_site(current())

func _switch()->void:
	game._atlas_open(not beyond)

func _button(caption:String,callback:Callable,active:=false)->Button:
	var b:=Button.new()
	b.text=caption
	b.custom_minimum_size=Vector2(46,45)
	b.add_theme_font_size_override("font_size",17)
	b.add_theme_stylebox_override("normal",G._btn_style(Color("235644") if active else Color("302736"),Color("7ecb94") if active else Color("8c704e")))
	b.pressed.connect(callback)
	return b

func locations()->Array:
	return DARK_POINTS if beyond else WORLD_POINTS

func names()->Array:
	return DARK_NAMES if beyond else WORLD_NAMES

func current()->int:
	var d:=w.story
	if beyond: return int(d.trail)
	match int(d.chapter):
		1,6,10: return 5 if d.gate_key else 6
		3: return clampi(int(d.found)+(0 if d.note else 1),1,4)
		4: return 5
		5: return 8
	return 0

func _layout()->void:
	var info_width:=clampf(size.x*0.234,278,340)
	var area:=Vector2(size.x-info_width-20,size.y-12)
	var scale_f:=minf(area.x/BASE.x,area.y/BASE.y)
	map_rect=Rect2(Vector2(6,6)+(area-BASE*scale_f)*0.5,BASE*scale_f)
	board.size=size
	var notes:=get_node("Notes") as PanelContainer
	notes.position=Vector2(size.x-info_width-6,6)
	notes.size=Vector2(info_width,size.y-12)
	for i in pins.size():
		var p:=point(i)
		var width:=minf(map_rect.size.x*0.17,maxf(80,text_width(i)))
		pins[i].size=Vector2(width,52)
		pins[i].position=p-Vector2(width*0.5,16)
	board.queue_redraw()

func point(i:int)->Vector2:
	return map_rect.position+Vector2(locations()[i])*map_rect.size/BASE

func text_width(i:int)->float:
	return ThemeDB.fallback_font.get_string_size(names()[i],HORIZONTAL_ALIGNMENT_LEFT,-1,px()).x+16

func px()->int:
	return clampi(int(map_rect.size.x/60),13,18)

func _draw()->void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("0d111b"))

func _line(a:int,b:int,via:Array,lit:bool)->void:
	var prev:=point(a)
	var color:=Color("ffe299") if lit else Color("d2c5ad")
	for v in via+[locations()[b]]:
		var target:=map_rect.position+Vector2(v)*map_rect.size/BASE
		board.draw_dashed_line(prev,target,Color("251421d9"),4.5,7)
		board.draw_dashed_line(prev,target,color,2,7)
		prev=target

func _paint()->void:
	if image==null or map_rect.size.x<1: return
	board.draw_texture_rect(image,map_rect,false)
	var d:=w.story
	if beyond:
		_line(0,1,[Vector2(363,350),Vector2(444,278)],d.branch==1)
		_line(0,2,[Vector2(321,542),Vector2(368,614)],d.branch==2)
		_line(1,3,[Vector2(761,288)],d.branch==1 and d.trail>=3)
		_line(2,3,[Vector2(783,556)],d.branch==2 and d.trail>=3)
		_line(3,4,[Vector2(1219,432)],d.trail>=4)
	else:
		_line(0,1,[Vector2(477,521)],d.chapter>=3)
		_line(1,2,[Vector2(305,344)],d.found>=1)
		_line(2,3,[Vector2(138,318),Vector2(113,477)],d.found>=2)
		_line(3,4,[Vector2(395,594),Vector2(748,504),Vector2(1011,463),Vector2(1131,345)],d.found>=3)
		_line(4,5,[Vector2(1534,313),Vector2(1494,539)],d.found>=4)
		_line(5,8,[Vector2(971,560),Vector2(665,369)],d.found>=5)
		_line(8,6,[Vector2(599,223),Vector2(756,340)],d.found>=6)
		_line(7,5,[Vector2(1347,566)],d.cache_taken)
		_line(6,5,[Vector2(1020,513)],d.gate_key)
	for i in pins.size():
		var p:=point(i)
		var chosen:=i==focus_id
		var active:bool=current()==i or (beyond and d.trail==0 and i in [1,2])
		var cleared:bool=i==0 or (i<=5 and d.found>=i) or (i==6 and d.lit==5) or (i==7 and d.cache_taken) or (i==8 and d.found==6)
		if beyond: cleared=i==0 or i==d.branch or (i>=3 and d.trail>=i)
		var rim:=HONEY if active or chosen else (JADE if cleared else Color("cbb893"))
		if chosen: board.draw_arc(p,20,0,TAU,32,HONEY,2,true)
		board.draw_circle(p,15,INK)
		board.draw_circle(p,13,rim)
		var symbol:="!" if active else ("+" if i==7 and not cleared else ("✓" if cleared else "·"))
		board.draw_string(ThemeDB.fallback_font,p+Vector2(-14,6),symbol,HORIZONTAL_ALIGNMENT_CENTER,28,18,INK)
		var width:=text_width(i)
		var x:=clampf(p.x-width/2,map_rect.position.x+9,map_rect.end.x-width-9)
		var rect:=Rect2(x,p.y+17,width,px()+8)
		board.draw_rect(rect,Color("332134f5") if chosen else Color("221a1bef"))
		board.draw_rect(rect,rim,false,1.3)
		board.draw_string(ThemeDB.fallback_font,rect.position+Vector2(0,px()+2),names()[i],HORIZONTAL_ALIGNMENT_CENTER,width,px(),rim)

func select_site(i:int)->void:
	if i<0 or i>=pins.size(): return
	focus_id=i
	for child in actions.get_children():
		actions.remove_child(child)
		child.queue_free()
	title.text=names()[i]
	board.queue_redraw()
	var d:=w.story
	counter.text="Глава %d / 10   ·   Камни %d / 5"%[d.chapter,mini(5,d.found)]
	if beyond:
		_dark_site(i)
		return
	if i==7:
		desc.text="Караван уже передал лекарства." if d.cache_taken else "Караван у пирамид оставил две порции лекарства. Заберите их после основания поселения."
		if not d.cache_taken and d.chapter>=3: actions.add_child(_button("Взять лекарства",_claim,true))
	elif i==current() and not d.done:
		if w.campaign_target():
			desc.text="Здесь ищут кристалл "+World.RELICS[i-1]+". Откройте метку и отправьте жителя к руинам." if i in [1,2,3,4,5] else "Откройте метку на местности и отправьте жителя исследовать руины."
			actions.add_child(_button("Показать на местности",game._story_ruin,true))
		elif i==5 and d.gate_key:
			desc.text="Ключ у Эйдена. За вратами путь раздваивается."
			actions.add_child(_button("Войти в Безмолвие",game._cross_gate,true) if not d.crossed else _button("За врата",_switch,true))
		else:
			desc.text=World.CHAPTERS[d.chapter-1]+"\nОткройте запись, чтобы увидеть следующее задание."
			actions.add_child(_button("К заданию",game._story_page,true))
	elif i==0:
		desc.text="Дом Эйдена. Здесь можно продолжить развитие поселения."
		actions.add_child(_button("К костру",_home,true))
	elif i<=5:
		desc.text=("Кристалл "+World.RELICS[i-1]+".\n"+World.FIELD_NOTES[i-1]) if d.found>=i else "Здесь спрятан кристалл "+World.RELICS[i-1]+". Путь откроется по ходу экспедиции."
	else:
		desc.text=("Здесь хранители зажгли пять огней." if d.lit==5 else "Для храма потребуются все пять кристаллов.") if i==6 else ("Здесь найден дневник Морвена." if d.found==6 else "След Морвена ведёт под гору. Вход откроется в пятой главе.")

func _home()->void:
	game.cam.position=w.center_of(w.spawn_cell)
	game._clamp_cam()
	game._close_panel()

func _claim()->void:
	if not w.atlas_cache():
		desc.text="Освободите на складе два места для лекарств."
		return
	game._atlas_save()
	select_site(7)

func _dark_site(i:int)->void:
	var d:=w.story
	counter.text="Эйден   ·   "+str(DARK_NAMES[d.trail])
	if d.done:
		desc.text="Печать восстановлена. В памяти остался путь через "+("Ледяной замок." if d.branch==1 else ("Рощу огней." if d.branch==2 else "врата."))
		return
	if i==0:
		desc.text="Два моста ведут к печати. Выберите Ледяной замок или Рощу огней." if d.trail==0 else "За порталом видна деревня. Путь назад скоро исчезнет."
	elif i in [1,2] and d.trail==0:
		desc.text="В замке часы застыли в полночь. Северный мост ведёт к ним." if i==1 else "Южный мост ещё цел. Рейнар сможет вывести Эйдена через рощу, если остался в разведке."
		actions.add_child(_button("Перейти мост",_walk.bind(i),true))
	elif i==d.trail and i in [1,2,3]:
		desc.text="В центре круга нет воды. Какой камень вернёт сюда затонувшее море?"
		if i==1: desc.text="Стрелки не движутся. Какой камень запустит часы?"
		if i==2: desc.text="Дерево высохло. Какой камень оживит корни?"
		var choices:Array=[[1,3],[2,0],[3,2]][i-1]
		for k in choices:
			actions.add_child(_button("Кристалл "+World.RELICS[k],_solve.bind(k)))
	elif i==4 and d.trail==4:
		desc.text="Ноктар тянется к разлому. На камне осталась последняя выемка."
		actions.add_child(_button("Запечатать разлом",game._advance_story,true))
	else:
		desc.text="Тропа закрыта. Эйден сейчас здесь — "+str(DARK_NAMES[d.trail])+"."
		actions.add_child(_button("К Эйдену",select_site.bind(int(d.trail))))

func _walk(i:int)->void:
	if w.atlas_travel(i):
		game._atlas_save()
		select_site(i)

func _solve(k:int)->void:
	if w.atlas_relic(k):
		game._atlas_save()
		select_site(int(w.story.trail))
	else: desc.text="Камень не отозвался. Попробуйте другой. Кристаллы остаются у Эйдена."
