extends ColorRect

const MENU := preload("res://scenes/menu.tscn")
const SOUND := preload("res://assets/arkada.ogg")
const DURATION := 5.0
const FADE_START := 4.45
const GOLD := Color("efb767")
var leaving := false
var elapsed := 0.0
var shine := ShaderMaterial.new()

var chime := AudioStreamPlayer.new()
@onready var title: Control = $Title
@onready var author: Label = $Title/Author

func _ready() -> void:
	title.modulate.a = 0.0
	$Credit.modulate.a = 0.0
	title.pivot_offset = title.size * 0.5
	shine.shader = preload("res://scripts/author.gdshader")
	author.material = shine
	chime.stream = SOUND
	add_child(chime)
	if G.settings.sfx > 0:
		chime.volume_db = linear_to_db(0.99 * float(G.settings.sfx))
		chime.play()

func fade_amount() -> float:
	return 1.0 - smoothstep(FADE_START, DURATION, elapsed)

func _process(dt: float) -> void:
	elapsed += dt
	if elapsed >= DURATION:
		finish()
		return
	var fade := fade_amount()
	var reveal := smoothstep(0.48, 1.36, elapsed)
	title.modulate.a = reveal * fade
	$Credit.modulate.a = smoothstep(0.40, 1.04, elapsed) * fade
	$Title/Depth.modulate.a = 0.61 * reveal
	# Scale to preserve the complete name even when previewed in a narrow window.
	var fit := minf(1.0, (size.x - 68.0) / maxf(title.size.x, 1.0))
	title.pivot_offset = title.size * 0.5
	title.scale = Vector2.ONE * maxf(0.10, fit)
	shine.set_shader_parameter("canvas_size", size)
	shine.set_shader_parameter("sweep", lerpf(-296.0,296.0,smoothstep(1.93,4.35,elapsed))*title.scale.x)
	shine.set_shader_parameter("gleam", fade)
	queue_redraw()

func _draw() -> void:
	var glint:=smoothstep(2.0,2.52,elapsed)*(1.0-smoothstep(3.79,4.29,elapsed))
	if glint>0:
		var spot:=size*0.5+Vector2(float(shine.get_shader_parameter("sweep")),55)
		for i in range(12,0,-1):
			var f:=i/12.0
			var light:=Color("ffc166").lerp(Color("fffde4"),1.0-f)
			draw_circle(spot,63*f,Color(light,0.046*glint*(1-f)))
			draw_line(spot-Vector2(134*f,0),spot+Vector2(134*f,0),Color(light,0.09*glint*(1-f)),0.9+f*2,true)
		for i in 12:
			var u:=fposmod(elapsed*1.5+i*0.618,1)
			var trail:=spot+Vector2(-u*96,(i%2*2-1)*(6+u*(14+i*2)))
			draw_circle(trail,1.55-u,Color("ffda95",glint*sin(u*PI)*0.82))
	var p := size * 0.5 - Vector2(0, 78)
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

# Заставка не пропускается: переход в меню только по истечении DURATION.
func finish() -> void:
	if leaving: return
	leaving = true
	chime.stop()
	G.from_intro = true
	get_tree().change_scene_to_packed(MENU)

