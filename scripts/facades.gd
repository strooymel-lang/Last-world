extends RefCounted
# Рисованные здания из assets/town (генератор tools/make_town.py). Файл вдвое крупнее, чем на карте.
const TYPES=["house","townhall","tower","barracks","workshop","storage","well","mine","sawmill","campfire","market"]
# где на картинке дома труба (доли ширины и высоты), по уровням
const CHIMNEY=[Vector2(0.36,0.12),Vector2(0.71,0.12),Vector2(0.69,0.07)]
var cache:Dictionary={}

func tex(kind:String,level:int)->Texture2D:
	var key:="%s_%d"%[kind,1 if kind=="market" else clampi(level,1,3)]
	if not cache.has(key): cache[key]=load("res://assets/town/%s.png"%key)
	return cache[key]

func size(kind:String,level:int,long_axis:=false)->Vector2:
	return tex(kind,level).get_size()*(0.36 if long_axis else 0.5)

func paint(canvas:CanvasItem,kind:String,level:int,feet:Vector2,flip:bool,long_axis:bool,progress:=1.0,opacity:=1.0)->void:
	var art:=tex(kind,level)
	var dims:=size(kind,level,long_axis)
	var src:=Rect2(Vector2.ZERO,art.get_size())
	var fraction:=clampf(progress,0.02,1)
	src.position.y=src.size.y*(1-fraction)
	src.size.y*=fraction
	dims.y*=fraction
	var dest:=Rect2(feet-Vector2(dims.x*0.5,dims.y),dims)
	if flip: dest.size.x*=-1
	canvas.draw_texture_rect_region(art,dest,src,Color(1,1,1,opacity))
