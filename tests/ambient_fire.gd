extends RefCounted

static func run(root)->void:
	var w:=World.new()
	root.add_child(w)
	w.new_world(341,false)
	var cam:=Camera2D.new()
	w.add_child(cam)
	w.camera=cam
	var a:=Ambient.new()
	a.world=w
	root.add_child(a)
	a.set_process(false)
	var saved:Dictionary=w.buildings
	var cell:Vector2i=w.cell_of(w.camera.get_screen_center_position())
	var fire:={"type":"campfire","done":true,"x":cell.x,"y":cell.y}
	w.buildings={}
	root.check("Нет костров: тишина",a._fire_near()==0.0)
	fire.done=false
	w.buildings={1:fire}
	root.check("Недостроенный костёр молчит",a._fire_near()==0.0)
	fire.done=true
	a._process(0.01)
	root.check("Костёр рядом слышен",a.fire_k>0.9)
	fire.fuel=0
	root.check("Потухший костёр молчит",a._fire_near()==0.0)
	w.buildings={}
	a._process(0.1)
	root.check("Звук костра кэшируется",a.fire_k>0.9)
	a._process(0.15)
	root.check("Удалённый костёр замолкает",a.fire_k==0.0)
	w.buildings=saved
	a.free()
	w.free()
