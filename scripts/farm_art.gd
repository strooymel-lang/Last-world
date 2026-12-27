extends RefCounted
# Поле: почва, этапы роста, стерня и сено — свой набор на каждый уровень графики.
# Рост берётся из b.grow (0..60), смена графики ничего не сбрасывает.

const SHEETS := ["res://assets/farm_0.png", "res://assets/farm_1.png", "res://assets/farm_2.png"]
const STUBBLE := 5
const HAY := 6
# начала этапов: зёрна, всходы, стебли, желтеют, спелые
const AT := [0.0, 6.0, 20.0, 36.0, 52.0]
static var _sheets := {}


static func sheet() -> Texture2D:
	var tier: int = G.texture_slot()
	if not _sheets.has(tier):
		var img: Image = (load(SHEETS[tier]) as Texture2D).get_image()
		if img.is_compressed(): img.decompress()
		img.generate_mipmaps()
		_sheets[tier] = ImageTexture.create_from_image(img)
	return _sheets[tier]


static func soil(winter: bool) -> Rect2:
	var k: float = G.texture_slot() + 1
	return Rect2(0, (64.0 if winter else 0.0) * k, 96.0 * k, 64.0 * k)


static func frame(index: int) -> Rect2:
	var k: float = G.texture_slot() + 1
	return Rect2(index * 24.0 * k, 128.0 * k, 24.0 * k, 32.0 * k)


# [этап, доля пути к следующему]
static func growth(stage: int, grow: float) -> Array:
	if stage >= 2:
		return [4, 0.0]
	var index := 0
	for i in AT.size():
		if grow >= AT[i]:
			index = i
	if index >= AT.size() - 1:
		return [index, 0.0]
	return [index, clampf((grow - AT[index]) / (AT[index + 1] - AT[index]), 0.0, 1.0)]


# Rotate the planting positions, keeping upright plants and bales inside the plot.
static func anchor(center:Vector2,half:Vector2,local:Vector2,turn:float,height:float)->Vector2:
	var point:=local.rotated(turn)
	var low:=Vector2(-half.x+11,-half.y+ceilf(height*27.0)+1)
	var high:=half-Vector2(11,3)
	return (center+point.clamp(low,high)).round()

# cut — доля убранного жнецом, sown — доля засеянного сеятелем
static func draw(w, b: Dictionary, cut: float, sown: float) -> void:
	var center := Vector2((b.x + b.sx * 0.5) * World.T, (b.y + b.sy * 0.5) * World.T)
	var turn := int(b.get("rot", 0)) * PI / 2.0
	var half:=Vector2(b.sx,b.sy)*World.T*0.5
	var winter: bool = w.season() == 3
	var tex := sheet()
	var stage := int(b.stage)
	for k in 12:
		var local := Vector2((k%4-1.5)*22.6,(k/4-1)*15.0)
		var point:=local.rotated(turn)
		point.y=remap(point.y,-half.y,half.y,-half.y+24,half.y)
		var foot := anchor(center,half,point,0,1.08)
		var share := (k + 0.5) / 12.0
		if stage == 0:
			if share < sown and not winter:
				_put(w, tex, foot, 0, 1.0, 1.0)
			elif b.get("hay", false) and not winter:
				_put(w, tex, foot, STUBBLE, 1.0, 1.0)
			continue
		if winter:
			continue
		if share < cut:
			_put(w, tex, foot, STUBBLE, 1.0, 1.0)
			continue
		var at := growth(stage, float(b.grow))
		var index: int = at[0]
		var part: float = at[1]
		# плавно: куст тянется вверх, а к концу этапа проступает следующий
		_put(w, tex, foot, index, lerpf(0.84, 1.08, part), 1.0)
		if part > 0.6:
			_put(w, tex, foot, index + 1, lerpf(0.66, 0.84, (part - 0.6) / 0.4), (part - 0.6) / 0.4)
	if b.get("hay", false):
		for spot in [Vector2(-36, 26), Vector2(36, 26)]:
			_put(w, tex, anchor(center,half,spot,turn,0.9), HAY + (1 if winter else 0), 0.9, 1.0)


static func _put(w, tex: Texture2D, foot: Vector2, index: int, height: float, alpha: float) -> void:
	w.draw_texture_rect_region(tex, Rect2(foot.x - 10, foot.y - 27.0 * height, 20, 28.0 * height), frame(index), Color(1, 1, 1, alpha))


static func release() -> void:
	_sheets.clear()
