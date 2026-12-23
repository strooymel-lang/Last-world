extends ColorRect

const MENU := preload("res://scenes/menu.tscn")
const SOUND := preload("res://assets/arkada.ogg")
const DURATION := 5.0
const FADE_START := 4.45
const GOLD := Color("efb767")
const POINTS := preload("res://scripts/author_points.gd")
var masks: Array[ShaderMaterial] = []
var leaving := false
var elapsed := 0.0
var shine := ShaderMaterial.new()
var atmosphere := ShaderMaterial.new()
var chime := AudioStreamPlayer.new()
@onready var title: Control = $Title
@onready var author: Label = $Title/Author

func _ready() -> void:
	title.modulate.a = 0.0
	$Credit.modulate.a = 0.0
	title.pivot_offset = title.size * 0.5
	shine.shader = preload("res://scripts/author.gdshader")
	author.material = shine
	masks.append(shine)
	for layer in [$Title/Depth, $Title/Shadow]:
		var mask := ShaderMaterial.new()
		mask.shader = shine.shader
		mask.set_shader_parameter("metallic", false)
		layer.material = mask
		masks.append(mask)
	atmosphere.shader = preload("res://scripts/intro_backdrop.gdshader")
	$Backdrop.material = atmosphere
	chime.stream = SOUND
	add_child(chime)
	if G.settings.sfx > 0:
		chime.volume_db = linear_to_db(0.62 * float(G.settings.sfx))
		chime.play()

func fade_amount() -> float:
	return 1.0 - smoothstep(FADE_START, DURATION, elapsed)

func _process(dt: float) -> void:
	elapsed += dt
	if elapsed >= DURATION:
		finish()
		return
	var fade := fade_amount()
	var reveal := smoothstep(0.32, 1.02, elapsed)
	title.modulate.a = reveal * fade
	$Credit.modulate.a = smoothstep(0.20, 0.85, elapsed) * fade
	# Scale to preserve the complete name even when previewed in a narrow window.
	var fit := minf(1.0, (size.x - 68.0) / maxf(title.size.x, 1.0))
	title.pivot_offset = title.size * 0.5
	title.scale = Vector2.ONE * maxf(0.10, fit)
	for mask in masks:
		mask.set_shader_parameter("canvas_size", size)
		mask.set_shader_parameter("fit", title.scale.x)
		mask.set_shader_parameter("age", elapsed)
	shine.set_shader_parameter("sweep", lerpf(-650.0, 650.0, smoothstep(2.36, 3.96, elapsed)))
	shine.set_shader_parameter("gleam", fade * smoothstep(0.65, 1.02, elapsed) * (1.0 - smoothstep(3.7, 4.05, elapsed)))
	atmosphere.set_shader_parameter("phase", elapsed)
	atmosphere.set_shader_parameter("intensity", fade * smoothstep(0.05, 1.15, elapsed))
	queue_redraw()

func _draw() -> void:
	var center := size * 0.5
	var fade := fade_amount()
	draw_assembly(center + Vector2(0, 24), title.scale.x)
	# Deterministic, slow-moving embers (no flashing/random spawn each frame).
	var show := smoothstep(0.25, 1.4, elapsed) * fade
	for i in 34:
		var x := float((i * 187 + 33) % 1031) / 1031.0
		var y := float((i * 113 + 71) % 613) / 613.0
		var age := fposmod(y + elapsed * (0.032 + float(i % 5) * 0.008), 1.0)
		var spark := Vector2(x * size.x + sin(elapsed * 0.9 + i) * 21.0, size.y * (1.05 - age * 0.68))
		var pulse := sin(age * PI) * (0.65 + 0.35 * sin(elapsed * 2 + i))
		var opacity := show * pulse * (0.20 + float(i % 4) * 0.09)
		draw_circle(spark, 3.0 + float(i % 3), Color(GOLD, opacity * 0.095))
		draw_circle(spark, 0.75 + float(i % 3) * 0.35, Color("ffdfaa", opacity))

# Diamonds reach the actual strokes just before the solid letters appear.
func draw_assembly(origin: Vector2, fit: float) -> void:
	if elapsed > 2.9: return
	for i in POINTS.TARGETS.size():
		var dest: Vector2 = POINTS.TARGETS[i]
		var seed_value := float((i * 137 + 23) % 401) / 401.0
		var landing := 0.98 + (dest.x + 319.0) * 0.00205 + seed_value * 0.21
		var duration := 0.82 + float((i * 41) % 107) * 0.006
		var t := clampf((elapsed - landing + duration) / duration, 0.0, 1.0)
		var alpha := smoothstep(0.0, 0.32, elapsed) * smoothstep(0.0, 0.25, t) * (1.0 - smoothstep(landing + 0.06, landing + 0.40, elapsed))
		if alpha < 0.008: continue
		var inv := 1.0 - t
		var angle := i * 2.39996 + inv * 0.95
		var drift := Vector2.from_angle(angle) * (125.0 + seed_value * 224.0) * inv * inv
		drift.y += 105.0 * inv * inv
		var point := origin + (dest + drift) * fit
		var flare := smoothstep(0.75, 1.0, t)
		var radius := (1.55 + 2.0 * seed_value + 0.65 * flare) * fit
		var tint := Color("e79730").lerp(Color("fff0b8"), seed_value * 0.61 + flare * 0.35)
		draw_circle(point, radius * 2.1, Color(GOLD, 0.075 * alpha))
		draw_diamond(point, radius * 0.82, radius * 1.18, Color(tint, alpha))

func draw_diamond(p: Vector2, rx: float, ry: float, tint: Color) -> void:
	if rx < 0.5 or ry < 0.5 or tint.a <= 0.0:
		return
	draw_colored_polygon(PackedVector2Array([p - Vector2(rx, 0), p - Vector2(0, ry), p + Vector2(rx, 0), p + Vector2(0, ry)]), tint)

# Заставка не пропускается: переход в меню только по истечении DURATION.
func finish() -> void:
	if leaving: return
	leaving = true
	chime.stop()
	get_tree().change_scene_to_packed(MENU)
