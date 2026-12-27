extends VBoxContainer

var value_label:=Label.new()
var damage_label:=Label.new()
var bar:=ProgressBar.new()
var fill:=StyleBoxFlat.new()

func _init()->void:
	var line:=HBoxContainer.new()
	line.add_child(value_label)
	line.add_child(damage_label)
	value_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	value_label.add_theme_font_size_override("font_size",19)
	damage_label.add_theme_font_size_override("font_size",16)
	add_child(line)
	bar.show_percentage=false
	bar.step=0.0
	bar.custom_minimum_size.y=11
	var base:=StyleBoxFlat.new()
	base.set_corner_radius_all(4)
	base.bg_color=Color("44272d")
	fill.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("background",base)
	bar.add_theme_stylebox_override("fill",fill)
	add_child(bar)

func refresh(unit,now:float)->void:
	var cap:float=unit.hp_limit() if unit is Villager else unit.maxhp
	var hp:float=clampf(unit.hp,0,cap)
	var lost:float=unit.loss.total(now)
	value_label.text="%d / %d HP"%[ceili(hp),ceili(cap)]
	damage_label.text=("Потеря за 3 с   "+unit.loss.format_loss(lost)+" HP") if lost>0 else "Без потерь за 3 с"
	damage_label.add_theme_color_override("font_color",Color("ff897b") if lost>0 else Color("b5c8bd"))
	bar.max_value=cap
	bar.value=hp
	fill.bg_color=Color("e45545") if hp<=cap*0.25 else (Color("f1b749") if hp<=cap*0.5 else Color("54c886"))
