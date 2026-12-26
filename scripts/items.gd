extends RefCounted
# Кирка, топор, копьё, лук, стрела и молоток: свой рисунок на каждый уровень графики.

# load, а не preload: скрипт подключается из автозагрузки ещё до импорта картинок
const SHEETS := ["res://assets/items_0.png", "res://assets/items_1.png", "res://assets/items_2.png"]
const NAMES := ["pickaxe", "axe", "spear", "bow", "arrow", "hammer"]
# где предмет держат (доля кадра)
const GRIP := {"pickaxe": Vector2(0.5, 0.82), "axe": Vector2(0.48, 0.82), "spear": Vector2(0.5, 0.64),
	"bow": Vector2(0.62, 0.5), "arrow": Vector2(0.5, 0.05), "hammer": Vector2(0.5, 0.82)}
static var _sheets := {}


static func sheet(tier: int) -> Texture2D:
	if not _sheets.has(tier):
		var img: Image = (load(SHEETS[tier]) as Texture2D).get_image()
		if img.is_compressed(): img.decompress()
		img.generate_mipmaps()
		_sheets[tier] = ImageTexture.create_from_image(img)
	return _sheets[tier]


static func src(kind: String, tier: int) -> Rect2:
	var cell := 16 << tier
	return Rect2(NAMES.find(kind) * cell, 0, cell, cell)


# angle: 0 — предмет смотрит вверх, по часовой стрелке.
# Четырёхугольник считается здесь, поэтому текущее преобразование холста не сбивается.
static func draw(canvas: CanvasItem, kind: String, grip: Vector2, angle: float, length: float, tint := Color.WHITE, mirror:=false) -> void:
	var tex := sheet(G.texture_slot())
	var low: Vector2 = -GRIP[kind] * length
	var index := NAMES.find(kind)
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	for corner in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
		var local:Vector2=low+corner*length
		if mirror: local.x=-local.x
		points.append(grip + local.rotated(angle))
		uvs.append(Vector2((index + corner.x) / NAMES.size(), corner.y))
	var colors := PackedColorArray([tint, tint, tint])
	for tri in [[0, 1, 2], [0, 2, 3]]:
		canvas.draw_primitive(PackedVector2Array([points[tri[0]], points[tri[1]], points[tri[2]]]), colors,
			PackedVector2Array([uvs[tri[0]], uvs[tri[1]], uvs[tri[2]]]), tex)


# значок для интерфейса в прежнем размере
static func icon(kind: String, size: Vector2i) -> Image:
	var tier: int = G.texture_slot()
	var img: Image = (load(SHEETS[tier]) as Texture2D).get_image()
	if img.is_compressed(): img.decompress()
	img = img.get_region(Rect2i(src(kind, tier)))
	img.convert(Image.FORMAT_RGBA8)
	img.resize(size.x, size.y, Image.INTERPOLATE_NEAREST if tier == 0 else Image.INTERPOLATE_LANCZOS)
	return img


static func release() -> void:
	_sheets.clear()
