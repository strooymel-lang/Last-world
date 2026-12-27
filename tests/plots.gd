extends RefCounted
const Farm:=preload("res://scripts/farm_art.gd")
const Work:=preload("res://scripts/work_anim.gd")

class Field:
	var winter:=false
	var limits:Rect2
	var inside:=true
	var count:=0
	func season():return 3 if winter else 1
	func draw_texture_rect_region(_tex,dst,_src,_mod):
		count+=1
		inside=inside and limits.encloses(dst)

static func run(root):
	var w:=World.new()
	var field:=Field.new()
	var tex:=G.tex("b_clinic")
	for rot in 4:
		var sz:=w.rot_size("farm",rot)
		var plot:={"type":"farm","x":2,"y":3,"rot":rot,"sx":sz.x,"sy":sz.y,"stage":0,"grow":0,"hay":true}
		field.limits=Rect2(Vector2(2,3)*World.T,Vector2(sz)*World.T)
		field.inside=true
		field.count=0
		for stage in [0,1,2]:
			plot.stage=stage
			plot.grow=51.95
			for winter in [true,false]:
				field.winter=winter
				Farm.draw(field,plot,0,0)
		root.check("Поле и тюки внутри участка %d"%rot,field.inside and field.count>12)
		var base:=World.mill_base(plot)
		var hub:=base-Vector2(0,23)
		root.check("Мельница и лопасти внутри участка %d"%rot,field.limits.encloses(Rect2(base-Vector2(19,44),Vector2(38,44))) and field.limits.encloses(Rect2(hub-Vector2(29,29),Vector2(58,58))))
		var clinic:={"type":"clinic","sx":sz.x,"sy":sz.y}
		var dims:Vector2=w._building_art(clinic,1,tex,tex.get_width(),tex.get_height())[2]
		var feet:=field.limits.end+Vector2(-field.limits.size.x/2,-2)
		var rect:=Rect2(feet-Vector2(dims.x/2,dims.y),dims)
		root.check("Крыша лазарета не перекрывает соседей %d"%rot,field.limits.encloses(rect) and is_equal_approx(dims.aspect(),tex.get_size().aspect()))
	w.free()
	for kind in ["hammer","axe","pickaxe"]:
		root.check("Компактный инструмент "+kind,Work.tool_size(kind)<=16 and Work.tool_size(kind)>=12)
	var actor:=Villager.new()
	for dir in [Vector2.RIGHT,Vector2.UP,Vector2.DOWN,Vector2(-1,1).normalized()]:
		actor.gait=0
		for n in 6: actor._stride(dir)
		root.check("Одинаковая частота шагов "+str(dir),is_equal_approx(actor.gait,0.25))
