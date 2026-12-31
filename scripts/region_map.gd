extends Control
const ATLAS=preload("res://assets/atlas_world.webp")
const INFO=["Ведьма питается грибами. Яд снимает 10 HP каждую секунду в течение 10 секунд.","Заброшенная башня в снегах.","Каменный свод среди дюн.","Разрушенная кузня на вулканической земле.","Жилая мельница среди лугов.","Обломки парусника и старые бочки.","Остатки святилища в лесу.","Торговый навес у старого тракта."]
var game
var w
var image:=TextureRect.new()
var pins:=[]
var panel:=PanelContainer.new()
var list:=VBoxContainer.new()
var current:=0
var count:=1

func setup(g)->void:
	game=g
	w=g.world
	mouse_filter=MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(image)
	image.texture=ATLAS
	image.texture_filter=TEXTURE_FILTER_LINEAR
	image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	for i in 8:
		var b=game._btn(str(i+1),choose.bind(i),46)
		add_child(b)
		pins.append(b)
	add_child(panel)
	panel.add_theme_stylebox_override("panel",G._btn_style(Color("19232a"),Color("c49c64")))
	panel.add_child(list)
	list.add_theme_constant_override("separation",7)
	resized.connect(layout)
	choose(0)
	layout()

func _draw()->void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("0b121a"))

func layout()->void:
	var area:=Vector2(size.x-342,size.y-10)
	image.size=Vector2(1672,941)*minf(area.x/1672,area.y/941)
	image.position=Vector2(4,5)+(area-image.size)/2
	panel.position=Vector2(size.x-332,6)
	panel.size=Vector2(326,size.y-12)
	for i in pins.size():
		pins[i].position=image.position+w.wilds.PINS[i]*image.size/Vector2(1672,941)-Vector2(23,23)

func note(line:String,gold:=false)->void:
	var label:=Label.new()
	label.text=line
	label.custom_minimum_size.x=270
	label.size.x=280
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size",21 if gold else 17)
	label.add_theme_color_override("font_color",Color("ffcd75") if gold else Color("f5edda"))
	list.add_child(label)

func choose(i:int)->void:
	current=i
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	for j in pins.size(): pins[j].modulate=Color("ffdd72") if i==j else Color.WHITE
	note(str(i+1)+" · "+w.wilds.NAMES[i],true)
	note(INFO[i])
	var a:Vector2i=w.wilds.sites[i]
	var known:bool=w.revealed[a.y*w.map_w+a.x]!=0
	if known: list.add_child(game._btn("Показать на местности",focus_site))
	else: note("Место не разведано")
	if i==0:
		var total:int=w.wilds.available(w)
		var sent:int=w.wilds.team.size()
		note("Ведьма  ·  %d / 400 HP"%ceili(w.wilds.hp) if w.wilds.hp>0 else "Ведьма повержена",true)
		if w.wilds.hp>0:
			note("Свободно %d   ·   В походе %d"%[total,sent])
			if total>0:
				count=clampi(count,1,total)
				var row:=HBoxContainer.new()
				list.add_child(row)
				row.add_child(game._btn("−",adjust.bind(-1),55))
				row.add_child(game._btn("Отправить %d"%count,send,158))
				row.add_child(game._btn("+",adjust.bind(1),55))
			if sent>0: list.add_child(game._btn("Отозвать отряд",recall))
	var pad:=Control.new()
	pad.size_flags_vertical=SIZE_EXPAND_FILL
	list.add_child(pad)
	list.add_child(game._btn("Мини-карта поселения",game._local_map))
	list.add_child(game._btn("Закрыть",game._close_panel))

func adjust(step:int)->void:
	count+=step
	choose(0)

func focus_site()->void:
	game.cam.position=w.center_of(w.wilds.sites[current])
	game._clamp_cam()
	game._close_panel()

func send()->void:
	var n:int=w.wilds.dispatch(w,count)
	game._close_panel()
	game._toast("Отправлено: %d из %d"%[n,count] if n>0 else "Нет доступной дороги")
	if n>0: game._atlas_save()

func recall()->void:
	w.wilds.recall(w)
	game._close_panel()
	game._atlas_save()
