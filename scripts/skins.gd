extends RefCounted
# Один выбор ресурсов по настройке «Текстуры»: атласы зверей, стен и шкал.
# В памяти держится только атлас текущего яруса; при смене набора мир не пересоздаётся.

const Table := preload("res://scripts/fauna_table.gd")
static var _cache := {}

static func tier() -> int:
	return G.texture_slot()

static func scale() -> int:
	return int(Table.SCALE[tier()])

static func _load(path: String) -> Texture2D:
	var img: Image = (load(path) as Texture2D).get_image()
	if img.is_compressed(): img.decompress()
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func atlas(kind: String) -> Texture2D:
	var t := tier()
	var entry = _cache.get(kind)
	if entry == null or entry[0] != t:
		entry = [t, _load("res://assets/%s_%d.png" % [kind, t])]
		_cache[kind] = entry
	return entry[1]

static func bars() -> Texture2D:
	if not _cache.has("bars"): _cache.bars = _load("res://assets/bars.png")
	return _cache.bars

static func has(kind: String) -> bool:
	return Table.ROWS.has(kind)

# Кадр зверя в пикселях атласа; cut - сколько игровых точек снизу не брать (тень в воде не нужна).
static func src(kind: String, frame: int, cut := 0.0) -> Rect2:
	var row: Array = Table.ROWS[kind]
	var s := scale()
	return Rect2((frame % int(row[3])) * int(row[1]) * s, int(row[0]) * s, int(row[1]) * s, (int(row[2]) - cut) * s)

static func size(kind: String) -> Vector2:
	var row: Array = Table.ROWS[kind]
	return Vector2(int(row[1]), int(row[2]))

static func wall_region(level: int, mask: int) -> Rect2:
	var s := scale()
	return Rect2(mask * 34 * s, (clampi(level, 1, 3) - 1) * 42 * s, 32 * s, 40 * s)

static func gate_region(level: int, opened: bool) -> Rect2:
	var s := scale()
	return Rect2(((clampi(level, 1, 3) - 1) * 2 + int(opened)) * 38 * s, 3 * 42 * s, 36 * s, 54 * s)


static func release() -> void:
	_cache.clear()
