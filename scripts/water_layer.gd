extends Node2D
# Море и водоёмы одним слоем с шейдером: волны не требуют перерисовки,
# куски вне экрана движок отсекает сам.

# load по требованию: в видеопамяти только узор текущего уровня
const ART := ["res://assets/water_0.png", "res://assets/water_1.png", "res://assets/water_2.png"]
const SHADER := preload("res://shaders/water.gdshader")
const OPEN_SHADER := preload("res://shaders/water_open.gdshader")
const FAR_SHADER := preload("res://shaders/water_far.gdshader")
const OPEN_FAR_SHADER := preload("res://shaders/water_open_far.gdshader")
const BLOCK := 24

var world
var mat := ShaderMaterial.new()      # берег
var open_mat := ShaderMaterial.new() # открытая вода
var far_mat := ShaderMaterial.new()      # то же для отдалённой камеры
var open_far_mat := ShaderMaterial.new()
var far := false
var mask: ImageTexture
var blocks: Array[Node2D] = []
var cells: Array = []      # клетки берега по блокам
var open_cells: Array = []
var open_blocks: Array[Node2D] = []
var stamp := [0, 0]
var wait := 0.0
var tier := -1
var uniforms:={}
static var _art := {}


static func art(level: int) -> Texture2D:
	if not _art.has(level):
		_art.clear()
		var img: Image = (load(ART[level]) as Texture2D).get_image()
		if img.is_compressed(): img.decompress()
		img.generate_mipmaps()
		_art[level] = ImageTexture.create_from_image(img)
	return _art[level]


func _ready() -> void:
	mat.shader = SHADER
	open_mat.shader = OPEN_SHADER
	far_mat.shader = FAR_SHADER
	open_far_mat.shader = OPEN_FAR_SHADER
	var per := 10
	for pair in [[blocks, cells, mat], [open_blocks, open_cells, open_mat]]:
		for i in per * 6:
			var node := Node2D.new()
			node.material = pair[2]
			node.draw.connect(_paint.bind(node, pair[1], i))
			add_child(node)
			pair[0].append(node)
			pair[1].append(PackedInt32Array())


func _set_both(key: String, value) -> void:
	if key!="t":
		if uniforms.get(key)==value: return
		uniforms[key]=value
	for m in [mat, open_mat, far_mat, open_far_mat]:
		m.set_shader_parameter(key, value)


func reset() -> void:
	stamp = [0, 0]
	wait = 0.0


func _process(delta: float) -> void:
	if world == null or world.revealed.is_empty():
		return
	var level: int = G.texture_slot()
	if level != tier:
		tier = level
		_set_both("tier", level)
		_set_both("art", art(level))
	_set_both("t", world.anim_t)
	_set_both("snow", clampf(world.snow_cover, 0.0, 1.0))
	_set_both("rain", 1.0 if world.weather in ["rain", "storm"] else 0.0)
	_set_both("motion", [0.6, 1.0, 1.0, 1.0][clampi(int(G.settings.motion), 0, 3)])
	set_far(world.relief or (world.camera != null and world.camera.zoom.x < 0.85))
	wait -= delta
	if wait <= 0.0:
		wait = 0.4
		sync()


# Мелких бликов и пены издалека не видно — меняем материал на дешёвый.
func set_far(value: bool) -> void:
	if value == far:
		return
	far = value
	for node in blocks: node.material = far_mat if far else mat
	for node in open_blocks: node.material = open_far_mat if far else open_mat


# Перестроить маску, только если изменились клетки или разведка.
func sync() -> void:
	var now := [hash(world.tiles), hash(world.revealed)]
	if now == stamp and mask != null:
		return
	stamp = now
	var w:int = world.map_w
	var h:int = world.map_h
	var tiles: PackedByteArray = world.tiles
	var seen: PackedByteArray = world.revealed
	var data := PackedByteArray()
	data.resize(w * h * 2)
	var lists: Array = []
	var open_lists: Array = []
	for i in blocks.size():
		lists.append(PackedInt32Array())
		open_lists.append(PackedInt32Array())
	var per := ceili(float(w) / BLOCK)
	for y in h:
		for x in w:
			var i := y * w + x
			var t := int(tiles[i])
			var wet := 255 if t <= G.T_SHALLOW else 0
			var deep := 255 if t == G.T_DEEP else 0
			if seen[i] == 0:
				# неразведанная клетка повторяет разведанных соседей и ничего не выдаёт
				var n := 0
				var water := 0
				var dark := 0
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						var nx := x + dx
						var ny := y + dy
						if nx < 0 or ny < 0 or nx >= w or ny >= h or seen[ny * w + nx] == 0:
							continue
						n += 1
						var nt := int(tiles[ny * w + nx])
						if nt <= G.T_SHALLOW: water += 1
						if nt == G.T_DEEP: dark += 1
				wet = 255 if n > 0 and water * 2 >= n else 0
				deep = 255 if n > 0 and dark * 2 >= n else 0
			data[i * 2] = wet
			data[i * 2 + 1] = deep
	for y in h:
		for x in w:
			var i := y * w + x
			if seen[i] == 0:
				continue
			var near := false
			var all := true
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var nx := clampi(x + dx, 0, w - 1)
					var ny := clampi(y + dy, 0, h - 1)
					if data[(ny * w + nx) * 2] != 0:
						near = true
					else:
						all = false
			if all:
				open_lists[(y / BLOCK) * per + x / BLOCK].append(i)
			elif near:
				lists[(y / BLOCK) * per + x / BLOCK].append(i)
	var img := Image.create_from_data(w, h, false, Image.FORMAT_RG8, data)
	if mask == null or mask.get_size()!=Vector2(w,h):
		mask = ImageTexture.create_from_image(img)
		_set_both("mask", mask)
	else:
		mask.update(img)
	for i in blocks.size():
		if lists[i] != cells[i]:
			cells[i] = lists[i]
			blocks[i].queue_redraw()
		if open_lists[i] != open_cells[i]:
			open_cells[i] = open_lists[i]
			open_blocks[i].queue_redraw()


# подряд идущие клетки строки рисуются одним прямоугольником
func _paint(node: Node2D, lists: Array, block: int) -> void:
	var list: PackedInt32Array = lists[block]
	var n := 0
	while n < list.size():
		var first := list[n]
		var count := 1
		while n + count < list.size() and list[n + count] == first + count and (first + count) % world.map_w != 0:
			count += 1
		node.draw_rect(Rect2((first % world.map_w) * World.T, (first / world.map_w) * World.T, World.T * count, World.T), Color.WHITE)
		n += count


static func release() -> void:
	_art.clear()
