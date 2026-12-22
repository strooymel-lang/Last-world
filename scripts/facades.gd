extends RefCounted
const TYPES=["house","townhall","tower","barracks","workshop","storage"]
const COLS=[[4,137],[140,288],[306,380],[394,551],[553,681],[683,838]]
const ROWS=[[0,133],[135,274],[274,419]]
const WIDTH=[64,96,39,96,96,96]
const HEIGHT=[58,91,74,66,74,65]
var sheet:Texture2D=load("res://assets/facades.webp")
var cache:Dictionary={}

func tile(kind:String,level:int)->AtlasTexture:
	var index:=TYPES.find(kind)
	var key:=index*3+level-1
	if not cache.has(key):
		var col:Array=COLS[index]
		var row:Array=ROWS[level-1]
		var piece:=AtlasTexture.new()
		piece.atlas=sheet
		piece.filter_clip=true
		piece.region=Rect2(col[0]*1.5,row[0]*1.5,(col[1]-col[0])*1.5,(row[1]-row[0])*1.5)
		cache[key]=piece
	return cache[key]

func paint(canvas:CanvasItem,kind:String,level:int,feet:Vector2,flip:bool,long_axis:bool,progress:=1.0,opacity:=1.0)->void:
	var art:=tile(kind,level)
	var idx:=TYPES.find(kind)
	var dims:=Vector2(WIDTH[idx],HEIGHT[idx])
	if long_axis: dims=Vector2(66,87)
	var src:=Rect2(Vector2.ZERO,art.get_size())
	var fraction:=clampf(progress,0.02,1)
	src.position.y=src.size.y*(1-fraction)
	src.size.y*=fraction
	dims.y*=fraction
	var dest:=Rect2(feet-Vector2(dims.x*0.5,dims.y),dims)
	if flip: dest.size.x*=-1
	canvas.draw_texture_rect_region(art,dest,src,Color(1,1,1,opacity))
