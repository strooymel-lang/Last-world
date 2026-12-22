extends PanelContainer

signal closed
const FORT := preload("res://scripts/stronghold.gd")
const GOLD := Color("f3cc89")
const GOALS := [1,10,50,100,500,1000,5000,10000,25000,50000,100000]
# Character sketches accompany the saved stats, never alter the simulation.
const TALES := {
	"builder":["Говорит коротко, считает шагами расстояния.","Крыша для того и нужна, чтобы знать, где течёт.","Первым заказом был мост. Он до сих пор стоит, хотя река давно высохла."],
	"hunter":["Шепчет даже за ужином.","Судя по следам, заяц тоже меня ищет.","В детстве следы волка привели к родному дому. С тех пор всегда оглядывается."],
	"farmer":["Разговаривает с ростками и терпеливо ждёт ответа.","У репы характер лучше, чем у старосты.","После голодной зимы в семье осталось семь зёрен. Из них выросло первое поле."],
	"miner":["Говорит отрывисто и любит поспорить.","Камень молчит. Вот это я понимаю, напарник.","В старой шахте до сих пор висит семейный фонарь. Его зажигают перед каждой сменой."],
	"fisher":["Тянет слова и любит преувеличивать.","Рыба была с лодку. Лодка, правда, игрушечная.","Дом на сваях унесло половодьем. От него осталась дверь, ставшая отличным плотом."],
	"explorer":["Задаёт десятки вопросов, носит карту в рукаве.","Мы не заблудились. Просто карта короткая.","На обороте старой карты есть путь к башне без дверей. Осталось найти начало пути."],
	"gatherer":["Знает лесные приметы и даёт всем прозвища.","Ещё один гриб, и корзину понесёт он.","С детства помнит тропу к ягодной поляне, где снег тает раньше всего."],
	"guard":["Сначала спрашивает пароль, потом здоровается.","Стой! Кто спит? А, это я.","В первую ночь на дозоре пришлось поднять весь гарнизон. Врагом оказалась коза."],
	"swordsman":["Отвечает прямо и смеётся громче всех.","У меня два довода. Один из них заточен.","От отца осталась рукоять. Новый клинок выковали из железа разбитых ворот."],
	"spearman":["Любит строевые команды и ласково говорит с конями.","Держу врагов на расстоянии. По работе.","Выросшие у заставы дети учились держать копьё на длинных жердях для сушки белья."],
	"archer":["Говорит тихо, замечает мелочи.","Я попадаю всегда. Иногда в соседнюю мишень.","Ветер у северной стены обманчив. Зарубки на башне напоминают, куда брать поправку."],
	"none":["Быстро заводит друзей, собирает слухи.","Ищу работу. Надеюсь, она меня тоже.","За плечами долгая дорога с караваном. Здесь впервые за много лет хочется остаться."],
	"spartan":["Немногословен, запоминает имена новобранцев.","Щит тяжёлый? С другой стороны ещё хуже.","После боя у перевала на щите осталось семь вмятин. Каждая напоминает о спасённом товарище."]
}

var body := VBoxContainer.new()
var heading := Label.new()
var people := []
var current := 0
var page: HBoxContainer
var painter = preload("res://scripts/province.gd").new()
var gesture = preload("res://scripts/panel_gesture.gd").new()
var scroll:ScrollContainer

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	offset_left=32
	offset_top=20
	offset_right=-32
	offset_bottom=-20
	var stack:=VBoxContainer.new()
	add_child(stack)
	var header:=HBoxContainer.new()
	stack.add_child(header)
	heading.size_flags_horizontal=SIZE_EXPAND_FILL
	heading.add_theme_color_override("font_color",GOLD)
	heading.add_theme_font_size_override("font_size",26)
	header.add_child(heading)
	_button(header,"Назад",_close)
	body.size_flags_vertical=SIZE_EXPAND_FILL
	stack.add_child(body)

func _close() -> void:
	G.sfx("click")
	hide()
	closed.emit()

func _button(parent:Control,caption:String,callback:Callable) -> void:
	var b:=Button.new()
	b.text=caption
	b.custom_minimum_size=Vector2(128,50)
	b.pressed.connect(callback)
	parent.add_child(b)

func _line(parent:Control,caption:String,ink:=Color("f0eada"),height:=21) -> Label:
	var label:=Label.new()
	label.text=caption
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal=SIZE_EXPAND_FILL
	label.add_theme_color_override("font_color",ink)
	label.add_theme_font_size_override("font_size",height)
	parent.add_child(label)
	return label

func _clear(parent:Control) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func open(stats:bool,cache:Dictionary) -> void:
	_clear(body)
	gesture.reset()
	scroll=null
	show()
	if stats:
		heading.text="ДОСТИЖЕНИЯ   /   Оба режима"
		_totals()
		return
	heading.text="ПЕРСОНАЖИ   /   Истории поселения"
	var nav:=HBoxContainer.new()
	body.add_child(nav)
	var worlds:=OptionButton.new()
	worlds.size_flags_horizontal=SIZE_EXPAND_FILL
	worlds.fit_to_longest_item=false
	worlds.clip_text=true
	nav.add_child(worlds)
	worlds.add_item("Все профессии",15)
	for i in 15:
		if cache.get(i,{}).get("people",0)>0 and FileAccess.file_exists(G.slot_path(i)):
			worlds.add_item("%02d   %s"%[i+1,cache[i].title],i)
	_button(nav,"‹  Ранее",_flip.bind(-1))
	_button(nav,"Далее  ›",_flip.bind(1))
	page=HBoxContainer.new()
	page.size_flags_vertical=SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation",26)
	body.add_child(page)
	worlds.item_selected.connect(func(i): _roster(worlds.get_item_id(i)))
	worlds.select(mini(1,worlds.item_count-1))
	_roster(worlds.get_selected_id())

func _roster(slot:int) -> void:
	people=[]
	if slot<15:
		var saved:=G.read_slot(slot)
		people=saved.get("v",[])
	if people.is_empty():
		for role in G.PROF_ORDER:
			people.append({"pr":role,"fem":people.size()%2==0,"hair":people.size()%3})
		people.append({"pr":"swordsman","spartan":true})
	current=0
	_flip(0)

func _flip(step:int) -> void:
	_clear(page)
	current=posmod(current+step,people.size())
	var d:Dictionary=people[current]
	var v:=Villager.new()
	v.prof=d.pr
	v.female=d.get("fem",false)
	v.hair=clampi(int(d.get("hair",0)),0,2)
	var special:bool=d.get("spartan",false)
	var role:String="Спартанец" if special else G.PROF_NAME[v.prof]
	var story:Array=TALES["spartan" if special else v.prof]
	var left:=VBoxContainer.new()
	left.custom_minimum_size.x=222
	left.alignment=BoxContainer.ALIGNMENT_CENTER
	page.add_child(left)
	var icon:=TextureRect.new()
	var atlas:=AtlasTexture.new()
	atlas.atlas=painter.skin(v)
	atlas.region=Rect2(0,0,16,24)
	icon.texture=atlas
	icon.texture_filter=TEXTURE_FILTER_NEAREST
	icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size=Vector2(190,212)
	icon.modulate=Color("ffd16c") if special else G.WARRIOR.get(v.prof,{}).get("tint",Color.WHITE)
	left.add_child(icon)
	_line(left,"%d  /  %d"%[current+1,people.size()],GOLD).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var info:=_scroll_list(page)
	_line(info,str(d.get("n",role)) + ("   ·   "+role if d.has("n") else ""),GOLD,30)
	var bio:="Женщина" if v.female else "Мужчина"
	if d.has("age"): bio+="   ·   Возраст %d"%int(d.age)
	bio+="   ·   Здоровье %d"%int(d.get("hp",250 if special else Villager.MAXHP))
	if special or G.is_warrior(v.prof): bio+="   ·   Урон %d"%(33 if special else G.WARRIOR[v.prof].dmg)
	if d.get("mounted",false): bio+="   ·   Верхом"
	_line(info,bio,Color("9dd8c8"))
	_line(info,"Защищает строй и отвлекает врагов" if special else G.PROF_DESC[v.prof])
	_line(info,story[0])
	_line(info,"«%s»"%story[1],GOLD,23)
	_line(info,story[2])

func _input(event:InputEvent) -> void:
	if visible and is_instance_valid(scroll): gesture.handle(event,scroll)

func _scroll_list(parent:Control) -> VBoxContainer:
	gesture.reset()
	scroll=ScrollContainer.new()
	scroll.scroll_deadzone=100000
	scroll.size_flags_horizontal=SIZE_EXPAND_FILL
	scroll.size_flags_vertical=SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	var list:=VBoxContainer.new()
	list.size_flags_horizontal=SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation",13)
	scroll.add_child(list)
	return list

func _totals() -> void:
	_line(body,"Все миры на устройстве   ·   Рубежи от 0 до 100 000   ·   Старые волны учтены в общем итоге и по гномам.",Color("b7c7ce"),18)
	var list:=_scroll_list(body)
	var titles:={"trees":"Срублено деревьев","total":"Всего повержено"}
	titles.merge(FORT.NAMES)
	for key in Animal.STATS:
		if key not in ["fish","dolphin"]: titles[key]=Animal.STATS[key].name
	for key in titles:
		var count:=int(G.feats.get(key,0))
		var target:=100000
		var rank:=0
		for goal in GOALS:
			if count<goal:
				target=goal
				break
			rank+=1
		var row:=HBoxContainer.new()
		row.custom_minimum_size.y=48
		row.add_theme_constant_override("separation",18)
		list.add_child(row)
		_line(row,titles[key],GOLD if key in ["trees","total"] else Color.WHITE).custom_minimum_size.x=275
		var bar:=ProgressBar.new()
		bar.size_flags_horizontal=SIZE_EXPAND_FILL
		bar.size_flags_vertical=SIZE_SHRINK_CENTER
		bar.custom_minimum_size=Vector2(160,14)
		bar.show_percentage=false
		bar.max_value=target
		bar.value=count
		bar.add_theme_stylebox_override("fill",G._btn_style(Color("ce913e"),GOLD))
		row.add_child(bar)
		_line(row,"%d / %d    •    %d из %d"%[mini(count,100000),target,rank,GOALS.size()],GOLD,19).custom_minimum_size.x=305
