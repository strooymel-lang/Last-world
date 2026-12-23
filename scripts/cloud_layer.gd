extends Control

var camera: Camera2D
var cover := 0.0
var wind := 0.0
var refresh:=0.0
var texture: Texture2D

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR
	texture = load("res://assets/clouds.webp")

func _process(delta:float) -> void:
	var target := 1.0 - smoothstep(0.56, 1.02, camera.zoom.x)
	if target == 0.0 and cover == 0.0:
		return
	cover = move_toward(cover, target, delta * 2.0)
	wind += delta
	refresh+=delta
	if refresh>=0.05 or cover==0:
		refresh=0
		queue_redraw()

func _draw() -> void:
	if cover <= 0.0: return
	var focus := camera.get_screen_center_position() * camera.zoom.x
	for i in (6 if G.settings.detail==0 else 9):
		var depth := 0.32 + 0.12 * (i % 4)
		var span := size.x * (0.22 + 0.19 * depth)
		var extent := Vector2(span, span * 0.5)
		var period := size + extent
		var pos := Vector2(0.38197*i+0.17, 0.277*i+0.23)*period - focus*depth
		pos += Vector2(14, 2)*wind*depth
		pos = pos.posmodv(period) - extent
		var dist := ((pos+extent*0.5)/size - Vector2(0.5,0.5)).length()
		var alpha := cover * (0.07 + 0.23*smoothstep(0.14,0.48,dist))
		draw_texture_rect_region(texture,Rect2(pos,extent),Rect2(0,192*(i%2),384,192),Color(1,1,1,alpha))
