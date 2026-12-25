extends Node2D
# Море и водоёмы одним слоем с шейдером: волны не требуют перерисовки,
# куски вне экрана движок отсекает сам.

const ART := [preload("res://assets/water_0.png"), preload("res://assets/water_1.png"), preload("res://assets/water_2.png")]
const SHADER := preload("res://shaders/water.gdshader")
const BLOCK := 24

var world
var mat := ShaderMaterial.new()
var mask: ImageTexture
var blocks: Array[Node2D] = []
var cells: Array = []      # клетки воды и берега по блокам
var stamp := [0, 0]
var wait := 0.0
var tier := -1
static var _art := {}


static func art(level: int) -> Texture2D:
	if not _art.has(level):
		var img: Image = ART[level].get_image()
		if img.is_compressed(): img.decompress()
		img.generate_mipmaps()
		_art[level] = ImageTexture.create_from_image(img)
	return _art[level]


func _ready() -> void:
	mat.shader = SHADER
	var per := ceili(float(World.W) / BLOCK)
	for i in per * per:
		var node := Node2D.new()
		node.material = mat
		node.draw.connect(_paint.bind(i))
		add_child(node)
		blocks.append(node)
		cells.append(PackedInt32Array())


func reset() -> void:
	stamp = [0, 0]
	wait = 0.0


func _process(delta: float) -> void:
	if world == null or world.revealed.is_empty():
		return
	var level: int = G.texture_slot()
	if level != tier:
		tier = level
		mat.set_shader_parameter("tier", level)
		mat.set_shader_parameter("art", art(level))
	mat.set_shader_parameter("t", world.anim_t)
	mat.set_shader_parameter("snow", clampf(world.snow_cover, 0.0, 1.0))
	mat.set_shader_parameter("rain", 1.0 if world.weather in ["rain", "storm"] else 0.0)
	mat.set_shader_parameter("motion", [0.6, 1.0, 1.0, 1.0][clampi(int(G.settings.motion), 0, 3)])
	wait -= delta
	if wait <= 0.0:
		wait = 0.4
		sync()


# Перестроить маску, только если изменились клетки или разведка.
func sync() -> void:
	var now := [hash(world.tiles), hash(world.revealed)]
	if now == stamp and mask != null:
		return
	stamp = now
	var w := World.W
	var h := World.H
	var tiles: PackedByteArray = world.tiles
	var seen: PackedByteArray = world.revealed
	var data := PackedByteArray()
	data.resize(w * h * 2)
	var lists: Array = []
	for i in blocks.size():
		lists.append(PackedInt32Array())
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
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var nx := clampi(x + dx, 0, w - 1)
					var ny := clampi(y + dy, 0, h - 1)
					if data[(ny * w + nx) * 2] != 0:
						near = true
			if near:
				lists[(y / BLOCK) * per + x / BLOCK].append(i)
	var img := Image.create_from_data(w, h, false, Image.FORMAT_RG8, data)
	if mask == null:
		mask = ImageTexture.create_from_image(img)
		mat.set_shader_parameter("mask", mask)
	else:
		mask.update(img)
	for i in blocks.size():
		if lists[i] != cells[i]:
			cells[i] = lists[i]
			blocks[i].queue_redraw()


func _paint(block: int) -> void:
	var node := blocks[block]
	for i in cells[block]:
		node.draw_rect(Rect2((i % World.W) * World.T, (i / World.W) * World.T, World.T, World.T), Color.WHITE)
