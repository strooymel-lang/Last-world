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
void vertex() { at = VERTEX; }
void fragment() {
	vec2 uv = (centre + (at - half_view) / zoom) / map_size;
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
var last_zoom:=0.0
var refresh:=0.0
var mask_age := 1.0
var mask_data := PackedByteArray()
var mask_tex: ImageTexture
var texture: Texture2D

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR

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
	refresh+=delta
	if world != null:
		mask_age += delta
		if mask_tex == null or mask_age >= 0.25: _update_mask()
		_aim_mask()
	if refresh>=0.05 or cover==0 or camera.zoom.x!=last_zoom:
		last_zoom=camera.zoom.x
		refresh=0
		queue_redraw()

# Маска - тот же массив открытых клеток, что и у основной карты: открытие, загрузка и смена режима видны сразу.
func _update_mask() -> void:
	mask_age = 0.0
	var seen: PackedByteArray = world.revealed
	if seen.size() != World.W * World.H or (mask_tex != null and seen == mask_data): return
	mask_data = seen.duplicate()
	var img := Image.create_from_data(World.W, World.H, false, Image.FORMAT_L8, mask_data)
	if mask_tex == null:
		mask_tex = ImageTexture.create_from_image(img)
		var shader := Shader.new()
		shader.code = MASK_SHADER
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("mask", mask_tex)
		mat.set_shader_parameter("map_size", Vector2(World.W, World.H) * World.T)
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
	var focus := camera.get_screen_center_position()
	var scale_factor:=pow(camera.zoom.x,0.35)
	for i in (6 if G.texture_slot()==1 else 9):
		var depth := 0.32 + 0.12 * (i % 4)
		var span := size.x * (0.22 + 0.19 * depth)
		var extent := Vector2(span, span * 0.5)*scale_factor
		var period := size + Vector2(span,span*0.5)*1.1
		var pos := Vector2(0.38197*i+0.17, 0.277*i+0.23)*period - focus*depth
		pos += Vector2(14, 2)*wind*depth
		pos = pos.posmodv(period) - (period-size+extent)*0.5
		var dist := ((pos+extent*0.5)/size - Vector2(0.5,0.5)).length()
		var alpha := cover * (0.07 + 0.23*smoothstep(0.14,0.48,dist))
		draw_texture_rect_region(texture,Rect2(pos,extent),Rect2(0,192*(i%2),384,192),Color(1,1,1,alpha))
