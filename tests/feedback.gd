extends Node
var failures:=0
func check(ok,label):
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1

func _ready():
	G.want_continue=false
	G.settings.sfx=0
	G.endless=true
	var scene=load("res://scenes/game.tscn").instantiate()
	add_child(scene)
	scene.root.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	scene.root.size=Vector2(1280,576)
	var w=scene.world
	w.frozen=true
	var f=w.stronghold
	for i in 5: await get_tree().process_frame
	check(not f.paved(w.spawn_cell),"unpaved fire")
	for i in 30: f.economy(1.0)
	check(f.total("gate")==4 and f.total("wall")==116,"real fence")
	check(not f.paved(w.spawn_cell+Vector2i(7,7)),"fence does not rush roads")
	f.data.gems=2
	f.data.wins=4
	scene.chronicle()
	for i in 5: await get_tree().process_frame
	var offers=scene.holder.find_children("*","Button",true,false).filter(func(b):return b.text=="Купить")
	check(scene.holder.find_children("*","Button",true,false).any(func(item):return item.disabled and "Купить" in item.text and "Не хватает" in item.text),"disabled price")
	check(offers.size()==3,"three affordable upgrades")
	check(scene.holder.find_children("*","RichTextLabel",true,false).any(func(l):return "4 / 5" in l.text),"medal progress")
	if offers.size(): offers[0].pressed.emit()
	check(f.data.gems==0 and f.data.get("health")==1,"paid once")
	f.data.wins=5
	f.medals()
	f.medals()
	check(f.data.gems==1,"medal once")
	scene._close_panel()
	var b=w.buildings[f.data.gate]
	b.wounds=60
	w.selected={"kind":"building","ref":b}
	scene._show_card()
	var fix=scene.card_box.find_children("*","Button",true,false).filter(func(item):return item.text.begins_with("Восстановить"))
	if fix.size(): fix[0].pressed.emit()
	check(b.get("fix",false),"gate repair")
	var v=w.villagers[0]
	v.tools={"axe":true,"pickaxe":1}
	v.use_tool("axe")
	v.use_tool("pickaxe")
	check(v.remaining("axe")==99 and not v.tools.has("pickaxe"),"wear and break")
	w.selected={"kind":"villager","ref":v}
	scene._show_card()
	# Needs are measured over a full second after the first sample.
	for tick in 12: w._sim(0.1)
	for i in 5: await get_tree().process_frame
	print(scene.card.get_global_rect()," ",scene.card_box.get_child(1).text)
	check(scene.card_health.value_label.text.contains("HP"),"visible numeric health")
	w.hurt_villager(v,8,"удар")
	scene.ui_t=0
	scene._process(0.01)
	check("−" in scene.card_health.damage_label.text,"visible health loss")
	check(v.rates.x<0 and "99/100" in scene._person(v) and scene.card.size.y>90,"live needs and card")
	check(scene.card.position.y>=70 and scene.card.get_global_rect().end.y<=510,"visible card")
	var other=World.new()
	add_child(other)
	check(other.load_dict(JSON.parse_string(JSON.stringify(w.to_dict()))) and other.villagers[0].remaining("axe")==99 and other.stronghold.data.palisade==120 and other.buildings[b.id].fix,"save roundtrip")
	other.free()
	check("Энергия" in scene._beast(w.animals[0]),"animal")
	f.launch()
	for a in w.animals:
		if a.enemy!="":
			check("Осада" in scene._beast(a),"enemy")
			break
	for profile in G.ART_LEVELS:
		G.choose_profile(profile)
		var art=w._building_art({"type":"depot","sx":3,"sy":2},1,null,0,0)
		check(art[0].get_width()==[60,144,306][G.texture_slot()],"depot %s"%profile)
	w.chat_unread=99
	w.hint_unread=99
	w.raid_wave=1234
	for i in 8:
		scene._update_hud()
		await get_tree().process_frame
	for label in [scene.lbl_time,scene.lbl_pop]:
		check(label.get_theme_font("font").get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,label.get_theme_font_size("font_size")).x<=label.size.x,label.text)
	scene.world.won=false
	G.want_continue=false
	scene.over=true
	scene._defeat()
	for i in 8: await get_tree().process_frame
	var art=scene.holder.get_child(1)
	check(art.size.y>=500 and art.size.y<=576 and art.position.x>=0,"defeat artwork")
	scene.free()
	G.silence()
	await get_tree().create_timer(0.2).timeout
	print("failures ",failures)
	get_tree().quit(int(failures>0))
