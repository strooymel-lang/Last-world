extends Node2D

const SKIN := preload("res://assets/dragon_flight.webp")
const FLIGHT := preload("res://scripts/dragon_flight.gdshader")
const ROAR := preload("res://assets/dragon_roar.ogg")
const PASS_TIME := 4.6
const INTERVAL := 300.0
const MOTTO := [
	"Пока я в небе, вы под защитой.",
	"С высоты я вижу каждый огонь.",
	"Храните очаг. Небо оставьте мне.",
	"Северный ветер принёс вести.",
	"Мой дозор длиннее зимней ночи.",
	"Помню эти стены ещё молодыми."
]
var menu := false
var clock := 0.0
var world
var origin := Vector2.ZERO
var extent := Vector2.ZERO
var started := false
var sounded := false
var materials: Array[ShaderMaterial] = []
var call_player := AudioStreamPlayer2D.new()

func _ready() -> void:
	visible = false
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	name = "SkyDragon"
	var wing := surface(true)
	part(wing,-1.0,Color("886274"))
	part(surface(false),0.0,Color.WHITE)
	part(wing,1.0,Color.WHITE)
	if not menu:
		z_index = 5
		call_player.stream = ROAR
		call_player.position = Vector2(-693,-33)
		add_child(call_player)
	else:
		call_player.free()

# Construct once. The wings share geometry, texture and shader code.
func surface(is_wing: bool) -> ArrayMesh:
	var xy := PackedVector2Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	var cols := 24 if is_wing else 40
	var rows := 10
	for y in range(rows+1):
		for x in range(cols+1):
			var u := float(x)/cols
			var v := float(y)/rows
			var texel := Vector2(u*1536.0, v*570.0 if is_wing else 590.0+v*360.0)
			uv.append(texel / Vector2(1536,1024))
			if is_wing:
				xy.append(Vector2(-333,-3) + (texel-Vector2(68,477))*Vector2(0.63,0.79))
			else:
				xy.append(texel-Vector2(768,780))
			if x<cols and y<rows:
				var a := y*(cols+1)+x
				var b := a+cols+1
				indices.append_array(PackedInt32Array([a,b,a+1,a+1,b,b+1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = xy
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.custom_aabb = AABB(Vector3(-810,-590,-1),Vector3(1700,1090,2))
	return mesh

func part(geometry:ArrayMesh, side:float, tint:Color) -> void:
	var piece := MeshInstance2D.new()
	var mat := ShaderMaterial.new()
	mat.shader = FLIGHT
	mat.set_shader_parameter("wing",side)
	materials.append(mat)
	piece.mesh = geometry
	piece.texture = SKIN
	piece.material = mat
	piece.self_modulate = tint
	add_child(piece)

func begin_pass() -> void:
	# Sample the view once. World movement and subsequent camera pans are independent.
	extent = get_viewport_rect().size
	origin = extent*0.5
	if not menu:
		extent /= world.camera.zoom
		origin = world.camera.get_screen_center_position()
		call_player.max_distance = extent.x * 1.3
		if world.stronghold!=null and not world.raid_on:
			world.banner.emit("СМОТРИТЕЛЬ РУБЕЖЕЙ\n«%s»"%MOTTO[int(clock/INTERVAL)%MOTTO.size()], "watch")
	started = true
	sounded = false
	visible = true

func _process(dt:float) -> void:
	if not menu:
		var paused:bool = world.frozen or world.speed<=0
		if call_player.stream_paused!=paused: call_player.stream_paused=paused
		if paused: return
	clock += dt
	if not menu:
		world.dragon_clock=clock
		if world.stronghold!=null and clock<INTERVAL: return
	var duration := 8.5 if menu else PASS_TIME
	var t := fmod(clock,26.0 if menu else INTERVAL)
	if not started:
		if t >= duration: return
		begin_pass()
	var progress := t/duration
	var u := minf(1.0,progress)
	var phase := t * (4.25 if menu else 6.6)
	var near := sin(PI*u)
	var width := (0.53 if menu else 0.96) * extent.x
	scale = Vector2.ONE * width / 1536.0 * (0.82 + 0.18*near)
	var run := extent.x * (0.87 if menu else 1.12)
	position = origin + Vector2(lerpf(run,-run,progress),extent.y*((-0.24 if menu else 0.055)+0.065*sin(u*TAU)) + width*0.012*sin(phase-0.8))
	rotation = -0.045*cos(u*TAU) - 0.012*sin(phase)
	# If the player zooms out or follows the tail, keep flying past the original frame.
	if t >= duration:
		var left := 0.0
		if not menu:
			left = world.camera.get_screen_center_position().x - get_viewport_rect().size.x / (2.0 * world.camera.zoom.x)
		if menu or position.x + scale.x * 920.0 < left:
			started = false
			visible = false
			if not menu: call_player.stop()
			return
	modulate.a = smoothstep(0.0,0.055,u)
	if menu: modulate.a *= 0.88*(1.0-smoothstep(0.945,1.0,u))
	var cry := 0.0
	if not menu:
		cry = smoothstep(0.92,1.33,t)*(1.0-smoothstep(2.35,3.35,t))
		if t>=0.92 and not sounded:
			sounded = true
			if G.settings.sfx>0 and t<3.9:
				call_player.play(t-0.92)
		if call_player.playing:
			call_player.volume_db = linear_to_db(maxf(0.0001,G.settings.sfx*0.74))
	for mat in materials:
		mat.set_shader_parameter("phase",phase)
		mat.set_shader_parameter("voice",cry)
