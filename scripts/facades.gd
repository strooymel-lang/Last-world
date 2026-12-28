extends RefCounted
# Два разрешения, зимний набор в нижней половине каждого листа.
const TYPES=["house","townhall","tower","barracks","workshop","storage","well","mine","sawmill","campfire"]
# где на картинке дома труба (доли ширины и высоты), по уровням
const CHIMNEY=[Vector2(0.70,0.05),Vector2(0.70,0.05),Vector2(0.70,0.05)]
const SPANS:=[80,116,90,107,104,100,56,88,108]
const ATLAS:=["res://assets/hamlet_mid.webp","res://assets/hamlet.webp"]
var winter:=false
var style:=-1
var cache:Dictionary={}

func tex(kind:String,level:int)->Texture2D:
	var key:="%s_%d"%[kind,clampi(level,1,3)]
	var index:=maxi(0,G.texture_slot()-1)
	var active:=index+2*int(winter)
	if active!=style:
		style=active
		cache.clear()
	if not cache.has(key):
		if kind=="campfire":
			cache[key]=load("res://assets/town/%s.png"%key)
		else:
			var i:=TYPES.find(kind)
			var cell:=96*(index+1)
			var part:=AtlasTexture.new()
			part.atlas=load(ATLAS[index])
			part.region=Rect2(i%3*cell,(i/3+3*int(winter))*cell,cell,cell)
			part.filter_clip=true
			cache[key]=part
	return cache[key]

func size(kind:String,level:int,long_axis:=false)->Vector2:
	if kind!="campfire":
		return Vector2.ONE*SPANS[TYPES.find(kind)]*(0.72 if long_axis else 1.0)*(1+0.045*(level-1))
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
	if kind!="campfire":
		canvas.draw_texture_rect(G.tex("glow"),Rect2(feet-Vector2(dims.x*0.64,dims.x*0.30),Vector2(dims.x*1.28,dims.x*0.40)),false,Color(0.12,0.08,0.05,0.64*opacity))
	canvas.draw_texture_rect_region(art,dest,src,Color(1,1,1,opacity))

	if kind!="campfire" and level>=2 and fraction>=1:
		# У знамён отдельная опора у входа, в том числе при развороте.
		for j in level-1:
			var side:=(-1 if flip else 1)*(1 if j==0 else -1)
			var a:=feet+Vector2(side*dims.x*(0.26 if kind=="tower" else 0.37),-dims.y*0.1)
			var top:=a-Vector2(0,dims.y*0.29)
			canvas.draw_line(a,top,Color("50301b",opacity),2)
			canvas.draw_rect(Rect2(top+Vector2(-4,1),Vector2(8,13)),Color("ffc965",opacity))
			canvas.draw_rect(Rect2(top+Vector2(-3,2),Vector2(6,11)),Color("962528" if level==2 else "352467",opacity))
			canvas.draw_circle(top+Vector2(0,6),1.6,Color("ffe9a1",opacity))
