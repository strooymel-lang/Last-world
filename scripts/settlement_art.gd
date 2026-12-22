extends RefCounted
# Пиксельные детали запекаются один раз для каждого вида и уровня.
const TYPES := ["house", "townhall", "tower", "barracks", "workshop", "storage"]
var cache := {}


func texture(key: String, kind: String, level: int, tex: Texture2D) -> Texture2D:
	if cache.has(key):
		return cache[key]
	var src := tex.get_image()
	if src == null or src.is_empty() or (src.is_compressed() and src.decompress() != OK):
		return tex
	src.convert(Image.FORMAT_RGBA8)
	var w := src.get_width()
	var h := src.get_height()
	var img := src.duplicate() as Image
	img.resize(w*2, h*2, Image.INTERPOLATE_NEAREST)
	var rng := RandomNumberGenerator.new()
	rng.seed = key.hash()
	var hall := kind == "townhall"
	var tower := kind == "tower"
	var house := kind == "house"
	var roof := (34 if level == 1 else 50) if hall else (20 if house else 10)
	if house and level == 3:
		roof = 16
	if tower:
		roof = 6 if level == 1 else 22
	var edge := roof + (30 if hall else (17 if tower else (27 if house else 26)))
	for y in range(roof, edge):
		var row := (y-roof)/4
		var offset := (y-roof)%4
		for x in range(2,w-2):
			if not hall and absf(x-w/2.0) > w/2.0 - (edge-y)*0.49 - 2:
				continue
			var c := src.get_pixel(x,y)
			if c.a < 0.95 or (hall and c.r < 0.27) or (kind == "barracks" and (x<18 or x>=78)):
				continue
			if hall and level > 1:
				c = Color("263553").lerp(Color("5278a1"), c.r * 0.72 + c.g * 0.2)
			var seam := (x+row*3)%6
			if seam == 0 or offset == 3:
				c = c.darkened(0.38)
			elif offset == 2:
				c = c.lightened(0.12)
			img.fill_rect(Rect2i(2*x,2*y,2,2),c)
			if seam == 1 and offset == 1:
				img.set_pixel(x*2,y*2,c.lightened(rng.randf_range(0.12,0.32)))
			if house and row > 2 and rng.randf() < 0.045:
				img.fill_rect(Rect2i(x*2,y*2,3,2),Color("526335"))
				img.set_pixel(x*2+1,y*2,Color("9a963e"))
	# Сохраняем исходное расположение окон у каждого уровня.
	for y in range(edge, h-4):
		for x in range(2,w-2):
			var c := src.get_pixel(x,y)
			if c.r < 0.85 or c.g < 0.57 or c.b > 0.54 or c.a < 0.9:
				continue
			if tower or (kind == "storage" and abs(x-w/2)<10) or (kind == "barracks" and (x<18 or x>=78)):
				continue
			img.fill_rect(Rect2i(x*2,y*2,2,2),Color("ffba48") if (y-edge)%6>2 else Color("fff09b"))
			if (y-edge)%6 == 3:
				img.fill_rect(Rect2i(x*2,y*2,2,1),Color("6a321b"))
	if house or hall:
		for i in range(2,w-4,6):
			if abs(i-w/2)<9:
				continue
			img.fill_rect(Rect2i(i*2,h*2-10,11,5),Color("30252a"))
			img.fill_rect(Rect2i(i*2+1,h*2-10,10,3),Color("736054").darkened(rng.randf()*0.32))
		for side in [-1,1]:
			var sx: int = w+side*(w-24)
			img.fill_rect(Rect2i(sx-12,h*2-14,24,5),Color("44241c"))
			for i in 18:
				var x := sx+rng.randi_range(-11,10)
				var y := h*2-rng.randi_range(15,21)
				img.fill_rect(Rect2i(x,y,2,h*2-13-y),Color("385123") if i%2 else Color("697a2c"))
				if i%3 == 0:
					img.fill_rect(Rect2i(x,y,3,3),Color("fe8675") if side==1 else Color("fbd87d"))
					img.set_pixel(x+1,y,Color("fff4bf"))
	if hall:
		var center := Vector2i(w-4,roof*2-12)
		for y in range(-12,13):
			for x in range(-12,13):
				var r := Vector2i(x,y).length()
				if r <= 12:
					img.set_pixelv(center+Vector2i(x,y),Color("36232a") if r>10 else (Color("c88635") if r>8 else Color("ffe1a0")))
		for i in 7:
			img.set_pixelv(center+Vector2i(0,-i),Color("3f2620"))
			img.set_pixelv(center+Vector2i(i,i/2),Color("3f2620"))
	if tower:
		var y := edge*2+21
		img.fill_rect(Rect2i(w-10,y,20,26),Color("e9a83f"))
		img.fill_rect(Rect2i(w-8,y,16,24),Color("244888"))
		for i in 12:
			img.fill_rect(Rect2i(w-6+abs(6-i),y+6+i,13-2*abs(6-i),1),Color("f3bc52"))
	cache[key] = ImageTexture.create_from_image(img)
	return cache[key]
