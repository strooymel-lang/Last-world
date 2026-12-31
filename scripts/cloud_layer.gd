extends Control
# Облака только над открытой территорией. На «Низкой» они выключены полностью.

const MASK_SHADER := """
shader_type canvas_item;
uniform sampler2D mask : filter_linear, repeat_disable;
uniform vec2 centre;
uniform vec2 half_view;
uniform vec2 map_size;
uniform float zoom;
varying vec2 at;
void vertex() { at = VERTEX; VERTEX = (VERTEX - centre) * zoom + half_view; }
void fragment() {
	vec2 uv = at / map_size;
	float seen = 0.0;
	if (uv.x > 0.0 && uv.x < 1.0 && uv.y > 0.0 && uv.y < 1.0) {
		seen = clamp(texture(mask, uv).r * 255.0, 0.0, 1.0);
	}
	COLOR.a *= smoothstep(0.5, 1.0, seen);
}
"""

var camera: Camera2D
var world
var cover := 0.0
var wind := 0.0
var mask_age := 1.0
var mask_data := PackedByteArray()
var mask_tex: ImageTexture
var texture: Texture2D

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR
	# Вершины хранятся в мировых координатах до проекции в шейдере.
	# Отсечение по их исходным координатам прячет облака на дальнем краю.
	RenderingServer.canvas_item_set_custom_rect(get_canvas_item(),true,Rect2(0,0,1,1))

func _process(delta:float) -> void:
	if G.texture_slot() == 0:
		# «Низкая»: ни рисования, ни обновлений, ни текстуры в памяти
		cover = 0.0
		visible = false
		texture = null
		return
	visible = true
	var target := 1.0 - smoothstep(0.56, 1.02, camera.zoom.x)
	if target == 0.0 and cover == 0.0:
		return
	if texture == null: texture = load("res://assets/clouds.webp")
	cover = move_toward(cover, target, delta * 2.0)
	wind += delta
	if world != null:
		mask_age += delta
		if mask_tex == null or mask_age >= 0.25: _update_mask()
		_aim_mask()
	queue_redraw()

# Маска - тот же массив открытых клеток, что и у основной карты: открытие, загрузка и смена режима видны сразу.
func _update_mask() -> void:
	mask_age = 0.0
	var seen: PackedByteArray = world.revealed
	if seen.size() != world.map_w * world.map_h or (mask_tex != null and seen == mask_data): return
	mask_data = seen.duplicate()
	var img := Image.create_from_data(world.map_w, world.map_h, false, Image.FORMAT_L8, mask_data)
	if mask_tex == null or mask_tex.get_size()!=Vector2(world.map_w,world.map_h):
		mask_tex = ImageTexture.create_from_image(img)
		var shader := Shader.new()
		shader.code = MASK_SHADER
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("mask", mask_tex)
		mat.set_shader_parameter("map_size", Vector2(world.map_w, world.map_h) * World.T)
		material = mat
	else:
		mask_tex.update(img)

func _aim_mask() -> void:
	var mat := material as ShaderMaterial
	if mat == null: return
	mat.set_shader_parameter("centre", camera.get_screen_center_position())
	mat.set_shader_parameter("half_view", size * 0.5)
	mat.set_shader_parameter("zoom", camera.zoom.x)

func _draw() -> void:
	if cover <= 0.0 or texture == null: return
	# Траектории в координатах мира. Перенос между краями происходит за границей карты.
	var bounds:=Vector2(world.map_w,world.map_h)*World.T
	var view:=size/camera.zoom
	var visible_area:=Rect2(camera.get_screen_center_position()-view*0.5,view)
	for i in (18 if G.texture_slot()==1 else 28):
		var phase:=wind*0.15+i*2.4
		var span:=510.0+80*(i%4)
		var extent:=Vector2(span,span*0.5)*(1.0+0.035*sin(phase))
		var x:=fposmod((i*0.38197+0.17)*(bounds.x+900)+wind*(7+i%5),bounds.x+900)-450
		var y:=fposmod(i*0.277+0.23,1.0)*bounds.y+25*sin(phase*0.39)
		var rect:=Rect2(Vector2(x,y)-extent*0.5,extent)
		if not visible_area.intersects(rect): continue
		draw_texture_rect_region(texture,rect,Rect2(0,192*(i%2),384,192),Color(1,1,1,cover*(0.16+0.04*cos(phase))))
