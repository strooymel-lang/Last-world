extends Control

signal back
signal campaign_chosen(title:String)
const STORY:=3
signal chosen(endless:bool, title:String)

const FONT := preload("res://assets/type/CormorantBold.ttf")
const NAMES := ["Стандартный","Бесконечный","Онлайн","Сюжет"]
const GOLD := Color("e3bc7f")
const REGIONS := [Rect2(99,235,424,518),Rect2(556,235,424,518),Rect2(1011,235,424,518)]
var art: Texture2D
var cards: Array[Button] = []
var title := LineEdit.new()
var cancel := Button.new()
var difficulty:=OptionButton.new()
var play:=Button.new()
var selected_mode:=0

func _select(i:int)->void:
	selected_mode=i
	for j in [0,1,STORY]:
		cards[j].modulate=Color.WHITE if j==i else Color(0.81,0.81,0.81)
		cards[j].queue_redraw()
	play.text="Начать сюжет" if i==STORY else "Играть"

func _play()->void:
	G.next_difficulty=difficulty.selected
	_choose(selected_mode)


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	art = load("res://assets/realms.webp")
	texture_filter = TEXTURE_FILTER_LINEAR
	for i in 4:
		var card := Button.new()
		card.name = NAMES[i]
		card.flat = true
		card.disabled = i == 2
		card.draw.connect(_paint_card.bind(card,i))
		if not card.disabled:
			card.pressed.connect(_select.bind(i))
			card.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		add_child(card)
		cards.append(card)
	move_child(cards[STORY],0)
	title.placeholder_text = "Название мира (необязательно)"
	title.max_length = 28
	title.alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.clear_button_enabled = true
	title.text_submitted.connect(func(_text): title.release_focus())
	add_child(title)
	cancel.text = "Назад"
	cancel.pressed.connect(back.emit)
	add_child(cancel)
	for level in G.DIFFICULTIES: difficulty.add_item(level)
	difficulty.add_theme_font_size_override("font_size",19)
	difficulty.item_selected.connect(func(_level): cards[0].queue_redraw())
	difficulty.select(1)
	play.text="Играть"
	add_child(difficulty)
	play.add_theme_stylebox_override("normal",G._btn_style(Color("245637"),Color("74c982")))
	play.pressed.connect(_play)
	add_child(play)
	_select(0)
	resized.connect(_layout)
	_layout()

func _choose(i:int) -> void:
	if i==STORY:
		campaign_chosen.emit(title.text.strip_edges())
	elif i in [0,1]:
		chosen.emit(i == 1, title.text.strip_edges())

func _layout() -> void:
	var scale_factor := minf((size.y-138)/518.0, size.x/1832.0)
	var extent := Vector2(424,518)*scale_factor
	for i in 4:
		cards[i].size = extent
		cards[i].position = (size-extent)*0.5 + Vector2((-1.5 if i==STORY else i-0.5)*extent.x*1.055,-4)
	title.size = Vector2(size.x-648,50)
	title.position = Vector2(195,size.y-64)
	difficulty.position=Vector2(size.x-442,size.y-64)
	difficulty.size=Vector2(214,50)
	play.position=Vector2(size.x-216,size.y-64)
	play.size=Vector2(200,50)
	cancel.size = Vector2(158,50)
	cancel.position = Vector2(26,size.y-64)
	queue_redraw()

func _paint_card(card:Button,i:int) -> void:
	var tone := Color.WHITE
	if card.disabled: tone = Color(0.79,0.79,0.82)
	elif card.button_pressed: tone = Color(0.78,0.78,0.78)
	elif card.is_hovered() or card.has_focus(): tone = Color(1.13,1.13,1.13)
	if i==STORY:
		card.draw_texture_rect(preload("res://assets/keeper.webp"),Rect2(Vector2.ZERO,card.size),false,tone)
	else:
		card.draw_texture_rect_region(art,Rect2(Vector2.ZERO,card.size),REGIONS[i],tone)
	if i==selected_mode:
		card.draw_rect(Rect2(Vector2.ZERO,card.size).grow(2),GOLD,false,3,true)
	# Cover the reference's baked-in headings with the actual mode names.
	var k := card.size.x/424.0
	var rim:Color = [GOLD,Color("dcafd8"),Color("a09994"),Color("ffcf83")][i]
	var fill:Color = [Color("432818"),Color("301b32"),Color("242327"),Color("351933")][i]
	var vertices := PackedVector2Array()
	for p in [Vector2(88,16),Vector2(336,16),Vector2(360,43),Vector2(336,70),Vector2(88,70),Vector2(64,43),Vector2(88,16)]:
		vertices.append(p*k)
	card.draw_colored_polygon(vertices,fill)
	card.draw_polyline(vertices,rim,2*k,true)
	card.draw_string(FONT,Vector2(0,52*k),NAMES[i].to_upper(),HORIZONTAL_ALIGNMENT_CENTER,card.size.x,int(28*k),rim)

	if i==STORY:
		card.draw_string(FONT,Vector2(0,480*k),"Пять хранителей",HORIZONTAL_ALIGNMENT_CENTER,card.size.x,int(34*k),rim)
	elif i<2:
		var goal: int=G.VICTORY_DAYS[difficulty.selected]
		var caption:="Выжить %d дней"%goal if i==0 else "Без ограничения дней"
		card.draw_rect(Rect2(36*k,425*k,352*k,72*k),Color("20150ffa"))
		card.draw_rect(Rect2(36*k,425*k,352*k,72*k),rim,false,2*k)
		card.draw_string(ThemeDB.fallback_font,Vector2(36,471)*k,caption,HORIZONTAL_ALIGNMENT_CENTER,352*k,maxi(12,int(27*k)),rim)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color(0.02,0.04,0.07,0.79))
	var mid := size.x/2
	draw_string(FONT,Vector2(0,44),"ВЫБОР РЕЖИМА",HORIZONTAL_ALIGNMENT_CENTER,size.x,36,GOLD)
	for side in [-1,1]:
		var point := Vector2(mid+side*184,32)
		draw_line(point,Vector2(mid+side*size.x*.46,32),Color(GOLD,.6),1.5)
		draw_colored_polygon(PackedVector2Array([point+Vector2(-5,0),point+Vector2(0,-8),point+Vector2(5,0),point+Vector2(0,8)]),GOLD)
	draw_line(Vector2(0,size.y-76),Vector2(size.x,size.y-76),Color(GOLD,.55),1.5)
