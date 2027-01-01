extends RefCounted

static func run(root)->void:
	var old:=G.settings.duplicate()
	for tier in [0,1,3]:
		G.settings.detail=tier
		G.settings.quality=tier
		root.check("Иллюстрации только на низкой · "+str(tier), G.still_art()==(tier==0))
	G.settings=old
	var film=preload("res://scripts/menu_film.gd")
	var skins=preload("res://scripts/skins.gd")
	var previous:int=G.settings.detail
	G.settings.detail=3
	for i in 8:
		root.check("Улов · кадр "+str(i),film.catch_frame((i+0.12)/11.0)==skins.src("fish",i).grow(-0.5))
	G.settings.detail=previous
	var wild=preload("res://scripts/wilds.gd").new()
	wild.cols=4
	wild.rows=4
	wild.colors[5]=Color("efad56")
	root.check("Плавное затухание границы",is_equal_approx(wild.tint_at(2,2).a,0.21) and wild.tint_at(3,3).a==0.0)
	root.check("Заброшенные постройки",wild.old_art.TYPES.has(11) and wild.old_art.TYPES.has(15) and wild.old_art.TYPES.has(13))
