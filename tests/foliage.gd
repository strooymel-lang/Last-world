extends RefCounted

static func run(root)->void:
	var saved:=G.settings.duplicate()
	var w:=World.new()
	root.add_child(w)
	w.new_world(341,false)
	root.check("Новая игра без листвы",w.leaf_litter==0.0)
	w.time_s=G.DAY_LEN*6.5
	w._update_litter(G.DAY_LEN)
	var autumn:float=w.leaf_litter
	root.check("Осенью листва накапливается",autumn>0.3 and autumn<0.5)
	w.time_s=G.DAY_LEN*9.5
	w._update_litter(G.DAY_LEN)
	root.check("Зимой листва сохраняется под снегом",w.leaf_litter==autumn)
	var d=JSON.parse_string(JSON.stringify(w.to_dict()))
	var other:=World.new()
	root.add_child(other)
	root.check("Листва в сохранении",other.load_dict(d) and absf(other.leaf_litter-autumn)<0.001)
	d.erase("leaf_litter")
	root.check("Старое зимнее сохранение",other.load_dict(d) and other.leaf_litter==1.0)
	w.time_s=G.DAY_LEN*0.5
	w._update_litter(G.DAY_LEN)
	root.check("Весной листва перегнивает",w.leaf_litter<autumn)
	other.free()
	root.check("Пятна: без снега пусто, полный покров ровный",World.cover_alpha(0,0)==0.0 and World.cover_alpha(1,1)==1.0 and World.cover_alpha(0.5,0)>World.cover_alpha(0.5,1))
	root.check("Край проталины: без тепла снег, у огня сухо",World.melt_mix(0,1)==0.0 and World.melt_mix(1,0)==1.0 and World.melt_mix(0.5,1)>World.melt_mix(0.5,0))
	var limits:Array=[]
	for q in [0,1,3]:
		G.settings.quality=q
		limits.append(Foliage.budget())
	root.check("Бюджет листьев по графике",limits==[24,64,128])
	G.settings=saved
	w.free()
