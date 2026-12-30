extends RefCounted

static func run(root) -> void:
	var picker := preload("res://scripts/mode_picker.gd").new()
	root.add_child(picker)
	root.check("Стандартный, бесконечный и закрытый онлайн",picker.cards[0].name=="Стандартный" and picker.cards[1].name=="Бесконечный" and picker.cards[2].disabled)
	root.check("Сюжет слева",picker.cards.size()==4 and picker.cards[3].name=="Сюжет" and not picker.cards[3].disabled)
	var story_choices:=[]
	picker.campaign_chosen.connect(func(title):story_choices.append(title))
	var choices := []
	picker.chosen.connect(func(mode,title): choices.append([mode,title]))
	picker.title.text = "  Зима "
	for i in 2:
		picker.cards[i].pressed.emit()
		picker.play.pressed.emit()
	root.check("Карточки передают название отдельно от режима",choices==[[false,"Зима"],[true,"Зима"]])
	picker.cards[3].pressed.emit()
	picker.play.pressed.emit()
	root.check("Отдельный запуск кампании",story_choices==["Зима"] and choices.size()==2)
	for dims in [Vector2(1280,576),Vector2(1024,576),Vector2(1440,810)]:
		picker.size=dims
		root.check("Границы карточек %s"%dims,picker.cards[3].position.x>=0 and picker.cards[3].get_rect().end.x<picker.cards[0].position.x and picker.cards[2].get_rect().end.x<=dims.x and picker.cards[1].get_rect().end.y<picker.title.position.y)
	picker.free()
	var camera := Camera2D.new()
	var cloud := preload("res://scripts/cloud_layer.gd").new()
	cloud.camera=camera
	root.add_child(camera)
	root.add_child(cloud)
	camera.zoom=Vector2.ONE*.55
	cloud._process(.1)
	root.check("Облака появляются постепенно",cloud.cover>0 and cloud.cover<1)
	cloud._process(.5)
	camera.zoom=Vector2.ONE*2
	cloud._process(.6)
	root.check("Вблизи облака исчезают",cloud.cover==0 and cloud.mouse_filter==Control.MOUSE_FILTER_IGNORE)
	cloud.free()
	camera.free()
	G._in_menu=false
	G._fade_out=0.0
	G._start_track(0)
	G._process(20.0)
	G._process(20.0)
	G._start_track(4)
	G._process(G.XFADE*0.5)
	root.check("Две темы звучат вместе во время перехода",G._mus_track==4 and is_equal_approx(G._mus_fade,.5) and G._music.volume_db>-20 and G._music_old.volume_db>-20 and G._music.stream==G._get_track(4) and G._music_old.stream==G._get_track(0))
	G._start_track(5)
	G._process(.1)
	root.check("Начатый переход не обрывается",G._mus_track==4)
	G._process(G.XFADE)
	G._process(.3)
	root.check("Следующая тема начинается тихо",G._mus_track==5 and G._mus_fade>0 and G._mus_fade<.5 and G._music.volume_db<G._music_old.volume_db)
	G.new_entry()
	G._pl_bags.clear()
	var seen:={}
	var repeated:=false
	var prev:=-1
	for i in G.PLAYLISTS.day.size():
		var t:int=G.playlist(null)
		repeated=repeated or seen.has(t) or t==prev
		seen[t]=true
		prev=t
		G._pl_time=1000.0
	root.check("Плейлист проходит все треки без повторов",not repeated and seen.size()==G.PLAYLISTS.day.size())
	var first:int=G.playlist(null)
	root.check("Трек держится до конца",G.playlist(null)==first)
	G.new_entry()
	root.check("При новом входе другой трек",G.playlist(null)!=first)
	G._start_track(0)
	var journal:=preload("res://scripts/journal.gd").new()
	root.add_child(journal)
	journal.open(false,{})
	for i in journal.people.size(): journal._flip(1)
	root.check("Полный круг профессий и спартанец",journal.current==0 and journal.people.size()==G.PROF_ORDER.size()+1)
	journal.open(true,{})
	root.check("В журнале есть цели до 100000",journal.GOALS.back()==100000 and journal.scroll.get_child(0).get_child_count()>=16)
	journal.free()
	var old:=G.feats
	var dirty:=G.feats_dirty
	G.feats={}
	for endless in [false,true]:
		var sample:=World.new()
		root.add_child(sample)
		sample.new_world(111,endless, true)
		sample.milestone.connect(G.record_feat)
		var wolf:=sample.spawn_animal("wolf",Vector2(500,500))
		sample.hit_animal(wolf,1,null)
		sample.hit_animal(wolf,500,null)
		sample.hit_animal(wolf,500,null)
		for obj in sample.objs:
			if obj!=null and obj.t=="tree":
				sample.deplete_obj(obj)
				break
		sample.free()
	root.check("Одна победа за волка и одно дерево в каждом режиме",G.feats=={"wolf":2,"total":2,"trees":2})
	G.feats=old
	G.feats_dirty=dirty
