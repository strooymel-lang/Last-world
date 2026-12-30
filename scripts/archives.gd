extends PanelContainer

const STANDARD := "Стандартный"
const ENDLESS := "Бесконечный"
var new_row:=HBoxContainer.new()
var edit_row:=HBoxContainer.new()
var edit_name:=LineEdit.new()
var edit_label:=Label.new()
var edit_slot:=-1
var original_name:=""
var save_name:Button

func is_story(data:Dictionary)->bool:
	var flag=data.get("story",false)
	return int(flag.get("chapter",0)) in range(1,11) if flag is Dictionary else flag==true

func mode_name(data:Dictionary)->String:
	if is_story(data): return "Сюжетный"
	return ENDLESS if data.get("endless",false) else STANDARD

var list := GridContainer.new()
# "" — все миры, "standard" — только выживание, "endless" — только бесконечные
var filter := ""
var header_label := Label.new()
const PREVIEW := preload("res://assets/realms.webp")
var message := Label.new()
signal request_new
var folder := LineEdit.new()
var login := LineEdit.new()
var secret := LineEdit.new()
var slot := OptionButton.new()
var request := HTTPRequest.new()
var busy := false
var selected := 0
var cache:={}
var sending := false
var confirm := ConfirmationDialog.new()

func button(c: Control, caption: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = caption
	b.custom_minimum_size.y = 44
	b.pressed.connect(cb)
	c.add_child(b)
	return b

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	offset_left=32
	offset_top=18
	offset_right=-32
	offset_bottom=-18
	var box := VBoxContainer.new()
	add_child(box)
	var header := HBoxContainer.new()
	box.add_child(header)
	var h := header_label
	h.text = "ХРОНИКИ   /   15 МИРОВ"
	h.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_theme_color_override("font_color",Color("ffdb93"))
	header.add_child(h)
	button(header,"Назад",func(): hide())
	var tabs := TabContainer.new()
	tabs.size_flags_vertical = SIZE_EXPAND_FILL
	box.add_child(tabs)
	var local := VBoxContainer.new()
	local.name="Мои миры"
	tabs.add_child(local)
	local.add_child(new_row)
	button(new_row,"Новый мир",request_new.emit)
	local.add_child(edit_row)
	edit_row.hide()
	edit_row.add_child(edit_label)
	edit_name.placeholder_text="Новое название мира"
	edit_name.max_length=28
	edit_name.size_flags_horizontal=SIZE_EXPAND_FILL
	edit_row.add_child(edit_name)
	save_name=button(edit_row,"Сохранить",apply_name)
	button(edit_row,"Отмена",cancel_name)
	edit_name.text_changed.connect(func(value): save_name.disabled=value.strip_edges().is_empty())
	edit_name.text_submitted.connect(func(_value): apply_name())
	var scroll := ScrollContainer.new()
	scroll.follow_focus=false
	visibility_changed.connect(func():
		if visible: scroll.scroll_vertical=0)
	scroll.size_flags_vertical=SIZE_EXPAND_FILL
	local.add_child(scroll)
	list.size_flags_horizontal=SIZE_EXPAND_FILL
	list.add_theme_constant_override("h_separation",12)
	list.add_theme_constant_override("v_separation",12)
	scroll.add_child(list)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.resized.connect(func(): list.columns=maxi(1,int(scroll.size.x/262.0)))
	var cloud := VBoxContainer.new()
	cloud.name="Облако · WebDAV"
	tabs.add_child(cloud)
	var hint := Label.new()
	hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	hint.text="Своя папка WebDAV по HTTPS. Копирование вручную. Загрузка с сервера создаёт новый местный мир. Пароль приложения не записывается на устройство."
	cloud.add_child(hint)
	folder.placeholder_text="https://…/папка"
	login.placeholder_text="Имя пользователя"
	secret.placeholder_text="Пароль приложения"
	secret.secret=true
	for field in [folder,login,secret]:
		field.custom_minimum_size.y=42
		cloud.add_child(field)
	cloud.add_child(slot)
	var buttons := HBoxContainer.new()
	cloud.add_child(buttons)
	button(buttons,"Сохранить в облако",func(): transfer(true))
	button(buttons,"Скачать в свободное место",func(): transfer(false))
	box.add_child(message)
	add_child(confirm)
	add_child(request)
	request.body_size_limit=4194304
	request.timeout=25
	request.max_redirects=0
	request.request_completed.connect(done)
	visibility_changed.connect(func():
		if visible: refresh()
		else:
			secret.clear()
			cancel_name())
	refresh()

func refresh() -> void:
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	slot.clear()
	for i in 15:
		var name_text := "Свободно"
		var exists := G.slot_exists(i)
		if exists and not cache.has(i):
			var saved:=G.read_slot(i)
			if saved.is_empty(): cache[i]={}
			else:
				var fort:Dictionary=saved.get("fort",{})
				cache[i]={"story":is_story(saved),"seed":saved.get("seed",0),"kills":fort.get("kills",0),"giants":fort.get("giants",0),"title":saved.get("title","Прежний мир"),"endless":saved.get("endless",false),"time":saved.time,"people":saved.v.size()}
		var d:Dictionary=cache.get(i,{}) if exists else {}
		if exists:
			name_text = str(d.get("title","Прежний мир" if i==0 else "Мир %d"%(i+1))) if not d.is_empty() else "Ошибка чтения"
		var prefix:="%02d  ·  "%(i+1)
		if not d.is_empty(): prefix+=mode_name(d)+"  ·  "
		slot.add_item(prefix+name_text)
		if not exists or not shown(d): continue
		list.add_child(card(i,d,name_text))
	slot.select(G.active_slot)
	new_row.get_child(0).text="Начать главу I" if filter=="story" else "Новый мир"
	header_label.text={"story":"СЮЖЕТ   /   ПЯТЬ ХРАНИТЕЛЕЙ","":"ХРОНИКИ   /   15 МИРОВ","standard":"ВЫЖИВАНИЕ   /   МИРЫ","endless":"БЕСКОНЕЧНЫЕ МИРЫ"}[filter]
	if list.get_child_count()==0:
		message.text={"story":"Морвен рассказывает легенду о пяти хранителях. У старых врат загорается первый огонь.","":"Пока нет миров. Выбери режим и нажми «Создать».","standard":"Пока нет миров выживания. Нажми «Новый мир».","endless":"Пока нет бесконечных миров. Нажми «Новый мир»."}[filter]
	elif filter=="story" or message.text.begins_with("Пока нет"): message.text=""

# Мир с нечитаемыми данными не имеет режима — показываем в обоих списках, чтобы не потерять.
func shown(d:Dictionary)->bool:
	if filter=="" or d.is_empty(): return true
	if filter=="story" or is_story(d): return filter=="story" and is_story(d)
	return bool(d.get("endless",false))==(filter=="endless")

func show_mode(value:String)->void:
	filter=value
	message.text=""
	if visible: refresh()
	else: show()

func card(i:int,d:Dictionary,name_text:String)->PanelContainer:
	var panel:=PanelContainer.new()
	panel.custom_minimum_size=Vector2(250,262)
	var v:=VBoxContainer.new()
	v.add_theme_constant_override("separation",3)
	panel.add_child(v)
	var icon:=TextureRect.new()
	var cut:=AtlasTexture.new()
	cut.atlas=PREVIEW
	cut.region=Rect2(556,315,424,260) if d.get("endless",false) else Rect2(99,315,424,260)
	icon.texture=cut
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	icon.custom_minimum_size=Vector2(0,92)
	v.add_child(icon)
	var title:=Label.new()
	title.clip_text=true
	title.text=name_text
	title.add_theme_color_override("font_color",Color("ffda93") if d.get("endless",false) else Color("a7dbcc"))
	v.add_child(title)
	var stats:=Label.new()
	stats.add_theme_font_size_override("font_size",14)
	stats.add_theme_color_override("font_color",Color("c6bfaf"))
	var stamp:=int(FileAccess.get_modified_time(G.slot_path(i)))+int(Time.get_time_zone_from_system().bias)*60
	var date:=Time.get_datetime_dict_from_unix_time(stamp)
	stats.text="%02d · %s\n%02d.%02d.%d" % [i+1,mode_name(d) if not d.is_empty() else "режим не определён",date.day,date.month,date.year]
	if not d.is_empty(): stats.text+="  ·  день %d  ·  жителей %d"%[1+int(float(d.time)/G.DAY_LEN),d.people]
	stats.clip_text=true
	v.add_child(stats)
	var enter:=button(v,"Войти",open_world.bind(i))
	enter.disabled=d.is_empty()
	panel.set_meta("enter",enter)
	var row:=HBoxContainer.new()
	v.add_child(row)
	var rename:=button(row,"Имя",begin_name.bind(i))
	rename.disabled=d.is_empty() or edit_slot>=0
	var remove:=button(row,"Удалить",erase_world.bind(i))
	remove.disabled=edit_slot>=0
	for b in [rename,remove]: b.size_flags_horizontal=SIZE_EXPAND_FILL
	return panel

func begin_name(i:int)->void:
	var saved:=G.read_slot(i)
	if saved.is_empty() or edit_slot>=0: return
	edit_slot=i
	message.text=""
	edit_label.text="%02d   %s   "%[i+1,mode_name(saved)]
	original_name=str(saved.get("title","Прежний мир"))
	edit_name.text=original_name
	save_name.disabled=edit_name.text.strip_edges().is_empty()
	new_row.hide()
	edit_row.show()
	refresh()
	edit_name.grab_focus()
	edit_name.select_all()

func cancel_name()->void:
	if edit_slot<0: return
	edit_slot=-1
	edit_name.release_focus()
	edit_name.clear()
	edit_row.hide()
	new_row.show()
	message.text=""
	if visible: refresh()

func apply_name()->void:
	var value:=edit_name.text.strip_edges()
	if edit_slot<0 or value.is_empty(): return
	var saved:=G.read_slot(edit_slot)
	if saved.is_empty():
		message.text="Не удалось прочитать мир."
		return
	saved["title"]=value
	if not G.write_slot(edit_slot,JSON.stringify(saved,"",true,true)):
		message.text="Не удалось сохранить название. Повтори попытку."
		return
	if G.active_slot==edit_slot: G.world_title=value
	cache.erase(edit_slot)
	cancel_name()
	message.text="Название изменено на устройстве."

func ask(caption: String, cb: Callable) -> void:
	for link in confirm.confirmed.get_connections():
		confirm.confirmed.disconnect(link.callable)
	confirm.dialog_text=caption
	confirm.confirmed.connect(cb,CONNECT_ONE_SHOT)
	confirm.popup_centered()

func erase_world(i: int) -> void:
	cache.erase(i)
	ask("Удалить местный мир №%d? Облачная копия сохранится."%(i+1),func():
		if G.erase_slot(i):
			refresh()
			message.text="Местный мир удалён"
		else: message.text="Не удалось удалить файл")

func start_new(endless_mode:bool, world_name:String, campaign:=false) -> void:
	var i := G.free_slot()
	if i<0:
		message.text="Все 15 мест заняты. Сначала освободи одно место."
		return
	G.active_slot=i
	G.world_title=world_name if not world_name.is_empty() else "Мир %d"%(i+1)
	G.next_story=campaign and not endless_mode
	G.endless=endless_mode
	G.want_continue=false
	if get_tree().change_scene_to_file("res://scenes/game.tscn")!=OK:
		message.text="Не удалось создать мир."

func open_world(i: int) -> void:
	if edit_slot>=0 and edit_name.text.strip_edges()!=original_name:
		ask("Войти без сохранения нового названия? Прогресс останется в сохранении.",enter_saved.bind(i))
		return
	enter_saved(i)

func enter_saved(i:int)->void:
	# Normal entry always follows the latest valid world, including backup recovery.
	G.manual_slot=-1
	if G.read_slot(i).is_empty():
		message.text="Не удалось прочитать мир №%d. Файл оставлен без изменений."%(i+1)
		return
	G.active_slot=i
	G.want_continue=true
	if get_tree().change_scene_to_file("res://scenes/game.tscn")!=OK:
		message.text="Не удалось открыть игру. Сохранение не изменено."

func transfer(upload: bool, approved := false) -> void:
	if busy: return
	var url := folder.text.strip_edges().trim_suffix("/")
	if not url.begins_with("https://") or "@" in url or "?" in url or login.text.is_empty() or secret.text.is_empty():
		message.text="Нужны адрес папки HTTPS, логин и пароль приложения."
		return
	var i := slot.selected
	if upload and G.read_slot(i).is_empty():
		message.text="В этом месте нет мира на телефоне."
		return
	if not upload and G.free_slot()<0:
		message.text="Нет свободного места на телефоне."
		return
	if upload and not approved:
		ask("Записать мир №%d в выбранную папку? Файл с этим номером будет заменён."%(i+1),transfer.bind(true,true))
		return
	selected=i
	sending=upload
	var headers := PackedStringArray(["Authorization: Basic "+Marshalls.utf8_to_base64(login.text+":"+secret.text),"Content-Type: application/json"])
	var data := JSON.stringify(G.read_slot(i),"",true,true) if upload else ""
	var err := request.request(url+"/lastworld-%02d.json"%(i+1),headers,HTTPClient.METHOD_PUT if upload else HTTPClient.METHOD_GET,data)
	busy=err==OK
	message.text="Копирование…" if busy else "Не удалось подключиться."

func done(result: int, code: int, _headers: PackedStringArray, data: PackedByteArray) -> void:
	busy=false
	if result!=HTTPRequest.RESULT_SUCCESS or code<200 or code>=300:
		message.text="Копирование не выполнено. Проверь папку и доступ (%d)."%code
		return
	if sending:
		message.text="Облачная копия №%d записана."%(selected+1)
		return
	var slot_id := G.free_slot()
	var raw := data.get_string_from_utf8()
	if slot_id<0 or not G.valid_world(JSON.parse_string(raw)) or not G.write_slot(slot_id,raw):
		message.text="Мир не загружен. Проверь файл и свободные места."
		return
	cache.erase(slot_id)
	refresh()
	message.text="Мир скачан в место №%d."%(slot_id+1)
