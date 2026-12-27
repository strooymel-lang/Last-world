extends RefCounted

const Rig:=preload("res://scripts/resident_rig.gd")
static func run(root)->void:
	var actor:=Villager.new()
	var start:=actor._pace(54,0.05)
	var cruise:=actor._pace(54,0.25)
	var slow:=actor._pace(54,0.05,1)
	root.check("Плавный старт и торможение у цели",start>0 and start<cruise and cruise==54 and slow>0 and slow<cruise)
	for heading in [Vector2.RIGHT,Vector2.LEFT,Vector2.UP,Vector2.DOWN,Vector2(1,1).normalized()]:
		actor._stride(heading*2.0)
		var span:=actor.step_span
		var contact:=Rig.foot(0.0,heading,span,0)
		var stable:=true
		for i in 25:
			var phase:=i/48.0
			var ankle:Vector2=Rig.foot(phase,heading,span,0)+heading*phase*span
			stable=stable and ankle.distance_to(contact)<0.001
		root.check("Стопа держит землю "+str(heading),stable)
		var foot:=Rig.foot(0.75,heading,span,0)
		var run:=Rig.foot(0.75,heading,span,1)
		root.check("Подъём ноги и вынос при беге "+str(heading),run.y<foot.y and foot.y<0)
	var still:=actor.gait
	actor._stride(Vector2.ZERO)
	root.check("Остановка без шага на месте",still==actor.gait)
	var a:=Vector2(0,-8)
	var b:=Vector2(3,0)
	var knee:=Rig.joint(a,b,4.6,1)
	root.check("Сгиб колена сохраняет длину сегментов",is_equal_approx(knee.distance_to(a),4.6) and is_equal_approx(knee.distance_to(b),4.6))
	root.check("Сустав без деления на ноль",Rig.joint(a,a,4.6,1).is_finite())
	actor.prof="spearman"
	actor.swing=0.14
	actor.aim=Vector2.RIGHT
	var right:=Rig.attack_grip(actor)
	actor.aim=Vector2.LEFT
	root.check("Зеркальный хват при выпаде",right.x>5 and Rig.attack_grip(actor)==Vector2(-right.x,right.y))
