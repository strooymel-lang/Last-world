extends ColorRect

const MENU := preload("res://scenes/menu.tscn")
const SOUND := preload("res://assets/arkada.ogg")
const DURATION := 5.0
const FADE_START := 4.45
const GOLD := Color("efb767")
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
	var reveal := smoothstep(0.32, 1.25, elapsed)
	title.modulate.a = reveal * fade
	$Credit.modulate.a = smoothstep(0.20, 0.85, elapsed) * fade
	# Scale to preserve the complete name even when previewed in a narrow window.
	var fit := minf(1.0, (size.x - 68.0) / maxf(title.size.x, 1.0))
	title.pivot_offset = title.size * 0.5
	title.scale = Vector2.ONE * maxf(0.10, fit) * lerpf(0.92, 1.0, reveal)
	shine.set_shader_parameter("canvas_size", size)
	shine.set_shader_parameter("sweep", lerpf(-650.0, 650.0, smoothstep(0.75, 2.65, elapsed)))
	shine.set_shader_parameter("gleam", fade * smoothstep(0.65, 1.02, elapsed) * (1.0 - smoothstep(2.5, 2.95, elapsed)))
	atmosphere.set_shader_parameter("phase", elapsed)
	atmosphere.set_shader_parameter("intensity", fade * smoothstep(0.05, 1.15, elapsed))
	queue_redraw()

func _draw() -> void:
	var center := size * 0.5
	var fade := fade_amount()
	var form := smoothstep(0.48, 1.37, elapsed)
	var fit := clampf(size.x / 1100.0, 0.38, 1.0)
	var p := center - Vector2(0, 76)
	# Fine hand-engraved ornaments, extending out from the author label.
	for side in [-1, 1]:
		var start := p + Vector2(84 * side * fit, 0)
		var tip := start + Vector2(104 * side * form * fit, 0)
		draw_line(start, tip, Color(GOLD, 0.58 * fade * form), 1.2, true)
		draw_diamond(tip, 4.0 * form, 3.0 * form, Color(GOLD, fade * form))
		var inner := start + Vector2(13 * side * form, 0)
		draw_line(inner, inner + Vector2(30 * side * form, -5 * form), Color(GOLD, 0.30 * fade * form), 1.0, true)
	# A short decorative rule beneath the name rises out of the amber light.
	var line_center := center + Vector2(0, 111)
	var rule := smoothstep(0.95, 1.80, elapsed)
	for side in [-1, 1]:
		var a := line_center + Vector2(side * 15, 0)
		var b := line_center + Vector2(side * (15 + 163 * rule * fit), 0)
		draw_line(a, b, Color(GOLD, 0.55 * rule * fade), 1.0, true)
		draw_diamond(b, 2.5 * rule, 2.5 * rule, Color(GOLD, 0.63 * fade * rule))
	draw_diamond(line_center, 9.0 * rule, 4.0 * rule, Color("ffe6ac", 0.8 * fade * rule))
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
	# Small restrained, moving glint outside the glyphs at the end of the sweep.
	var star_phase := smoothstep(1.65, 1.98, elapsed) * (1.0 - smoothstep(2.04, 2.42, elapsed))
	var star := center + Vector2(290 * fit, -22)
	draw_line(star - Vector2(0, 9) * star_phase, star + Vector2(0, 9) * star_phase, Color("fff0c8", star_phase * fade), 1.2, true)
	draw_line(star - Vector2(6, 0) * star_phase, star + Vector2(6, 0) * star_phase, Color("fff0c8", star_phase * fade), 1.0, true)

func draw_diamond(p: Vector2, rx: float, ry: float, tint: Color) -> void:
	if rx <= 0.0 or ry <= 0.0 or tint.a <= 0.0:
		return
	draw_colored_polygon(PackedVector2Array([p - Vector2(rx, 0), p - Vector2(0, ry), p + Vector2(rx, 0), p + Vector2(0, ry)]), tint)

# Заставка не пропускается: переход в меню только по истечении DURATION.
func finish() -> void:
	if leaving: return
	leaving = true
	chime.stop()
	get_tree().change_scene_to_packed(MENU)
