extends SceneTree
# Exercise the game's real rig in CI without a window or an Android device.
var calls:=0
var faces:=0
var seen:={}
var stage
func draw_set_transform(pos:Vector2,rot:float,scale:Vector2)->void:
	assert(pos.is_finite() and scale.is_finite() and is_finite(rot))
func draw_texture_rect_region(tex:Texture2D,dest:Rect2,src:Rect2,_color:Color=Color.WHITE)->void:
	assert(tex!=null and dest.size.x>0 and dest.size.y>0)
	assert(src.position.x>=0 and src.position.y>=0 and src.end.x<=tex.get_width() and src.end.y<=tex.get_height())
	if tex==stage.FACES: faces+=1
	calls+=1
func draw_circle(_p:Vector2,r:float,_col:Color)->void:
	assert(r>0)
func draw_rect(_d:Rect2,_col:Color)->void: pass
func draw_line(_p:Vector2,_q:Vector2,_col:Color,width:float)->void:
	assert(width>0)
func _init()->void:
	run.call_deferred()
func run()->void:
	stage=load("res://scripts/gate_stage.gd").new()
	var pickup:=Vector2.ZERO
	for frame in range(660):
		var t:=frame/30.0
		faces=0
		stage.paint(self,t,Vector2(1280,576))
		assert(faces==(1 if t<9.8 else (2 if t<20 else 0)))
		if frame==189: pickup=stage.hand
		if frame==225: assert(stage.hand.y<pickup.y-50)
		var id:int=stage.line(t)
		if id>=0: seen[id]=true
	assert(seen.size()==9 and calls>10000)
	print("PASS gate motion ",calls)
	quit()
