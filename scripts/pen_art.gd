extends RefCounted
# Загон: свой лист на каждый уровень графики, зимний вариант и калитка.

const SHEETS := ["res://assets/pen_0.png", "res://assets/pen_1.png", "res://assets/pen_2.png"]
static var _sheets := {}


static func sheet() -> Texture2D:
	var tier: int = G.texture_slot()
	if not _sheets.has(tier):
		var img: Image = (load(SHEETS[tier]) as Texture2D).get_image()
		if img.is_compressed(): img.decompress()
		img.generate_mipmaps()
		_sheets[tier] = ImageTexture.create_from_image(img)
	return _sheets[tier]


static func draw(w, rect: Rect2, winter: bool, opened: bool, mod: Color) -> void:
	var k: float = G.texture_slot() + 1
	var tex := sheet()
	w.draw_texture_rect_region(tex, rect, Rect2(0, (96.0 if winter else 0.0) * k, 128 * k, 96 * k), mod)
	var scale := rect.size / Vector2(128, 96)
	var gate := Rect2(rect.position + Vector2(48, 75) * scale, Vector2(32, 18) * scale)
	w.draw_texture_rect_region(tex, gate, Rect2((40.0 if opened else 0.0) * k, 193 * k, 32 * k, 18 * k), mod)


static func release() -> void:
	_sheets.clear()
