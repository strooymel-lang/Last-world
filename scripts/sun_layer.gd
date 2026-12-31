extends "res://scripts/cloud_layer.gd"
# Солнечные лучи: светят только на открытую часть карты (та же маска, что у облаков),
# на неразведанную черноту и за край карты не попадают. На «Низкой» выключены.

const TINT := Color(1.0, 0.86, 0.5)
const PEAK := 0.17
var glow := 0.0
var drawn := 0.0
var drawn_size := Vector2.ZERO

static func strength(hour: float, weather: String, slot: int) -> float:
	if slot == 0 or weather != "clear": return 0.0
	return smoothstep(5.5, 8.0, hour) * (1.0 - smoothstep(17.0, 20.0, hour))

func _process(delta: float) -> void:
	if world == null: return
	glow = move_toward(glow, strength(world.hour(), world.weather, G.texture_slot()), delta * 0.5)
	visible = glow > 0.0
	if not visible: return
	mask_age += delta
	if mask_tex == null or mask_age >= 0.25:
		var made := mask_tex == null
		_update_mask()
		if made and mask_tex != null:
			# свет складывается с картинкой: земля светлеет, а не затягивается дымкой
			var mat := material as ShaderMaterial
			mat.shader.code = MASK_SHADER.replace("shader_type canvas_item;", "shader_type canvas_item;\nrender_mode blend_add;")
	_aim_mask()
	# лучи закреплены на карте: перерисовываем только при заметной смене яркости или размера
	if absf(glow - drawn) > 0.01 or size != drawn_size: queue_redraw()

func _draw() -> void:
	drawn = glow
	drawn_size = size
	if glow <= 0.0 or mask_tex == null: return
	var height:=float(world.map_h*World.T)
	var slant := height * 0.42
	var bright := Color(TINT, PEAK * glow)
	var faint := Color(TINT, PEAK * glow * 0.35)
	var clear := Color(TINT, 0.0)
	for i in range(-ceili(slant/380),ceili(world.map_w*World.T/380.0)):
		var x:=380.0*i+95.0
		var top := 70.0 if i % 2 == 0 else 50.0
		var low := top * 2.0
		# яркая середина и мягкие края
		var a := Vector2(x, 0)
		var b := Vector2(x + top * 0.5, 0)
		var c := Vector2(x + top, 0)
		var d := Vector2(x + slant, height)
		var e := Vector2(x + slant + low * 0.5, height)
		var f := Vector2(x + slant + low, height)
		draw_polygon(PackedVector2Array([a, b, e, d]), PackedColorArray([clear, bright, faint, clear]))
		draw_polygon(PackedVector2Array([b, c, f, e]), PackedColorArray([bright, clear, clear, faint]))
