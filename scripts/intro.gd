extends ColorRect

const MENU := preload("res://scenes/menu.tscn")
const SOUND := preload("res://assets/arkada.ogg")
const DURATION := 5.0
const FADE_START := 4.45
const GOLD := Color("f2bc66")
var leaving := false
var elapsed := 0.0
var shine := ShaderMaterial.new()
var chime := AudioStreamPlayer.new()
@onready var author: RichTextLabel = $Author

func _ready() -> void:
	author.modulate.a = 0.0
	$Credit.modulate.a = 0.0
	author.pivot_offset = author.size * 0.5
	shine.shader = preload("res://scripts/author.gdshader")
	author.material = shine
	chime.stream = SOUND
	add_child(chime)
	if G.settings.sfx > 0:
		chime.volume_db = linear_to_db(0.62 * float(G.settings.sfx))
		chime.play()

func _process(dt: float) -> void:
	elapsed += dt
	if elapsed >= DURATION:
		finish()
		return
	var reveal := smoothstep(0.42, 1.15, elapsed)
	author.modulate.a = reveal * (1.0 - smoothstep(FADE_START, DURATION, elapsed))
	$Credit.modulate.a = author.modulate.a
	author.scale = Vector2.ONE * lerpf(0.93, 1.0, reveal)
	shine.set_shader_parameter("width", size.x)
	shine.set_shader_parameter("sweep", lerpf(-235.0, 235.0, smoothstep(0.58, 1.74, elapsed)))
	queue_redraw()

func _draw() -> void:
	var p := size * 0.5 - Vector2(0, 65)
	var fade := 1.0 - smoothstep(FADE_START, DURATION, elapsed)
	var pulse := exp(-maxf(0.0, elapsed - 0.54) * 5.0) * smoothstep(0.40, 0.54, elapsed)
	var form := smoothstep(0.04, 0.54, elapsed)
	var open := smoothstep(0.54, 1.07, elapsed)
	for i in range(1, 13):
		draw_circle(p, i * 7.5, Color(GOLD, (0.008 * form + 0.023 * pulse) * fade * (1.0 - i / 13.0)))
	for side in [-1, 1]:
		var top := p - Vector2(0, 32)
		var corner := p + Vector2(23 * side, 0)
		var bottom := p + Vector2(0, 32)
		var tip := top.lerp(corner, minf(1.0, form * 2.0))
		draw_line(top, tip, Color(GOLD, fade * form), 2.0, true)
		if form > 0.5:
			tip = corner.lerp(bottom, form * 2.0 - 1.0)
			draw_line(corner, tip, Color(GOLD, fade), 2.0, true)
		draw_circle(tip, 2.0, Color("fff6d5", fade * form))
		if open > 0:
			var start := p + Vector2(34 * side, 0)
			var end := start + Vector2(89 * side * open, 0)
			draw_line(start, end, Color(GOLD, 0.54 * open * fade), 1.1, true)
			draw_circle(end, 1.8, Color(GOLD, fade * open))
	if elapsed < 0.54: return
	var burst := elapsed - 0.54
	for i in 22:
		var ray := Vector2.from_angle(i * 2.4)
		var dist := (1.0 - exp(-burst * 3)) * (34 + (i * 53) % 103)
		var spark := p + ray * dist * Vector2(1.3, 0.65) - Vector2(0, burst * 16)
		draw_line(spark, spark + ray * (1 + pulse * 10), Color(GOLD, fade * exp(-burst * 2.5)), 1.6, true)
	var points := PackedVector2Array()
	for i in 8:
		var length_px := 4.0 if i%2 else (19.0 if i%4 else 12.0)
		points.append(p + Vector2.from_angle(i * PI / 4) * length_px * (1.0 + pulse * 0.48))
	draw_colored_polygon(points, Color(GOLD.lerp(Color.WHITE, pulse), fade))
	draw_line(p - Vector2(150,0)*pulse, p + Vector2(150,0)*pulse, Color("ffefc9", pulse * fade), 1.8, true)

func _input(event: InputEvent) -> void:
	if (event is InputEventScreenTouch or event is InputEventMouseButton or event is InputEventKey) and event.is_pressed():
		get_viewport().set_input_as_handled()
		finish()

func finish() -> void:
	if leaving: return
	leaving = true
	chime.stop()
	get_tree().change_scene_to_packed(MENU)
