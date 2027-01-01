extends RefCounted
# Противники: свой лист на каждый уровень графики. Лист выбирается при каждом кадре,
# поэтому смена качества не сбрасывает ни состояние, ни фазу шага.

const SHEETS := ["res://assets/enemies_0.png", "res://assets/enemies_1.png", "res://assets/enemies_2.png"]
const KINDS := ["elf", "dwarf", "bow", "pike", "rider", "giant", "bandit"]
const SIZE := 48.0
const FOOT := 4.0   # от подошв до нижнего края кадра
static var _sheets := {}


static func sheet() -> Texture2D:
	var tier: int = G.texture_slot()
	if not _sheets.has(tier):
		var img: Image = (load(SHEETS[tier]) as Texture2D).get_image()
		if img.is_compressed(): img.decompress()
		img.generate_mipmaps()
		_sheets[tier] = ImageTexture.create_from_image(img)
	return _sheets[tier]


static func has(kind: String) -> bool:
	return KINDS.has(kind)


# 0 стоит, 1..8 шаг, 9 замах, 10 удар
static func frame(a, motion: int) -> int:
	if a.attack_pose > 0.0:
		return 9 if a.attack_pose > 0.1 else 10
	if not a.moving:
		return 0
	var step := floori(float(a.frame)+0.5) % 8
	return 1 + (step & 6 if motion == 0 else step)


static func src(kind: String, index: int, cut := 0.0) -> Rect2:
	var k: float = G.texture_slot() + 1
	return Rect2(index * SIZE * k, KINDS.find(kind) * SIZE * k, SIZE * k, (SIZE - cut) * k)


static func draw(w, kind: String, a, wet := false) -> void:
	var tex := sheet()
	var index := frame(a, int(G.settings.motion))
	if wet:
		var bob := sin(w.anim_t * 5.0 + float(a.get_instance_id() % 97)) * 1.2
		w._blit(tex, src(kind, index, 16.0), Vector2(SIZE, SIZE - 16.0), a.pos + Vector2(0, 1 + bob), a.face < 0, Color(0.82, 0.92, 1.0))
	else:
		w._blit(tex, src(kind, index), Vector2(SIZE, SIZE), a.pos + Vector2(0, FOOT), a.face < 0)


static func release() -> void:
	_sheets.clear()
