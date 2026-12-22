extends PanelContainer

var list := VBoxContainer.new()
var message := Label.new()
var title := LineEdit.new()
var mode := OptionButton.new()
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
	var h := Label.new()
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
	var row := HBoxContainer.new()
	local.add_child(row)
	title.placeholder_text="Название нового мира"
	title.max_length=28
	title.size_flags_horizontal=SIZE_EXPAND_FILL
	row.add_child(title)
	mode.add_item("Обычный")
	mode.add_item("Бесконечный")
	row.add_child(mode)
	button(row,"Создать",create_world)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical=SIZE_EXPAND_FILL
	local.add_child(scroll)
	list.size_flags_horizontal=SIZE_EXPAND_FILL
	scroll.add_child(list)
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
		else: secret.clear())
	refresh()

func refresh() -> void:
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	slot.clear()
	for i in 15:
		var name_text := "Свободно"
		var exists := FileAccess.file_exists(G.slot_path(i))
		if exists and not cache.has(i):
			var saved:=G.read_slot(i)
			if saved.is_empty(): cache[i]={}
			else: cache[i]={"title":saved.get("title","Прежний мир"),"endless":saved.get("endless",false),"time":saved.time,"people":saved.v.size()}
		var d:Dictionary=cache.get(i,{}) if exists else {}
		if exists:
			name_text = str(d.get("title","Прежний мир" if i==0 else "Мир %d"%(i+1))) if not d.is_empty() else "Ошибка чтения"
		slot.add_item("%02d  ·  "%(i+1)+name_text)
		if not exists: continue
		var row := HBoxContainer.new()
		list.add_child(row)
		var info := Label.new()
		info.clip_text=true
		info.size_flags_horizontal=SIZE_EXPAND_FILL
		info.text="%02d    %s    ·    %s    ·    День %d    ·    Жителей %d"%[i+1,name_text,"Бесконечный" if d.get("endless",false) else "Обычный",1+int(float(d.get("time",0))/G.DAY_LEN),d.get("people",0)]
		row.add_child(info)
		button(row,"Войти",open_world.bind(i)).disabled=d.is_empty()
		button(row,"Удалить",erase_world.bind(i))
	slot.select(G.active_slot)
	if list.get_child_count()==0: message.text="Пока нет миров. Выбери режим и нажми «Создать»."

func ask(caption: String, cb: Callable) -> void:
	for link in confirm.confirmed.get_connections():
		confirm.confirmed.disconnect(link.callable)
	confirm.dialog_text=caption
	confirm.confirmed.connect(cb,CONNECT_ONE_SHOT)
	confirm.popup_centered()

func erase_world(i: int) -> void:
	cache.erase(i)
	ask("Удалить местный мир №%d? Облачная копия сохранится."%(i+1),func():
		if DirAccess.remove_absolute(ProjectSettings.globalize_path(G.slot_path(i)))==OK:
			refresh()
			message.text="Местный мир удалён"
		else: message.text="Не удалось удалить файл")

func create_world() -> void:
	var i := G.free_slot()
	if i<0:
		message.text="Все 15 мест заняты. Сначала освободи одно место."
		return
	G.active_slot=i
	G.world_title=title.text.strip_edges() if not title.text.strip_edges().is_empty() else "Мир %d"%(i+1)
	G.endless=mode.selected==1
	G.want_continue=false
	get_tree().change_scene_to_file("res://scenes/game.tscn")

func open_world(i: int) -> void:
	if G.read_slot(i).is_empty(): return
	G.active_slot=i
	G.want_continue=true
	get_tree().change_scene_to_file("res://scenes/game.tscn")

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
	var data := FileAccess.get_file_as_string(G.slot_path(i)) if upload else ""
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
