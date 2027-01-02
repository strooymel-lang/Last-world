class_name World
extends Node2D
# Мир: генерация, симуляция, отрисовка, сохранение.

signal message(text: String)
signal milestone(key:String)
signal game_over
var won := false
var difficulty := 1

func wave_size() -> int:
	return G.WAVES[difficulty][max_bld_level()-1]

func wave_title(active:=-1) -> String:
	return "Волна №%d   ·   Врагов: %d" % [raid_wave,active if active>=0 else raiders_alive()]

func reached_goal() -> bool:
	return story.is_empty() and stronghold==null and time_s>=G.VICTORY_DAYS[difficulty]*G.DAY_LEN and not villagers.is_empty()

signal hint_posted(text: String)
signal banner(text: String, kind: String)

const T := 32
const TL_SAND := 2
const TL_GRASS := 3
const TL_DARK := 4
const TL_DIRT := 5
const TL_STONE := 6
const W := 120
const H := 120
var map_w:=W
var map_h:=H
var wilds=preload("res://scripts/wilds.gd").new()

func set_dimensions(wide:bool)->void:
	map_w=225 if wide else W
	map_h=128 if wide else H
	spawn_cell=Vector2i(73,80) if wide else Vector2i(60,60)

# [текстура, ширина кадра, высота кадра, число кадров]
const OBJ_SPR := {
	"dead": ["o_dead", 40, 56, 2], "rock": ["o_rock", 32, 28, 3], "iron": ["o_iron", 32, 28, 2],
	"coal": ["o_coal", 32, 28, 2], "crystal": ["o_crystal", 32, 32, 2], "bush": ["o_bush", 32, 24, 2],
	"mush": ["o_mush", 24, 16, 2], "ruin": ["o_ruin", 64, 56, 2], "ruinwall": ["o_ruinwall", 32, 32, 3],
	"cave": ["o_cave", 48, 40, 1],
}
const TARGET := {"wood": 80, "stone": 50, "iron": 25, "coal": 20, "berries": 40, "mushrooms": 25, "apples": 30}
const MAX_ACTIVE_LIGHTS := 9
const MAX_VISIBLE_LIGHTS := 13
const LIGHT_SCALE := {"campfire": 3.4, "tower": 2.6, "house": 1.7, "workshop": 2.0, "barracks": 2.0}
const Skins := preload("res://scripts/skins.gd")
var bar_queue: Array = []
# Жители ставят и восстанавливают постройки сами только с разрешения игрока.
var auto_build := false
var restore_order := false
var bar_shown := {}
const WEATHER_NAME := {"clear": "Ясно", "cloudy": "Облачно", "rain": "Дождь", "storm": "Гроза", "snow": "Снег"}
const SEASON_NAME := ["Весна", "Лето", "Осень", "Зима"]
const SEASON_BASE := [11.0, 21.0, 8.0, -14.0]
const WEATHER_TEMP := {"clear": 0.0, "cloudy": -1.5, "rain": -4.0, "storm": -6.0, "snow": -3.0}
const DAY_KEYS := [[0.0, Color(0.27, 0.32, 0.52)], [4.5, Color(0.28, 0.33, 0.53)], [5.5, Color(0.50, 0.45, 0.62)],
	[6.5, Color(0.95, 0.68, 0.55)], [8.0, Color(1.0, 0.96, 0.9)], [10.0, Color(1, 1, 1)], [16.0, Color(1, 1, 1)],
	[18.0, Color(1.0, 0.9, 0.78)], [19.5, Color(0.98, 0.62, 0.42)], [20.5, Color(0.75, 0.48, 0.55)],
	[22.0, Color(0.40, 0.38, 0.58)], [24.0, Color(0.27, 0.32, 0.52)]]

var stronghold = null
var seed_val := 0
var tiles := PackedByteArray()
var tvar := PackedByteArray()
var revealed := PackedByteArray()
var solid := PackedByteArray()
var objs: Array = []
var bgrid := PackedInt32Array()
var buildings := {}
# Индекс казарм: не нужно обходить все стены и дома при расчёте характеристик каждого воина.
var barracks_ids: Array[int] = []
var next_bid := 1
var next_vid := 1
var villagers: Array = []
var animals: Array = []
var stock := {}
var astar := AStarGrid2D.new()
# Successful and failed paths share a bounded cache. Guard queries use
# a separate key because they temporarily open the alarm gates.
var paths_cache:={}
var guard_query:=false
var astar_ready := false
var story:Dictionary={}
var time_s := 0.0
var weather := "clear"
var weather_t := 90.0
var temp_mod := 0.0
var temp_mod_t := 0.0
var claimed := {}
var craft_queue: Array = []
var spawn_cell := Vector2i(60, 60)
var bank_cells: Array = []
var poi: Array = []
var lights := {}
var fxs: Array = []
const Flight = preload("res://scripts/flight.gd")
const Items = preload("res://scripts/items.gd")
const FarmArt = preload("res://scripts/farm_art.gd")
const PenArt := preload("res://scripts/pen_art.gd")
const EnemyArt := preload("res://scripts/enemy_art.gd")
const WorkAnim = preload("res://scripts/work_anim.gd")
var shots: Array = []
var stumps: Array = []
var avoid := {}
var falls: Array = []
var speed := 1.0
var anim_t := 0.0
var camera: Camera2D
var mod_node: CanvasModulate
var ghost := {}
var selected := {}
var event_t := 80.0
var respawn_t := 60.0
const FIRST_RAID_DELAY := 720.0
const RAID_DELAY_MIN := 600.0
const RAID_DELAY_MAX := 900.0
var raid_cd := FIRST_RAID_DELAY
var tiers=preload("res://scripts/facades.gd").new()
var province=preload("res://scripts/province.gd").new()
var snow_cover := 0.0
var leaf_litter := 0.0   # опавшая листва под лиственными деревьями, 0..1
var foliage: Foliage
var horse_pos := Vector2.ZERO
var horse_goal := Vector2.ZERO
var horse_wait := 0.0
var horse_walk:=0.0
var horse_rest:=0.0
var horse_phase := 0.0
var horse_side := -1.0
var horse_moving := false
var horse_rng := RandomNumberGenerator.new()
var crews := {}
var art = preload("res://scripts/frontier.gd").new()


# One contribution per worker tick. Travelling and idle builders do not count.
func site_seconds(site: Dictionary, dt: float) -> float:
	crews[site.id] = int(crews.get(site.id, 0)) + 1
	return real_dt(dt)


func site_eta(site: Dictionary) -> int:
	var remaining := float(site.upg) if site.done else float(site.time) * (1.0 - float(site.prog))
	return maxi(0, ceili(remaining - 0.00001))


func site_caption(site: Dictionary) -> String:
	var count := int(crews.get(site.id, 0))
	var task := "Улучшение" if site.done else "Стройка %d%%" % int(float(site.prog)*100)
	if site.has("supply"):
		if site.get("issued",false): return "Материалы в пути"
		return "Ожидание выдачи" if site.get("carrier",0)!=0 else "Резерв · нужен строитель"
	if count == 0:
		return task + " · нужен строитель"
	return "%s · темп ×%d · осталось %d с работы" % [task, count, site_eta(site)]


func release_mount(v: Villager) -> void:
	v.mounted = false
	v.saddle_rest=0
	if horse_pos == Vector2.ZERO:
		horse_pos = v.pos
		horse_goal = Vector2.ZERO


func _horse_clear(c: Vector2i) -> bool:
	if not in_map(c) or (stronghold!=null and not stronghold.inside(c)):
		return false
	var i := c.y*map_w+c.x
	return revealed[i] != 0 and solid[i] == 0 and bgrid[i] == 0 and tiles[i] > G.T_SHALLOW and objs[i] == null


func _walk_horse(dt: float) -> void:
	horse_moving = false
	if horse_pos == Vector2.ZERO:
		horse_goal = Vector2.ZERO
		return
	# The spearman's route ends at the current position, so wait for him.
	for v in villagers:
		if v.alive and v.goal == "tame" and v.state in ["walk","work"]:
			horse_rest=0
			return
	if raid_on or nearest_hostile(horse_pos,150)!=null:
		horse_rest=0
	elif horse_rest>0:
		horse_rest=maxf(0,horse_rest-dt)
		return
	elif horse_walk>=225 and horse_goal==Vector2.ZERO:
		horse_rest=11
		horse_walk=0
		return
	horse_wait = maxf(0.0,horse_wait-dt)
	if horse_wait > 0:
		return
	var here := cell_of(horse_pos)
	if horse_goal == Vector2.ZERO:
		var options: Array[Vector2i] = []
		for direction in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			for step in range(1,4):
				var c: Vector2i = here + direction*step
				if not _horse_clear(c) or (c-spawn_cell).length_squared()>maxi(100,(here-spawn_cell).length_squared()):
					break
				options.append(c)
		if options.is_empty():
			horse_wait = 1.0
			return
		horse_goal = center_of(options[horse_rng.randi_range(0,options.size()-1)])
	var next := horse_pos.move_toward(horse_goal,29.0*dt)
	if not _horse_clear(cell_of(next)):
		horse_goal = Vector2.ZERO
		horse_wait = 0.35
		return
	var delta := next-horse_pos
	if absf(delta.x)>0.01:
		horse_side = signf(delta.x)
	horse_walk+=delta.length()
	horse_phase = fposmod(horse_phase+delta.length()*TAU/30.0,TAU)
	horse_moving = true
	horse_pos = next
	if horse_pos == horse_goal:
		horse_goal = Vector2.ZERO
		horse_wait = horse_rng.randf_range(1.4,3.8)


func _pasture() -> void:
	if horse_pos != Vector2.ZERO and _horse_clear(cell_of(horse_pos)):
		return
	horse_pos = Vector2.ZERO
	horse_goal = Vector2.ZERO
	horse_wait = 0.0
	var riders := 0
	for v in villagers:
		if v.mounted:
			riders += 1
	if riders >= 1 and (not cavalry_unlocked() or riders >= maxi(1, villagers.size() / 5)):
		return
	var origin := center_of(spawn_cell)
	for c in land_cells_near(origin + Vector2(128, 96), 6, 64):
		if _horse_clear(c) and (_horse_clear(c+Vector2i.LEFT) or _horse_clear(c+Vector2i.RIGHT) or _horse_clear(c+Vector2i.UP) or _horse_clear(c+Vector2i.DOWN)) and path_any(origin + Vector2(0,64), [c]) != null:
			horse_pos = center_of(c)
			break

var memorials: Array = []
var wild_attack_cd := 0.0
var raid_on := false
var raid_t := 0.0
var raid_wave := 0
var hint_cd := {}
var hint_unread := 0
var hint_log: Array = []
const GATHERABLE := ["wood","stone","iron","coal","copper","gold","emerald","crystal","berries","mushrooms","apples"]
const GATHER_ART:=preload("res://assets/gather_atlas.webp")
const SEAM_ART:=[preload("res://assets/seams_0.png"),preload("res://assets/seams_1.png"),preload("res://assets/seams_2.png")]
const DEPOSITS:=["rock","iron","coal","copper","gold","emerald"]
var mined_cells:={}
const MINERALS:=["rock","iron","coal","copper","gold","emerald","crystal"]

var request_res := ""
var request_left := 0

var wood_plan:Array[int]=[]
var wood_retry:=0.0

func _plan_wood(origin:Vector2i)->void:
	wood_plan.clear()
	wood_retry=time_s+1.5
	var need:=request_left
	for v in villagers:
		if not v.alive or v.prof!="miner": continue
		need-=int(v.carry.get("wood",0))
		if v.goal!="gather" or not v.gdata.has("cell"): continue
		var c:Vector2i=v.gdata.cell
		var obj=obj_at(c)
		if obj!=null and obj.t in ["tree","dead"]:
			wood_plan.append(c.y*map_w+c.x)
			need-=wood_yield(obj)
	if need<=0: return
	var area:=Rect2i(origin-Vector2i(45,45),Vector2i(91,91)).intersection(Rect2i(0,0,map_w,map_h))
	if stronghold!=null:
		var edge:Vector2i=Vector2i.ONE*(stronghold.R-1)
		area=area.intersection(Rect2i(spawn_cell-edge,edge*2+Vector2i.ONE))
	var candidates:Array[int]=[]
	for y in range(area.position.y,area.end.y):
		for x in range(area.position.x,area.end.x):
			var i:=y*map_w+x
			var obj=objs[i]
			if obj==null or revealed[i]==0 or obj.t not in ["tree","dead"] or obj.amt<=0: continue
			if claimed.has(i) or i in wood_plan or float(avoid.get(i,0))>time_s: continue
			candidates.append(origin.distance_squared_to(Vector2i(x,y))*map_w*map_h+i)
	candidates.sort()
	for key in candidates:
		var i:=key%(map_w*map_h)
		wood_plan.append(i)
		need-=wood_yield(objs[i])
		if need<=0: break

static func wood_yield(obj)->int:
	return floori(obj.amt*2.5) if obj.t=="tree" else int(obj.amt)*2

func ordered_tree(pos:Vector2)->Variant:
	var origin:=cell_of(pos)
	for attempt in 2:
		for i in wood_plan:
			var obj=objs[i]
			if claimed.has(i) or obj==null or float(avoid.get(i,0))>time_s: continue
			if maxi(absi(obj.x-origin.x),absi(obj.y-origin.y))<=45: return obj
		if attempt==1 or time_s<wood_retry: break
		_plan_wood(origin)
	return null

func _draw_wood_plan(view:Rect2)->void:
	var scale_factor:=clampf(1.0/camera.zoom.x,0.7,1.55)
	for n in wood_plan.size():
		var i:=wood_plan[n]
		var obj=objs[i]
		if obj==null or revealed[i]==0: continue
		var base:=center_of(Vector2i(obj.x,obj.y))
		if not view.has_point(base): continue
		var tint:=Color("65ffd1") if claimed.has(i) else Color("ffce55")
		var badge:=base-Vector2(0,22)
		draw_arc(base,12,0,TAU,20,Color("261b19"),4.0*scale_factor)
		draw_arc(base,12,0,TAU,20,tint,2.0*scale_factor)
		draw_circle(badge,9*scale_factor,Color("261b19"))
		draw_circle(badge,7.8*scale_factor,tint)
		draw_string(font,badge+Vector2(-9,4)*scale_factor,str(n+1),HORIZONTAL_ALIGNMENT_CENTER,18*scale_factor,roundi(11*scale_factor),Color("281f1b"))

func request_goods(res:String, amount:int)->void:
	request_left = clampi(amount,0,100) if res in GATHERABLE else 0
	request_res = res if request_left>0 else ""
	wood_plan.clear()
	if request_res=="wood":
		var origin:=spawn_cell
		for v in villagers:
			if v.alive and v.prof=="miner":
				origin=cell_of(v.pos)
				break
		_plan_wood(origin)

# Из заказа вычитаем только принятый груз. Для распределения работ
# дополнительно учитываем то, что уже несут и добывают другие шахтёры.
func request_needs_worker()->bool:
	var left:=request_left
	for v in villagers:
		if not v.alive or v.prof!="miner": continue
		left-=int(v.carry.get(request_res,0))
		if v.goal=="mine" and v.gdata.get("res","")==request_res:
			left-=2
		elif v.goal=="gather" and v.gdata.has("cell"):
			var obj=obj_at(v.gdata.cell)
			if obj!=null and G.OBJ[obj.t].res==request_res:
				left-=wood_yield(obj) if obj.t in ["tree","dead"] else mini(obj.amt,G.OBJ[obj.t].yield)
		if left<=0: return false
	return left>0

func delivered_goods(res:String, amount:int)->void:
	if amount<=0 or res!=request_res: return
	request_left=maxi(0,request_left-amount)
	if request_left==0: request_goods("",0)
	if request_left==0: warn("Заказ выполнен · "+str(G.RES_NAME[res]))

var hint_ver := 0
const HINT_LIFE_MS := 360000
const HINT_MAX := 30
var hint_scan_t := 3.0
var assign_t := 2.0
var dead_count := 0
var rng := RandomNumberGenerator.new()
var night_f := 0.0
var tile_tex: Array = []
var warn_cd := 0.0
var frozen := false
var font: Font
var speech_queue:Array[Villager]=[]
var smoke_budget:=0
var bubble_style: StyleBoxFlat


var mist:Node2D
var mist_key:=[]
var terrain:Node2D
var terrain_key:=[]
var perf:={}   # имя -> [микросекунды, вызовы]; читает tests/perf.gd
func _clock(key:String,from:int)->void:
	var row:Array=perf.get(key,[0,0])
	row[0]+=Time.get_ticks_usec()-from
	row[1]+=1
	perf[key]=row
var terrain_view:=Rect2i()
var terrain_revision:=0
# Земля разбита на куски 8x8 клеток: перерисовывается только то, что изменилось, и не всё в один кадр.
const CHUNK:=8
const CHUNKS_PER_FRAME:=5
var chunks:={}          # Vector2i -> {base, over, trees, key, water, painted, dirty, tree_key}
# Вдали деревья, камни и кусты лежат в тех же кусках и не рисуются заново каждый кадр.
const TREE_CHECKS:=14
var chunk_trees:Node2D
var tree_cursor:=0
var chunk_cursor:=0
var chunk_base:Node2D
var water:Node2D
const WaterLayer=preload("res://scripts/water_layer.gd")
var chunk_over:Node2D
var chunk_heat:={}      # Vector2i -> сколько раз вокруг менялся растаявший снег
var chunk_repaints:=0
var meadow:Node2D
var meadow_wait:=0.0

func _ready() -> void:
	mist=Node2D.new()
	add_child(mist)
	mist.draw.connect(_paint_mist)
	terrain=Node2D.new()
	terrain.show_behind_parent=true
	add_child(terrain)
	chunk_base=Node2D.new()
	terrain.add_child(chunk_base)
	water=WaterLayer.new()
	water.world=self
	terrain.add_child(water)
	chunk_over=Node2D.new()
	terrain.add_child(chunk_over)
	chunk_trees=Node2D.new()
	terrain.add_child(chunk_trees)
	meadow=Node2D.new()
	var glow_material:=CanvasItemMaterial.new()
	glow_material.light_mode=CanvasItemMaterial.LIGHT_MODE_UNSHADED
	meadow.material=glow_material
	terrain.add_child(meadow)
	meadow.draw.connect(_paint_meadow)
	font = ThemeDB.fallback_font
	bubble_style = StyleBoxFlat.new()
	bubble_style.bg_color = Color(0.075, 0.09, 0.12, 0.96)
	bubble_style.border_color = Color(0.78, 0.66, 0.43, 0.95)
	bubble_style.set_border_width_all(1)
	bubble_style.set_corner_radius_all(6)
	bubble_style.content_margin_left = 7.0
	bubble_style.content_margin_right = 7.0
	bubble_style.content_margin_top = 5.0
	bubble_style.content_margin_bottom = 5.0
	mod_node = CanvasModulate.new()
	add_child(mod_node)
	for n in G.TILE_TEX:
		tile_tex.append(G.tex(n))
	G.graphics_changed.connect(_refresh_graphics)
	_refresh_graphics()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS


# =================================================================== утилиты
func hour() -> float:
	return fmod(time_s, G.DAY_LEN) / G.DAY_LEN * 24.0


func day_num() -> int:
	return int(time_s / G.DAY_LEN) + 1


func season() -> int:
	return int(time_s / G.DAY_LEN / 3.0) % 4


func is_night() -> bool:
	var h := hour()
	return h >= 22.0 or h < 5.0


func ambient_temp() -> float:
	var h := hour()
	var daily := -5.0 * cos((h - 3.0) / 24.0 * TAU)
	return float(SEASON_BASE[season()]) + daily + float(WEATHER_TEMP.get(weather, 0.0)) + temp_mod


func cell_of(p: Vector2) -> Vector2i:
	return Vector2i(clampi(int(floor(p.x / T)), 0, map_w - 1), clampi(int(floor(p.y / T)), 0, map_h - 1))


func center_of(c: Vector2i) -> Vector2:
	return Vector2(c.x * T + T * 0.5, c.y * T + T * 0.5)


func in_map(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < map_w and c.y < map_h


func motion_tile(p:Vector2)->int:
	var c:=cell_of(p)
	return tiles[c.y*map_w+c.x]

func animal_step_allowed(pos:Vector2,p:Vector2,avoid_shallow:=false)->bool:
	# Test the destination once per movement substep. Only a deep
	# destination needs the source tile (animals may swim out).
	var x:=floori(p.x/T)
	var y:=floori(p.y/T)
	if x<0 or y<0 or x>=map_w or y>=map_h: return false
	var index:=y*map_w+x
	if solid[index]!=0: return false
	var tile:=tiles[index]
	if tile>G.T_SHALLOW: return true
	if tile==G.T_DEEP: return in_deep_px(pos)
	return not avoid_shallow or in_water_px(pos)


func walkable_px(p: Vector2) -> bool:
	var c := Vector2i(int(floor(p.x / T)), int(floor(p.y / T)))
	if not in_map(c):
		return false
	return solid[c.y * map_w + c.x] == 0


func is_shallow_px(p: Vector2) -> bool:
	var c := cell_of(p)
	return tiles[c.y * map_w + c.x] == G.T_SHALLOW


func msg(t: String) -> void:
	message.emit(t)
	add_chat("", t)


var wrecks:=[]
var gem_until:=0.0
var gems:={}
var leaf_cache:={}

func diamond()->Texture2D:
	var tier:=G.texture_slot()
	if not gems.has(tier):
		var n:int=[12,24,36][tier]
		var art_img:=Image.create(n,n,false,Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var u:=(x+0.5)/n-0.5
				var v:=(y+0.5)/n
				var half_width:=0.46-(0.32-v)*0.95 if v<0.32 else (0.94-v)*0.74
				if v<0.11 or absf(u)>half_width: continue
				var tone:=Color("8ffaff") if v<0.32 else (Color("29bfe6") if absf(u)<half_width*0.43 else Color("1477be"))
				if tier>0: tone=tone.lightened(clampf(-u*0.67+0.14,0,0.45))
				if tier==2 and (absf(v-0.32)<0.022 or absf(u+0.15)+absf(v-0.24)<0.09): tone=Color.WHITE
				art_img.set_pixel(x,y,tone)
		gems[tier]=ImageTexture.create_from_image(art_img)
	return gems[tier]

func seasonal_tree(v:int)->Texture2D:
	var epoch:=season()
	var tier:=G.texture_slot()
	var key:=epoch*100+tier*10+v%6
	if leaf_cache.has(key): return leaf_cache[key]
	var original:Texture2D=art.plant(v%6,false) if tier>0 else G.tex("o_oak")
	var img:=original.get_image()
	if img.is_compressed(): img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			var c:=img.get_pixel(x,y)
			if c.a<0.1 or c.g<=c.r*0.93 or c.g<=c.b: continue
			var shade:=clampf(c.g*1.45,0.2,1.0)
			if epoch==3:
				c.a=0.0
			elif epoch==2:
				var hue:Color=[Color("f6bc43"),Color("db6027"),Color("c64729")][(v+x/13+y/14)%3]
				c=Color(hue*shade,c.a)
			elif epoch==0:
				c=c.lerp(Color("a6d25b")*shade,0.42)
			elif tier==2: c=c.lightened(0.055)
			img.set_pixel(x,y,c)
	leaf_cache[key]=ImageTexture.create_from_image(img)
	return leaf_cache[key]

var stones:=[]
const CHAT_LIMIT := 80
var dialogue_id:=0
var chat_log: Array = []
var chat_unread := 0
var chat_ver := 0
var chat_purge_t := 5.0
const CHAT_LIFE_MS := 120000

func hint(key: String, text: String, cd: float = 90.0, subject = null) -> bool:
	# важная подсказка: отдельный стиль в чате, крупный текст на экране и перчатка у кнопки чата
	if time_s < float(hint_cd.get(key, 0.0)):
		return false
	hint_cd[key] = time_s + cd
	# подсказки идут в отдельный чат "Советы", а не в общий и не на экран
	hint_ver += 1
	hint_log.append({"portrait": province.skin(subject) if subject!=null else null, "d": day_num(), "h": hour(), "t": text, "ms": Time.get_ticks_msec()})
	if hint_log.size() > HINT_MAX:
		hint_log.pop_front()
	hint_unread += 1
	hint_posted.emit(text)
	G.sfx("hint")
	return true


const TALK_GAP := 2.5      # настоящих секунд между репликами во время нападения
var talk_wait := 0.0
var attack_t := 0.0
var last_speaker := 0
var speaker_wait := 0.0
var battle_lines: Array = []


func under_attack() -> bool:
	return raid_on or attack_t > 0.0


# Можно ли сейчас заговорить: один за раз, тот же житель не подряд, фраза не повторяется.
func take_turn(v, text: String) -> bool:
	if talk_wait > 0.0 or (v.id == last_speaker and speaker_wait > 0.0) or text in battle_lines:
		return false
	talk_wait = TALK_GAP
	speaker_wait = TALK_GAP * 3.0
	last_speaker = v.id
	battle_lines.append(text)
	if battle_lines.size() > 3:
		battle_lines.pop_front()
	return true


func _talk_clock(delta: float) -> void:
	talk_wait = maxf(0.0, talk_wait - delta)
	speaker_wait = maxf(0.0, speaker_wait - delta)
	attack_t = maxf(0.0, attack_t - delta)


func log_say(v, text: String) -> void:
	# Не засоряем чат одинаковыми репликами одного жителя.
	if str(v.get("last_say")) == text and time_s - float(v.get("last_say_t")) < 90.0:
		return
	v.last_say = text
	v.last_say_t = time_s
	add_chat(v.vname, text)


func _hint_scan(dt: float) -> void:
	hint_scan_t -= dt
	if hint_scan_t > 0.0:
		return
	hint_scan_t = 4.0
	for v in villagers:
		if not v.alive:
			continue
		var nm: String = v.vname
		var fem: bool = v.female
		if v.hunger < 28.0:
			if food_total() < 6:
				if hint("food_" + str(v.id), "СРОЧНО НУЖНА ЕДА! %s голодает, а на складе пусто. Постройте ферму, отправьте охотников и добытчиков, испеките хлеб на костре." % nm, 100.0, v):
					return
			elif hint("hungry_" + str(v.id), "%s очень %s. Еда на складе есть: пусть сходит поесть (или приготовьте хлеб на костре)." % [nm, "голодна" if fem else "голоден"], 140.0, v):
				return
		if v.hp < Villager.MAXHP * 0.45:
			var cure := ""
			if get_stock("medicine") <= 0:
				cure = " Срочно нужно ЛЕКАРСТВО: Склад → Крафт → Лекарство (ягоды и грибы, костёр) и еда."
			else:
				cure = " На складе есть лекарство, пусть отдохнёт дома и поест."
			if hint("hurt_" + str(v.id), "%s тяжело %s!%s" % [nm, "ранена" if fem else "ранен", cure], 120.0, v):
				return
		if G.WANT_TOOLS_ALL.has(str(v.prof)):
			for tl in G.WANT_TOOLS_ALL[str(v.prof)]:
				if not v.tools.has(tl):
					var how := "Склад → Крафт → %s." % str(G.RES_NAME.get(tl, tl))
					if not has_station("workshop"):
						how = "Постройте мастерскую, затем создайте в Крафте: %s." % str(G.RES_NAME.get(tl, tl))
					if hint("tool_%s_%s" % [str(v.prof), tl], "%s (%s): нужен инструмент - %s. %s Без него работа идёт медленнее." % [nm, str(G.PROF_NAME[v.prof]), str(G.RES_NAME.get(tl, tl)), how], 180.0, v):
						return
		if v.energy < 15.0 and int(v.home) == 0:
			if hint("sleep_" + str(v.id), "%s %s и спит на земле. Постройте дом: в нём сон лечит и согревает." % [nm, "вымотана" if fem else "вымотан"], 150.0, v):
				return
		if v.warmth < 25.0:
			if hint("cold_" + str(v.id), "%s замерзает! Нужен костёр рядом и дрова. Постройте дом." % nm, 120.0, v):
				return
		if v.thirst < 18.0:
			if hint("thirst_" + str(v.id), "%s хочет пить. Постройте колодец или стройте рядом с водой." % nm, 120.0, v):
				return


# Only spoken lines belong to the save. Event timestamps use process uptime.
func _saved_dialogues() -> Array:
	var rows := []
	for m in chat_log:
		if m.has("dialogue"):
			rows.append([m.dialogue,m.d,m.h,m.w,m.t])
	return rows


func _restore_dialogues(data:Dictionary) -> void:
	conversation.clear()
	chat_log.clear()
	chat_ver+=1
	chat_unread=0
	chat_purge_t=3.0
	dialogue_id=0
	var rows=data.get("dialogues",[])
	if not rows is Array: return
	for row in rows.slice(maxi(0,rows.size()-CHAT_LIMIT)):
		if not row is Array or row.size()!=5: continue
		if not (typeof(row[0]) in [TYPE_INT,TYPE_FLOAT] and typeof(row[1]) in [TYPE_INT,TYPE_FLOAT] and typeof(row[2]) in [TYPE_INT,TYPE_FLOAT]): continue
		if not row[3] is String or not row[4] is String or row[4].is_empty(): continue
		if int(row[0])<=dialogue_id or int(row[1])<1 or float(row[2])<0 or float(row[2])>=24: continue
		dialogue_id=int(row[0])
		chat_log.append({"dialogue":dialogue_id,"d":int(row[1]),"h":float(row[2]),"w":row[3],"t":row[4],"ms":0})
	if typeof(data.get("dialogue_id")) in [TYPE_INT,TYPE_FLOAT]:
		dialogue_id=maxi(dialogue_id,int(data.dialogue_id))


static func repeat_key(line:String)->String:
	if line.begins_with("Готово: "): return line.get_slice(" (на складе",0)
	if line.contains(": приказ в очереди ("): return line.get_slice(" (",0)
	return ""

func add_chat(who: String, text: String) -> void:
	var key:=repeat_key(text)
	if who=="" and key!="" and not chat_log.is_empty():
		var prev:Dictionary=chat_log.back()
		var now:=Time.get_ticks_msec()
		if prev.get("key","")==key and now-int(prev.ms)<8000:
			prev.n+=1
			prev.t=text+" ×"+str(prev.n)
			prev.ms=now
			prev.h=hour()
			chat_ver+=1
			return
	chat_ver += 1
	chat_log.append({"key":key,"n":1,"d": day_num(), "h": hour(), "w": who, "t": text, "ms": Time.get_ticks_msec()})
	if chat_log.size() > CHAT_LIMIT:
		chat_log.pop_front()
	chat_unread = mini(chat_log.size(),chat_unread+1)


func _voice(v, angry: bool, line: String = "") -> void:
	var g := "vf" if v.female else "vm"
	var nm := ""
	if angry:
		nm = g + "_angry"
	elif line.ends_with("?"):
		nm = "%s_q%d" % [g, rng.randi_range(1, 2)]
	elif line.ends_with("!"):
		nm = g + "_exc"
	else:
		var r := rng.randf()
		if r < 0.08:
			nm = g + "_laugh"
			v.set_emote("happy", 2.5)
		elif r < 0.15:
			nm = g + "_hm"
		elif r < 0.073:
			nm = g + "_sigh"
		else:
			nm = "%s%d" % [g, 1 + (int(v.voice) + rng.randi_range(0, 3)) % 8]
	sfx_at(v.pos, nm, float(v.vpitch))


const Dialogues = preload("res://scripts/dialogues.gd")
var conversation := {}
var recent_topics: Array = []
var talk_check := 0.25

func _choose_scene(v) -> Array:
	var tags := [str(v.prof), weather]
	if is_night():
		tags.append("night")
	if food_total() < 12:
		tags.append("food")
	if get_stock("wood") < 10:
		tags.append("wood")
	if raid_wave > 0:
		tags.append("peace")
	var contextual: Array = []
	for tag in tags:
		for scene in Dialogues.SCENES.get(tag, []):
			if not recent_topics.has(scene[0]):
				contextual.append(scene)
	var pool: Array = []
	for scene in Dialogues.SCENES.any + Dialogues.DISPUTES:
		if not recent_topics.has(scene[0]):
			pool.append(scene)
	if not contextual.is_empty() and rng.randf() < 0.55:
		pool = contextual
	var lines: Array = pool[rng.randi() % pool.size()]
	recent_topics.append(lines[0])
	if recent_topics.size() > 20:
		recent_topics.pop_front()
	return lines


func _can_pause(v) -> bool:
	return v.alive and not v.inside and v.hp >= 60.0 and v.hunger >= 38.0 and v.thirst >= 35.0 and v.warmth >= 32.0 and v.energy >= 22.0 and v.order.is_empty() and v.order_q.is_empty() and not in_water_px(v.pos)


func _close_pair(v, o) -> bool:
	if raid_on or v == o or v.pos.distance_to(o.pos) > 52.0:
		return false
	for i in range(1, 7):
		var point: Vector2 = v.pos.lerp(o.pos, float(i) / 7.0)
		if not walkable_px(point) or in_water_px(point):
			return false
	return _can_pause(v) and _can_pause(o) and nearest_hostile(v.pos, 170.0) == null and nearest_hostile(o.pos, 170.0) == null


func _free_to_chat(v) -> bool:
	return v.state == "rest" and v.rest_left >= 6.0 and v.chat_cd <= 0.0 and v.say_t <= 0.0


func start_chat(v, o) -> bool:
	if not conversation.is_empty() or not _close_pair(v, o):
		return false
	for actor in [v, o]:
		if not _free_to_chat(actor):
			return false
	var lines := _choose_scene(v)
	dialogue_id+=1
	conversation = {"id":dialogue_id,"pair": [v, o], "lines": lines, "index": 0, "wait": 0.25}
	for actor in [v, o]:
		actor.goal = ""
		actor.state = "talk"
		actor.act = "Беседует с " + str(o.vname if actor == v else v.vname)
		actor.chat_cd = 95.0
		actor.emote_t = 0.0
		actor.say = ""
	_face_pair(v, o)
	return true


func _face_pair(v, o) -> void:
	var d: Vector2 = o.pos - v.pos
	if absf(d.x) >= absf(d.y):
		v.dir = 3 if d.x >= 0.0 else 2
		o.dir = 5 - v.dir
	else:
		v.dir = 0 if d.y > 0.0 else 1
		o.dir = 1 - v.dir


func _end_chat() -> void:
	for actor in conversation.pair:
		if conversation.lines.has(actor.say):
			actor.say_t = 0.0
			actor.say = ""
		if actor.alive and actor.state == "talk":
			if raid_on or not _can_pause(actor) or nearest_hostile(actor.pos, 170.0) != null:
				actor._idle(0.0)
			else:
				actor.state = "rest"
				actor.act = "Отдыхает"
	conversation.clear()
	talk_check = 4.0


func _update_chat(dt: float) -> void:
	if conversation.is_empty():
		talk_check -= dt
		if talk_check > 0.0 or raid_on:
			return
		talk_check = 0.6
		for i in range(villagers.size() - 1, -1, -1):
			var v = villagers[i]
			if not _free_to_chat(v):
				continue
			for o in villagers:
				if o != v and _free_to_chat(o) and start_chat(v, o):
					return
		return
	var a = conversation.pair[0]
	var b = conversation.pair[1]
	if a.state != "talk" or b.state != "talk" or not _close_pair(a, b):
		_end_chat()
		return
	conversation.wait -= real_dt(dt)
	if conversation.wait > 0.0:
		return
	var i := int(conversation.index)
	if i >= conversation.lines.size():
		a.add_skill(a.prof, 0.04)
		b.add_skill(b.prof, 0.04)
		_end_chat()
		return
	var speaker = conversation.pair[i % 2]
	var listener = conversation.pair[1 - i % 2]
	var line: String = conversation.lines[i]
	var duration := clampf(1.35 + line.length() * 0.046, 2.0, 4.0)
	duration = minf(duration, maxf(0.5, (minf(a.rest_left, b.rest_left) - 0.18) / (conversation.lines.size() - i) - 0.32))
	speaker.bubble(line, duration, false)
	if i==0:
		add_chat("Беседа №%d · %s и %s"%[conversation.id,a.vname,b.vname],"")
		conversation.entry=chat_log.back()
		conversation.entry.dialogue=conversation.id
	if conversation.has("entry"):
		conversation.entry.t+=("\n" if i>0 else "")+str(speaker.vname)+" — "+line
		chat_ver+=1
	speaker.set_emote("talk", duration)
	listener.emote_t = 0.0
	_voice(speaker, i < 2 and Dialogues.DISPUTES.has(conversation.lines), line)
	conversation.index = i + 1
	conversation.wait = duration + 0.22


func warn(t: String) -> void:
	if warn_cd <= 0.0:
		warn_cd = 25.0
		msg(t)


const DAMAGE_INK:=Color("ff3446")
const SHARDS:={"rock":Color("d3dae2"),"iron":Color("86bcf5"),"copper":Color("ff833f"),"coal":Color("353142"),"gold":Color("ffda19"),"emerald":Color("30ff8d"),"crystal":Color("cc77ff")}

func damage_fx(unit,amount:float)->void:
	if amount<=0: return
	fx_text(unit.pos,unit.loss.format_loss(amount),DAMAGE_INK)
	fxs.back()["impact"]=unit.pos

func fx_text(p: Vector2, t: String, c: Color) -> void:
	fxs.append({"p": p + Vector2(0, -22), "t": 1.6, "txt": t, "c": c})


func sfx_at(p: Vector2, name: String, pitch: float = 0.0) -> void:
	if camera == null:
		return
	var d := camera.get_screen_center_position().distance_to(p)
	if d < 900.0:
		G.sfx(name, clampf(1.0 - d / 1000.0, 0.15, 1.0), pitch)


func real_dt(dt: float) -> float:
	# стройка и улучшения идут по обычным секундам, даже если игра ускорена
	return dt / maxf(1.0, speed)


func get_stock(r: String) -> int:
	return int(stock.get(r, 0))


func take_stock(r: String, n: int) -> bool:
	if get_stock(r) >= n:
		stock[r] = get_stock(r) - n
		return true
	return false


func stock_cap() -> int:
	var cap := 0
	for b in buildings.values():
		if b.done:
			if b.type == "campfire":
				cap += 180 + 90 * (int(b.lvl) - 1)
			elif b.type == "storage":
				cap += 360 + 180 * (int(b.lvl) - 1)
	return maxi(cap, 40)


func add_stock(r: String, n: int) -> int:
	var cur := get_stock(r)
	var a := clampi(stock_cap() - cur, 0, n)
	stock[r] = cur + a
	return a


func food_total() -> int:
	var n := 0
	for f in G.FOOD_VAL:
		n += get_stock(f)
	return n


func get_building(id: int) -> Variant:
	return buildings.get(id, null)


func obj_at(c: Vector2i) -> Variant:
	if not in_map(c):
		return null
	return objs[c.y * map_w + c.x]


func footprint_cells(b: Dictionary) -> Array:
	var out: Array = []
	for dy in int(b.sy):
		for dx in int(b.sx):
			out.append(Vector2i(int(b.x) + dx, int(b.y) + dy))
	return out


func access_cells(b: Dictionary) -> Array:
	var out: Array = []
	for dy in range(-1, int(b.sy) + 1):
		for dx in range(-1, int(b.sx) + 1):
			if dx >= 0 and dx < int(b.sx) and dy >= 0 and dy < int(b.sy):
				continue
			out.append(Vector2i(int(b.x) + dx, int(b.y) + dy))
	return out


func entrance(b: Dictionary) -> Vector2i:
	var c := Vector2i(int(b.x), int(b.y))
	var size := Vector2i(int(b.sx), int(b.sy))
	match int(b.get("rot", 0)):
		1: return c + Vector2i(-1, size.y / 2)
		2: return c + Vector2i(size.x / 2, -1)
		3: return c + Vector2i(size.x, size.y / 2)
	return c + Vector2i(size.x / 2, size.y)


func work_path(pos: Vector2, b: Dictionary) -> Variant:
	var front := entrance(b)
	var path = path_any(pos, [front])
	return path if path != null else path_any(pos, access_cells(b))


func target_cells(c: Vector2i) -> Array:
	var out: Array = [c]
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if dx != 0 or dy != 0:
				out.append(c + Vector2i(dx, dy))
	return out


func _set_blocked(c: Vector2i, on: bool) -> void:
	terrain_revision+=1
	var i := c.y * map_w + c.x
	solid[i] = 1 if on else 0
	if astar_ready:
		paths_cache.clear()
		astar.set_point_solid(c, on)


# =================================================================== пути
func _cell_weight(i: int) -> float:
	if tiles[i] == G.T_DEEP:
		return 200.0
	if tiles[i] == G.T_SHALLOW:
		return 8.0
	var o = objs[i]
	if o != null and (o.t == "tree" or o.t == "dead"):
		return 2.5
	return 1.0


func in_water_px(p: Vector2) -> bool:
	var c := cell_of(p)
	return in_map(c) and tiles[c.y * map_w + c.x] <= G.T_SHALLOW


func in_deep_px(p: Vector2) -> bool:
	var c := cell_of(p)
	return in_map(c) and tiles[c.y * map_w + c.x] == G.T_DEEP


func nearest_land_px(p: Vector2) -> Variant:
	var c := cell_of(p)
	for r in range(1, 16):
		var best = null
		var bd := 1e9
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var n := c + Vector2i(dx, dy)
				if in_map(n) and tiles[n.y * map_w + n.x] > G.T_SHALLOW and solid[n.y * map_w + n.x] == 0 and bgrid[n.y * map_w + n.x] == 0:
					var d := float(dx * dx + dy * dy)
					if d < bd:
						bd = d
						best = n
		if best != null:
			return center_of(best)
	return null


func land_cells_near(p: Vector2, rad: int = 10, limit: int = 8) -> Array:
	# несколько ближайших свободных клеток суши (для пути к берегу через A*)
	var c := cell_of(p)
	var found: Array = []
	for dy in range(-rad, rad + 1):
		for dx in range(-rad, rad + 1):
			var n := c + Vector2i(dx, dy)
			if in_map(n):
				var i := n.y * map_w + n.x
				if tiles[i] > G.T_SHALLOW and solid[i] == 0 and bgrid[i] == 0:
					found.append(n)
	found.sort_custom(func(a, b): return (a - c).length_squared() < (b - c).length_squared())
	if found.size() > limit:
		found.resize(limit)
	return found


func _free_neighbor(c: Vector2i) -> Variant:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var n := c + Vector2i(dx, dy)
			if in_map(n) and solid[n.y * map_w + n.x] == 0:
				return n
	return null


const MAX_FORD := 3

func _astar_path(from: Vector2i, to: Vector2i) -> PackedVector2Array:
	var key:=Vector3i(from.y*map_w+from.x,to.y*map_w+to.x,int(guard_query))
	if paths_cache.has(key): return paths_cache[key].duplicate()
	var result:=_compute_route(from,to)
	if paths_cache.size()>=512: paths_cache.clear()
	paths_cache[key]=result.duplicate()
	return result

func _compute_route(from: Vector2i, to: Vector2i) -> PackedVector2Array:
	var out := PackedVector2Array()
	var f := from
	if solid[f.y * map_w + f.x] == 1:
		var nb = _free_neighbor(f)
		if nb == null:
			return out
		f = nb
		out.append(center_of(f))
	var p = astar.get_id_path(f, to)
	if p.is_empty():
		return PackedVector2Array()
	# Через глубокую воду не ходим: иначе житель тонет, выбирается и идёт тем же путём снова.
	# Разрешено только выбраться из неё, если путь начинается в глубине.
	# Один проход сохраняет оба ограничения: выход из глубины и короткий брод.
	var left_deep:=false
	var on_land:=false
	var run:=0
	for k in p.size():
		var pc:Vector2i=p[k]
		var tile:=tiles[pc.y*map_w+pc.x]
		if tile==G.T_DEEP:
			if left_deep: return PackedVector2Array()
		else: left_deep=true
		if tile>G.T_SHALLOW:
			on_land=true
			run=0
		elif on_land:
			run+=1
			if run>MAX_FORD: return PackedVector2Array()
		if k>0: out.append(center_of(pc))
	if p.size() == 1 and out.is_empty():
		out.append(center_of(to))
	return out


# Только на время синхронного запроса маршрута бойца. До возврата из функции восстанавливаем обе карты.
func guard_path(pos: Vector2, cell: Vector2i):
	for gate in alarm_gates:
		astar.set_point_solid(Vector2i(gate.x,gate.y),false)
		solid[gate.y*map_w+gate.x]=0
	guard_query=true
	var route=path_any(pos,[cell])
	guard_query=false
	for gate in alarm_gates:
		astar.set_point_solid(Vector2i(gate.x,gate.y),raid_on)
		solid[gate.y*map_w+gate.x]=1
	return route


func path_any(pos: Vector2, cands: Array) -> Variant:
	var from := cell_of(pos)
	var list: Array = []
	for c in cands:
		if in_map(c) and solid[c.y * map_w + c.x] == 0:
			list.append(c)
	if list.is_empty():
		return null
	list.sort_custom(func(a, b): return (a - from).length_squared() < (b - from).length_squared())
	var tries := 0
	for c in list:
		if c == from:
			return PackedVector2Array([center_of(c)])
		var p := _astar_path(from, c)
		if p.size() > 0:
			return p
		tries += 1
		if tries >= 4:
			break
	return null


# =================================================================== генерация
func _quantile(arr: PackedFloat32Array, q: float) -> float:
	var c := arr.duplicate()
	c.sort()
	return c[int(q * (c.size() - 1))]


# Разорвать взаимные ссылки перед заменой мира и перед его удалением.
func drop_links() -> void:
	_buckets.clear()
	_bucket_count = -1
	for a in animals: a.unlink()
	for v in villagers:
		v.hunt_target = null
		v.herd_beast = null


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		drop_links()


func new_world(sd: int, endless := false, garrisoned := false, level := 1, wide:=false) -> void:
	set_dimensions(wide)
	story={}
	hint_log.clear()
	_restore_dialogues({})
	request_goods("",0)
	difficulty=clampi(level,0,2)
	won=false
	drop_links()
	auto_build = false
	restore_order = false
	stronghold=null
	seed_val = sd
	rng.seed = sd
	_alloc()
	_gen_terrain()
	if wide: wilds.shape_land(self)
	_gen_objects()
	if endless:
		stronghold=preload("res://scripts/stronghold.gd").new(self)
		stronghold.foundation()
	_finish_setup()
	_gen_animals()
	if endless:
		animals=animals.filter(func(a): return not stronghold.inside(cell_of(a.pos),3))
		if garrisoned: stronghold.start()   # готовая крепость нужна проверкам
		else: stronghold.found_village()
	else:
		_start_settlement()
	_pasture()
	province.setup(self,{})
	_plant_apples()
	_restock_flock()
	_root_plants()
	wilds.setup(self,{})

# После окончательной раскладки шахт и ресурсов. Не меняет последовательность генератора.
func _root_plants()->void:
	for i in objs.size():
		if tiles[i]!=G.T_STONE: continue
		var plant=objs[i]
		if plant==null or plant.t not in ["tree","bush","mush","dead"]: continue
		var home:=Vector2i(i%map_w,i/map_w)
		for r in range(1,13):
			if objs[i]==null: break
			for y in range(home.y-r,home.y+r+1):
				if objs[i]==null: break
				for x in range(home.x-r,home.x+r+1):
					if maxi(absi(x-home.x),absi(y-home.y))!=r or not _cell_free(x,y): continue
					var j:=y*map_w+x
					if tiles[j] not in [G.T_GRASS,G.T_DARK,G.T_DIRT]: continue
					if stronghold!=null and stronghold.streets.has(Vector2i(x,y)): continue
					objs[j]=plant
					plant.x=x
					plant.y=y
					objs[i]=null
					if regrowth_cells.erase(i): regrowth_cells[j]=true
					break
		# Широкие каменные гряды: свободной земли рядом может не быть, тогда земля под растением.
		if map_w!=W and objs[i]!=null: tiles[i]=G.T_DIRT

func _alloc() -> void:
	wilds.sites.clear()
	wilds.decor.clear()
	wilds.colors.clear()
	wilds.corners.clear()
	wilds.zones.clear()
	mined_cells.clear()
	stones.clear()
	wrecks.clear()
	frozen=false
	_clear_chunks()
	thaw.clear()
	leaf_litter = 0.0
	if foliage != null: foliage.bits.clear()
	heat_sources.clear()
	warmth_tick=0
	bear_year=-1
	var n := map_w * map_h
	tiles.resize(n)
	tvar.resize(n)
	revealed.resize(n)
	solid.resize(n)
	bgrid.resize(n)
	regrowth_cells.clear()
	objs.resize(n)
	for i in n:
		objs[i] = null
		_trees_changed(i)


func _noise(sd: int, freq: float, oct: int) -> FastNoiseLite:
	var nz := FastNoiseLite.new()
	nz.seed = sd
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.frequency = freq
	nz.fractal_type = FastNoiseLite.FRACTAL_FBM
	nz.fractal_octaves = oct
	return nz


func _gen_terrain() -> void:
	var n := map_w * map_h
	var ne := _noise(seed_val, 0.03, 4)
	var nm := _noise(seed_val + 101, 0.05, 3)
	var nr := _noise(seed_val + 202, 0.018, 2)
	var nf := _noise(seed_val + 303, 0.09, 1)
	var ev := PackedFloat32Array()
	var mv := PackedFloat32Array()
	var rv := PackedFloat32Array()
	var fv := PackedFloat32Array()
	ev.resize(n)
	mv.resize(n)
	rv.resize(n)
	fv.resize(n)
	for y in map_h:
		for x in map_w:
			var i := y * map_w + x
			ev[i] = ne.get_noise_2d(x, y)
			mv[i] = nm.get_noise_2d(x, y)
			rv[i] = absf(nr.get_noise_2d(x, y))
			fv[i] = nf.get_noise_2d(x, y)
	var q_deep := _quantile(ev, 0.10)
	var q_shal := _quantile(ev, 0.14)
	var q_sand := _quantile(ev, 0.17)
	var q_rock := _quantile(ev, 0.81)
	var q_mount := _quantile(ev, 0.88)
	var q_forest := _quantile(mv, 0.60)
	var q_rdeep := _quantile(rv, 0.035)
	var q_rshal := _quantile(rv, 0.065)
	var q_ford := _quantile(fv, 0.70)
	for y in map_h:
		for x in map_w:
			var i := y * map_w + x
			var e: float = ev[i]
			var edge := mini(mini(x, y), mini(map_w - 1 - x, map_h - 1 - y))
			if edge < 7:
				e -= float(7 - edge) * 0.07
			var d := Vector2(x - spawn_cell.x, y - spawn_cell.y).length()
			var t: int = G.T_GRASS
			if e < q_deep:
				t = G.T_DEEP
			elif e < q_shal:
				t = G.T_SHALLOW
			elif e < q_sand:
				t = G.T_SAND
			elif ev[i] > q_mount:
				t = G.T_STONE
			elif ev[i] > q_rock:
				t = G.T_DIRT
			else:
				t = G.T_DARK if mv[i] > q_forest else G.T_GRASS
			if d > 10.0 and t != G.T_STONE and edge >= 3:
				if rv[i] < q_rdeep:
					t = G.T_SHALLOW if fv[i] > q_ford else G.T_DEEP
				elif rv[i] < q_rshal and t != G.T_DEEP:
					t = G.T_SHALLOW
			if edge < 3:
				t = G.T_DEEP
			if d < 9.0:
				t = G.T_GRASS
			tiles[i] = t
			tvar[i] = rng.randi() % 4
	# песок у берегов
	for y in range(1, map_h - 1):
		for x in range(1, map_w - 1):
			var i2 := y * map_w + x
			var t2 := int(tiles[i2])
			if t2 == G.T_GRASS or t2 == G.T_DARK:
				if tiles[i2 - 1] <= G.T_SHALLOW or tiles[i2 + 1] <= G.T_SHALLOW or tiles[i2 - map_w] <= G.T_SHALLOW or tiles[i2 + map_w] <= G.T_SHALLOW:
					if rng.randf() < 0.75 and Vector2(x - spawn_cell.x, y - spawn_cell.y).length() > 9.0:
						tiles[i2] = G.T_SAND


func _put(cx: int, cy: int, t: String, v: int = -1) -> void:
	var i := cy * map_w + cx
	var o := {"t": t, "x": cx, "y": cy, "amt": int(G.OBJ[t].amt), "v": (v if v >= 0 else rng.randi() % 6), "rg": 0.0}
	objs[i] = o
	if t=="bush" or t=="mush": regrowth_cells[i]=true
	if bool(G.OBJ[t].solid):
		solid[i] = 1


# Яблони: несколько деревьев у поселения. Свой генератор случайных чисел: остальной мир не меняется.
func _plant_apples() -> void:
	var gen := RandomNumberGenerator.new()
	gen.seed = seed_val ^ 0xA991E
	var reach := 15.0 if stronghold == null else float(stronghold.R - 3)
	var doors := {}
	for b in buildings.values():
		doors[entrance(b)] = true
	for v in villagers:
		doors[v.cell()] = true
	var planted := 0
	for attempt in 900:
		if planted >= 9: break
		var spot := Vector2.from_angle(gen.randf() * TAU) * gen.randf_range(6.0, reach)
		var c := spawn_cell + Vector2i(roundi(spot.x), roundi(spot.y))
		if not _cell_free(c.x, c.y) or doors.has(c): continue
		var i := c.y * map_w + c.x
		if int(tiles[i]) != G.T_GRASS and int(tiles[i]) != G.T_DARK: continue
		if stronghold != null and stronghold.streets.has(c): continue
		_put(c.x, c.y, "apple", gen.randi() % 6)
		objs[i].amt = 4 if season() == 2 else 0
		_trees_changed(i)
		planted += 1

# Плоды есть только осенью. Вызывается в момент смены сезона, не каждый кадр.
func _season_apples() -> void:
	var amt := 4 if season() == 2 else 0
	for o in objs:
		if o != null and o.t == "apple":
			o.amt = amt

func _cell_free(cx: int, cy: int) -> bool:
	if cx < 2 or cy < 2 or cx >= map_w - 2 or cy >= map_h - 2:
		return false
	var i := cy * map_w + cx
	return objs[i] == null and tiles[i] > G.T_SHALLOW and solid[i] == 0 and bgrid[i] == 0


func _scatter_near(t: String, count: int, rmin: float, rmax: float) -> void:
	for k in count:
		for tr in 40:
			var ang := rng.randf() * TAU
			var r := rng.randf_range(rmin, rmax)
			var cx := spawn_cell.x + int(cos(ang) * r)
			var cy := spawn_cell.y + int(sin(ang) * r)
			if _cell_free(cx, cy):
				_put(cx, cy, t)
				break


func _gen_objects() -> void:
	for y in range(3, map_h - 3):
		for x in range(3, map_w - 3):
			var i := y * map_w + x
			if objs[i] != null:
				continue
			var d := Vector2(x - spawn_cell.x, y - spawn_cell.y).length()
			if d < 6.0:
				continue
			var t := int(tiles[i])
			var r := rng.randf()
			match t:
				TL_GRASS:
					if r < 0.045:
						_put(x, y, "tree")
					elif r < 0.060:
						_put(x, y, "bush")
					elif r < 0.068:
						_put(x, y, "mush")
					elif r < 0.071:
						_put(x, y, "rock")
				TL_DARK:
					if r < 0.42:
						if rng.randf() < 0.08:
							_put(x, y, "dead")
						else:
							_put(x, y, "tree")
					elif r < 0.435:
						_put(x, y, "mush")
					elif r < 0.445:
						_put(x, y, "bush")
					elif r < 0.448:
						_put(x, y, "rock")
				TL_DIRT:
					if r < 0.018:
						_put(x, y, "rock")
					elif r >=0.05 and r < 0.08:
						_put(x, y, "dead")
					elif r >=0.08 and r < 0.084:
						_put(x, y, "iron")
				TL_STONE:
					if r < 0.025:
						_put(x, y, "rock")
					elif r < 0.046:
						_put(x, y, "iron")
					elif r < 0.058:
						_put(x, y, "coal")
					elif r < 0.21:
						# Preserve the variant draw consumed by the previous generator.
						rng.randi()
					elif r >=0.255 and r < 0.261:
						_put(x, y, "crystal")
				TL_SAND:
					if r < 0.004:
						_put(x, y, "rock")
	# гарантированные ресурсы у старта
	_scatter_near("tree", 16, 6.5, 12.0)
	_scatter_near("bush", 7, 5.5, 10.0)
	_scatter_near("mush", 4, 6.0, 11.0)
	_scatter_near("rock", 5, 6.5, 11.0)
	_gen_outcrop()
	_gen_ruins()
	_gen_caves()


func _gen_outcrop() -> void:
	var cands := [Vector2i(-13, -7), Vector2i(13, -8), Vector2i(-12, 9), Vector2i(12, 10), Vector2i(0, -15), Vector2i(0, 15)]
	for off in cands:
		var c: Vector2i = spawn_cell + off
		var t := int(tiles[c.y * map_w + c.x])
		if t == G.T_GRASS or t == G.T_DARK or t == G.T_DIRT:
			for dy in range(-3, 4):
				for dx in range(-3, 4):
					if Vector2(dx, dy).length() <= 3.4:
						var i := (c.y + dy) * map_w + c.x + dx
						if tiles[i] > G.T_SHALLOW:
							tiles[i] = G.T_DIRT
							objs[i] = null
							_trees_changed(i)
							solid[i] = 0
			for k in 8:
				var cc := c + Vector2i(rng.randi_range(-3, 3), rng.randi_range(-3, 3))
				if _cell_free(cc.x, cc.y):
					_put(cc.x, cc.y, "rock")
			for k in 5:
				var cc2 := c + Vector2i(rng.randi_range(-3, 3), rng.randi_range(-3, 3))
				if _cell_free(cc2.x, cc2.y):
					_put(cc2.x, cc2.y, "iron")
			for k in 4:
				var cc3 := c + Vector2i(rng.randi_range(-3, 3), rng.randi_range(-3, 3))
				if _cell_free(cc3.x, cc3.y):
					_put(cc3.x, cc3.y, "coal")
			return


func _gen_ruins() -> void:
	var made := 0
	var tries := 0
	var centers: Array = []
	while made < 6 and tries < 600:
		tries += 1
		var c := Vector2i(rng.randi_range(14, map_w - 15), rng.randi_range(14, map_h - 15))
		if Vector2(c - spawn_cell).length() < 24.0:
			continue
		var ok := true
		for o in centers:
			if Vector2(c - o).length() < 22.0:
				ok = false
		if not ok:
			continue
		var t0 := int(tiles[c.y * map_w + c.x])
		if t0 != G.T_GRASS and t0 != G.T_DARK and t0 != G.T_DIRT:
			continue
		centers.append(c)
		made += 1
		for dy in range(-5, 6):
			for dx in range(-5, 6):
				var x := c.x + dx
				var y := c.y + dy
				var i := y * map_w + x
				if tiles[i] <= G.T_SHALLOW or tiles[i] == G.T_STONE:
					continue
				if Vector2(dx, dy).length() < 5.2:
					tiles[i] = G.T_COBBLE if rng.randf() < 0.5 else G.T_DIRT
					objs[i] = null
					_trees_changed(i)
					solid[i] = 0
		var placed: Array = []
		var nh := rng.randi_range(3, 5)
		for k in nh:
			for tr in 20:
				var cc := c + Vector2i(rng.randi_range(-4, 4), rng.randi_range(-4, 4))
				var near := false
				for pp in placed:
					if absi(pp.x - cc.x) < 3 and absi(pp.y - cc.y) < 3:
						near = true
				if not near and _cell_free(cc.x, cc.y):
					_put(cc.x, cc.y, "ruin")
					placed.append(cc)
					break
		for k in 7:
			var cw := c + Vector2i(rng.randi_range(-4, 4), rng.randi_range(-4, 4))
			if _cell_free(cw.x, cw.y):
				_put(cw.x, cw.y, "ruinwall")


func _gen_caves() -> void:
	var cands: Array = []
	for y in range(8, map_h - 8):
		for x in range(8, map_w - 8):
			var i := y * map_w + x
			if tiles[i] == G.T_STONE and objs[i] == null:
				if tiles[i - 1] != G.T_STONE or tiles[i + 1] != G.T_STONE or tiles[i - map_w] != G.T_STONE or tiles[i + map_w] != G.T_STONE:
					if Vector2(x - spawn_cell.x, y - spawn_cell.y).length() > 20.0:
						cands.append(Vector2i(x, y))
	cands.shuffle()
	var chosen: Array = []
	for c in cands:
		var ok := true
		for o in chosen:
			if Vector2(c - o).length() < 16.0:
				ok = false
		if ok:
			chosen.append(c)
			_put(c.x, c.y, "cave", 0)
		if chosen.size() >= 7:
			break


func _biome_ok(kind: String, t: int, d: float) -> bool:
	match kind:
		"wolf":
			return d >= 24.0 and (t == G.T_DARK or t == G.T_GRASS)
		"bear":
			return d >= 32.0 and (t == G.T_DARK or t == G.T_STONE)
		"boar":
			return d >= 14.0 and (t == G.T_DARK or t == G.T_DIRT)
		"fox":
			return d >= 12.0 and (t == G.T_DARK or t == G.T_GRASS)
		"sheep", "ram":
			return d >= 9.0 and t == G.T_GRASS
		"deer":
			return d >= 11.0 and (t == G.T_DARK or t == G.T_GRASS)
		_:
			return d >= 11.0 and (t == G.T_GRASS or t == G.T_DARK)


# Наземные звери: в 4 раза больше прежнего. Морские и птицы - в province.restock(), без изменений.
const ANIMAL_TARGET := {"deer": 96, "rabbit": 88, "fox": 36, "sheep": 56, "ram": 24, "boar": 36, "wolf": 44, "bear": 20,"hen":5,"rooster":2,"goat":4}

# Пространственный индекс зверей: поиск добычи и угрозы смотрит только соседние участки.
const BUCKET := 192.0
var _buckets := {}
var _bucket_count := -1
var _bucket_t := 0.0

# погибший зверь не должен оставаться в индексе
func _forget_buckets() -> void:
	target_count=-1
	_buckets.clear()
	_bucket_count = -1

func animals_near(pos: Vector2, r: float) -> Array:
	if _bucket_count != animals.size() or _bucket_t <= 0.0:
		_bucket_count = animals.size()
		_bucket_t = 0.4
		_buckets.clear()
		for a:Animal in animals:
			var key := Vector2i((a.pos / BUCKET).floor())
			if not _buckets.has(key): _buckets[key] = []
			_buckets[key].append(a)
	var out: Array = []
	# запас на участок: звери успевают сместиться между перестроениями
	var lo := Vector2i(((pos - Vector2(r + 40.0, r + 40.0)) / BUCKET).floor())
	var hi := Vector2i(((pos + Vector2(r + 40.0, r + 40.0)) / BUCKET).floor())
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			out.append_array(_buckets.get(Vector2i(x, y), []))
	return out


func _gen_animals() -> void:
	for kind in ANIMAL_TARGET:
		var made := 0
		var tries := 0
		while made < int(ANIMAL_TARGET[kind]) and tries < 2500:
			tries += 1
			var c := Vector2i(rng.randi_range(5, map_w - 6), rng.randi_range(5, map_h - 6))
			var d := Vector2(c - spawn_cell).length()
			var t := int(tiles[c.y * map_w + c.x])
			if solid[c.y * map_w + c.x] == 1 or t <= G.T_SHALLOW:
				continue
			if stronghold!=null and stronghold.inside(c,3): continue
			if not _biome_ok(kind, t, d):
				continue
			spawn_animal(kind, center_of(c))
			made += 1


func _someone_near(p: Vector2) -> bool:
	for v in villagers:
		if v.alive and v.pos.distance_to(p) < 20.0:
			return true
	for a:Animal in animals:
		if a.alive and a.pos.distance_to(p) < 20.0:
			return true
	return false


func count_villagers_near(p: Vector2, r: float) -> int:
	var n := 0
	for v in villagers:
		if v.alive and not v.inside and v.pos.distance_to(p) < r:
			n += 1
	return n


func spawn_animal(kind: String, p: Vector2) -> Animal:
	var a := Animal.new()
	a.setup(kind, p, self)
	animals.append(a)
	return a


func _finish_setup() -> void:
	terrain_key.clear()
	poi.clear()
	for o in objs:
		if o != null and (o.t == "ruin" or o.t == "cave"):
			poi.append(o)
	paths_cache.clear()
	astar = AStarGrid2D.new()
	astar.region = Rect2i(0, 0, map_w, map_h)
	astar.cell_size = Vector2(1, 1)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.update()
	for i in map_w * map_h:
		var c := Vector2i(i % map_w, i / map_w)
		if solid[i] == 1:
			astar.set_point_solid(c, true)
		else:
			var wgt := _cell_weight(i)
			if wgt != 1.0:
				astar.set_point_weight_scale(c, wgt)
	astar_ready = true
	bank_cells.clear()
	for y in range(2, map_h - 2):
		for x in range(2, map_w - 2):
			var i2 := y * map_w + x
			if tiles[i2] > G.T_SHALLOW and solid[i2] == 0:
				if tiles[i2 - 1] <= G.T_SHALLOW or tiles[i2 + 1] <= G.T_SHALLOW or tiles[i2 - map_w] <= G.T_SHALLOW or tiles[i2 + map_w] <= G.T_SHALLOW:
					bank_cells.append(Vector2i(x, y))


func _ensure_path(a: Vector2i, b: Vector2i) -> void:
	if not astar.get_id_path(a, b).is_empty():
		return
	var steps := int(Vector2(b - a).length()) + 1
	for k in steps + 1:
		var c := Vector2i(Vector2(a).lerp(Vector2(b), float(k) / steps).round())
		var i := c.y * map_w + c.x
		if tiles[i] == G.T_DEEP:
			tiles[i] = G.T_SHALLOW
		if tiles[i] == G.T_STONE:
			tiles[i] = G.T_DIRT
		objs[i] = null
		_trees_changed(i)
		_set_blocked(c, false)
		if tiles[i] == G.T_SHALLOW:
			paths_cache.clear()
			astar.set_point_weight_scale(c, 2.0)


# Only new Standard maps. The central meadow is dry for every terrain seed.
func _starter_mine()->void:
	var site:=spawn_cell+Vector2i(-3,-3)
	for y in 2:
		for x in 2:
			var c:=site+Vector2i(x,y)
			tiles[c.y*map_w+c.x]=G.T_STONE
	# Supply missing materials in harvestable seams, never in the stockpile.
	var need:Dictionary=G.build_cost("mine")
	for kind in ["iron","rock","coal"]:
		var item:String=G.OBJ[kind].res
		var missing:=int(need.get(item,1))-get_stock(item)
		for dy in range(-8,9):
			if missing<=0: break
			for dx in range(-8,9):
				var c:=spawn_cell+Vector2i(dx,dy)
				var o=objs[c.y*map_w+c.x]
				if o!=null and o.t==kind and revealed[c.y*map_w+c.x] and path_any(center_of(spawn_cell+Vector2i(0,2)),target_cells(c))!=null:
					missing-=int(o.amt)
					if missing<=0: break
		for offset in [Vector2i(-4,-1),Vector2i(-4,1),Vector2i(-1,-4),Vector2i(1,-4),Vector2i(4,-1)]:
			if missing<=0: break
			var c:Vector2i=spawn_cell+offset
			if not _cell_free(c.x,c.y): continue
			_put(c.x,c.y,kind,0)
			_set_blocked(c,true)
			missing-=int(G.OBJ[kind].amt)

func _start_settlement() -> void:
	# проходимость стартовой зоны
	for off in [Vector2i(-13, -7), Vector2i(13, -8), Vector2i(-12, 9), Vector2i(12, 10)]:
		var c: Vector2i = spawn_cell + off
		if tiles[c.y * map_w + c.x] == G.T_DIRT:
			_ensure_path(spawn_cell + Vector2i(0, 2), c)
	stock = {"wood": 30, "stone": 12, "berries": 14, "mushrooms": 6, "grain": 6}
	reveal(spawn_cell, 11)
	_starter_mine()
	var fire = place_building("campfire", spawn_cell, true)
	fire.done = true
	fire.prog = 1.0
	_make_light(fire)
	var profs := ["builder", "miner", "miner", "hunter"]
	for k in 4:
		var c2 := spawn_cell + Vector2i(k - 2, 2)
		add_villager(c2, profs[k])
	time_s = G.DAY_LEN * 8.0 / 24.0
	msg("Вы очнулись в чужом мире. Соберите ресурсы и постройте дом.")


func add_villager(c: Vector2i, prof: String) -> Villager:
	if prof=="gatherer": prof="miner"
	var v := Villager.new()
	v.w = self
	v.id = next_vid
	next_vid += 1
	var fem := rng.randf() < 0.45
	var names: Array = G.NAMES_F if fem else G.NAMES_M
	v.female = fem
	v.voice = rng.randi_range(1, 8)
	v.vpitch = rng.randf_range(0.88, 1.15)
	v.vname = str(names[rng.randi() % names.size()])
	v.age = rng.randi_range(17, 52)
	v.hair = rng.randi() % 3
	v.prof = prof
	v.hp = v.hp_limit()
	v.pos = center_of(c) + Vector2(rng.randf_range(-6, 6), rng.randf_range(-4, 4))
	for p in G.PROF_ORDER:
		if p != "none":
			v.skills[p] = float(rng.randi_range(0, 2))
	if prof != "none":
		v.skills[prof] = float(v.skills.get(prof, 0.0)) + 2.0
	v.timer = rng.randf_range(0.2, 1.2)
	villagers.append(v)
	reveal(c, 5)
	return v


# =================================================================== туман и объекты
func reveal(c: Vector2i, r: int) -> void:
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if dx * dx + dy * dy <= r * r + r:
				var x := c.x + dx
				var y := c.y + dy
				if x >= 0 and y >= 0 and x < map_w and y < map_h:
					if not revealed[y * map_w + x]:
						terrain_revision+=1
						var at:=Vector2i(x,y)/CHUNK
						if chunks.has(at): chunks[at].dirty=true
						# мягкие переходы заходят в соседние клетки, в том числе другого куска
						for side in [Vector2i(-1,-1),Vector2i(1,-1),Vector2i(-1,1),Vector2i(1,1)]:
							var adjacent:Vector2i=(Vector2i(x,y)+side)/CHUNK
							if chunks.has(adjacent): chunks[adjacent].dirty=true
					revealed[y * map_w + x] = 1


func _near_revealed(c: Vector2i, r: int) -> bool:
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var x := c.x + dx
			var y := c.y + dy
			if x >= 0 and y >= 0 and x < map_w and y < map_h and revealed[y * map_w + x] == 1:
				return true
	return false


func remains_at(c: Vector2i) -> Variant:
	if not in_map(c):
		return null
	var i := c.y*map_w+c.x
	if revealed[i]==0 or bgrid[i]!=0:
		return null
	var obj = objs[i]
	if obj != null:
		return obj if obj.t in ["bush","mush","ruin","ruinwall","cave"] and int(obj.amt)==0 else null
	for st in stumps:
		if st.x==c.x and st.y==c.y:
			return st
	return null


func salvage(item: Dictionary) -> String:
	return "wood" if not item.has("amt") or item.t=="bush" else "stone"


func clear_remains(item: Dictionary) -> bool:
	var c := Vector2i(item.x,item.y)
	if not is_same(remains_at(c),item):
		return false
	if item.has("amt"):
		remove_obj(c)
	else:
		stumps.erase(item)
	# The single salvage reward must not be lost at the storage limit.
	# Stumps store growth time in t, not the object type.
	var resource := salvage(item)
	stock[resource] = get_stock(resource)+1
	fx_text(center_of(c),"+1 "+G.RES_NAME[resource],Color("ffdb89"))
	return true


func _clear_footprint(c: Vector2i) -> void:
	var item = remains_at(c)
	if item!=null and not item.has("amt"):
		clear_remains(item)


func remove_obj(c: Vector2i) -> void:
	var i := c.y * map_w + c.x
	var o = objs[i]
	objs[i] = null
	wood_plan.erase(i)
	_trees_changed(i)
	if o != null and (o.t == "ruin" or o.t == "cave"):
		poi.erase(o)
	if bgrid[i] == 0:
		_set_blocked(c, false)
		if astar_ready:
			paths_cache.clear()
			astar.set_point_weight_scale(c, _cell_weight(i))
	claimed.erase(i)


func deplete_obj(o: Dictionary) -> void:
	if o.t=="apple":
		o.amt=0
		_trees_changed(int(o.y)*map_w+int(o.x))
		return
	if o.t in MINERALS:
		mined_cells[int(o.y)*map_w+int(o.x)]=true
	if o.t == "bush" or o.t == "mush":
		o.rg = 0.0
		_trees_changed(int(o.y)*map_w+int(o.x))
	else:
		if o.t == "tree" or o.t == "dead":
			milestone.emit("trees")
			var fp := Vector2(int(o.x) * T + T * 0.5, int(o.y) * T + 30)
			falls.append({"p": fp, "v": int(o.v), "t": 0.0, "dead": o.t == "dead"})
			sfx_at(fp, "treefall")
			if o.t == "tree":
				stumps.append({"x": int(o.x), "y": int(o.y), "v": int(o.v), "t": 0.0})
		remove_obj(Vector2i(o.x, o.y))


func claim_obj(o: Dictionary, v) -> void:
	release_claim(v)
	v.claim_idx = int(o.y) * map_w + int(o.x)
	claimed[v.claim_idx] = v.id


func release_claim(v) -> void:
	if v.goal in ["pickup","build"]:
		var site=get_building(int(v.gdata.get("bid",0)))
		if site!=null and site.get("carrier",0)==v.id:
			site.carrier=0
			site.issued=false
	if v.claim_idx >= 0:
		if claimed.get(v.claim_idx, -1) == v.id:
			claimed.erase(v.claim_idx)
		v.claim_idx = -1


func find_resource(res: String, pos: Vector2, vid: int, maxd: int = 45) -> Variant:
	var pc := cell_of(pos)
	var best = null
	var bd := 1e9
	var area:=Rect2i(pc-Vector2i.ONE*maxd,Vector2i.ONE*(2*maxd+1)).intersection(Rect2i(0,0,map_w,map_h))
	if stronghold!=null:
		var edge:Vector2i=Vector2i.ONE*(stronghold.R-1)
		area=area.intersection(Rect2i(spawn_cell-edge,edge*2+Vector2i.ONE))
	for y in range(area.position.y,area.end.y):
		for x in range(area.position.x,area.end.x):
			var i := y * map_w + x
			var o = objs[i]
			if o == null or revealed[i] == 0 or int(o.amt) <= 0:
				continue
			if G.OBJ[o.t].res != res:
				continue
			if claimed.has(i) and claimed[i] != vid:
				continue
			if float(avoid.get(i, 0.0)) > time_s:
				continue
			var d := float((x - pc.x) * (x - pc.x) + (y - pc.y) * (y - pc.y))
			if d < bd:
				bd = d
				best = o
	return best


func find_forage(pos: Vector2, vid: int) -> Variant:
	var a = find_resource("berries", pos, vid, 30)
	var b = find_resource("mushrooms", pos, vid, 30)
	var fruit = find_resource("apples", pos, vid, 30)
	if fruit != null and (a == null or pos.distance_squared_to(center_of(Vector2i(fruit.x,fruit.y))) < pos.distance_squared_to(center_of(Vector2i(a.x,a.y)))):
		a = fruit
	if a == null:
		return b
	if b == null:
		return a
	var pc := cell_of(pos)
	var da := Vector2(a.x - pc.x, a.y - pc.y).length()
	var db := Vector2(b.x - pc.x, b.y - pc.y).length()
	return a if da <= db else b


func rank_needs(list: Array) -> Array:
	var out := list.duplicate()
	out.sort_custom(func(a, b): return float(get_stock(a)) / float(TARGET.get(a, 40)) < float(get_stock(b)) / float(TARGET.get(b, 40)))
	return out


func loot_obj(o: Dictionary, v) -> void:
	if not story.is_empty() and not story.note and o.t=="ruin" and o.amt>0 and o.x==story.x and o.y==story.y:
		campaign_find(v.vname)
	o.amt = 0
	poi.erase(o)
	var c := Vector2i(o.x, o.y)
	if o.t == "ruin":
		var items := {"iron": rng.randi_range(0, 4), "grain": rng.randi_range(2, 6), "plank": rng.randi_range(0, 4), "wood": rng.randi_range(2, 8)}
		if rng.randf() < 0.25:
			items["crystal"] = 1
		if rng.randf() < 0.3:
			items["medicine"] = 1
		for k in items:
			if int(items[k]) > 0:
				add_stock(str(k), int(items[k]))
		var text := "%s нашёл припасы в руинах." % v.vname
		if rng.randf() < 0.45 and villagers.size() < 40:
			var nv := add_villager(c + Vector2i(0, 1), "none")
			nv.bubble("Спасибо, что нашли меня!", 4.0)
			text += " Выживший присоединился к посёлку!"
		msg(text)
	elif o.t == "cave":
		if rng.randf() < 0.25:
			var bear := spawn_animal("bear", center_of(c + Vector2i(0, 1)))
			bear.home = bear.pos
			msg("Из пещеры вышел медведь!")
		else:
			add_stock("iron", rng.randi_range(2, 5))
			add_stock("coal", rng.randi_range(2, 6))
			var tx := "%s обыскал пещеру: железо и уголь." % v.vname
			if rng.randf() < 0.3:
				add_stock("crystal", rng.randi_range(1, 2))
				tx += " Найдены кристаллы!"
			msg(tx)
	fx_text(center_of(c), "Находка!", Color(0.6, 1, 0.9))
	G.sfx("click")


# =================================================================== здания
func tower_range_px(lvl: int) -> float:
	return (7.0 + float(lvl - 1)) * T


func tower_damage(lvl: int) -> float:
	return 14.0 + 8.0 * float(clampi(lvl, 1, 3) - 1)


func tower_center(b: Dictionary) -> Vector2:
	return Vector2((int(b.x) + 0.5) * T, (int(b.y) - 1) * T)


# Площадка каменной вышки в долях высоты картинки (ячейка 192): где стоят ноги и какую полосу занимает передний парапет.
const DECK_FEET := 68.0 / 192.0
const DECK_RAIL := [60.0 / 192.0, 90.0 / 192.0]

func tower_deck(b: Dictionary) -> Dictionary:
	if not G.painted("tower"):
		return {"feet": tower_center(b) + Vector2(0, 4), "scale": 1.0}
	var level := clampi(int(b.get("lvl", 1)), 1, 3)
	var dims: Vector2 = tiers.size("tower", level)
	var base := Vector2((int(b.x) + int(b.sx) * 0.5) * T, (int(b.y) + int(b.sy)) * T - 2)
	return {"feet": base - Vector2(0, (1.0 - DECK_FEET) * dims.y), "scale": 0.85, "level": level, "base": base, "dims": dims}

# Передний парапет рисуется после стражника, чтобы он стоял за зубцами, а не поверх башни.
func tower_deck_front(b: Dictionary, deck: Dictionary) -> void:
	if not deck.has("level"): return
	var art: Texture2D = tiers.tex("tower", deck.level)
	var dims: Vector2 = deck.dims
	var src := Rect2(0, art.get_height() * DECK_RAIL[0], art.get_width(), art.get_height() * (DECK_RAIL[1] - DECK_RAIL[0]))
	var at: Vector2 = deck.base + Vector2(-dims.x * 0.5, -dims.y * (1.0 - DECK_RAIL[0]))
	var size := Vector2(dims.x, dims.y * (DECK_RAIL[1] - DECK_RAIL[0]))
	if int(b.get("rot", 0)) >= 2 and not fixed_roof("tower"): size.x = -size.x
	draw_texture_rect_region(art, Rect2(at, size), src)

func _draw_range(c: Vector2, r: float, col: Color) -> void:
	draw_circle(c, r, Color(col.r, col.g, col.b, 0.10))
	draw_arc(c, r, 0.0, TAU, 72, Color(col.r, col.g, col.b, 0.85), 2.0)
	draw_arc(c, r - 3.0, 0.0, TAU, 72, Color(col.r, col.g, col.b, 0.25), 1.0)


func _is_wall_cell(c: Vector2i) -> bool:
	if not in_map(c):
		return false
	var id: int = int(bgrid[c.y * map_w + c.x])
	if id == 0:
		return false
	var wb = buildings.get(id)
	return wb != null and wb.type in ["wall","gate"]


func wall_mask(c: Vector2i) -> int:
	var m := 0
	if _is_wall_cell(c + Vector2i(0, -1)):
		m |= 1
	if _is_wall_cell(c + Vector2i(1, 0)):
		m |= 2
	if _is_wall_cell(c + Vector2i(0, 1)):
		m |= 4
	if _is_wall_cell(c + Vector2i(-1, 0)):
		m |= 8
	return m


static func fixed_roof(kind:String)->bool:
	return kind in ["glasshouse","storage","workshop","sawmill","barracks","clinic","depot"]

func rot_size(t: String, rot: int) -> Vector2i:
	var info: Dictionary = G.BUILD[t]
	if rot % 2 == 1:
		return Vector2i(int(info.size[1]), int(info.size[0]))
	return Vector2i(int(info.size[0]), int(info.size[1]))


func can_place(t: String, c: Vector2i, rot: int = 0) -> bool:
	var rs := rot_size(t, rot)
	if stronghold!=null and (not stronghold.territory(c,1) or not stronghold.territory(c+rs-Vector2i.ONE,1)): return false
	var sx: int = rs.x
	var sy: int = rs.y
	var stone := 0
	for dy in sy:
		for dx in sx:
			var x := c.x + dx
			var y := c.y + dy
			if x < 2 or y < 2 or x >= map_w - 2 or y >= map_h - 2:
				return false
			var i := y * map_w + x
			if Vector2i(x,y) in wilds.sites and wilds.decor.has(Vector2i(x,y)): return false
			if revealed[i] == 0 or solid[i] == 1 or bgrid[i] != 0 or objs[i] != null:
				return false
			if tiles[i] <= G.T_SHALLOW:
				return false
			if tiles[i] == G.T_STONE:
				stone += 1
	if t == "mine" and stone < 2:
		return false
	return true


func can_afford(t: String, cost: Dictionary = {}) -> bool:
	if cost.is_empty(): cost = G.build_cost(t)
	for k in cost:
		if get_stock(str(k)) < int(cost[k]):
			return false
	return true


func hall_level() -> int:
	for b in buildings.values():
		if b.type == "townhall" and b.done:
			return int(b.get("lvl", 1))
	return 1


func has_hall() -> bool:
	for b in buildings.values():
		if b.type == "townhall":
			return true
	return false


func start_hall_upgrade(b: Dictionary) -> String:
	var nl := int(b.get("lvl", 1)) + 1
	if not G.HALL_UP.has(nl):
		return "Достигнут максимальный уровень"
	if not b.done or float(b.upg) > 0.0:
		return "Улучшение уже идёт"
	var info: Dictionary = G.HALL_UP[nl]
	if villagers.size() < int(info.pop):
		return "Нужно жителей: %d" % int(info.pop)
	for k in info.cost:
		if get_stock(str(k)) < int(info.cost[k]):
			return "Не хватает ресурсов"
	for k in info.cost:
		take_stock(str(k), int(info.cost[k]))
	b.upg = float(info.time)
	b.upg_t = b.upg
	msg("Ратуша: началось улучшение до уровня %d" % nl)
	return ""


const UPG_TEX := ["house", "storage", "workshop", "barracks", "sawmill", "mine", "well", "tower", "townhall", "wall", "campfire"]
const UPGRADABLE := ["gate", "glasshouse", "clinic", "depot", "pen", "house", "storage", "campfire", "well", "workshop", "sawmill", "tower", "wall", "barracks", "mine", "farm"]
var upg_cd := 30.0


func max_bld_level() -> int:
	# 1 уровень строится без ратуши, 2 и 3 уровни зданий открывают Ратуша 2 и 3
	return clampi(hall_level(), 1, 3)


func upgrade_cost(b: Dictionary) -> Dictionary:
	var out := {}
	var base: Dictionary = G.BUILD[b.type].cost
	for k in base:
		out[k] = int(ceil(float(base[k]) * 0.7 * float(b.lvl)))
	return out


func upgrade_time(b: Dictionary) -> float:
	return maxf(16.0, float(G.BUILD[b.type].time) * float(b.lvl))


func can_afford_upgrade(b: Dictionary) -> bool:
	var c := upgrade_cost(b)
	for k in c:
		if get_stock(str(k)) < int(c[k]):
			return false
	return true


func pending_hall() -> Variant:
	for b in buildings.values():
		if b.type == "townhall" and b.done and float(b.upg) > 0.0:
			return b
	return null


func find_upgrade(pos: Vector2) -> Variant:
	var best = null
	var bd := 1e9
	for b in buildings.values():
		if not b.done or not UPGRADABLE.has(b.type):
			continue
		var d: float = Vector2((int(b.x) + 0.5) * T, (int(b.y) + 0.5) * T).distance_to(pos)
		if float(b.upg) > 0.0:
			if d < bd:
				bd = d
				best = b
			continue
		if int(b.lvl) >= max_bld_level():
			continue
		if not bool(b.pri):
			if upg_cd > 0.0:
				continue
			# оставляем запас дерева и камня на новые стройки
			var c := upgrade_cost(b)
			var ok := true
			for k in c:
				if get_stock(str(k)) < int(c[k]) + 12:
					ok = false
			if not ok:
				continue
		elif not can_afford_upgrade(b):
			continue
		if b.type == "tower":
			d -= 600.0
		if bool(b.pri):
			d -= 5000.0
		if d < bd:
			bd = d
			best = b
	return best


func begin_upgrade(b: Dictionary) -> bool:
	if float(b.upg) > 0.0:
		return true
	if b.type == "townhall" or int(b.lvl) >= max_bld_level() or not can_afford_upgrade(b):
		return false
	var c := upgrade_cost(b)
	for k in c:
		take_stock(str(k), int(c[k]))
	b.upg = upgrade_time(b)
	b.upg_t = float(b.upg)
	b.pri = false
	upg_cd = 40.0
	return true


const BURST_COLORS := [Color("ffd570"), Color("73efdf"), Color("ff8277"), Color("b49aff"), Color("83d5ff"), Color("ff91cf")]
var fireworks: Array = []

func _celebrate(b: Dictionary) -> void:
	var base := Vector2((b.x + b.sx * 0.5) * T, b.y * T - 6)
	if b.type == "tower":
		base.y -= 78.0
	var count := 1 if b.type == "wall" else int([1,2,3,6][int(G.settings.motion)])
	for i in count:
		var dest := base + Vector2([0,-21,21,-49,49,0][i],[-36,-19,-25,-51,-60,-91][i])
		fireworks.append({"p": dest, "age": -0.125*i, "color": BURST_COLORS[i], "origin": base + Vector2.DOWN*10})
	G.firework("fw_burst%d" % randi_range(1, 4), 0.87)   # остальные ракеты звучат по мере взлёта
	while fireworks.size() > 24:
		fireworks.pop_front()


# салют на всё село после отбитой волны
func victory_show() -> void:
	var spots: Array = []
	for b in buildings.values():
		if b.done and b.type not in ["wall", "gate", "farm", "pen"]:
			spots.append(Vector2((b.x + b.sx * 0.5) * T, b.y * T - 6))
	spots.shuffle()
	if spots.is_empty():
		spots.append(settlement_center())
	for i in 36:
		var base: Vector2 = spots[i % spots.size()]
		var dest := base + Vector2(randf_range(-40, 40), randf_range(-100, -40))
		fireworks.append({"p": dest, "age": -0.12 * i, "color": BURST_COLORS[i % BURST_COLORS.size()], "origin": base, "quiet": true})
	G.firework("fw_show", 1.25)
	for v in villagers:
		if v.alive and v.state != "sleep":
			v.joy_t = randf_range(4.0, 6.0)


func _update_fireworks(dt: float) -> void:
	for i in range(fireworks.size() - 1, -1, -1):
		var before := float(fireworks[i].age)
		fireworks[i].age += dt
		if before < 0.0 and fireworks[i].age >= 0.0 and not fireworks[i].get("quiet", false):
			G.firework("fw_burst%d" % randi_range(1, 4), 0.63)
		if fireworks[i].age > 1.05:
			fireworks.remove_at(i)


func _draw_fireworks() -> void:
	if gem_until>anim_t:
		var left:=gem_until-anim_t
		draw_texture_rect(diamond(),Rect2(center_of(spawn_cell)-Vector2(13,82-left*14),Vector2(26,26)),false,Color(1,1,1,minf(1,left*2)))
	for f in fireworks:
		var t := float(f.age)
		if t < 0.0:
			continue
		var color: Color = f.color
		var ultra: bool = G.settings.motion == 3
		if t < 0.25:
			var tip: Vector2 = f.p.lerp(f.origin, pow(1.0 - t * 4.0, 2))
			if ultra:
				draw_line(f.p.lerp(f.origin, pow(1.0-t*4.0,2)+0.18),tip,Color(color,0.6),3.0)
			draw_line(tip, tip + Vector2.DOWN * 8, color, 1.5)
			draw_circle(tip, 2.0, Color.WHITE)
			continue
		t -= 0.25
		var n := int([6,10,14,30][int(G.settings.motion)])
		color.a = 1.0 - smoothstep(0.2, 0.8, t)
		draw_circle(f.p, 6.0, Color(color, 0.65 * maxf(0.0, 1.0 - t * 7.0)))
		for j in n:
			if G.settings.motion == 0:
				color = Color(BURST_COLORS[j],color.a)
			var vel := Vector2.from_angle(TAU * j / n + f.p.x) * (55.0 if j % 2 else 83.0)
			if ultra:
				vel *= 1.85 if j%2 == 0 else 1.36
			var past := maxf(t - 0.065, 0.0)
			var spark: Vector2 = f.p + vel * t * (1.0 - 0.55 * t) + Vector2.DOWN * 42.0 * t * t
			var tail: Vector2 = f.p + vel * past * (1.0 - 0.55 * past) + Vector2.DOWN * 42.0 * past * past
			if ultra:
				draw_line(tail, spark, Color(color,0.24*color.a),4.0)
				if j%3 == 0 and t>0.24:
					var glint := 2.5+sin(32*t+j)*1.6
					for axis in [Vector2.UP,Vector2.RIGHT]:
						draw_line(spark-axis*glint,spark+axis*glint,Color(1,0.94,0.68,color.a),1.0)
			draw_line(tail, spark, color, 1.5)
			draw_circle(spark, 1.3, Color(1, 1, 0.9, color.a))


func can_train(role:String)->bool:
	if role=="guard" or role=="gatherer": return false
	var rank:=G.RECRUITS.find(role)+1
	return rank==0 or has_station("barracks",rank)

func _recruit(b:Dictionary)->void:
	if b.type!="barracks" or int(b.get("troop_level",0))>=int(b.lvl): return
	b.troop_level=b.lvl
	var cell:=spawn_cell
	for c in [entrance(b)]+access_cells(b):
		if walkable_px(center_of(c)) and not in_water_px(center_of(c)):
			cell=c
			break
	var unit:=add_villager(cell,G.RECRUITS[int(b.lvl)-1])
	unit.job_locked=true
	if unit.prof=="spearman":
		unit.mounted=true
		unit.horse_name=Villager.HORSES[unit.id%Villager.HORSES.size()]
		unit.hp=unit.hp_limit()
	msg("В гарнизон прибыл %s — %s"%[unit.vname,"конный копейщик" if unit.mounted else G.PROF_NAME[unit.prof]])

func finish_upgrade(b: Dictionary) -> void:
	b.upg = 0.0
	b.lvl = int(b.lvl) + 1
	_recruit(b)
	_celebrate(b)
	msg("Улучшено: %s (уровень %d)" % [str(G.BUILD[b.type].name), int(b.lvl)])
	if b.type == "barracks":
		msg("Казарма ур. %d: %s" % [int(b.lvl), G.military_bonus_text(int(b.lvl))])
		if int(b.lvl) == 3:
			msg("Открыта конница! Копейщики теперь могут приручать белых коней.")
	sfx_at(center_of(Vector2i(b.x, b.y)), "build")
	assign_homes()


func place_building(t: String, c: Vector2i, free: bool = false, rot: int = 0, repair: bool = false) -> Variant:
	if t in ["wall","gate"]:
		rot = 0
	if not free:
		if int(G.BUILD[t].get("lvl", 1)) > hall_level():
			return null
		if t == "townhall" and has_hall():
			return null
		# восстановление разрушенного — это ремонт, его цена не менялась
		var price: Dictionary = G.BUILD[t].cost if repair else G.build_cost(t)
		if not can_place(t, c, rot) or not can_afford(t, price):
			return null
		for k in price:
			take_stock(str(k), int(price[k]))
	var info: Dictionary = G.BUILD[t]
	var rs2 := rot_size(t, rot)
	var b := {"half": not repair,"full_hall": t=="townhall" and not repair,"price_scale":3,"id": next_bid, "type": t, "x": c.x, "y": c.y, "sx": rs2.x, "sy": rs2.y, "rot": rot,
		"prog": 0.0, "done": false, "time": 4.0*float(info.time), "stage": 0, "grow": 0.0, "tender": 0, "users": 0, "cd": 0.0, "lvl": 1, "up": 0.0, "upg": 0.0, "upg_t": 1.0, "upg_stamp": 0.0, "pri": false}
	if not free and not repair:
		b["supply"]=G.build_cost(t).duplicate()
		b["carrier"]=0
		b["issued"]=false
	next_bid += 1
	buildings[b.id] = b
	if t == "barracks":
		barracks_ids.append(int(b.id))
	terrain_key.clear()
	for fc in footprint_cells(b):
		_clear_footprint(fc)
		bgrid[fc.y * map_w + fc.x] = b.id
		if bool(info.solid):
			_set_blocked(fc, true)
	if t=="gate" and gate_alarm: sync_gates()
	if not free:
		G.sfx("click")
	return b


func can_move_to(b: Dictionary, c: Vector2i, rot: int) -> bool:
	# своё место считается свободным: на время проверки снимаем следы здания с карты
	var own := footprint_cells(b)
	var solid_own: bool = bool(G.BUILD[b.type].solid)
	for fc in own:
		bgrid[fc.y * map_w + fc.x] = 0
		if solid_own:
			solid[fc.y * map_w + fc.x] = 0
	var ok := can_place(str(b.type), c, rot)
	for fc in own:
		bgrid[fc.y * map_w + fc.x] = int(b.id)
		if solid_own:
			solid[fc.y * map_w + fc.x] = 1
	return ok


func placement_ok()->bool:
	if ghost.is_empty(): return false
	var rot:=int(ghost.get("rot",0))
	if ghost.has("move"):
		var b=get_building(int(ghost.move))
		return b!=null and can_move_to(b,ghost.cell,rot)
	return can_afford(ghost.type) and can_place(ghost.type,ghost.cell,rot) and int(G.BUILD[ghost.type].get("lvl",1))<=hall_level() and (ghost.type!="townhall" or not has_hall())


func move_building(b: Dictionary, c: Vector2i, rot: int = 0) -> bool:
	# перенос бесплатный, прогресс, уровень и урожай сохраняются; жители, связанные со зданием, бросают текущее дело
	if (b.type=="gate" and raid_on) or not buildings.has(b.id) or (stronghold!=null and b.id==int(stronghold.data.gate)):
		return false
	var t := str(b.type)
	if t in ["wall","gate"]:
		rot = 0
	if not can_move_to(b, c, rot):
		return false
	for v in villagers:
		if v.post==b.id: v.post=0
		if int(v.claim_b) == int(b.id) or int(v.gdata.get("bid", 0)) == int(b.id) or (v.goal=="sleep_home" and v.home==b.id):
			v.interrupt()
			v.claim_b = 0
	b.users = 0
	b.tender = 0
	for fc in footprint_cells(b):
		bgrid[fc.y * map_w + fc.x] = 0
		if t=="gate" or bool(G.BUILD[t].solid):
			_set_blocked(fc, false)
	var rs := rot_size(t, rot)
	b.x = c.x
	b.y = c.y
	b.sx = rs.x
	b.sy = rs.y
	b.rot = rot
	terrain_key.clear()
	for fc in footprint_cells(b):
		_clear_footprint(fc)
		bgrid[fc.y * map_w + fc.x] = int(b.id)
		if bool(G.BUILD[t].solid):
			_set_blocked(fc, true)
	if t=="gate": sync_gates()
	if lights.has(b.id):
		lights[b.id].position = Vector2((int(b.x) + int(b.sx) * 0.5) * T, (int(b.y) + int(b.sy)) * T - (44 if t == "tower" else 12))
	if bool(b.done):
		reveal(Vector2i(int(b.x) + int(b.sx) / 2, int(b.y) + int(b.sy) / 2), 11 if t == "tower" else 5)
	assign_homes()
	msg("Перенесено: " + str(G.BUILD[t].name))
	return true


func finish_building(b: Dictionary) -> void:
	if b.done: return
	if b.type=="house" and not story.is_empty(): story.house=true
	b.done = true
	if b.type=="gate": sync_gates()
	_recruit(b)
	if stronghold!=null: stronghold.data.built=int(stronghold.data.get("built",0))+1
	b.prog = 1.0
	b.lit_at = anim_t
	var r := 5
	if b.type == "tower":
		r = 11
	reveal(Vector2i(int(b.x) + int(b.sx) / 2, int(b.y) + int(b.sy) / 2), r)
	_make_light(b)
	assign_homes()
	_celebrate(b)
	msg("Построено: " + str(G.BUILD[b.type].name))
	sfx_at(center_of(Vector2i(b.x, b.y)), "done")


func refund_fraction(b: Dictionary) -> float:
	if b.get("starter",false): return 0.0
	# готовое здание возвращает половину; стройка, которую отменили, — от 100% (ещё не начата) до 50% (больше половины готово)
	if b.done:
		return 0.5
	return maxf(0.5, 1.0 - float(b.prog))


func demolish(b: Dictionary,destroyed:=false) -> void:
	terrain_key.clear()
	if destroyed and b.done:
		if wrecks.size()>=14: wrecks.pop_front()
		wrecks.append({"p":Vector2((b.x+b.sx*0.5)*T,(b.y+b.sy)*T-2),"age":0.0,"size":minf(48,b.sx*14.0),"cell":b.y*map_w+b.x})
	if b.type=="gate": alarm_gates.erase(b)
	var frac := 0.0 if destroyed else refund_fraction(b)
	# возврат от той цены, что была заплачена: старые постройки стоили полную
	var paid: Dictionary = G.build_cost(b.type) if b.get("half", false) else G.BUILD[b.type].cost
	# ратуша, оплаченная до подорожания, возвращает ровно то, что за неё отдали
	if b.type=="townhall" and b.get("half",false) and not b.get("full_hall",false): paid={"wood":90,"stone":60,"iron":6}
	for k in paid:
		add_stock(str(k), int(floor(float(paid[k]) * frac * int(b.get("price_scale",1))/3.0)))
	for fc in footprint_cells(b):
		bgrid[fc.y * map_w + fc.x] = 0
		if tiles[fc.y * map_w + fc.x] != G.T_DEEP and objs[fc.y * map_w + fc.x] == null:
			_set_blocked(fc, false)
	if lights.has(b.id):
		lights[b.id].queue_free()
		lights.erase(b.id)
	buildings.erase(b.id)
	if b.type == "barracks":
		barracks_ids.erase(int(b.id))
	for v in villagers:
		if b.type == "barracks" and G.is_fighter(v.prof):
			v.hp = minf(v.hp, v.hp_limit())
		if v.post==b.id: v.post=0
		if b.type=="mine" and int(v.claim_b)==int(b.id): v.interrupt()
		if v.home == b.id:
			if v.goal=="sleep_home": v.interrupt()
			v.home = 0
	assign_homes()
	msg(("Здание снесено: " if b.done else "Стройка отменена: ") + str(G.BUILD[b.type].name))


const SettlementArt = preload("res://scripts/settlement_art.gd")
var facades := SettlementArt.new()
var ground_tier:=-1
var hd_tiles: Array = []
const EDGES:=[preload("res://assets/transition_0.png"),preload("res://assets/transition_1.png"),preload("res://assets/transition_2.png")]
const LAND:=[preload("res://assets/land0.png"),preload("res://assets/land1.png"),preload("res://assets/land2.png")]
const HERBS:=[preload("res://assets/herbs0.png"),preload("res://assets/herbs1.png"),preload("res://assets/herbs2.png")]
var wind_material:ShaderMaterial

func _herb_layer(at:Vector2i)->void:
	if not chunks.has(at): return
	var part:Dictionary=chunks[at]
	for tuft in part.plants:
		part.herbs.draw_texture_rect_region(tuft[0],tuft[1],tuft[2])

# Трава своя для каждого набора: 8 вариантов клетки; строки - луг, чаща, луг зимой, чаща зимой.
const GRASS:=[preload("res://assets/grass_0.png"),preload("res://assets/grass_1.png"),preload("res://assets/grass_2.png")]
const GRASS_FAR:=[preload("res://assets/grass_far_0.png"),preload("res://assets/grass_far_1.png"),preload("res://assets/grass_far_2.png")]

func grass_src(x: int, y: int, v: int, dark: bool, cell: int) -> Rect2:
	var pick := (((x * 92837111) ^ (y * 689287499) ^ (v * 283923481)) >> 7) & 7
	var row := (1 if dark else 0) + (2 if season() == 3 else 0)
	return Rect2(pick * cell, row * cell, cell, cell)
var amber: ShaderMaterial

func _refresh_graphics() -> void:
	if G.settings.low_gfx:
		for light in lights.values():
			light.queue_free()
		lights.clear()
	else:
		for b in buildings.values():
			if b.done:
				_make_light(b)
	if G.settings.light == 3:
		if amber == null:
			amber = ShaderMaterial.new()
			amber.shader = preload("res://scripts/amber.gdshader")
		material = amber
	else:
		material = null
	# Новые травы - только на «Ультра». Ниже - тайлы из первых версий: они проще и мельче.
	var rich := G.ultra != null
	if ground_tier!=G.texture_slot():
		ground_tier=G.texture_slot()
		hd_tiles.clear()
	tile_tex[G.T_GRASS] = GRASS[G.texture_slot()]
	tile_tex[G.T_DARK] = GRASS[G.texture_slot()]
	if not G.classic_rich():
		facades.cache.clear()
	if rich and hd_tiles.is_empty():
		# Один раз запекаем мелкие штрихи в атлас, размер каждой клетки 64×64.
		var noise := RandomNumberGenerator.new()
		noise.seed = 817
		for i in tile_tex.size():
			# траве запекать нечего: у неё свой лист
			var img: Image = null if i == G.T_GRASS or i == G.T_DARK else tile_tex[i].get_image()
			if img == null or img.is_empty():
				hd_tiles.append(null)
				continue
			if img.is_compressed():
				img.decompress()
			img.resize(256,64,Image.INTERPOLATE_NEAREST)
			for j in (570 if G.texture_slot()==2 else 290):
				var x := noise.randi_range(0,254)
				var y := noise.randi_range(1,63)
				var base := img.get_pixel(x,y)
				var tint := base.lightened(0.09) if j%2 == 0 else base.darkened(0.18)
				img.set_pixel(x,y,tint)
				if i < 2 and x%64 < 63:
					img.set_pixel(x+1,y,tint)
				elif i == G.T_GRASS or i == G.T_DARK:
					img.set_pixel(x,y-1,tint)
			hd_tiles.append(ImageTexture.create_from_image(img))
	elif not rich:
		hd_tiles.clear()
	queue_redraw()


func _make_light(b: Dictionary) -> void:
	if bool(G.settings.low_gfx) or not LIGHT_SCALE.has(b.type) or lights.has(b.id):
		return
	var l := PointLight2D.new()
	l.texture = G.tex("fx_light")
	l.texture_scale = float(LIGHT_SCALE[b.type])
	l.color = Color(1.0, 0.72, 0.42)
	l.energy = 0.0
	l.position = Vector2((int(b.x) + int(b.sx) * 0.5) * T, (int(b.y) + int(b.sy)) * T - (44 if b.type == "tower" else 12))
	add_child(l)
	lights[b.id] = l


func assign_homes() -> void:
	var cap := {}
	for b in buildings.values():
		if b.type == "house" and b.done:
			cap[b.id] = 1 + int(b.lvl)
	for v in villagers:
		if cap.has(v.home) and int(cap[v.home]) > 0:
			cap[v.home] = int(cap[v.home]) - 1
		else:
			v.home = 0
	for v in villagers:
		if v.home == 0:
			for hid in cap:
				if int(cap[hid]) > 0:
					v.home = hid
					cap[hid] = int(cap[hid]) - 1
					break


func free_beds() -> int:
	var n := 0
	for b in buildings.values():
		if b.type == "house" and b.done:
			n += 2
	return n - villagers.size()


func nearest_building_of(pos: Vector2, types: Array, lit_only := false) -> Variant:
	var best = null
	var bd := 1e9
	for b in buildings.values():
		if b.done and types.has(b.type) and (not lit_only or b.type != "campfire" or campfire_lit(b)):
			var d := pos.distance_to(Vector2((int(b.x) + int(b.sx) * 0.5) * T, (int(b.y) + int(b.sy) * 0.5) * T))
			if d < bd:
				bd = d
				best = b
	return best


func nearest_storage(pos: Vector2) -> Variant:
	return nearest_building_of(pos, ["campfire", "storage"])


func campfire_lit(b: Dictionary) -> bool:
	return weather not in ["rain","storm"] and float(b.get("fuel", 100.0)) > 0.0


func fire_needing(v) -> Variant:
	if weather in ["rain","storm"]: return null
	if get_stock("wood") < 2:
		return null
	var best = null
	var bd := 1e9
	for b in buildings.values():
		if b.done and b.type == "campfire" and float(b.get("fuel", 100.0)) < 35.0:
			if int(b.get("ftend", 0)) != 0 and int(b.ftend) != int(v.id) and time_s - float(b.get("fstamp", 0.0)) < 25.0:
				continue
			var d: float = v.pos.distance_to(Vector2((int(b.x) + 0.5) * T, (int(b.y) + 0.5) * T))
			if d < bd:
				bd = d
				best = b
	if best != null:
		best.ftend = int(v.id)
		best.fstamp = time_s
	return best


var heat_sources:Array[Vector3]=[]
var scanning_residents:=false
var combatants:Array[Animal]=[]
var attackers:Array[Animal]=[]
var thaw:Dictionary={}
var warmth_tick:=0.0
var heat_revision:=0
var winter_temp:=0.0

func collect_heat()->void:
	heat_sources.clear()
	for b in buildings.values():
		if not b.done or b.type!="campfire" or not campfire_lit(b): continue
		var radius:=float(72+12*(int(b.lvl)-1))*lerpf(0.63,1.0,minf(1,float(b.get("fuel",100))/20))
		heat_sources.append(Vector3((b.x+0.5)*T,(b.y+0.5)*T,radius))

func heat_at(point:Vector2)->float:
	if not scanning_residents: collect_heat()
	var power:=0.0
	for source in heat_sources:
		var d:=point.distance_squared_to(Vector2(source.x,source.y))
		if d<source.z*source.z: power=maxf(power,1.0-d/(source.z*source.z))
	return power

func near_fire(pos:Vector2)->bool:
	return heat_at(pos)>0.1

func update_thaw(dt:float)->void:
	warmth_tick+=dt
	if warmth_tick<0.5: return
	var elapsed:=warmth_tick
	warmth_tick=0
	if snow_cover<=0:
		if not thaw.is_empty():
			for i in thaw: _touch_heat(i)
			thaw.clear()
			heat_revision+=1
		return
	var hot:Dictionary={}
	for source in heat_sources:
		var cell:=cell_of(Vector2(source.x,source.y))
		for y in range(maxi(0,cell.y-3),mini(map_h,cell.y+4)):
			for x in range(maxi(0,cell.x-3),mini(map_w,cell.x+4)):
				var d:=Vector2i(x,y).distance_squared_to(cell)
				var power:=1.0-float(d*T*T)/(source.z*source.z)
				var index:=y*map_w+x
				if power>0: hot[index]=maxf(power,hot.get(index,0.0))
	var changed:=false
	for i in thaw.keys():
		if not hot.has(i): hot[i]=0.0
	for i in hot:
		var old:=float(thaw.get(i,0.0))
		var next:=move_toward(old,hot[i],elapsed*(0.14 if hot[i]>old else 0.05))
		if next!=old:
			changed=true
			_touch_heat(i)
			if next<=0: thaw.erase(i)
			else: thaw[i]=next
	if changed: heat_revision+=1

# Углы соседних клеток берут среднее, поэтому задеты и куски в одной клетке от этой.
func _touch_heat(i:int)->void:
	var cell:=Vector2i(i%map_w,i/map_w)
	var seen:={}
	for off in [Vector2i(-1,-1),Vector2i(1,-1),Vector2i(-1,1),Vector2i(1,1)]:
		var at:Vector2i=(cell+off)/CHUNK
		if not seen.has(at):
			seen[at]=true
			chunk_heat[at]=int(chunk_heat.get(at,0))+1

# Повреждённая постройка, которую ещё никто не чинит; забор и ворота - первыми.
func find_damaged(pos: Vector2, who) -> Variant:
	var best = null
	var bd := INF
	for b in buildings.values():
		if not b.done or float(b.get("wounds",0))<=0 or not (auto_build or b.get("fix",false)): continue
		if villagers.any(func(v):return v!=who and v.alive and v.goal=="mend" and int(v.gdata.get("bid",0))==b.id): continue
		var d:=pos.distance_to(Vector2(b.x*T,b.y*T))+(0.0 if b.type in ["gate","wall"] else 100000.0)
		if b.get("fix",false): d-=200000.0
		if d<bd:
			bd=d
			best=b
	return best


func restore_queue() -> Array:
	return stronghold.data.get("gaps",[]) if stronghold!=null else province.data.get("rebuild",[])


# Сколько построек ждут восстановления или ремонта.
func restore_count() -> int:
	return restore_queue().size()+buildings.values().filter(func(b):return b.done and float(b.get("wounds",0))>0).size()


# Разовый приказ игрока «Отстроить всё»: разрушенное вернуть, повреждённое починить.
func restore_all() -> void:
	restore_order=not restore_queue().is_empty()
	for b in buildings.values():
		if b.done and float(b.get("wounds",0))>0: b.fix=true


# Стройка, на которой долго ничего не происходит, не должна держать остальные.
# Наблюдение живёт только в памяти: после загрузки отсчёт начинается заново.
const STALL_AFTER:=150.0
var site_watch := {}
var site_watch_cd := 0.0

func watch_sites(dt: float) -> void:
	site_watch_cd-=dt
	if site_watch_cd>0.0: return
	var step:=5.0-site_watch_cd
	site_watch_cd=5.0
	var seen:={}
	for b in buildings.values():
		if b.done: continue
		var entry: Dictionary=site_watch.get(b.id,{"prog":float(b.prog),"idle":0.0,"skip":0.0})
		if float(b.prog)>float(entry.prog)+0.001:
			entry.idle=0.0
		elif not raid_on:
			entry.idle=float(entry.idle)+step
		entry.prog=float(b.prog)
		seen[b.id]=entry
	site_watch=seen

func is_stalled(b: Dictionary) -> bool:
	return not b.done and float(site_watch.get(b.id,{}).get("idle",0.0))>=STALL_AFTER

# До стройки нет прохода: не проверяем её снова полминуты.
func skip_site(b: Dictionary) -> void:
	var entry: Dictionary=site_watch.get(b.id,{"prog":float(b.prog),"idle":0.0,"skip":0.0})
	entry.skip=time_s+30.0
	site_watch[b.id]=entry

# Незавершённые стройки в порядке очереди: зависшие - после всех остальных.
func site_queue(pos: Vector2,restoration_only:=false) -> Array:
	var queue:=[]
	for b in buildings.values():
		if b.done or b.get("carrier",0)!=0 or (restoration_only and not b.get("restoring",false)): continue
		if time_s<float(site_watch.get(b.id,{}).get("skip",0.0)): continue
		var priority:=0 if b.get("restoring",false) and b.type in ["gate","wall"] else (1 if b.get("restoring",false) else 2)
		if is_stalled(b): priority+=10
		queue.append([pos.distance_to(Vector2(b.x*T,b.y*T))+priority*100000.0,b.id,b])
	queue.sort_custom(func(p,q): return p[0]<q[0] if p[0]!=q[0] else p[1]<q[1])
	return queue.map(func(entry): return entry[2])

func find_site(pos: Vector2,restoration_only:=false) -> Variant:
	var queue:=site_queue(pos,restoration_only)
	return null if queue.is_empty() else queue[0]


func find_mine(pos: Vector2) -> Variant:
	var best = null
	var bd := 1e9
	for b in buildings.values():
		if b.done and b.type == "mine" and int(b.users) < 2:
			var d := pos.distance_to(Vector2(int(b.x) * T, int(b.y) * T))
			if d < bd:
				bd = d
				best = b
	return best


func collect_grain(field:Dictionary)->int:
	if not is_same(buildings.get(field.get("id")),field) or field.type!="farm" or not field.done or int(field.stage)!=2:
		return 0
	var quantity:int=province.grain_yield(field)
	if stock_cap()-get_stock("grain")<quantity: return -1
	field.stage=0
	field.grow=0.0
	field.hay=true
	field.tender=0
	add_stock("grain",province.harvest(field))
	fx_text(province.middle(field),"+%d зерна"%quantity,Color("ffe28b"))
	return quantity


func find_farm_job(pos: Vector2) -> Variant:
	var best = null
	var bd := INF
	for b in buildings.values():
		if b.done and b.type=="farm" and int(b.stage)==0 and int(b.tender)==0:
			var d:=pos.distance_squared_to(Vector2(b.x*T,b.y*T))
			if d<bd:
				bd=d
				best={"b":b,"act":"plant"}
	return best


func water_spots(pos: Vector2, include_wells:=true) -> Array:
	var out: Array = []
	if include_wells:
		for well in buildings.values():
			if well.type=="well" and well.done:
				out.append_array(access_cells(well))
	var pc := cell_of(pos)
	var picks: Array = []
	for c in bank_cells:
		if stronghold!=null and not stronghold.territory(c): continue
		if revealed[c.y * map_w + c.x] == 0:
			continue
		var d: int = (c.x - pc.x) * (c.x - pc.x) + (c.y - pc.y) * (c.y - pc.y)
		if d > 2500:
			continue
		picks.append([d, c])
	picks.sort_custom(func(a, b): return a[0] < b[0])
	for k in mini(6, picks.size()):
		out.append(picks[k][1])
	return out


func find_bank(pos: Vector2) -> Variant:
	var pc := cell_of(pos)
	var picks: Array = []
	for c in bank_cells:
		if stronghold!=null and not stronghold.inside(c): continue
		if revealed[c.y * map_w + c.x] == 0:
			continue
		var d: int = (c.x - pc.x) * (c.x - pc.x) + (c.y - pc.y) * (c.y - pc.y)
		if d > 2500 or objs[c.y * map_w + c.x] != null:
			continue
		var near_deep := tiles[c.y * map_w + c.x - 1] == G.T_DEEP or tiles[c.y * map_w + c.x + 1] == G.T_DEEP or tiles[c.y * map_w + c.x - map_w] == G.T_DEEP or tiles[c.y * map_w + c.x + map_w] == G.T_DEEP
		picks.append([d - (400 if near_deep else 0), c])
	if picks.is_empty():
		return null
	picks.sort_custom(func(a, b): return a[0] < b[0])
	return picks[rng.randi() % mini(5, picks.size())][1]


func nearest_water_cell(c: Vector2i) -> Vector2i:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var n := c + Vector2i(dx, dy)
			if in_map(n) and tiles[n.y * map_w + n.x] <= G.T_SHALLOW:
				return n
	return c


func base_center() -> Vector2:
	var s := Vector2.ZERO
	var n := 0
	for b in buildings.values():
		s += Vector2(int(b.x), int(b.y))
		n += 1
	if n == 0:
		return Vector2(spawn_cell)
	return s / n


func defense_zone(point:Vector2)->bool:
	var c:=cell_of(point)
	if stronghold!=null: return stronghold.inside(c,3)
	if c.distance_squared_to(spawn_cell)<=100: return true
	for b in buildings.values():
		if b.done and b.type in ["house","townhall","barracks","tower","gate","storage"] and c.distance_squared_to(Vector2i(b.x,b.y))<=49: return true
	return false

func settlement_area_contains(c: Vector2i) -> bool:
	if stronghold!=null: return stronghold.territory(c)
	# Стартовая зона всегда остаётся доступной; каждое здание расширяет
	# поселение вокруг себя. Зоны объединяются, поэтому поселение растёт
	# вслед за новыми домами и постройками.
	if Vector2(c - spawn_cell).length() <= 12.0:
		return true
	for b in buildings.values():
		var center := Vector2(int(b.x) + int(b.sx) * 0.5, int(b.y) + int(b.sy) * 0.5)
		if Vector2(c).distance_to(center) <= 12.0:
			return true
	return false


func find_explore(pos: Vector2, vid: int) -> Variant:
	var pc := cell_of(pos)
	var best_o = null
	var bd := 1e9
	for o in poi:
		if int(o.amt) <= 0:
			continue
		var oc := Vector2i(int(o.x), int(o.y))
		if not settlement_area_contains(oc):
			continue
		var i := int(o.y) * map_w + int(o.x)
		if revealed[i] == 0 or (claimed.has(i) and claimed[i] != vid):
			continue
		var d := Vector2(o.x - pc.x, o.y - pc.y).length()
		if d < bd:
			bd = d
			best_o = o
	if best_o != null and bd < 75.0:
		return {"kind": "loot", "obj": best_o}
	var best = null
	bd = 1e9
	for k in 70:
		var ang := rng.randf() * TAU
		var r := rng.randf_range(4.0, 15.0)
		var c := Vector2i(int(pc.x + cos(ang) * r), int(pc.y + sin(ang) * r))
		if c.x < 3 or c.y < 3 or c.x >= map_w - 3 or c.y >= map_h - 3:
			continue
		if not settlement_area_contains(c):
			continue
		var i2 := c.y * map_w + c.x
		if revealed[i2] == 1 or solid[i2] == 1 or tiles[i2] <= G.T_SHALLOW or not _near_revealed(c, 3):
			continue
		var d2 := Vector2(c - pc).length()
		if d2 < bd:
			bd = d2
			best = c
	if best != null:
		return {"kind": "explore", "cell": best}
	return null


# During one synchronous simulation step positions and life are read
# from live objects. Preserve insertion order for ties. Outside the step
# tools and loading code can change raid flags, so use the original array.
var tracking_targets:=false
var target_count:=-1
func _targets(raid_only:bool)->Array:
	if not tracking_targets: return animals
	if target_count!=animals.size():
		target_count=animals.size()
		combatants.clear()
		attackers.clear()
		for unit:Animal in animals:
			if unit.alive and unit.hostile():
				combatants.append(unit)
				if unit.raider: attackers.append(unit)
	return attackers if raid_only else combatants

func nearest_hostile(pos: Vector2, r: float) -> Variant:
	var best = null
	var bd := r*r
	if r<=0: return null
	for a:Animal in _targets(false):
		var d:=a.pos.distance_squared_to(pos)
		if d<bd and a.alive and a.hostile():
			bd=d
			best=a
	return best


func nearest_villager(pos: Vector2, r: float) -> Variant:
	var best = null
	var bd := r
	for v in villagers:
		if v.alive and not v.inside:
			var d: float = v.pos.distance_to(pos)
			if v.spartan and d<r: d*=0.45
			if d < bd:
				bd = d
				best = v
	return best


# Цель для налётчика: соседние жители делятся между врагами, а не достаются все одному.
func victim(a, r: float, reach: float = 33.0, skip_post: bool = false) -> Variant:
	if a.focus != 0 and a.focus_t > 0.0:
		for v in villagers:
			if v.id == a.focus:
				if v.alive and not v.inside and not (skip_post and v.post != 0) and a.pos.distance_to(v.pos) < r:
					return v
				break
	var taken := {}
	for o:Animal in _targets(true):
		if o != a and o.alive and o.raider and o.focus != 0:
			taken[o.focus] = int(taken.get(o.focus, 0)) + 1
	var best = null
	var rank := INF
	for v in villagers:
		if not v.alive or v.inside or (skip_post and v.post != 0): continue
		var d: float = a.pos.distance_to(v.pos)
		if d >= r: continue
		# спартанец в пределах удара забирает внимание на себя
		if v.spartan and d < reach:
			best = v
			break
		var score := d * (0.55 if v.spartan and d < 210.0 else 1.0) + 90.0 * int(taken.get(v.id, 0)) - (30.0 if v.id == a.focus else 0.0)
		if score < rank:
			rank = score
			best = v
	a.focus = 0 if best == null else int(best.id)
	a.focus_t = 1.0 + 0.1 * float(a.get_instance_id() % 6)
	return best


# Цель для защитника: враги распределяются между бойцами.
func spread_foe(guard, inside_only: bool) -> Variant:
	var taken := {}
	for v in villagers:
		if v != guard and v.alive and v.state == "hunt" and v.hunt_target != null:
			taken[v.hunt_target] = int(taken.get(v.hunt_target, 0)) + 1
	var best = null
	var rank := INF
	for a:Animal in _targets(true):
		if not a.alive or not a.raider: continue
		if inside_only and not stronghold.inside(cell_of(a.pos), 3): continue
		var score: float = guard.pos.distance_to(a.pos) + 120.0 * int(taken.get(a, 0))
		if score < rank:
			rank = score
			best = a
	return best


# Налётчики не слипаются в одну колонну.
func _separate_raiders() -> void:
	var bins := {}
	for a:Animal in _targets(true):
		if not a.alive or not a.raider: continue
		var cell := cell_of(a.pos)
		var index := cell.x + cell.y * map_w
		var nearby: Array = []
		# Only consider bins intersecting the 14 px separation circle.
		var low:=cell_of(a.pos-Vector2(14,14))
		var high:=cell_of(a.pos+Vector2(14,14))
		for y in range(low.y,high.y+1):
			for x in range(low.x,high.x+1):
				var key:=y*map_w+x
				if bins.has(key): nearby.append_array(bins[key])
		if not bins.has(index): bins[index] = []
		bins[index].append(a)
		for u in nearby:
			var delta: Vector2 = a.pos - u.pos
			if delta.length_squared() >= 196.0: continue
			var axis := delta.normalized() if delta.length_squared() > 0.001 else Vector2.RIGHT.rotated(float(a.get_instance_id() % 628) * 0.01)
			var push := axis * (14.0 - delta.length()) * 0.25
			for pair in [[a, push], [u, -push]]:
				var np: Vector2 = pair[0].pos + pair[1]
				if walkable_px(np) and (not in_water_px(np) or in_water_px(pair[0].pos)):
					pair[0].pos = np


func short_of_food() -> bool:
	var nutrition:=0.0
	for item in G.FOOD_VAL:
		nutrition+=get_stock(item)*float(G.FOOD_VAL[item])
	for v in villagers:
		if not v.alive: continue
		for item in ["bread","meat","grain"]:
			nutrition+=(int(v.carry.get(item,0))+int(v.pocket.get(item,0)))*float(G.FOOD_VAL[item])
	return nutrition<60.0*villagers.size()

func find_prey(pos: Vector2) -> Variant:
	var options:=[]
	var bd := 35.0 * T
	for a:Animal in animals:
		if a.alive and a.livestock():
			if a.pen != 0 and (a.pen < 0 or pen_load(a.pen) <= 2): continue
			if villagers.any(func(v): return v.alive and v.state=="hunt" and v.hunt_target==a): continue
			var c := cell_of(a.pos)
			# Не выбираем добычу за пределами поселения: иначе охотник снова
			# начинал погоню за тем же зверем сразу после отказа от неё.
			if not settlement_area_contains(c):
				continue
			if revealed[c.y * map_w + c.x] == 0:
				continue
			var d: float = a.pos.distance_to(pos)
			if d<bd: options.append([d,a])
	options.sort_custom(func(a,b):return a[0]<b[0])
	for option in options:
		var candidate:Animal=option[1]
		if option[0]<=18 or path_any(pos,[cell_of(candidate.pos)])!=null: return candidate
	return null


func can_wild_attack(a: Animal) -> bool:
	# The first minutes let a new settlement establish itself.
	if time_s < G.DAY_LEN or raid_on:
		return false
	return a.pos.distance_to(settlement_center()) > 120.0 or day_num() >= 3


const HEAVY_SOURCES := ["петарды", "Гном с дубинкой", "Эльф-лучник"]

func hurt_villager(v, dmg: float, src: String, att = null) -> void:
	if not v.alive or v.hp <= 0.0:
		return
	if src!="Яд ведьмы" and stronghold!=null: dmg*=1.0-0.05*int(stronghold.data.get("armor",0))
	if src!="Яд ведьмы" and G.is_fighter(v.prof) and v.armor > 0.0:
		# динамит, дубинки гномов и стрелы эльфов разбивают броню втрое быстрее зубов
		var wear := 3.0 if src in HEAVY_SOURCES else 1.0
		v.armor = maxf(0.0, v.armor - dmg * wear)
		dmg *= 1.0 - G.military_armor_reduction(military_rank())
	v.flinch=0.17
	v.recoil=-1.0 if att!=null and att.pos.x>v.pos.x else 1.0
	var actual_loss:=minf(v.hp,dmg)
	v.loss.note(time_s,v.hp,dmg)
	v.hp -= dmg
	attack_t = 6.0
	if att != null and not att.raider:
		wild_attack_cd = 2.5
	# Мирный житель отвечает только тому, кто ударил его в упор, без погони.
	if att!=null and att.alive and v.hp>0 and not G.is_fighter(v.prof) and v.atk_cd<=0 and v.toss<0 and v.pos.distance_squared_to(att.pos)<=34*34 and att.kind not in ["bird","shark"]:
		v.atk_cd=2.0
		v.swing=0.24
		v.aim=v.pos.direction_to(att.pos)
		hit_animal(att,2.0,null)
	if att != null and att.alive:
		for g in villagers:
			if g != v and g.alive and g.state != "hunt" and g.state != "sleep" and g.hp > Villager.MAXHP * 0.4:
				var dd: float = g.pos.distance_to(v.pos)
				var guard: bool = G.is_fighter(g.prof)
				var help_r: float = 420.0 if att.raider else 110.0
				if (guard and dd < 450.0) or dd < help_r:
					g.help_call(att, v)
	v.death_cause = "нападения (%s)" % src
	damage_fx(v,actual_loss)
	sfx_at(v.pos, ("hurt_f" if v.female else "hurt_m") + str(rng.randi_range(1, 3)), float(v.vpitch))
	if src not in ["Яд ведьмы","Королева пауков","Песчаный паук"] and v.state != "hunt" and v.goal!="shore":
		v.interrupt()


func fire_arrow(archer, target, dmg: float) -> void:
	if archer.prof == "archer":
		if archer.arrows <= 0:
			return
		archer.arrows -= 1
	_launch_arrow(archer.pos + Vector2(0,-13),target,dmg,archer)


func enemy_arrow(shooter, target, dmg: float) -> void:
	var start: Vector2 = shooter.pos + Vector2(0, -16)
	var aim: Vector2 = target.pos + Vector2(0, -7)
	shots.append({"a": start, "b": aim, "elapsed": 0.0, "duration": clampf(start.distance_to(aim) / 380.0, 0.18, 0.7),
		"target": target, "damage": dmg, "owner": null, "hostile": true, "src": "Эльф-лучник"})
	sfx_at(start, "bow")


func _launch_arrow(start: Vector2, target, damage: float, owner = null) -> void:
	if target == null or not target.alive:
		return
	var aim: Vector2 = target.pos + Vector2(0,-7)
	var velocity: Vector2 = target.velocity.limit_length(110.0)
	var duration := clampf(start.distance_to(aim)/455.0,0.22,0.85)
	for i in 2:
		duration = clampf(start.distance_to(aim+velocity*duration)/455.0,0.22,0.85)
	shots.append({"a":start,"b":aim+velocity*duration,"elapsed":0.0,"duration":duration,
		"target":target,"damage":damage,"owner":owner})
	sfx_at(start,"bow")


func _advance_stones(dt:float)->void:
	for i in range(stones.size()-1,-1,-1):
		var rock:Dictionary=stones[i]
		rock.elapsed+=dt
		if rock.elapsed<rock.duration: continue
		stones.remove_at(i)
		var victim:Animal=rock.target
		if not victim.alive or not victim.hostile(): continue
		if (victim.pos+Vector2(0,-7)).distance_squared_to(rock.b)<=16*16:
			hit_animal(victim,7.0,rock.owner if rock.owner.alive else null,false,true)

func _pebble(p:Vector2)->void:
	draw_circle(p,3.1,Color("392d2a"))
	draw_circle(p,2.35,Color("90857c"))
	draw_circle(p+Vector2(-0.6,-0.9),1.22,Color("f2dfc2"))

func _advance_arrows(dt: float, count := -1) -> void:
	if count < 0:
		count = shots.size()
	for i in range(count-1,-1,-1):
		var s: Dictionary = shots[i]
		s.elapsed += dt
		if s.elapsed < s.duration:
			continue
		shots.remove_at(i)
		var target = s.target
		if s.get("hostile",false):
			if target!=null and target.alive and target.pos.distance_to(s.b)<26:
				hurt_villager(target,s.damage,s.get("src","Лучник"))
			elif s.get("building")!=null and buildings.has(s.building.id):
				stronghold.strike(s.building,s.damage)
			continue
		if not target.alive:
			continue
		# На длинном кадре проверяем положение в момент прилёта.
		var impact: Vector2 = target.pos + Vector2(0,-7) - target.velocity*(s.elapsed-s.duration)
		var radius := maxf(10.0,float(Animal.STATS[target.kind].fw)*0.52)
		if impact.distance_squared_to(s.b) <= radius*radius:
			sfx_at(impact,"arrowhit")
			hit_animal(target,s.damage,s.owner if s.owner != null and s.owner.alive else null,true)


func hit_animal(a, dmg: float, by, arrow:=false, stone:=false) -> void:
	if not stone and by!=null and by.prof=="hunter" and (not a.livestock() or by.pos.distance_to(a.pos)>19 or not short_of_food()): return
	if by!=null and by.prof=="archer" and a.livestock(): return
	if a.kind=="bird" and (by==null or by.prof!="archer"): return
	var was: bool = a.alive
	a.flinch=0.17
	a.recoil=-1.0 if by!=null and by.pos.x>a.pos.x else 1.0
	if a.commander and a.hp>a.maxhp*0.5 and raiders_alive()>1:
		dmg*=0.5
	var actual_loss:=minf(a.hp,dmg) if was else 0.0
	a.hurt(dmg, by)
	if was and a.commander and a.alive and a.hp<=a.maxhp*0.5 and a.hp+dmg>a.maxhp*0.5:
		msg("Щит Крейгарда разбит. Теперь он атакует быстрее!")
	if was and not a.alive:
		milestone.emit(a.kind if a.enemy=="" else a.enemy)
	damage_fx(a,actual_loss)
	if a.enemy!="":
		if was and not a.alive and stronghold!=null:
			var stats:Dictionary=stronghold.data
			stats.kills=int(stats.get("kills",0))+1
			if a.enemy=="giant": stats.giants=int(stats.get("giants",0))+1
		if not arrow: sfx_at(a.pos,"hit")
		return
	var animal_sound: Dictionary = Animal.STATS[a.kind]
	if not arrow: sfx_at(a.pos, "hit")
	if was and not a.alive:
		var death:=str(animal_sound.get("death_snd",animal_sound.snd))
		if not death.is_empty(): sfx_at(a.pos,death,float(animal_sound.get("death_pitch",0.0)))
	elif not arrow or animal_sound.get("hurt_snd",animal_sound.snd)!="hit":
		sfx_at(a.pos, str(animal_sound.get("hurt_snd", animal_sound.snd)), float(animal_sound.get("hurt_pitch", 0.0)))
	if was and not a.alive and by != null:
		if a.kind=="bandit":
			province.recover(a)
			by.add_skill(by.prof,0.3)
			return
		var meat: int = int(Animal.STATS[a.kind].meat)
		if meat <= 0:
			by.add_skill(by.prof, 0.3)
			msg("%s одолел: %s" % [by.vname, Animal.STATS[a.kind].name])
			return
		by.carry["meat"] = int(by.carry.get("meat", 0)) + meat
		by.add_skill(by.prof, 0.2)
		fx_text(by.pos, "+%d Мясо" % meat, Color(1, 0.6, 0.5))
		if a.hostile():
			msg("%s одолел: %s" % [by.vname, Animal.STATS[a.kind].name])


# =================================================================== крафт
# Глобальный уровень подготовки определяется лучшей ДОСТРОЕННОЙ казармой.
# Несколько казарм не складывают бонусы; без казармы остаются базовые параметры.
func military_rank() -> int:
	var rank := 1
	for bid in barracks_ids:
		var b = buildings.get(bid)
		if b != null and b.done:
			rank = maxi(rank, clampi(int(b.lvl), 1, 3))
	return rank


func cavalry_unlocked() -> bool:
	return military_rank() == 3


func has_station(st: String, min_level: int = 1) -> bool:
	for b in buildings.values():
		if b.done and b.type == st and int(b.get("lvl", 1)) >= min_level:
			return true
	return false


func start_craft(rid: String) -> String:
	for r in G.RECIPES:
		if r.id == rid:
			if not has_station(r.st):
				return "Нужно построить: " + str(G.STATION_NAME[r.st])
			for k in r["in"]:
				if get_stock(str(k)) < int(r["in"][k]):
					return "Не хватает: " + str(G.RES_NAME[k])
			for k in r["in"]:
				take_stock(str(k), int(r["in"][k]))
			craft_queue.append({"id": rid, "left": float(r.t), "name": r.name})
			G.sfx("click")
			return ""
	return "Неизвестный рецепт"


# =================================================================== симуляция
func _auto_assign_jobs() -> void:
	# Жители без работы и простаивающие жители сами закрывают дефицит профессий.
	if villagers.is_empty():
		return
	var population := villagers.size()
	var has_farm := false
	var has_barracks := false
	var has_building_work := false
	for b in buildings.values():
		if b.type == "farm" and b.done:
			has_farm = true
		elif b.type == "barracks" and b.done:
			has_barracks = true
		if not b.done or float(b.get("upg", 0.0)) > 0.0:
			has_building_work = true
	var desired := {
		"builder": mini(3, maxi(1, int(ceil(float(population) * 0.15)))),
		"miner": mini(10,maxi(1,ceili(population*0.5))),
		"farmer": 1 if has_farm else 0,
		"hunter": mini(4, int(ceil(float(population) * 0.20))) if population >= 5 else 0,
		"explorer": mini(2, int(ceil(float(population) * 0.10))) if population >= 9 else 0,
		"swordsman": 1 if has_barracks and population >= 6 else 0,
		"fisher": 1 if not bank_cells.is_empty() and population >= 8 else 0
	}
	if population >= 4 and has_building_work:
		desired["builder"] = mini(3, int(desired["builder"]) + 1)
	if food_total() < 25 and population >= 6:
		desired["miner"] = mini(6, int(desired["miner"]) + 1)
	if has_barracks and population >= 4:
		desired["spearman"] = maxi(1, population / 5)
		desired["archer"] = maxi(1,population/6)
	if stronghold!=null: desired=stronghold.roles()
	for role in G.RECRUITS:
		if not can_train(role): desired.erase(role)
	var counts := {}
	for role in desired:
		counts[role] = 0
	for v in villagers:
		if counts.has(v.prof):
			counts[v.prof] = int(counts[v.prof]) + 1
	for v in villagers:
		if not v.alive or v.state != "idle" or not v.order.is_empty() or not v.order_q.is_empty():
			continue
		if v.job_locked or v.mounted or v.job_wait > 0.0:
			continue
		if v.prof != "none":
			if not desired.has(v.prof) or int(counts[v.prof]) <= int(desired[v.prof]):
				continue
		var best_role := ""
		var best_score := 0.0
		for role in desired:
			var need := int(desired[role])
			var have := int(counts.get(role, 0))
			if have >= need:
				continue
			var priority := 1.0
			match str(role):
				"spearman":
					priority = 1.65
				"builder":
					priority = 1.35
				"miner":
					priority = 1.25
				"farmer":
					priority = 1.1
				"hunter":
					priority = 1.0
				"guard":
					priority = 1.05
				"explorer":
					priority = 0.75
				"fisher":
					priority = 0.7
			var score := float(need - have) / float(maxi(1, need)) * priority
			if score > best_score:
				best_score = score
				best_role = str(role)
		if stronghold!=null and v.prof=="none" and best_role=="": best_role="miner"
		if best_role != "" and v.prof != best_role:
			if counts.has(v.prof):
				counts[v.prof] = maxi(0, int(counts[v.prof]) - 1)
			v.prof = best_role
			v.job_wait = 180.0
			counts[best_role] = int(counts[best_role]) + 1
			v.act = "Новая работа: " + str(G.PROF_NAME.get(best_role, best_role))


func _purge_chat(delta: float) -> void:
	chat_purge_t -= delta
	if chat_purge_t > 0.0:
		return
	chat_purge_t = 3.0
	var now := Time.get_ticks_msec()
	var hn := hint_log.size()
	hint_log = hint_log.filter(func(m): return now - int(m.ms) < HINT_LIFE_MS)
	if hint_log.size() != hn:
		hint_ver += 1
		hint_unread = mini(hint_unread, hint_log.size())
	if chat_log.is_empty():
		return
	var before := chat_log.size()
	chat_log = chat_log.filter(func(m): return m.has("dialogue") or now - int(m.ms) < CHAT_LIFE_MS)
	if chat_log.size() != before:
		chat_ver += 1
		chat_unread = mini(chat_unread, chat_log.size())


var alarm_gates:=[]
var door_open:={}      # id ворот -> насколько открыты створки (только вид, не сохраняется)
var door_scan:=0.0
var door_list:=[]
var gate_alarm:=false
var gate_raid:=false
var gate_hold:=0.0
var gate_scan:=0.0

# Ворота закрыты во время волны и пока враг у города. Вне волны свои проходят, чтобы никто не застрял снаружи.
func sync_gates()->void:
	gate_raid=raid_on
	gate_alarm=raid_on or gate_hold>0.0
	alarm_gates.clear()
	for b in buildings.values():
		if b.type!="gate" or not b.done: continue
		var cell:=Vector2i(b.x,b.y)
		_set_blocked(cell,gate_alarm)
		if gate_alarm:
			alarm_gates.append(b)
			if not raid_on and astar_ready: astar.set_point_solid(cell,false)

func _town_threatened()->bool:
	var gates:=buildings.values().filter(func(b):return b.type=="gate" and b.done)
	if gates.is_empty(): return false
	for a:Animal in animals:
		if not a.alive or not a.hostile(): continue
		if cell_of(a.pos).distance_squared_to(spawn_cell)<=100: return true
		for b in gates:
			if a.pos.distance_squared_to(center_of(Vector2i(b.x,b.y)))<200.0*200.0: return true
	return false

func _watch_gates(delta:float)->void:
	if frozen or speed<=0.0: return
	gate_hold=maxf(0.0,gate_hold-delta)
	gate_scan-=delta
	if gate_scan<=0.0:
		gate_scan=0.5
		if _town_threatened(): gate_hold=8.0
	if (raid_on or gate_hold>0.0)!=gate_alarm or raid_on!=gate_raid:
		var was:=gate_alarm
		sync_gates()
		if gate_alarm and not was and not alarm_gates.is_empty(): msg("Враг у города: ворота закрыты!")

const DOOR_SPEED := 2.4

# Створки: открыты в мирное время и пока в проёме идёт свой житель, иначе закрываются.
func _swing_doors(delta: float) -> void:
	door_scan -= delta
	if door_scan <= 0.0 or door_list.any(func(g): return not buildings.has(g.id)):
		door_scan = 0.5
		door_list = buildings.values().filter(func(g): return g.type == "gate")
	for gate in door_list:
		var goal := 0.0 if gate_alarm else 1.0
		if gate_alarm:
			var mid := center_of(Vector2i(gate.x, gate.y))
			for v in villagers:
				if v.alive and not v.inside and v.pos.distance_squared_to(mid) < 26.0 * 26.0 and v.guard_pass(mid):
					goal = 1.0
					break
		var now: float = door_open.get(gate.id, goal)
		door_open[gate.id] = move_toward(now, goal, delta * DOOR_SPEED)

func vertical_gate(cell:Vector2i)->bool:
	var mask:=wall_mask(cell)
	return (mask&5)!=0 and ((mask&10)==0 or ((mask&5)==5 and (mask&10)!=10))

func _draw_gate(b: Dictionary, level: int, feet: Vector2) -> void:
	if vertical_gate(Vector2i(b.x,b.y)):
		draw_set_transform(feet-Vector2(0,16),PI/2)
		_gate_panels(b,level,Vector2(0,27))
		draw_set_transform(Vector2.ZERO)
	else:
		_gate_panels(b,level,feet)

func _gate_panels(b: Dictionary, level: int, feet: Vector2) -> void:
	var sheet := Skins.atlas("walls")
	var open: float = door_open.get(b.id, 0.0 if gate_alarm else 1.0)
	var size := Vector2(36, 54)
	var at := feet - Vector2(size.x * 0.5, size.y)
	if open >= 0.999:
		draw_texture_rect_region(sheet, Rect2(at, size), Skins.gate_region(level, true))
		return
	if open <= 0.001:
		draw_texture_rect_region(sheet, Rect2(at, size), Skins.gate_region(level, false))
		return
	# открытый проём снизу, поверх него две створки, сжимающиеся к своим петлям
	draw_texture_rect_region(sheet, Rect2(at, size), Skins.gate_region(level, true))
	var closed := Skins.gate_region(level, false)
	var k := closed.size.x / size.x
	var width := 11.0 * (1.0 - open * 0.85)
	var shade := Color.WHITE.darkened(open * 0.35)
	draw_texture_rect_region(sheet, Rect2(at + Vector2(7, 10), Vector2(width, 42)), Rect2(closed.position + Vector2(7, 10) * k, Vector2(11, 42) * k), shade)
	draw_texture_rect_region(sheet, Rect2(at + Vector2(29 - width, 10), Vector2(width, 42)), Rect2(closed.position + Vector2(18, 10) * k, Vector2(11, 42) * k), shade)

var sim_acc:=0.0
var blend:=1.0
var light_acc:=0.0
var relief:=false
var load_score:=0.0
var render_wait:=0.0

func sample_load(dt:float)->void:
	# Two seconds under load, twelve healthy seconds to restore detail.
	if frozen or dt<=0 or dt>0.25: return
	var slow:=dt>1.0/minf(42.0,float(G.FPS[int(G.settings.frames)])*0.82)
	if slow: load_score=minf(2,load_score+dt)
	elif dt<=1.0/minf(48.0,float(G.FPS[int(G.settings.frames)])*0.91):
		load_score=maxf(0,load_score-dt*(0.16 if relief else 1.0))
	if load_score>=2: relief=true
	elif load_score<=0: relief=false

func _process(delta: float) -> void:
	sample_load(delta)
	_purge_chat(delta)
	_talk_clock(delta)
	anim_t += delta
	if speed > 0.0 and not frozen:
		mill_angle=fmod(mill_angle+delta*speed*0.72,TAU)
		sim_acc+=minf(delta,0.1)
		# При большой нагрузке шаг логики 1/30 с, отрисовка остаётся независимой.
		var step:=1.0/24 if villagers.size()>=40 or animals.size()>=140 else 1.0/30
		while sim_acc>=step and not frozen:
			sim_acc-=step
			for v in villagers: v.render_prev=v.pos
			for a in animals: a.render_prev=a.pos
			_sim(step*speed)
		blend=sim_acc/step
	else:
		blend=1.0
		sim_acc=0.0
	_watch_gates(delta)
	_swing_doors(delta)
	light_acc+=delta
	_update_visuals(delta)
	_refresh_ground()
	if foliage == null and camera != null:
		foliage = Foliage.new()
		foliage.world = self
		add_child(foliage)
	if foliage != null: foliage.tick(delta)
	meadow_wait-=delta
	if meadow!=null and meadow_wait<=0:
		meadow_wait=0.1 if relief or frozen else 0.05
		meadow.queue_redraw()
	render_wait-=delta
	if not frozen or render_wait<=0:
		render_wait=1.0/15.0
		queue_redraw()


func _separate_villagers() -> void:
	var bins:={}
	for v in villagers:
		if v.inside or not v.alive or v.drowning or v.state=="enter_home":
			continue
		# Стройка или перенос могли закрыть клетку под жителем.
		if not walkable_px(v.pos) and not v.guard_pass(v.pos):
			var free_cells := land_cells_near(v.pos, 4, 1)
			if not free_cells.is_empty():
				v.interrupt()
				v.pos = center_of(free_cells[0])
		var cell:=cell_of(v.pos)
		var index:=cell.x+cell.y*map_w
		var nearby:Array=[]
		for dy in range(-1,2):
			for dx in range(-1,2):
				var key:=index+dy*map_w+dx
				if bins.has(key): nearby.append_array(bins[key])
		if not bins.has(index): bins[index]=[]
		bins[index].append(v)
		for u in nearby:
			if v.pos.distance_squared_to(u.pos) >= 144.0:
				continue
			var delta: Vector2 = v.pos - u.pos
			var axis := delta.normalized() if delta.length_squared() > 0.001 else Vector2.RIGHT.rotated(float(v.id + u.id) * 2.4)
			var push := axis * (12.0 - delta.length()) * 0.5
			for actor in [v, u]:
				if actor.on_break() or actor.state == "walk" or (actor.state=="work" and actor.work_kind in ["gather","lane"]):
					continue
				var offset := push if actor == v else -push
				if u.on_break() or v.on_break() or u.state == "walk" or v.state == "walk":
					offset *= 2.0
				var np: Vector2 = actor.pos + offset
				if cell_of(np) == cell_of(actor.pos) and walkable_px(np):
					actor.pos = np


func _sim(dt: float) -> void:
	for i in range(wrecks.size()-1,-1,-1):
		wrecks[i].age+=dt
		if wrecks[i].age>=6 or bgrid[wrecks[i].cell]!=0: wrecks.remove_at(i)
	wilds.tick(self,real_dt(dt))
	_advance_stones(dt)
	var in_flight := shots.size()
	var old_season:=season()
	time_s += dt
	if not story.is_empty() and not villagers.is_empty():
		var sunset:=G.DAY_LEN*0.8
		var dawn:=G.DAY_LEN*1.25
		if time_s>=sunset and time_s-dt<sunset:
			villagers[0].bubble("У врат вспыхнул второй огонь!",5.0)
			msg("Сумерки. За деревьями дважды вспыхивает огонь.")
		if time_s>=dawn and time_s-dt<dawn:
			villagers[-1].bubble("Рейнар принёс карту!",5.0)
			msg("Рассвет. Проверьте записи в журнале главы.")
	if not won and reached_goal():
		won=true
		frozen=true
		game_over.emit()
		return
	if old_season != season():
		_season_apples()
	if old_season!=3 and season()==3:
		weather="snow"
		weather_t=110.0
		_winter_visitor()
	elif old_season==3 and season()!=3:
		for a:Animal in animals:
			if a.kind=="polar": a.alive=false
	_update_fireworks(real_dt(dt))
	_update_chat(dt)
	wild_attack_cd = maxf(0.0, wild_attack_cd - real_dt(dt))
	_update_snow(dt)
	_update_litter(dt)
	warn_cd = maxf(0.0, warn_cd - dt)
	upg_cd = maxf(0.0, upg_cd - dt)
	_update_weather(dt)
	if temp_mod_t > 0.0:
		temp_mod_t -= dt
		if temp_mod_t <= 0.0:
			temp_mod = 0.0
	_walk_horse(real_dt(dt))
	crews.clear()
	collect_heat()
	update_thaw(dt)
	winter_temp=ambient_temp()
	tracking_targets=true
	target_count=-1
	scanning_residents=true
	var inspected=selected.get("ref")
	if not inspected is Villager: stats_target=null
	var checking_animal:=inspected is Animal
	for v in villagers.duplicate():
		v.tick(dt)
		if is_same(v,inspected) and dt>0:
			if stats_target!=v:
				stats_target=v
				v.stats_time=0
				v.stats_ready=false
			v.sample_stats(dt)
		v.reveal_cd -= dt
		if v.reveal_cd <= 0.0 and stronghold==null:
			v.reveal_cd = 0.5
			var cell:=cell_of(v.pos)
			var radius:=8 if v.prof=="explorer" else 4
			if cell!=v.last_reveal or radius!=v.last_radius:
				reveal(cell,radius)
				v.last_reveal=cell
				v.last_radius=radius
		if v.hp <= 0.0 and v.alive:
			_kill_villager(v)
	scanning_residents=false
	var near_view:=Rect2()
	if camera!=null:
		var view_size:=get_viewport_rect().size/camera.zoom
		near_view=Rect2(camera.get_screen_center_position()-view_size*0.5,view_size).grow(160)
	var distant:=far_view()
	var use_lod:=camera!=null or animals.size()>200
	for a:Animal in animals.duplicate():
		if not a.alive:
			a.unlink()
			animals.erase(a)
			_forget_buckets()
			continue
		var elapsed:float=dt+a.lod_dt
		# вне экрана звери думают реже: спокойные и блуждающие - раз в 0,25 с, остальные - раз в 0,12 с
		if use_lod and not a.raider and a.angry_t<=0.0:
			var seen:=near_view.has_point(a.pos)
			if not seen or (distant and a.pen==0):
				var calm:=a.state=="idle" or a.state=="wander" or a.kind=="bird" or a.kind=="fish" or a.kind=="dolphin"
				var wait:float=(0.12 if calm else 0.08) if seen else (0.4 if calm else 0.2)
				# у каждого зверя свой ритм, чтобы сотни зверей не думали в один и тот же шаг (рывки)
				wait*=0.85+0.04*float(a.get_instance_id()%8)
				if elapsed<wait:
					a.lod_dt=elapsed
					continue
		a.lod_span=elapsed if elapsed>dt and elapsed<=0.21 and distant and near_view.has_point(a.pos) else 0.0
		a.lod_dt=0
		var previous: Vector2 = a.pos
		if checking_animal and is_same(a,inspected):
			var stamina:=a.stam
			a.tick(elapsed)
			a.stam_rate=(a.stam-stamina)/maxf(elapsed,0.0001)
		else: a.tick(elapsed)
		if a.lod_span>0:
			a.lod_start=previous
		a.velocity = (a.pos-previous)/maxf(elapsed,0.0001)
		if not a.alive:
			a.unlink()
			animals.erase(a)
			_forget_buckets()
	_advance_arrows(dt,in_flight)
	province.tick(dt)
	watch_sites(dt)
	_separate_villagers()
	_separate_raiders()
	# ратуша развивается автоматически, когда поселение доросло и накопило ресурсы.
	# Это открывает следующие уровни для домов и остальных построек.
	var sites:=buildings.values()
	if auto_build and ghost.is_empty():
		for hall in sites:
			if hall.type == "townhall" and hall.done and float(hall.upg) <= 0.0:
				if int(hall.get("lvl", 1)) < 3:
					start_hall_upgrade(hall)
				break
	# костры прогорают; жители сами подбрасывают дрова и разжигают
	for cb in sites:
		if cb.type == "campfire" and cb.done:
			var fr := 100.0 / G.DAY_LEN
			if weather == "rain" or weather == "storm":
				cb.fuel = 0.0
				if lights.has(cb.id):
					lights[cb.id].energy=0.0
					lights[cb.id].visible=false
				continue
			elif weather == "snow":
				fr *= 1.4
			var was: bool = float(cb.get("fuel", 100.0)) > 0.0
			cb.fuel = maxf(0.0, float(cb.get("fuel", 100.0)) - fr * dt)
			if was and float(cb.fuel) <= 0.0:
				msg("Костёр погас. Нужны дрова: жители разожгут его сами.")
				hint("fire_out", "Костёр погас! Без огня холодно и темно. Жители разожгут его сами, если на складе есть дрова (2 шт.).", 200.0)
	# башни
	for b in sites:
		if not b.done: continue
		var kind:String=b.type
		if kind=="clinic" or kind=="glasshouse":
			service_tick(b,dt)
		elif kind=="tower":
			b.cd = maxf(0.0, float(b.cd) - dt)
			if float(b.cd) <= 0.0:
				var tp := tower_center(b)
				var tg = nearest_hostile(tp, tower_range_px(int(b.lvl)))
				if tg==null: b.cd=0.2
				if tg != null:
					var manned:bool=stronghold!=null and stronghold.staffed(b)
					var heavy:bool=stronghold!=null and b.x<spawn_cell.x
					b.cd = (1.45 if heavy else 0.88) if manned else (1.05 if stronghold!=null else 1.5)
					_launch_arrow(tp,tg,tower_damage(int(b.lvl))*(2.1 if heavy and manned else 1.0))
		elif kind=="farm" and int(b.stage) == 1:
			var gm := 1.0
			if weather == "rain":
				gm = 1.4
			if season() == 3:
				gm = 0.2
			if is_night():
				gm *= 0.4
			b.grow = float(b.grow) + dt * gm
			if float(b.grow) >= 60.0:
				b.stage = 2
	tracking_targets=false
	combatants.clear()
	attackers.clear()
	# отрастание ягод и грибов
	if int(time_s * 2.0) != int((time_s - dt) * 2.0):
		_regrow(0.5)
	# крафт
	if not craft_queue.is_empty():
		var q = craft_queue[0]
		q.left = float(q.left) - dt
		if float(q.left) <= 0.0:
			var made: Array[String] = []
			for r in G.RECIPES:
				if r.id == q.id:
					for k in r.out:
						add_stock(str(k), int(r.out[k]))
						made.append("%s +%d (на складе %d)" % [G.RES_NAME[k], int(r.out[k]), get_stock(k)])
			if not story.is_empty() and q.id=="bread" and not story.bread:
				story.bread=true
				if not villagers.is_empty(): villagers[0].bubble("Разделим на четверых. Как дома.",4.0)
			msg("Готово: " + ", ".join(made))
			craft_queue.pop_front()
	_bucket_t -= dt
	assign_t -= dt
	if assign_t <= 0.0:
		assign_t = 3.0
		assign_homes()
		_pasture()
		_auto_assign_jobs()
		_plan_pen()
	if stronghold!=null:
		stronghold.economy(real_dt(dt))
	else:
		_events(dt)
	_raid_tick(dt)
	_hint_scan(dt)
	respawn_t -= dt
	if respawn_t <= 0.0:
		respawn_t = 70.0
		_respawn_animals()


func service_tick(b:Dictionary,dt:float)->void:
	var period:=12.0 if b.type=="clinic" else 45.0
	b.service=float(b.get("service",period))-dt
	if b.service>0: return
	b.service=period
	if b.type=="clinic":
		var patient=null
		var worst:=1.0
		var center:=Vector2(b.x+1.5,b.y+1.0)*T
		for v in villagers:
			if not v.alive or v.drowning or v.hp<=0 or v.pos.distance_squared_to(center)>65536: continue
			var ratio:float=v.hp/v.hp_limit()
			if ratio<worst and v.hp_limit()-v.hp>=10:
				worst=ratio
				patient=v
		if patient!=null and take_stock("medicine",1): patient.heal(35)
	else:
		var capacity:=stock_cap()
		if get_stock("berries")>=capacity and get_stock("medicine")>=capacity: return
		if season()==3 and not take_stock("wood",2): return
		add_stock("berries",6)
		add_stock("medicine",1)
		fx_text(center_of(Vector2i(b.x+1,b.y)),"Урожай",Color("aeec82"))

var regrowth_cells:Dictionary={}
func _regrow(dt: float) -> void:
	for st in stumps.duplicate():
		st.t = float(st.t) + dt
		if float(st.t) >= 60.0:
			if _cell_free(int(st.x), int(st.y)) and not _someone_near(center_of(Vector2i(int(st.x), int(st.y)))):
				_put(int(st.x), int(st.y), "tree", int(st.v))
				stumps.erase(st)
			elif float(st.t) >= 120.0:
				stumps.erase(st)
	for cell in regrowth_cells:
		var o=objs[cell]
		if o != null and (o.t == "bush" or o.t == "mush"):
			var mx: int = int(G.OBJ[o.t].amt)
			if int(o.amt) < mx:
				var stage:=int(o.rg/8.0)
				o.rg = float(o.rg) + dt
				if stage!=int(o.rg/8.0): _trees_changed(int(cell))
				if float(o.rg) >= (40.0 if o.t == "bush" else 70.0) * (3.0 if season() == 3 else 1.0):
					o.rg = 0.0
					o.amt = int(o.amt) + 1
					_trees_changed(int(cell))


func _kill_villager(v) -> void:
	wilds.team.erase(str(v.id))
	wilds.dunes.team.erase(str(v.id))
	wilds.poison.erase(str(v.id))
	v.alive = false
	release_claim(v)
	var b = get_building(v.claim_b)
	if b != null:
		b.users = maxi(0, int(b.users) - 1)
		if int(b.tender) == v.id:
			b.tender = 0
	if v.mounted:
		release_mount(v)
	v.hunt_target = null
	v.interrupt()
	villagers.erase(v)
	memorials.append({"p": v.pos, "t": 10.0, "v": v})
	sfx_at(v.pos, "memorial")
	dead_count += 1
	msg("%s погиб от %s." % [v.vname, v.death_cause])
	if villagers.is_empty():
		game_over.emit()


func _update_snow(dt: float) -> void:
	if weather == "snow":
		snow_cover = move_toward(snow_cover, 1.0, dt / 95.0)
	elif season()!=3 and ambient_temp() > 1.0:
		snow_cover = move_toward(snow_cover, 0.0, dt / 180.0)


func _update_litter(dt: float) -> void:
	match season():
		2: leaf_litter = move_toward(leaf_litter, 1.0, dt / (G.DAY_LEN * 2.5))
		3: pass  # зимой лежит под снегом
		_: leaf_litter = move_toward(leaf_litter, 0.0, dt / (G.DAY_LEN * 2.0))


# Ели и сосны не облетают. Набор деревьев на «Ультра» другой.
static func deciduous(v: int) -> bool:
	return v % 6 >= (2 if G.ultra != null else 3)


# Стабильный шум в углу клетки, общий для четырёх соседей.
static func corner_noise(x: int, y: int) -> float:
	return float((((x * 374761393) ^ (y * 668265263)) >> 5) & 255) / 255.0


# Снег ложится и сходит пятнами; при полном покрове ровный.
static func cover_alpha(cover: float, n: float) -> float:
	return clampf(cover * 1.6 - n * 0.6, 0.0, 1.0)


# Неровный край проталины; без тепла 0, у самого огня 1.
static func melt_mix(s: float, n: float) -> float:
	return clampf(s + (n - 0.5) * 0.9 * (1.0 - s) * minf(1.0, s * 4.0), 0.0, 1.0)


func _paint_litter(canvas: Node2D, cells: Rect2i) -> void:
	var seen := 1.0 - _snow_alpha()
	if leaf_litter <= 0.01 or seen <= 0.01:
		return
	var q := int(G.settings.quality)
	var most := 6 if q <= 0 else (16 if q >= 3 else 10)
	var count := ceili(most * leaf_litter)
	var alpha := clampf(leaf_litter * 4.0, 0.0, 1.0) * seen
	var rot := 0.45 if season() == 0 else 0.0
	var leaf := Foliage.leaf_texture()
	for y in range(cells.position.y, cells.end.y):
		for x in range(cells.position.x, cells.end.x):
			var i := y * map_w + x
			var o = objs[i]
			if o == null or o.t != "tree" or not revealed[i] or bgrid[i] != 0 or not deciduous(int(o.v)):
				continue
			var feet := Vector2(x * T + T * 0.5, y * T + 28)
			for k in count:
				var h := hash(Vector3i(x, y, k))
				var angle := float(h & 1023) / 1024.0 * TAU
				var dist := sqrt(float((h >> 10) & 255) / 255.0)
				var color: Color = Foliage.COLORS[(h >> 18) % Foliage.COLORS.size()]
				color = color.darkened(0.12 + rot)
				color.a = alpha
				canvas.draw_set_transform(feet + Vector2(cos(angle) * 18.0, sin(angle) * 8.0) * dist, float((h >> 20) & 63) * 0.1, Vector2(0.62, 0.62))
				canvas.draw_texture(leaf, Vector2(-5, -3), color)
	canvas.draw_set_transform(Vector2.ZERO)


func _update_weather(dt: float) -> void:
	weather_t -= dt
	if weather_t > 0.0:
		return
	weather_t = rng.randf_range(70.0, 160.0)
	var table: Array
	match season():
		0:
			table = [["clear", 0.35], ["cloudy", 0.25], ["rain", 0.33], ["storm", 0.07]]
		1:
			table = [["clear", 0.6], ["cloudy", 0.2], ["rain", 0.15], ["storm", 0.05]]
		2:
			table = [["clear", 0.28], ["cloudy", 0.3], ["rain", 0.35], ["storm", 0.07]]
		_:
			table = [["clear", 0.35], ["cloudy", 0.25], ["snow", 0.4]]
	var r := rng.randf()
	var acc := 0.0
	var old := weather
	for e in table:
		acc += float(e[1])
		if r <= acc:
			weather = str(e[0])
			break
	if weather != old and weather != "clear":
		msg("Погода: " + str(WEATHER_NAME[weather]))


# =================================================================== волны зверей
func settlement_center() -> Vector2:
	var s := Vector2.ZERO
	var n := 0
	for b in buildings.values():
		if b.done and b.type not in ["wall","gate","farm","pen"]:
			s += Vector2((int(b.x) + int(b.sx) * 0.5) * T, (int(b.y) + int(b.sy) * 0.5) * T)
			n += 1
	if n == 0:
		return center_of(spawn_cell)
	return s / float(n)


func raiders_alive() -> int:
	var n := 0
	for a:Animal in animals:
		if a.alive and a.raider:
			n += 1
	return n


func nearest_raider(p: Vector2) -> Variant:
	var best = null
	var bd := 1e9
	for a:Animal in _targets(true):
		if a.alive and a.raider:
			var d: float = a.pos.distance_to(p)
			if d < bd:
				bd = d
				best = a
	return best


func _raid_tick(dt: float) -> void:
	if stronghold!=null:
		stronghold.waves(real_dt(dt))
		return
	if raid_on:
		raid_t += real_dt(dt)
		if raiders_alive() == 0:
			if not story.is_empty() and story.chapter==8 and story.battle:
				story.victory=true
				story.battle=false
			raid_on = false
			raid_cd = randf_range(RAID_DELAY_MIN, RAID_DELAY_MAX)
			msg("Крейгард отступил. Путь к разлому открыт." if not story.is_empty() and story.chapter==8 and story.victory else "ПОБЕДА! Волна отбита, звери побеждены.")
			banner.emit("ПОБЕДА! ВОЛНА ОТБИТА", "win")
			G.sfx("victory")
			_raid_cleanup(true)
			victory_show()
		elif raid_t > 220.0:
			for a:Animal in animals:
				if a.alive and a.raider:
					a.raider = false
					if Animal.STATS[a.kind].get("man", false):
						a.alive = false
					a.rest_t = 240.0
					a.home = a.rhome
					a.target = a.rhome
					a.timer = 0.0
			raid_on = false
			raid_cd = randf_range(RAID_DELAY_MIN, RAID_DELAY_MAX)
			msg("Уцелевшие звери отступили.")
			banner.emit("Звери отступили", "win")
			_raid_cleanup(false)
		return
	if villagers.is_empty():
		return
	raid_cd -= real_dt(dt)
	if raid_cd <= 0.0:
		_start_raid()


func _raid_cell_ok(c: Vector2i) -> bool:
	if c.x < 6 or c.y < 6 or c.x >= map_w - 6 or c.y >= map_h - 6:
		return false
	var i := c.y * map_w + c.x
	return solid[i] == 0 and tiles[i] > G.T_SHALLOW


func _start_raid() -> void:
	var ctr := settlement_center()
	var cc := cell_of(ctr)
	var pick := Vector2i(-1, -1)
	var tgt := cc
	for v0 in villagers:
		tgt = cell_of(v0.pos)
		break
	for k in 120:
		var ang := randf() * TAU
		var r := randf_range(22.0, 34.0)
		var c := Vector2i(cc.x + int(cos(ang) * r), cc.y + int(sin(ang) * r))
		# звери должны иметь дорогу к посёлку (не остров за рекой)
		if _raid_cell_ok(c) and not _astar_path(c, tgt).is_empty():
			pick = c
			break
	if pick.x < 0:
		raid_cd = 60.0
		return
	raid_wave += 1
	var limit:=wave_size()
	var n:int
	n=limit-mini(limit/3,mini(1+raid_wave/2,5)+mini(1+raid_wave/3,4)) if villagers.size()>=8 else limit
	var fronts:=[pick]
	for side_index in range(1,4):
		var angle:float=Vector2(pick-cc).angle()+side_index*PI*0.5
		for attempt in 10:
			var point:=cc+Vector2i(Vector2.RIGHT.rotated(angle+rng.randf_range(-0.42,0.42))*rng.randf_range(22,34))
			if _raid_cell_ok(point) and not _astar_path(point,tgt).is_empty():
				fronts.append(point)
				break
	var kinds: Array = []
	var bears := 0
	for i in n:
		var kd := "wolf"
		var species_roll := randf()
		if raid_wave >= 2 and species_roll > 0.68:
			kd = "boar"
		if raid_wave >= 4 and species_roll > 0.94 and bears < maxi(1, int(n / 18)):
			kd = "bear"
			bears += 1
		kinds.append(kd)
	for idx in kinds.size():
		var kd:String=kinds[idx]
		pick=fronts[idx%fronts.size()]
		var sc := pick
		for k in 8:
			var c2 := pick + Vector2i(randi_range(-2, 2), randi_range(-2, 2))
			if _raid_cell_ok(c2):
				sc = c2
				break
		if not story.is_empty() and story.chapter>=8 and idx%2==0:
			kd="dwarf" if idx%4==0 else "elf"
		var a := spawn_animal(str(kd), center_of(sc))
		a.raider = true
		a.rhome = center_of(pick)
		a.home = ctr
	# вместе со зверями приходят гномы и эльфы, когда посёлок уже окреп
	var men: Array = []
	if villagers.size() >= 8:
		for i in mini(1 + raid_wave / 2, 5):
			men.append("dwarf")
		for i in mini(1 + raid_wave / 3, 4):
			men.append("elf")
	men.resize(limit-n)
	for idx in men.size():
		var kd:String=men[idx]
		pick=fronts[(idx+n)%fronts.size()]
		var at := pick
		for k in 8:
			var c3 := pick + Vector2i(randi_range(-3, 3), randi_range(-3, 3))
			if _raid_cell_ok(c3):
				at = c3
				break
		var m := spawn_animal(str(kd), center_of(at))
		m.raider = true
		m.rhome = center_of(pick)
		m.home = ctr
	raid_on = true
	sync_gates()
	raid_t = 0.0
	var dv := center_of(pick) - ctr
	var side := "с юга"
	if absf(dv.x) > absf(dv.y):
		side = "с востока" if dv.x > 0.0 else "с запада"
	elif dv.y < 0.0:
		side = "с севера"
	if fronts.size()>1: side="с разных сторон"
	if men.is_empty():
		msg("ТРЕВОГА! Волна зверей %s: %d хищников. Жители бегут к домам!" % [side, n])
		banner.emit(wave_title(), "danger")
	else:
		msg("ТРЕВОГА! Нападение %s: зверей %d, гномов и эльфов %d!" % [side, n, men.size()])
		banner.emit(wave_title(), "danger")
	G.sfx("alarm")
	for v in villagers:
		v.raid_chk = 0.0


func _raid_cleanup(win: bool) -> void:
	attack_t = 0.0
	battle_lines.clear()
	sync_gates()
	# после конца волны жители сразу возвращаются к своим делам
	var k := 0
	for v in villagers:
		var stop := false
		if v.goal == "raid":
			stop = true
		elif v.state == "hunt":
			stop = v.hunt_target == null or not v.hunt_target.alive or not v.hunt_target.hostile()
		if stop:
			v.interrupt()
		v.raid_chk = 0.0
		if win and v.state != "sleep" and k < 3:
			v.bubble(["Отбились!", "Ура, победа!", "Дом цел!"][k % 3], 3.0)
			v.set_emote("happy", 3.0)
			k += 1


func _events(dt: float) -> void:
	event_t -= dt
	if event_t > 0.0:
		return
	event_t = rng.randf_range(55.0, 110.0)
	match rng.randi() % 6:
		0:
			if free_beds() > 0 and villagers.size() < 40:
				var c := spawn_cell + Vector2i(rng.randi_range(-3, 3), 4)
				var nv := add_villager(c, "none")
				nv.bubble("Можно остаться у вас?", 4.0)
				msg("К посёлку присоединился странник: %s." % nv.vname)
			else:
				msg("Мимо прошёл странник, но свободных домов нет. Постройте больше домов.")
		1:
			if day_num() >= 3 and not raid_on and wild_attack_cd <= 0.0 and rng.randf() < 0.12:
				var bc := base_center()
				var ang := rng.randf() * TAU
				var c2 := Vector2i(int(bc.x + cos(ang) * 22), int(bc.y + sin(ang) * 22))
				c2 = Vector2i(clampi(c2.x, 4, map_w - 5), clampi(c2.y, 4, map_h - 5))
				var made := 0
				for k in 12:
					var cc := c2 + Vector2i(rng.randi_range(-3, 3), rng.randi_range(-3, 3))
					if in_map(cc) and solid[cc.y * map_w + cc.x] == 0 and tiles[cc.y * map_w + cc.x] > G.T_SHALLOW and made < 1:
						spawn_animal("wolf", center_of(cc))
						made += 1
				if made > 0:
					msg("Волк бродит у границ посёлка!")
					wild_attack_cd = 120.0
			else:
				msg("Вдали слышен волчий вой.")
		2:
			var gift := {"iron": rng.randi_range(2, 6), "grain": rng.randi_range(4, 10), "plank": rng.randi_range(0, 4)}
			for k in gift:
				add_stock(str(k), int(gift[k]))
			msg("Торговец оставил подарок: железо, зерно и доски.")
		3:
			if villagers.size() > 0:
				var v: Villager = villagers[rng.randi() % villagers.size()]
				v.loss.note(time_s,v.hp,minf(35.0,v.hp-5.0))
				v.hp = maxf(5.0, v.hp - 35.0)
				v.death_cause = "болезни"
				msg("%s заболел. Лекарство поможет." % v.vname)
		4:
			temp_mod = -9.0
			temp_mod_t = 75.0
			msg("Внезапный холод! Держитесь поближе к огню.")
		5:
			for o in objs:
				if o != null and (o.t == "bush" or o.t == "mush"):
					o.amt = int(G.OBJ[o.t].amt)
			msg("Урожайный сезон: кусты и грибы снова полны.")


var bear_year:=-1

func _winter_visitor()->void:
	var year:=int(time_s/(G.DAY_LEN*12.0))
	if season()!=3 or bear_year==year: return
	for i in 60:
		var c:=spawn_cell+Vector2i(Vector2.RIGHT.rotated(rng.randf()*TAU)*11)
		if stronghold!=null: c=stronghold.gate()+Vector2i(rng.randi_range(-3,3),rng.randi_range(5,9))
		if not _cell_free(c.x,c.y) or in_water_px(center_of(c)) or nearest_villager(center_of(c),160)!=null: continue
		var a:=spawn_animal("polar",center_of(c))
		a.scan_t=0
		bear_year=year
		msg("На снегу огромные следы. К поселению идёт белый медведь!")
		return

func _restock_flock()->void:
	var count:=0
	for a:Animal in animals:
		if a.alive and a.livestock() and settlement_area_contains(cell_of(a.pos)): count+=1
	if count>=3: return
	for i in 50:
		var c:=spawn_cell+Vector2i(Vector2.RIGHT.rotated(rng.randf()*TAU)*10)
		if not _cell_free(c.x,c.y) or in_water_px(center_of(c)) or _someone_near(center_of(c)): continue
		spawn_animal("sheep" if count%2==0 else "ram",center_of(c))
		break

func _respawn_animals() -> void:
	_winter_visitor()
	_restock_flock()
	province.restock()
	var have := {}
	for a:Animal in animals:
		if a.alive:
			have[a.kind] = int(have.get(a.kind, 0)) + 1
	for kind in ANIMAL_TARGET:
		var want := int(ANIMAL_TARGET[kind])
		if int(have.get(kind, 0)) >= int(want * 0.7):
			continue
		# восполнение постепенное: не больше трёх особей вида за раз, в разных местах
		var added := 0
		var gap := int(want * 0.7) - int(have.get(kind, 0))
		for k in 90:
			var c := Vector2i(rng.randi_range(5, map_w - 6), rng.randi_range(5, map_h - 6))
			var i := c.y * map_w + c.x
			if revealed[i] == 1 or solid[i] == 1 or tiles[i] <= G.T_SHALLOW:
				continue
			if not _biome_ok(kind, int(tiles[i]), Vector2(c - spawn_cell).length()):
				continue
			spawn_animal(kind, center_of(c))
			added += 1
			if added >= mini(3, gap): break


func _update_visuals(delta: float) -> void:
	for v in villagers:
		v.flinch=maxf(0,v.flinch-delta)
		v.swing=maxf(0,v.swing-delta)
	for a in animals: a.flinch=maxf(0,a.flinch-delta)
	for m in memorials:
		m.t = float(m.t) - delta
	memorials = memorials.filter(func(m): return float(m.t) > 0.0)
	for f in fxs:
		f.t = float(f.t) - delta
		f.p = f.p + Vector2(0, -14.0 * delta)
	fxs = fxs.filter(func(f): return float(f.t) > 0.0)
	for fl in falls:
		fl.t = float(fl.t) + delta
	falls = falls.filter(func(fl): return float(fl.t) < 1.4)
	# день и ночь
	var h := hour()
	var col := Color(1, 1, 1)
	for k in range(DAY_KEYS.size() - 1):
		var a = DAY_KEYS[k]
		var b = DAY_KEYS[k + 1]
		if h >= float(a[0]) and h <= float(b[0]):
			col = (a[1] as Color).lerp(b[1], (h - float(a[0])) / (float(b[0]) - float(a[0])))
			break
	match weather:
		"rain":
			col *= 0.86
		"storm":
			col *= 0.72
		"cloudy":
			col *= 0.94
		"snow":
			col *= 0.95
	col.a = 1.0
	if bool(G.settings.low_gfx):
		col = col.lerp(Color(0.62, 0.66, 0.8), 0.5) if (col.r + col.g + col.b) / 3.0 < 0.6 else col
	if mod_node != null:
		mod_node.color = col
	night_f = night_strength(h)
	var cc2 := Vector2.ZERO
	var vr := 1e9
	if camera != null:
		cc2 = camera.get_screen_center_position()
		vr = (get_viewport_rect().size / camera.zoom).length() * 0.5 + 100.0
	if light_acc>=(0.10 if relief else 0.05):
		_apply_light_budget(cc2, vr, light_acc)
		light_acc=0.0


static func night_strength(h:float)->float:
	# Дневная гроза затемняет ландшафт, но не включает освещение домов.
	return 1.0-smoothstep(4.5,7.0,h)+smoothstep(19.0,22.0,h)

func _apply_light_budget(cc2: Vector2, vr: float, delta: float) -> void:
	# Godot рисует не больше ~16 источников 2D-света на один объект (а мир - один объект).
	# Горят MAX_ACTIVE_LIGHTS ближайших к камере (костёр важнее башни, башня важнее дома);
	# остальные гаснут быстро, а общее число видимых (вместе с гаснущими) не превышает MAX_VISIBLE_LIGHTS.
	var cand: Array = []
	for id0 in lights:
		var l0: PointLight2D = lights[id0]
		var b0 = buildings.get(id0)
		var bonus := 0.0
		var on0 := true
		if b0 != null:
			if b0.type == "campfire":
				on0 = campfire_lit(b0)
				bonus = 500.0
			elif b0.type == "tower":
				bonus = 150.0
		if on0 and l0.position.distance_squared_to(cc2) < (vr + 360.0) * (vr + 360.0):
			# уже горящий источник держит своё место: иначе два костра на границе лимита мигают по очереди
			if l0.energy > 0.05: bonus += 64.0
			cand.append([l0.position.distance_to(cc2) - bonus, id0])
	cand.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	var slot := {}
	var budget := mini(MAX_ACTIVE_LIGHTS, int([0,4,6,8][int(G.settings.light)]))
	if camera!=null and camera.zoom.x<1: budget=mini(3,budget)
	if relief: budget=mini(2,budget)
	if night_f<0.1: budget=mini(2,budget)
	for k in mini(cand.size(), budget):
		slot[cand[k][1]] = true
	var fading: Array = []
	var shown := 0
	for id in lights:
		var l: PointLight2D = lights[id]
		var b2 = buildings.get(id)
		var base := 1.0
		if b2 != null and b2.type == "house":
			base = 0.7
		var in_slot: bool = slot.has(id)
		var vis := clampf(1.0 - (l.position.distance_to(cc2) - vr) / 360.0, 0.0, 1.0)
		var target := night_f * base * (1.0 if in_slot else 0.0) * vis * (0.9 + 0.1 * sin(anim_t * 9.0 + float(id)))
		l.energy = lerpf(l.energy, target, minf(1.0, delta * (3.0 if in_slot else 7.0)))
		l.visible = l.energy > 0.01 or target > 0.01
		if l.visible:
			shown += 1
			if not in_slot:
				fading.append([l.energy, id])
	var cap:=2 if relief else MAX_VISIBLE_LIGHTS
	if shown > cap:
		# переход слишком резкий: самые тусклые из гаснущих выключаем сразу
		fading.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
		var k2 := 0
		while shown > cap and k2 < fading.size():
			var lf: PointLight2D = lights[fading[k2][1]]
			lf.energy = 0.0
			lf.visible = false
			shown -= 1
			k2 += 1


func visible_lights_count() -> int:
	var n := 0
	for id in lights:
		if (lights[id] as PointLight2D).visible:
			n += 1
	return n


# =================================================================== отрисовка
func _spr(tex: Texture2D, src: Rect2, bc: Vector2, flip: bool = false, mod: Color = Color.WHITE) -> void:
	bc = bc.round()
	var sz := src.size
	if flip:
		draw_set_transform(bc, 0.0, Vector2(-1, 1))
		draw_texture_rect_region(tex, Rect2(Vector2(-sz.x * 0.5, -sz.y), sz), src, mod)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_texture_rect_region(tex, Rect2(bc + Vector2(-sz.x * 0.5, -sz.y), sz), src, mod)


func _shadow(p: Vector2, r: float) -> void:
	if far_view(): return
	# готовый круг из текстуры: draw_circle строил многоугольник и рвал пакеты отрисовки
	disc_tex_ready()
	draw_texture_rect(disc_tex, Rect2(p - Vector2(r, r * 0.4), Vector2(r * 2.0, r * 0.8)), false, Color(0, 0, 0, 0.32))


func _ground_sprite(canvas:Node2D,tex:Texture2D,src:Rect2,p:Vector2,flip:bool,col:Color)->void:
	var size:=src.size
	var at:=p-Vector2(size.x/2,size.y)
	if flip: size.x=-size.x
	canvas.draw_texture_rect_region(tex,Rect2(at,size),src,col)

func _refresh_ground()->void:
	if camera==null or tile_tex.is_empty() or terrain==null: return
	var cp:=camera.get_screen_center_position()
	var half:=get_viewport_rect().size/camera.zoom*0.5
	var view:=Rect2i(Vector2i(((cp-half)/T).floor()),Vector2i((half*2/T).ceil())+Vector2i(2,2)).intersection(Rect2i(0,0,map_w,map_h))
	if not terrain_view.encloses(view): terrain_view=view.grow(4).intersection(Rect2i(0,0,map_w,map_h))
	var fog_key:=[terrain_view,terrain_revision,stronghold!=null]
	if mist_key!=fog_key:
		mist_key=fog_key
		mist.queue_redraw()
	_update_chunks()

func _clear_chunks()->void:
	for chunk in chunks.values():
		for node in [chunk.base,chunk.herbs,chunk.over,chunk.trees]:
			node.get_parent().remove_child(node)
			node.queue_free()
	chunks.clear()
	chunk_heat.clear()
	if water!=null: water.reset()

func _chunk(at:Vector2i)->Dictionary:
	if chunks.has(at): return chunks[at]
	var chunk:={"base":Node2D.new(),"over":Node2D.new(),"trees":Node2D.new(),"tree_key":[],"key":[],"painted":false,"dirty":false}
	chunk_base.add_child(chunk.base)
	if wind_material==null:
		wind_material=ShaderMaterial.new()
		wind_material.shader=preload("res://scripts/herbs.gdshader")
	chunk.herbs=Node2D.new()
	chunk.plants=[]
	chunk.herbs.material=wind_material
	chunk_base.add_child(chunk.herbs)
	chunk.herbs.draw.connect(_herb_layer.bind(at))
	chunk_over.add_child(chunk.over)
	chunk.base.draw.connect(_paint_ground.bind(at))
	chunk.over.draw.connect(_paint_ground_over.bind(at))
	# нижние ряды должны рисоваться позже верхних, в каком бы порядке куски ни появились
	var place:=0
	for other in chunks:
		if other.y<=at.y: place+=1
	chunk_trees.add_child(chunk.trees)
	chunk_trees.move_child(chunk.trees,place)
	chunk.trees.draw.connect(_paint_trees.bind(at))
	chunks[at]=chunk
	return chunk

func _chunk_key(at:Vector2i,chunk:Dictionary)->Array:
	return [G.settings.detail,camera.zoom.x>=1.4,camera.zoom.x>=0.85,int(snow_cover*40),int(leaf_litter*16),season(),int(G.settings.quality),chunk_heat.get(at,0),province.junctions.size(),province.route_key,province.data.get("progress",0),stronghold!=null,G.ultra!=null]

func _update_chunks()->void:
	if tile_tex.is_empty() or terrain_view.size.x<=0 or terrain_view.size.y<=0: return
	var first:=terrain_view.position/CHUNK
	var last:=(terrain_view.end-Vector2i.ONE)/CHUNK
	var stale:Array=[]
	for cy in range(first.y,last.y+1):
		for cx in range(first.x,last.x+1):
			var at:=Vector2i(cx,cy)
			var chunk:=_chunk(at)
			var key:=_chunk_key(at,chunk)
			if chunk.key==key and not chunk.dirty: continue
			# новые куски и только что разведанная земля рисуются сразу, остальные по очереди
			if not chunk.painted or chunk.dirty: _repaint_chunk(chunk,key)
			else: stale.append([chunk,key])
	_update_trees(first,last)
	for i in mini(CHUNKS_PER_FRAME,stale.size()):
		var item:Array=stale[(chunk_cursor+i)%stale.size()]
		_repaint_chunk(item[0],item[1])
	chunk_cursor+=CHUNKS_PER_FRAME

func _repaint_chunk(chunk:Dictionary,key:Array)->void:
	chunk.key=key
	chunk.painted=true
	chunk.dirty=false
	chunk_repaints+=1
	chunk.base.queue_redraw()
	chunk.over.queue_redraw()
	chunk.tree_key=[]

func _trees_cached()->bool:
	return camera!=null and camera.zoom.x<1.0

# Что видно в куске: по этому отпечатку замечаем выросшие, обобранные и срубленные растения.
func _tree_stamp(at:Vector2i)->Array:
	var cells:=_chunk_cells(at)
	var mark:=0
	for y in range(cells.position.y,cells.end.y):
		for x in range(cells.position.x,cells.end.x):
			var o=objs[y*map_w+x]
			if o!=null and revealed[y*map_w+x]:
				mark=(mark*31+hash(o.t)+int(o.v)*8+(1 if int(o.amt)>0 else 0)+x*64+y)&0x3fffffff
	return [mark,int(_snow_alpha()*20),G.ultra!=null,G.texture_slot(),season()]

func _update_trees(first:Vector2i,last:Vector2i)->void:
	var on:=_trees_cached()
	chunk_trees.visible=on
	if not on: return
	var wide:=last.x-first.x+1
	var total:=wide*(last.y-first.y+1)
	for cy in range(first.y,last.y+1):
		for cx in range(first.x,last.x+1):
			var chunk:Dictionary=chunks[Vector2i(cx,cy)]
			if chunk.tree_key.is_empty(): _check_trees(Vector2i(cx,cy))
	for i in mini(1 if relief else TREE_CHECKS,total):
		var n:=(tree_cursor+i)%total
		_check_trees(first+Vector2i(n%wide,n/wide))
	tree_cursor=(tree_cursor+(1 if relief else TREE_CHECKS))%total

func _check_trees(at:Vector2i)->void:
	var chunk:Dictionary=chunks[at]
	var stamp:=_tree_stamp(at)
	if chunk.tree_key!=stamp:
		chunk.tree_key=stamp
		chunk.trees.queue_redraw()

# Объект убран: его кусок обновляется в этом же кадре.
func _trees_changed(i:int)->void:
	var at:=Vector2i(i%map_w,i/map_w)/CHUNK
	if chunks.has(at):
		chunks[at].tree_key=[]
		if leaf_litter>0.0: chunks[at].over.queue_redraw()

func _paint_trees(at:Vector2i)->void:
	if not chunks.has(at): return
	var canvas:Node2D=chunks[at].trees
	var cells:=_chunk_cells(at)
	for y in range(cells.position.y,cells.end.y):
		for x in range(cells.position.x,cells.end.x):
			var o=objs[y*map_w+x]
			if o!=null and revealed[y*map_w+x]: _paint_obj_still(canvas,o)

func _paint_obj_still(canvas:Node2D,o:Dictionary)->void:
	var t:String=o.t
	var bc:=Vector2(int(o.x)*T+T*0.5,int(o.y)*T+30)
	var mod:=Color.WHITE
	if (t=="ruin" or t=="cave") and int(o.amt)<=0: mod=Color(0.75,0.75,0.8)
	_put_obj_art(canvas,t,_obj_art(o),bc,mod)

# Клетки перед теми, кто стоит: объекты там рисуются поверх них ещё раз, чтобы дерево по-прежнему заслоняло.
func _near_cells(buckets:Array,x0:int,x1:int,y0:int,y1:int)->Dictionary:
	var near:={}
	for ry in buckets.size():
		for it in buckets[ry]:
			var left:int
			var right:int
			if int(it[1])==2:
				left=int(it[2].x)-1
				right=int(it[2].x)+int(it[2].sx)
			else:
				var cx:=int((horse_pos.x if int(it[1])==4 else it[2].pos.x)/T)
				left=cx-1
				right=cx+1
			for y in range(y0+ry,mini(y1,y0+ry+2)+1):
				for x in range(maxi(x0,left),mini(x1,right)+1):
					near[y*map_w+x]=true
	# Draw foreground canopies over stumps and saplings just like actors.
	# Keep the stump itself visible through transparent parts of the tree.
	for stump in stumps:
		var sx:=int(stump.x)
		var sy:=int(stump.y)
		if sx<x0 or sx>x1 or sy<y0 or sy>y1: continue
		for y in range(sy+1,mini(y1,sy+2)+1):
			for x in range(maxi(x0,sx-1),mini(x1,sx+1)+1):
				var front=objs[y*map_w+x]
				if front!=null and front.t in ["tree","apple"]: near[y*map_w+x]=true
	if selected.get("kind","") in ["obj","remains"]:
		var i:=int(selected.ref.y)*map_w+int(selected.ref.x)
		var row:=i/map_w
		if row>=y0 and row<=y1: near[i]=true
	return near

func _chunk_cells(at:Vector2i)->Rect2i:
	return Rect2i(at*CHUNK,Vector2i(CHUNK,CHUNK)).intersection(Rect2i(0,0,map_w,map_h))

func _paint_ground(at:Vector2i)->void:
	if camera==null or tile_tex.is_empty() or not chunks.has(at): return
	var started:=Time.get_ticks_usec()
	var canvas:Node2D=chunks[at].base
	var cells:=_chunk_cells(at)
	var detail := int(G.settings.detail)
	var hd := G.ultra != null and camera.zoom.x >= 1.4 and hd_tiles.size() == tile_tex.size()
	var flowers := 6 if detail==0 else (13 if detail == 1 else 23)
	var snow_tex: Texture2D = G.tex("t_snow") if snow_cover > 0.001 else null
	# --- земля: сначала все клетки, потом пучки, потом снег. Одинаковые картинки подряд
	# склеиваются в один вызов отрисовки - зимой на отдалении это главный расход кадра.
	var surfaces:={}
	var tier:=G.texture_slot()
	var far:=camera.zoom.x<0.85
	var cell:=16 if far else 64
	var meadow:Texture2D=(GRASS_FAR if far else GRASS)[tier]
	var land:Texture2D=LAND[tier]
	var n:=land.get_width()>>2
	var herbs:Texture2D=HERBS[tier]
	var tw:=herbs.get_width()>>3
	var th:=herbs.get_height()
	var tufts:Array=chunks[at].plants
	tufts.clear()
	var snowed:=[]
	var edged:=[]
	for y in range(cells.position.y, cells.end.y):
		for x in range(cells.position.x, cells.end.x):
			var i := y * map_w + x
			if revealed[i] == 0:
				continue
			var t := _surface(i)
			var v := int(tvar[i])
			if t <= G.T_SHALLOW:
				# воду рисует отдельный слой; у берега под ней лежит тот же песок, что и на суше
				if not _beside_land(x,y): continue
				t=G.T_SAND
			# Непересекающиеся тайлы объединяем по текстуре, сохраняя порядок слоёв.
			var surface:Texture2D
			var src:Rect2
			if t==G.T_GRASS or t==G.T_DARK:
				surface=meadow
				src=grass_src(x,y,v,t==G.T_DARK,cell)
			elif t==G.T_SAND or t==G.T_DIRT or t==G.T_STONE:
				surface=land
				var row:=0 if t==G.T_SAND else t-G.T_DIRT+1
				src=Rect2(v*n,row*n,n,n)
			elif hd and hd_tiles[t]!=null:
				surface=hd_tiles[t]
				src=Rect2(v*64,0,64,64)
			else:
				surface=tile_tex[t]
				src=Rect2(v*32,0,32,32)
			if not surfaces.has(surface): surfaces[surface]=[]
			surfaces[surface].append([Rect2(x*T,y*T,T,T),src])
			if ground_rank(t)>=0: edged.append(Vector2i(x,y))
			if objs[i]==null and season() != 3 and snow_cover < 0.55 and camera.zoom.x >= 0.85 and (t == G.T_GRASS or t == G.T_DARK):
				var hh := ((x * 73856093) ^ (y * 19349663)) & 0xFFFF
				if hh % 100 < flowers + 9:
					var variant := (14 if hh%100 < flowers-8 else 10) + hh%4
					# 0-3 пучки травы, 4-7 цветы; лист нарисован вдвое крупнее, чтобы не было пикселей
					var kind:int=(4 if (variant>=14 or (detail==0 and hh%7==0)) else 0)+variant%4
					tufts.append([herbs,Rect2(x*T+(hh>>3)%14,y*T+8+(hh>>6)%16,18,14),Rect2(kind*tw,0,tw,th)])
			if snow_tex != null:
				snowed.append(Vector2i(x,y))
	var meadow_tint:=Color.WHITE
	if tier>0:
		meadow_tint=[Color(1.10,1.14,1.04),Color(1.02,1.12,0.95),Color(1.68,1.02,0.70),Color(1,1.05,1.15)][season()]
	for tex_group in surfaces:
		var tint:=meadow_tint if tex_group==meadow else Color.WHITE
		for pair in surfaces[tex_group]:
			canvas.draw_texture_rect_region(tex_group,pair[0],pair[1],tint)
	for c in edged:
		_blend_ground(canvas,c,EDGES[0 if far else tier],meadow_tint)
	for xy in edged:
		var id:int=xy.y*map_w+xy.x
		if tiles[id]>G.T_SHALLOW:
			wilds.ground(canvas,xy.x,xy.y,tier,tiles[id] in [G.T_GRASS,G.T_DARK] and not far and season()!=3 and bgrid[id]==0)
	chunks[at].herbs.queue_redraw()
	for c in snowed:
		_snow_tile(canvas, c.x, c.y, (((c.x * 73856093) ^ (c.y * 19349663)) & 0xFFFF) % 4, snow_tex)
	_clock("ground",started)

# Переходы между видами земли: верхний слой заходит на нижний неровным тающим краем.
# -1 - мостовая: у неё свои края. Дно у берега считается песком.
static func ground_rank(t:int)->int:
	match t:
		G.T_DEEP, G.T_SHALLOW, G.T_SAND: return 0
		G.T_DIRT: return 1
		G.T_STONE: return 2
		G.T_GRASS: return 3
		G.T_DARK: return 4
	return -1

func _beside_land(x:int,y:int)->bool:
	for oy in [-1,0,1]:
		for ox in [-1,0,1]:
			var nx:int=x+ox
			var ny:int=y+oy
			if nx>=0 and ny>=0 and nx<map_w and ny<map_h and tiles[ny*map_w+nx]>G.T_SHALLOW: return true
	return false

# В старом мире не перемещаем объекты, на которые уже назначены рабочие.
func _surface(i:int)->int:
	if tiles[i]==G.T_STONE and objs[i]!=null and objs[i].t in ["tree","bush","mush","dead"]: return G.T_DIRT
	return tiles[i]

# Мягкая кромка уже в альфа-канале атласа. Одна команда вместо восьми треугольников.
func _blend_ground(canvas:Node2D,c:Vector2i,atlas:Texture2D,grass_tint:=Color.WHITE)->void:
	var own:=ground_rank(_surface(c.y*map_w+c.x))
	if own>=4: return
	var higher:=[]
	for oy in range(-1,2):
		for ox in range(-1,2):
			var at:=c+Vector2i(ox,oy)
			if (ox==0 and oy==0) or not in_map(at): continue
			var i:=at.y*map_w+at.x
			if revealed[i]==0: continue
			var rank:=ground_rank(_surface(i))
			if rank<=own: continue
			if ox!=0 and oy!=0:
				if ground_rank(_surface(c.y*map_w+at.x))>=rank or ground_rank(_surface(at.y*map_w+c.x))>=rank: continue
			var k:=(oy+1)*3+ox+1
			var row:=rank-1+(2 if rank>=3 and season()==3 else 0)
			higher.append(row*16+(int(tvar[i])%2)*8+(k if k<4 else k-1))
	higher.sort()
	var n:=atlas.get_width()/8
	for code in higher:
		canvas.draw_texture_rect_region(atlas,Rect2(c*T,Vector2(T,T)),Rect2((code%8)*n,(code/8)*n,n,n),grass_tint if code>=32 else Color.WHITE)

# Сугробы и тропы выступают за клетку, поэтому лежат отдельным слоем поверх всех кусков земли.
func _paint_ground_over(at:Vector2i)->void:
	if camera==null or tile_tex.is_empty() or not chunks.has(at): return
	var canvas:Node2D=chunks[at].over
	var cells:=_chunk_cells(at)
	var drift_tex: Texture2D = G.tex("d_snowdrift") if snow_cover > 0.25 else null
	var man_tex: Texture2D = G.tex("d_snowman") if snow_cover > 0.60 else null
	if drift_tex != null:
		for y in range(cells.position.y, cells.end.y):
			for x in range(cells.position.x, cells.end.x):
				var i := y * map_w + x
				if revealed[i] == 0 or tiles[i] <= G.T_SHALLOW or bgrid[i] != 0 or objs[i] != null or thaw.has(i):
					continue
				var hs := ((x * 73856093) ^ (y * 19349663)) & 0xFFFF
				if hs % 100 < 12:
					_ground_sprite(canvas, drift_tex, Rect2(0, 0, 32, 16), center_of(Vector2i(x, y)) + Vector2(0, 10), hs % 2 == 0, Color(1, 1, 1, clampf((snow_cover - 0.25) * 2.0, 0.0, 1.0)))
				if man_tex != null and hs % 131 == 0 and Vector2(Vector2i(x, y) - spawn_cell).length() < 10.0:
					_ground_sprite(canvas, man_tex, Rect2(0, 0, 24, 28), center_of(Vector2i(x, y)) + Vector2(0, 10), false, Color(1, 1, 1, clampf((snow_cover - 0.6) * 2.5, 0.0, 1.0)))
	var started:=Time.get_ticks_usec()
	_paint_litter(canvas, cells)
	_clock("litter",started)
	province.ground(canvas, cells)

# Непрозрачность снега задаётся в углах клетки (среднее четырёх соседних), поэтому у костра нет квадратов.
func _snow_tile(canvas:Node2D,x:int,y:int,variant:int,snow_tex:Texture2D)->void:
	var pts:=PackedVector2Array()
	var cols:=PackedColorArray()
	var uvs:=PackedVector2Array()
	var width:float=snow_tex.get_width()
	var melted:=false
	for corner in [Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(0,1)]:
		var sum:=0.0
		if not thaw.is_empty():
			for off in [Vector2i(-1,-1),Vector2i(0,-1),Vector2i(-1,0),Vector2i(0,0)]:
				var n:Vector2i=Vector2i(x,y)+corner+off
				sum+=float(thaw.get(n.y*map_w+n.x,0.0))
		var alpha:=1.0
		# шум нужен только там, где снег неровный: при полном покрове не тратим время
		if sum>0 or snow_cover<0.999:
			var n:=corner_noise(x+corner.x,y+corner.y)
			alpha=cover_alpha(snow_cover,n)*(1.0-melt_mix(minf(1.0,sum*0.25),n))
			melted=true
		pts.append(Vector2(x+corner.x,y+corner.y)*T)
		cols.append(Color(1,1,1,alpha))
		uvs.append(Vector2((variant+corner.x)*T/width,corner.y))
	if melted:
		# двумя треугольниками: у четырёхугольника движок теряет свет на второй половине (ночью были «зубья»)
		for tri in [[0,1,2],[0,2,3]]:
			canvas.draw_primitive(PackedVector2Array([pts[tri[0]],pts[tri[1]],pts[tri[2]]]),
				PackedColorArray([cols[tri[0]],cols[tri[1]],cols[tri[2]]]),
				PackedVector2Array([uvs[tri[0]],uvs[tri[1]],uvs[tri[2]]]),snow_tex)
	else:
		canvas.draw_texture_rect_region(snow_tex,Rect2(x*T,y*T,T,T),Rect2(variant*T,0,T,T),Color(1,1,1,snow_cover))

func _paint_mist()->void:
	if stronghold!=null: return
	for y in range(terrain_view.position.y,terrain_view.end.y):
		var start:=-1
		for x in range(terrain_view.position.x,terrain_view.end.x+1):
			var idx:=y*map_w+x
			if x<terrain_view.end.x and revealed[idx]==0:
				if start<0: start=x
				continue
			if start>=0:
				mist.draw_rect(Rect2(start*T,y*T,(x-start)*T,T),Color("040508"))
				start=-1
			if x==terrain_view.end.x: break
			var n:=0
			if x>0 and not revealed[idx-1]: n+=1
			if x<map_w-1 and not revealed[idx+1]: n+=1
			if y>0 and not revealed[idx-map_w]: n+=1
			if y<map_h-1 and not revealed[idx+map_w]: n+=1
			if n>0: mist.draw_rect(Rect2(x*T,y*T,T,T),Color(0.015,0.02,0.03,0.2*n))

# One small group per visible meadow patch. No actors, timers or RNG.
func _paint_meadow()->void:
	if camera==null or tiles.is_empty() or terrain_view.size.x<=0: return
	var x0:=maxi(0,terrain_view.position.x)
	var y0:=maxi(0,terrain_view.position.y)
	var x1:=mini(map_w,terrain_view.end.x)-1
	var y1:=mini(map_h,terrain_view.end.y)-1
	if (far_view() and night_f<0.5) or season()==3 or weather in ["rain","storm","snow"]: return
	var stride:int=10 if far_view() else (7 if relief else [7,5,4][G.texture_slot()])
	for y in range(y0+posmod(-y0,stride),y1+1,stride):
		for x in range(x0+posmod(-x0,stride),x1+1,stride):
			var i:=y*map_w+x
			if revealed[i]==0 or tiles[i] not in [G.T_GRASS,G.T_DARK] or bgrid[i]!=0 or objs[i]!=null: continue
			var t:=anim_t*1.7+i*0.71
			var p:=Vector2(x*T+16+sin(t)*8,y*T+13+cos(t*1.7)*4)
			wilds.insect(self,meadow,p,hash(i)&65535)

func _draw() -> void:
	tiers.winter=season()==3
	if camera == null or tile_tex.is_empty():
		return
	var started:=Time.get_ticks_usec()
	speech_queue.clear()
	smoke_budget=6 if relief else [8,22,36][G.texture_slot()]
	var cp := camera.get_screen_center_position()
	var vs := get_viewport_rect().size / camera.zoom
	var x0 := maxi(0, int(floor((cp.x - vs.x * 0.5) / T)) - 1)
	var x1 := mini(map_w - 1, int(ceil((cp.x + vs.x * 0.5) / T)) + 1)
	var y0 := maxi(0, int(floor((cp.y - vs.y * 0.5) / T)) - 1)
	var y1 := mini(map_h - 1, int(ceil((cp.y + vs.y * 0.5) / T)) + 4)
	# Terrain commands persist on their own canvas between water frames.
	# При переносе оставляем контур старого места. Карта меняется только после подтверждения.
	var moving := int(ghost.get("move", -1))
	if buildings.has(moving):
		var original: Dictionary = buildings[moving]
		draw_rect(Rect2(original.x*T, original.y*T, original.sx*T, original.sy*T), Color("ffc77a"), false, 1.5)
	# --- фермы и загоны лежат на земле
	for b in buildings.values():
		if b.id != moving and b.type in ["farm","pen"] and b.x <= x1 and b.x + b.sx >= x0 and b.y <= y1 and b.y + b.sy >= y0:
			if not b.done: _worksite(b)
			elif b.type=="farm": _draw_farm(b)
			else: _draw_pen(b)
			_structure_fx(b)
	# --- сортировка по строкам
	var rows_n := y1 - y0 + 1
	var buckets: Array = []
	buckets.resize(rows_n)
	for k in rows_n:
		buckets[k] = []
	for v in villagers:
		if v.inside:
			continue
		var r := int(v.pos.y / T)
		if r >= y0 and r <= y1 and v.pos.x >= (x0-1)*T and v.pos.x <= (x1+2)*T:
			buckets[r - y0].append([v.pos.y, 0, v])
	if horse_pos != Vector2.ZERO:
		var hc := cell_of(horse_pos)
		if hc.y>=y0 and hc.y<=y1 and hc.x>=x0 and hc.x<=x1 and revealed[hc.y*map_w+hc.x]:
			buckets[hc.y-y0].append([horse_pos.y,4,null])
	var flying:=[]
	for a:Animal in animals:
		var c := cell_of(a.pos)
		if c.x >= x0 and c.x <= x1 and c.y >= y0 and c.y <= y1 and (revealed[c.y * map_w + c.x] == 1 or (a.enemy!="" and stronghold.inside(c,8))):
			if a.kind=="bird": flying.append(a)
			else: buckets[c.y - y0].append([a.pos.y, 1, a])
	for b in buildings.values():
		if b.id == moving or b.type in ["farm","pen"]:
			continue
		var br := int(b.y) + int(b.sy) - 1
		if br >= y0 and br <= y1 and int(b.x) <= x1 + 2 and int(b.x) + int(b.sx) >= x0 - 2:
			buckets[br - y0].append([float(int(b.y) + int(b.sy)) * T - 1.0, 2, b])
	_draw_stumps(x0, x1, y0, y1)
	for worker in villagers:
		if worker.state=="work" and worker.work_kind=="lane" and worker.gdata.has("start"):
			var start:=center_of(worker.gdata.start)
			var delta:Vector2=worker.pos-start
			if delta.length_squared()<1: continue
			var dir:=delta.normalized()
			var normal:=dir.orthogonal()
			var quality:=G.texture_slot()
			for i in int(delta.length()/3.5):
				var mid:=start+dir*(i*3.5+1.75)
				var offset:=normal*(4.4+sin(i*2.7)*0.42)
				draw_line(mid-offset,mid+offset,Color("836548"),3.65,true)
				var seam:=normal*(1.3 if i%2 else -1.3)
				var tint:=Color("c9b993" if quality>0 else "b89468")
				draw_line(mid-offset*0.93,mid+seam,tint,3.0,true)
				draw_line(mid+seam+normal*0.45,mid+offset*0.92,tint.darkened(0.06),3.0,true)
				if quality==2: draw_line(mid-offset*0.8-dir,mid+seam-dir,Color("ecdbb8"),0.4,true)
	var cached:=_trees_cached()
	if cached:
		for i in _near_cells(buckets,x0,x1,y0,y1):
			if objs[i]!=null and revealed[i]==1:
				buckets[i/map_w-y0].append([(i/map_w)*T+30.0,3,objs[i]])
	wilds.queue_sites(self,buckets,x0,y0,x1,y1)
	for ry in range(y0, y1 + 1):
		var bk: Array = buckets[ry - y0]
		if not cached:
			for x in range(x0, x1 + 1):
				var o = objs[ry * map_w + x]
				if o != null and revealed[ry * map_w + x] == 1:
					if bk.is_empty():
						_draw_obj(o)
					else:
						bk.append([ry * T + 30.0, 3, o])
		if not bk.is_empty():
			bk.sort_custom(func(p, q): return p[0] < q[0])
			for it in bk:
				match int(it[1]):
					0:
						_combat_sprite(it[2],true)
					1:
						_combat_sprite(it[2],false)
					2:
						_draw_building(it[2])
						_structure_fx(it[2])
					3:
						_draw_obj(it[2])
					5: wilds.landmark(self,it[2])
					4:
						_shadow(horse_pos,14)
						if selected.get("kind","")=="horse": draw_arc(horse_pos,17,0,TAU,22,Color("ffcb70"),1.4)
						if horse_rest>0: sleeping_horse(horse_pos,horse_side)
						else: art.horse(self,horse_pos,horse_side,horse_phase if horse_moving else 0.0,false,0.0,0.0 if horse_moving else horse_wait)
	wilds.effects(self)
	for bird in flying: _combat_sprite(bird,false)
	if campaign_target():
		var mark:=center_of(Vector2i(story.x,story.y))-Vector2(0,51+sin(anim_t*3)*3)
		var gem:=PackedVector2Array([mark+Vector2.UP*9,mark+Vector2.RIGHT*6,mark+Vector2.DOWN*9,mark+Vector2.LEFT*6])
		draw_circle(mark,11,Color("28192ee0"))
		draw_colored_polygon(gem,Color("ffd782"))
		draw_circle(mark,3,Color("8b4e23"))
		var at:=center_of(Vector2i(story.x,story.y))+Vector2(0,6)
		for j in 3:
			var spot:=at+Vector2((j-1)*11,-abs(j-1)*4)
			var pulse:=0.5+0.5*sin(anim_t*3.1+j*2)
			var tint:=Color("ffbb57") if story.chapter==1 else Color("81dcff")
			if story.chapter==1 and j==2: tint=Color("63524a")
			draw_arc(spot,3,0,TAU,10,tint,0.75,true)
			if story.chapter!=1 or j<2:
				draw_circle(spot,1.3+pulse,tint)
				if G.texture_slot()>0:
					draw_circle(spot+Vector2(0,-pulse*8),0.73,Color(tint,1-pulse))
					draw_texture_rect(G.tex("glow"),Rect2(spot-Vector2(10,10),Vector2(20,20)),false,Color(tint,0.46))
	_ignar()
	_draw_falls()
	for wreck in wrecks:
		if revealed[wreck.cell]==0 or absf(wreck.p.x-cp.x)>vs.x*0.5+64 or absf(wreck.p.y-cp.y)>vs.y*0.5+96: continue
		var age:float=wreck.age
		var p:Vector2=wreck.p
		var fade:=1.0-smoothstep(4,6,age)
		for j in 8:
			var at:=p+Vector2((j-3.5)*wreck.size/4,-(j%3)*3-(1-smoothstep(0,0.6,age))*(18+j*3))
			draw_rect(Rect2(at,Vector2(8,5)),Color(Color("61544a") if j%2 else Color("372d29"),fade))
			if j%2==0:
				var u:=fmod(age*0.65+j*0.17,1.0)
				disc(at-Vector2(0,4+u*26),3+5*u,Color(0.08,0.07,0.08,0.48*fade*(1-u)))
				disc(at-Vector2(0,2),2+sin(anim_t*8+j),Color(1,0.42,0.08,fade*(1-age/6)))
	province.draw_events()
	# A quiet, purely symbolic memorial; no extra PointLight2D slots.
	for m in memorials:
		var mp: Vector2 = m.p
		var alpha := clampf(float(m.t) / 3.0, 0.0, 1.0)
		var age := 10.0 - float(m.t)
		if m.has("v"):
			_draw_fading_villager(m.v, mp, age)
		for j in 5:
			var haze := Vector2(sin(age + j * 3.1) * 9, -age * 0.7 + j - 2)
			disc(mp + haze, 4 + age * 0.45, Color(0.8,0.9,1,0.14 * alpha * smoothstep(5.0,8.0,age)))
		for k in range(4, 0, -1):
			disc(mp + Vector2(0, -age * 1.5), float(k) * 4.0, Color(0.95, 0.87, 0.65, alpha * 0.055))
		disc(mp + Vector2(0, -age * 1.5), 2.0, Color(1.0, 0.95, 0.8, alpha * 0.7))
	_draw_fireworks()
	_queue_building_bars(x0,x1,y0,y1)
	_flush_bars()
	if not wood_plan.is_empty(): _draw_wood_plan(Rect2(cp-vs*0.5,vs))
	_draw_overlay()
	if not speech_queue.is_empty():
		var margin:=Vector2(6,84)/camera.zoom
		_draw_speech(Rect2(cp-vs*0.5+margin,vs-margin*2))
		speech_queue.clear()
	_clock("draw",started)


func _tree_tex(v: int, dead := false) -> Array:
	if dead:
		return [G.tex("o_dead"),40,56,v%2]
	if deciduous(v):
		if season()==3:
			if G.ultra!=null: return [art.plant(v%6,false,true),64,80,0]
			return [G.tex("o_dead"),40,56,v%2]
		return [seasonal_tree(v),64,80,0] if G.ultra!=null else [seasonal_tree(v),48,64,v%6-3]
	if G.ultra != null:
		return [art.plant(v%6,false),64,80,0]
	# ниже Ультра - деревья из первых версий
	var k := v%6
	if k < 3:
		return [G.tex("o_pine"),40,64,k]
	return [G.tex("o_oak"),48,64,k-3]


# Насколько деревья и кусты припорошены: растёт вместе со снегом на земле и тает вместе с ним.
func _snow_alpha() -> float:
	return clampf((snow_cover - 0.08) / 0.6, 0.0, 1.0)


# Снежный слой для дерева: та же раскладка кадров, что и у самой текстуры.
func _tree_snow(v: int, dead := false) -> Texture2D:
	if not dead and season()==3 and deciduous(v) and G.ultra!=null: return art.plant(v%6,true,true)
	if dead or (season()==3 and deciduous(v)):
		return G.tex("o_dead_snow")
	if G.ultra != null:
		return art.plant(v%6, true)
	return G.tex("o_pine_snow" if v%6 < 3 else "o_oak_snow")


const GROWTH_STAGES:=preload("res://assets/growth_stages.png")

func growth_art(kind:int,progress:float) -> Dictionary:
	# Сосна, лиственное дерево, куст, грибы. Общий низ кадров удерживает корни на месте.
	var stage:=clampi(int(progress*3),0,2)
	var tier:=G.texture_slot()
	var span:=float([52,60,64][tier])
	return {"tex":GROWTH_STAGES,"snow":null,"fw":64,"fh":64,"fr":kind*3+stage,
		"row":tier*4+season(),"size":Vector2.ONE*span,"drop":span/64.0}

func _draw_stumps(x0: int, x1: int, y0: int, y1: int) -> void:
	for st in stumps:
		var sx := int(st.x)
		var sy := int(st.y)
		if sx < x0 or sx > x1 or sy < y0 or sy > y1 or revealed[sy * map_w + sx] == 0:
			continue
		if objs[sy*map_w+sx]!=null: continue
		var bc := Vector2(sx * T + T * 0.5, sy * T + 30)
		var tt := float(st.t)
		if tt<=15.0:
			var look:=_obj_art({"t":"tree","v":st.v})
			var k:=Skins.scale()
			_blit(Skins.atlas("village"),Rect2(Vector2(118,30)*k,Vector2(20,14)*k),Vector2(20,14)*(float(look.fw)/64.0),bc+Vector2(0,1))
		if selected.get("kind","")=="remains" and is_same(selected.ref,st):
			draw_arc(bc-Vector2(0,3),10,0,TAU,20,Color("f0c669"),1.5)
		if tt>15:
			var young:=growth_art(1 if deciduous(int(st.v)) else 0,(tt-15.0)/45.0)
			_put_obj_art(self,"young",young,bc,Color.WHITE)

# Круг одной общей картинкой: в отличие от draw_circle такие круги собираются в один вызов отрисовки.
static var disc_tex: Texture2D

func disc_tex_ready()->void:
	if disc_tex==null:
		var img:=Image.create(32,32,false,Image.FORMAT_RGBA8)
		for y in 32:
			for x in 32:
				var d:=Vector2(x-15.5,y-15.5).length()
				img.set_pixel(x,y,Color(1,1,1,clampf(16.0-d,0.0,1.0)))
		img.generate_mipmaps()
		disc_tex=ImageTexture.create_from_image(img)

func disc(at:Vector2,r:float,color:Color,canvas:CanvasItem=null)->void:
	disc_tex_ready()
	(canvas if canvas!=null else self).draw_texture_rect(disc_tex,Rect2(at-Vector2(r,r),Vector2(r*2,r*2)),false,color)

# Прощание: тот же человек в той же одежде и в том же наборе графики плавно тает, поднимаясь.
# Картинка берётся в момент рисования, поэтому смена качества видна сразу.
func _draw_fading_villager(v: Villager, at: Vector2, age: float) -> void:
	var fade := clampf(1.0 - (age - 1.0) / 5.0, 0.0, 1.0)
	if fade <= 0.0: return
	var rise := Vector2(0, -age * 1.8)
	var tone := Color(1,1,1).lerp(Color(0.8,0.88,1.0), clampf(age/3.0,0.0,1.0))
	tone.a = fade
	if G.ultra != null:
		G.ultra.person(self,v.prof,at+Vector2(0,2)+rise,3,0,false,false,province.skin(v,true),tone)
	else:
		var tint: Color = G.WARRIOR[v.prof].tint if G.is_warrior(v.prof) else Color.WHITE
		tone *= Color(tint.r,tint.g,tint.b,1.0)
		draw_texture_rect_region(province.skin(v),Rect2((at+rise).round()+Vector2(-8,-21),Vector2(16,24)),Rect2(0,0,16,24),tone)

func _draw_falls() -> void:
	for fl in falls:
		var tt := float(fl.t)
		var ang := 0.0
		var al := 1.0
		var dirn := 1.0 if int(fl.v) % 2 == 0 else -1.0
		if tt < 0.9:
			var k := tt / 0.9
			ang = dirn * k * k * 1.45
		else:
			ang = dirn * 1.45
			al = clampf(1.0 - (tt - 0.9) / 0.5, 0.0, 1.0)
		var ti := _tree_tex(int(fl.v), fl.dead)
		var fw: int = int(ti[1])
		var fh: int = int(ti[2])
		draw_set_transform(fl.p, ang, Vector2.ONE)
		var dest := Rect2(Vector2(-fw * 0.5, -fh), Vector2(fw, fh))
		var src := Rect2(int(ti[3]) * fw, 0, fw, fh)
		draw_texture_rect_region(ti[0], dest, src, Color(1, 1, 1, al))
		if _snow_alpha() > 0.0:
			draw_texture_rect_region(_tree_snow(int(fl.v), fl.dead), dest, src, Color(1, 1, 1, al * _snow_alpha()))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# Кусты и залежи: лист 11 кадров 80×72, по строке на набор графики.
const NATURE6=preload("res://assets/nature6.png")
const APPLE_TREE=preload("res://assets/apple_tree.png")
const NATURE_COL:={"bush":0,"rock":4,"iron":5,"coal":6,"gold":7,"copper":8,"emerald":9,"crystal":10}

# Что рисовать для объекта на карте: текстура, снежный слой (или null), размер кадра и номер кадра.
func _obj_art(o: Dictionary) -> Dictionary:
	var t: String = o.t
	var a := {"tex": null, "snow": null, "fw": 0, "fh": 0, "fr": 0}
	if t == "tree":
		var info := _tree_tex(int(o.v))
		a = {"tex": info[0], "snow": _tree_snow(int(o.v)), "fw": info[1], "fh": info[2], "fr": info[3]}
	elif t == "apple":
		# 0 листва, 1 плоды, 2 обобранная осенью, 3 голая зима; 4 и 5 - снег на листве и на ветках
		var state := 3 if season() == 3 else (1 if int(o.amt) > 0 else (2 if season() == 2 else 0))
		var low := G.texture_slot() == 0
		a = {"tex": APPLE_TREE, "snow": APPLE_TREE, "fw": 128, "fh": 160, "fr": state, "row": G.texture_slot(), "snow_fr": 5 if state == 3 else 4, "size": Vector2(52,65) if low else Vector2(64,80), "drop": 4.0 if low else 5.0}
	elif t in DEPOSITS:
		var idx:=DEPOSITS.find(t)
		var tier:=G.texture_slot()
		var stage:=clampi((50-int(o.amt))/10,0,4)
		var width:=float(44+2*tier)-stage*3.5
		var span:=40*(tier+1)
		var variant:=int(o.get("v",0))
		a={"tex":SEAM_ART[tier],"snow":null,"fw":span,"fh":span,
			"fr":idx/3,"row":idx%3,"size":Vector2(width,width),
			"drop":4.0,"mirror":variant%2==1}
	elif NATURE_COL.has(t):
		var col:int=NATURE_COL[t]+(1 if t=="bush" and int(o.amt)<=0 else 0)
		a = {"tex": NATURE6, "snow": NATURE6 if t=="bush" else null, "fw": 80, "fh": 72, "fr": col, "row": G.texture_slot(), "snow_fr": col+2, "size": Vector2(40,36), "drop": 3.0}
	elif t == "mush" and int(o.amt)>=int(G.OBJ.mush.amt):
		return growth_art(3,1.0)
	elif t == "mush" and G.ultra != null:
		var idx := 8 + (1 if int(o.amt) <= 0 else 0)
		var tex: Texture2D = art.plant(idx, false)
		a = {"tex": tex, "snow": null, "fw": tex.get_width(), "fh": tex.get_height(), "fr": 0}
	else:
		var sp: Array = OBJ_SPR[t]
		a = {"tex": G.tex(sp[0]), "snow": null, "fw": int(sp[1]), "fh": int(sp[2]), "fr": int(o.v) % int(sp[3])}
		if t == "mush":
			# как в первых версиях: первый кадр - с урожаем, второй - обобранный
			a.fr = 0 if int(o.amt) > 0 else 1
		if t == "dead":
			a.snow = G.tex("o_%s_snow" % t)
	if t in ["bush","mush"] and int(o.amt)<int(G.OBJ[t].amt):
		var period:float=(40.0 if t=="bush" else 70.0)*(3 if season()==3 else 1)
		var progress:float=(int(o.amt)+clampf(float(o.get("rg",0))/period,0,1))/float(G.OBJ[t].amt)
		return growth_art(2 if t=="bush" else 3,progress)
	return a


# Рисует объект так, чтобы низ кадра встал в точку bc (на карте или в кэше куска).
# Сохраняем исходное разрешение и порядок перекрытия крон. Один атлас на активный сезон.
var grove_atlas:ImageTexture
var grove_stamp:=-1
var grove_sources:={}
func _grove()->void:
	var stamp:=season()*4+G.texture_slot()
	if grove_stamp==stamp: return
	grove_sources.clear()
	grove_stamp=stamp
	var sheet:=Image.create(512,256,false,Image.FORMAT_RGBA8)
	for k in 6:
		var tree:=_tree_tex(k)
		var dims:=Vector2i(tree[1],tree[2])
		var src:=Rect2i(Vector2i(tree[3]*dims.x,0),dims)
		var at:=Vector2i(2+84*k,2)
		for snow in 2:
			var tex:Texture2D=tree[0] if snow==0 else _tree_snow(k)
			var pixels:=tex.get_image()
			if pixels==null or pixels.is_empty(): continue
			if pixels.is_compressed() and pixels.decompress()!=OK: continue
			if not Rect2i(Vector2i.ZERO,pixels.get_size()).encloses(src): continue
			if pixels.get_format()!=Image.FORMAT_RGBA8: pixels.convert(Image.FORMAT_RGBA8)
			var target:=at+Vector2i(0,86*snow)
			sheet.blit_rect(pixels,src,target)
			if not grove_sources.has(tex): grove_sources[tex]={}
			grove_sources[tex][int(tree[3])]=Rect2(Vector2(target),Vector2(dims))
	grove_atlas=ImageTexture.create_from_image(sheet)

func _put_obj_art(canvas: CanvasItem, t: String, look: Dictionary, bc: Vector2, mod: Color) -> void:
	var frame:=Vector2(int(look.fw),int(look.fh))
	var size:Vector2=look.get("size",frame)
	var row:=int(look.get("row",0))*int(look.fh)
	var src:=Rect2(Vector2(int(look.fr)*int(look.fw),row),frame)
	var dest:=Rect2(bc.round()+Vector2(-size.x*0.5,-size.y+float(look.get("drop",0.0))),size)
	if t in DEPOSITS:
		# Contact shade and loose chips at the foot of the seam.
		if look.get("mirror",false): dest.size.x=-dest.size.x
		mod*=Color("d7d0ba") if season()!=3 else Color("d2d9e4")
		if G.texture_slot()>0 and not far_view():
			var rock_size:=Vector2(size.x*0.75,size.y*0.25)
			canvas.draw_texture_rect_region(NATURE6,Rect2(bc-Vector2(rock_size.x*0.34,rock_size.y*0.78),rock_size),Rect2(320,144,80,72),Color("887964"))
	var white:=_snow_alpha() if look.snow!=null else 0.0
	if t=="tree":
		_grove()
		var frame_id:=int(look.fr)
		if grove_sources.has(look.tex) and grove_sources[look.tex].has(frame_id):
			var covered:bool=white>=0.99 and G.ultra!=null and frame.x==64
			var has_snow:bool=grove_sources.has(look.snow) and grove_sources[look.snow].has(frame_id)
			if white<=0.0 or has_snow:
				if not covered: canvas.draw_texture_rect_region(grove_atlas,dest,grove_sources[look.tex][frame_id],mod)
				if white>0.0: canvas.draw_texture_rect_region(grove_atlas,dest,grove_sources[look.snow][frame_id],mod if covered else Color(mod,white))
				return
	# у новых деревьев снежный вариант - целая картинка: под полным снегом вторую не рисуем
	if t=="bush" and look.tex==NATURE6:
		if season()==0: mod*=Color(1.12,1.14,0.9)
		elif season()==2: mod*=Color(1.52,0.74,0.48)
		elif season()==3: mod*=Color(0.83,0.76,0.69)
	if white>=0.99 and G.ultra!=null and t=="tree" and frame.x==64:
		canvas.draw_texture_rect_region(look.snow,dest,src,mod)
		return
	canvas.draw_texture_rect_region(look.tex,dest,src,mod)
	if white>0.0:
		var over:=Rect2(Vector2(int(look.get("snow_fr",look.fr))*int(look.fw),row),frame)
		canvas.draw_texture_rect_region(look.snow,dest,over,Color(mod.r,mod.g,mod.b,white))

func _draw_obj(o: Dictionary) -> void:
	var t: String = o.t
	var bc := Vector2(int(o.x) * T + T * 0.5, int(o.y) * T + 30)
	var base:=bc
	var sway:bool=t in ["tree","bush","apple"] and G.settings.motion>0 and (camera==null or camera.zoom.x>=1.0)
	if sway:
		var wind:=sin(anim_t*1.56+bc.x*0.012)+0.42*sin(anim_t*2.7+bc.y*0.025)
		draw_set_transform(bc,wind*(0.059 if weather=="storm" else (0.042 if weather=="rain" else 0.026)),Vector2.ONE)
		bc=Vector2.ZERO
	var mod := Color.WHITE
	if t=="bush" and G.texture_slot()>0 and season()!=3 and not far_view() and (int(o.x)+int(o.y)*3)%11==0:
		var u:float=anim_t*3+o.x
		if is_night():
			var hop:=maxf(0,sin(u*1.5))*4
			draw_texture_rect_region(GATHER_ART,Rect2(bc+Vector2(5,-10-hop),Vector2(10,11)),Rect2(0,400,200,200))
		else:
			var span:=10+6*absf(sin(u*3))
			var p:=bc+Vector2(sin(u)*11,-25+cos(u*1.5)*4)
			draw_texture_rect_region(GATHER_ART,Rect2(p-Vector2(span/2,7),Vector2(span,14)),Rect2(200,400,200,200))
	if (t == "ruin" or t == "cave") and int(o.amt) <= 0:
		mod = Color(0.75, 0.75, 0.8)
	_put_obj_art(self,t,_obj_art(o),bc,mod)
	if sway:
		draw_set_transform(Vector2.ZERO)
		bc=base
	if selected.get("kind", "") in ["obj","remains"] and selected.ref == o:
		draw_arc(bc + Vector2(0, -12), 15.0, 0.0, TAU, 20, Color(1, 0.9, 0.3), 2.0)


func _draw_ultra_person(v: Villager, sc: Vector2i) -> void:
	var action := 3 if v.dir==0 else (4 if v.dir==1 else 0)
	var phase := sc.x
	var left: bool = v.dir==2 or (v.dir<2 and v.facing<0)
	if sc.y==3:
		action = 2 if v.state=="hunt" else 1
	if v.state=="hunt" and v.prof=="archer" and v.atk_cd>0.7:
		action = 2
		phase = clampi(int((1.3-v.atk_cd)*8),0,3)
	if v.state=="sleep":
		draw_set_transform(v.pos,PI/2,Vector2.ONE)
		G.ultra.person(self,v.prof,Vector2(0,13),3,0,false,false,province.skin(v,true))
		draw_set_transform(Vector2.ZERO)
		draw_string(font,v.pos+Vector2(5,-14),"z",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("c6eaff"))
	elif v.state=="talk":
		var angle := anim_t*(11 if v.say_t>0 else 4)+v.id
		draw_set_transform(v.pos+Vector2(0,2),0.05*sin(angle),Vector2(1,1-0.046*absf(sin(angle))))
		G.ultra.person(self,v.prof,Vector2.ZERO,action,0,left,false,province.skin(v,true))
		draw_set_transform(Vector2.ZERO)
	else:
		var wet := in_water_px(v.pos)
		G.ultra.person(self,v.prof,v.pos+Vector2(0,2),action,phase,left,wet,province.skin(v,true))
		if wet:
			_swim_ripples(v.pos,v.swim,v.id,-34.0)


func _draw_harvest(v: Villager, obj: Dictionary) -> void:
	var base := center_of(v.gdata.cell)+Vector2(0,14)
	var side := -1.0 if base.x<v.pos.x else 1.0
	if obj.t=="apple" and not v.gdata.get("fell",false):
		var cycle:=fposmod((1-clampf(v.timer/v.work_tot,0,1))*mini(2,int(obj.amt)),1)
		var lift:=smoothstep(0.04,0.48,cycle)*(1-smoothstep(0.56,0.96,cycle))
		var hand:=v.pos+Vector2(side*(3+6*lift),-9-12*lift)
		resident_rig.draw(self,v,hand,side,lift*0.32)
		if cycle>0.48:
			draw_circle(hand,2.3,Color("962321"))
			draw_circle(hand-Vector2(0.4,0.5),1.6,Color("f45632"))
			draw_line(hand+Vector2(0,-2),hand+Vector2(1.5,-3),Color("97bc44"),1.3)
		return
	var gather: bool = obj.t in ["bush","mush"]
	var wood: bool = obj.t in ["tree","dead","apple"]
	if not gather:
		var point := base+Vector2(-side*2,-11)
		if not wood:
			point = center_of(v.gdata.cell)+(v.pos-center_of(v.gdata.cell)).limit_length(10)
		var tool_kind := "axe" if wood else ("hammer" if obj.t=="ruin" else "pickaxe")
		WorkAnim.draw(self,v,point,tool_kind,Color("ffbc66") if wood else SHARDS.get(obj.t,Color("c9ced3")))
		return
	# сбор руками: наклон к кусту и обратно
	var phase := fposmod(v.frame/6.0,1.0)
	var hit := smoothstep(0.18,0.46,phase)*(1-smoothstep(0.59,0.99,phase))
	var reach:=v.pos+Vector2(side*(3.0+hit*4.5),-8+hit*4.0)
	resident_rig.draw(self,v,reach,side,hit*0.35)

# Стройка, ремонт и улучшение: удары молотком по ближайшей стене.
func _build_site(v: Villager) -> Dictionary:
	if v.state!="work" or v.work_kind not in ["build","mend","upgrade"]: return {}
	var b = get_building(int(v.gdata.get("bid",0)))
	return {} if b==null else b


# Всадник - верхняя часть фигуры того же жителя: [текстура, кусок, место на коне, оттенок].
func _rider_art(v: Villager) -> Array:
	if G.ultra != null:
		var row := int(G.Ultra.ROLES.get(v.prof, 5)) * 5
		return [province.skin(v,true), Rect2(0, row * 64, 80, 44), Rect2(-19, -36, 35, 19.25), Color.WHITE]
	var tint: Color = G.WARRIOR[v.prof].tint if G.is_warrior(v.prof) else Color.WHITE
	# боковой кадр смотрит влево; отрицательная ширина отражает его вправо, к голове коня
	return [province.skin(v), Rect2(0, 48, 16, 17), Rect2(-13, -32, -16, 17), tint]


func _draw_villager(v: Villager) -> void:
	if v.state=="enter_home":
		var house=get_building(v.home)
		if house!=null:
			var anchor:=v.pos
			var u:=smoothstep(0,0.38,0.38-v.timer)
			v.pos+=anchor.direction_to(province.middle(house))*u*18
			_draw_villager_art(v)
			v.pos=anchor
			return
	if v.hug_t>0 and v.state=="deal":
		var home_pos:=v.pos
		var blend_t:=smoothstep(0,0.36,minf(1.2-v.hug_t,v.hug_t))
		v.pos+=v.hug_offset*blend_t
		_draw_villager_art(v)
		var palm:=v.pos-Vector2(0,11)
		draw_line(palm,palm+v.hug_offset.normalized()*8*blend_t,Color("dba673"),2.5)
		v.pos=home_pos
		return
	if v.state=="rest" and v.prof=="spearman" and not v.mounted and v.rest_pose>0:
		var amt:=smoothstep(0,0.5,minf(v.rest_left,10-v.rest_left))
		var tilt:=0.0 if v.rest_pose==2 else (1.25+0.18*sin(anim_t*5) if v.rest_pose==1 else 1.54)
		var anchor:=v.pos
		draw_set_transform(anchor,amt*tilt,Vector2(1,1-amt*0.32 if v.rest_pose==2 else 1))
		v.pos=Vector2.ZERO
		_draw_villager_art(v)
		v.pos=anchor
		draw_set_transform(Vector2.ZERO)
		return
	if v.joy_t <= 0.0 or v.mounted or v.state in ["sleep", "work", "hunt"]:
		_draw_villager_art(v)
		return
	var feet: Vector2 = v.pos
	_shadow(feet + Vector2(0, 2), 5.0)
	if v.flip_t>0:
		var phase:=1-v.flip_t/0.7
		draw_set_transform(feet-Vector2(0,11+16*sin(PI*phase)),TAU*phase)
		v.pos=Vector2(0,11)
		_draw_villager_art(v)
		draw_set_transform(Vector2.ZERO)
		v.pos=feet
		return
	v.pos = feet + Vector2(0, -absf(sin(anim_t * 9.0 + v.id)) * 9.0)
	_draw_villager_art(v)
	v.pos = feet


var resident_rig:=preload("res://scripts/resident_rig.gd").new()

func _draw_villager_art(v: Villager) -> void:
	if v.post!=0 and v.state=="idle" and buildings.has(v.post): return
	_shadow(v.pos + Vector2(0, 2), 14.0 if v.mounted else 7.0)
	var sc := v.sprite_cell()
	if G.settings.motion == 0:
		sc.x = sc.x & 2
	if v.toss>=0:
		var grip:=v.stone_hand(v.toss)
		resident_rig.draw(self,v,grip,v.toss_side,-0.22*sin(v.toss*TAU/Villager.RECOVER))
		if v.toss<Villager.RELEASE: _pebble(grip)
	elif v.spartan:
		draw_set_transform(v.pos,0,Vector2(1.55,1.55))
		draw_rect(Rect2(-9,-17,13,15),Color("911931"))
		draw_texture_rect_region(G.tex("ch_guard_0"),Rect2(-8,-24,16,24),Rect2(sc.x*16,mini(2,sc.y)*24,16,24),Color("ffd16c"))
		draw_arc(Vector2(0,-19),7,PI,TAU,12,Color("e33d36"),3)
		draw_circle(Vector2(5,-9),6,Color("e9ad44"))
		draw_circle(Vector2(5,-9),4,Color("972326"))
		draw_line(Vector2(-7,-5),Vector2(-9-v.atk_cd*10,-30+v.atk_cd*20),Color("ffe09e"),2)
		draw_set_transform(Vector2.ZERO)
	elif v.state=="work" and v.work_kind=="gather" and v._at_resource():
		_draw_harvest(v,obj_at(v.gdata.cell))
	elif not v.mounted and not _build_site(v).is_empty():
		var site:=_build_site(v)
		var wall:=Vector2(clampf(v.pos.x,site.x*T+3.0,(site.x+site.sx)*T-3.0),clampf(v.pos.y-8.0,site.y*T+2.0,(site.y+site.sy)*T-8.0))
		WorkAnim.draw(self,v,wall,"hammer",Color("e0cfa8"))
	elif v.mounted and v.saddle_rest>0:
		sleeping_horse(v.pos+Vector2(-9,0),-1)
		# Reuse the seated rider's full character sheet when dismounted.
		var feet:=v.pos+Vector2(14,1)
		_shadow(feet,6.0)
		if G.ultra!=null:
			G.ultra.person(self,v.prof,feet,0,0,true,false,province.skin(v,true))
		else:
			_spr(province.skin(v),Rect2(0,48,16,24),feet,false,G.WARRIOR[v.prof].tint if G.is_warrior(v.prof) else Color.WHITE)
	elif v.mounted and v.state != "sleep" and not in_water_px(v.pos):
		var thrust := sin(clampf((1.0-v.atk_cd)*3.0,0,1)*PI) if v.state=="hunt" else 0.0
		var side := (-1.0 if v.dir==2 else 1.0) if v.dir>=2 else v.facing
		var rider := _rider_art(v)
		art.horse(self,v.pos,side,v.gait*TAU if v.travelling else 0.0,true,thrust,0.0,rider[0],rider[1],rider[2],rider[3])
	elif not v.mounted and v.state!="sleep" and v.flip_t<=0 and not in_water_px(v.pos) and not (v.state=="rest" and v.prof=="spearman" and v.rest_pose>0):
		if v.state=="work":
			resident_rig.task(self,v)
		else:
			resident_rig.draw(self,v)
	elif G.ultra != null:
		_draw_ultra_person(v,sc)
	else:
		var tex: Texture2D = province.skin(v)
		var tint: Color = G.WARRIOR[v.prof].tint if G.is_warrior(v.prof) else Color.WHITE
		if v.state == "sleep":
			draw_set_transform(v.pos + Vector2(0, 2), PI * 0.5, Vector2.ONE)
			draw_texture_rect_region(tex, Rect2(Vector2(-8, -20), Vector2(16, 24)), Rect2(0, 0, 16, 24))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			draw_string(font, v.pos + Vector2(4, -14), "z", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.8, 0.9, 1))
		else:
			if v.state == "talk":
				var speaking := v.say_t > 0.0
				var phase := anim_t * (11.0 if speaking else 4.5) + v.id
				var lean := (0.065 if speaking else 0.028) * sin(phase)
				var nod := (1.5 if speaking else 0.8) * absf(sin(phase * 0.65))
				draw_set_transform(v.pos + Vector2(0, 3), lean, Vector2(-1 if v.dir == 3 else 1, 1.0 - nod / 24.0))
				draw_texture_rect_region(tex, Rect2(-8, -24, 16, 24), Rect2(0, sc.y * 24, 16, 24), tint)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			elif in_water_px(v.pos):
				_draw_swimmer(tex, Rect2(sc.x * 16, sc.y * 24, 16, 24), v.pos, v.dir == 3 and sc.y == 2, tint, float(v.swim), int(v.id), -34.0)
			else:
				_spr(tex, Rect2(sc.x * 16, sc.y * 24, 16, 24), v.pos + Vector2(0, 3), v.dir == 3 and sc.y == 2, tint)
	if v.state=="work" and v.work_kind=="lane":
		var phase:=anim_t*8
		var tip:Vector2=v.pos+Vector2(-7 if v.dir==2 else 7,-3+sin(phase)*3)
		draw_line(v.pos+Vector2(0,-11),tip,Color("9c6b39"),1.8)
		draw_line(tip-Vector2(2,0),tip+Vector2(2,0),Color("e6e0bd"),2)
		for i in 3:
			var dust:=fmod(anim_t*1.7+i*0.33,1.0)
			draw_circle(tip+Vector2((i-1)*dust*7,-dust*6),1.4,Color(0.9,0.74,0.45,1-dust))
	if v.state == "work" and v.work_kind == "farm_plant":
		var sdir := -1.0 if v.dir == 2 else 1.0
		for k in 5:
			var ph := fmod(anim_t * 1.8 + float(k) * 0.2, 1.0)
			var sp := v.pos + Vector2(sdir * (5.0 + ph * 15.0), -13.0 + ph * 17.0 - sin(ph * PI) * 9.0)
			draw_circle(sp, 1.3, Color(0.88, 0.72, 0.36, 1.0 - ph * 0.7))
	if selected.get("kind", "") == "villager" and selected.ref == v:
		draw_arc(v.pos + Vector2(0, -6), 12.0, 0.0, TAU, 18, Color(1, 0.9, 0.3), 2.0)
		draw_string_outline(font, v.pos + Vector2(-24, -74 if v.mounted or v.spartan else -62), v.vname, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 4, Color(0, 0, 0, 0.9))
		draw_string(font, v.pos + Vector2(-24, -74 if v.mounted or v.spartan else -62), v.vname, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1))
	_draw_emote(v)
	if v.say_t>0 and not v.say.is_empty(): speech_queue.append(v)
	# на отдалении значок нужды не различить, а стоит он как целый житель
	if not far_view() and (v.warmth<45 or (season()==1 and v.thirst<45)):
		var cold:=v.warmth<45 and (season()!=1 or v.warmth<=v.thirst)
		var deficit:=1.0-(v.warmth if cold else v.thirst)/45.0
		var badge:=v.pos+Vector2(19,-40 if v.mounted else -27)
		disc(badge,5.5,Color("192938cc"))
		draw_arc(badge,4,-PI/2,-PI/2+TAU*deficit,12,Color("bbf1ff" if cold else "46acff"),2)
	health_strip(v.pos+Vector2(0,-43 if v.mounted or v.spartan else -32),v.hp,v.hp_limit(),raid_on or (selected.get("kind")=="villager" and selected.get("ref")==v),false,v)
	if v.heal_time>0: healing_glow(v.pos-Vector2(0,38),v.heal_time)
	if G.is_fighter(v.prof) and v.armor < Villager.ARMOR_MAX - 0.5:
		var at := v.pos + Vector2(-11, -48 if v.mounted or v.spartan else -37)
		draw_rect(Rect2(at, Vector2(22, 3)), Color("131424e6"))
		draw_rect(Rect2(at, Vector2(22.0 * v.armor / Villager.ARMOR_MAX, 3)), Color("7fc4ff"))


func healing_glow(p:Vector2,t:float)->void:
	for i in 3:
		var u:=1.0-t-0.12*i
		if u<0: continue
		var center:=p+Vector2((i-1)*9,-24*u)
		var tint:=Color(0.45,1,0.69,sin(PI*u))
		draw_circle(center,5,Color(0.1,0.98,0.48,tint.a*0.22))
		draw_line(center-Vector2(3,0),center+Vector2(3,0),tint,2)
		draw_line(center-Vector2(0,3),center+Vector2(0,3),tint,2)

# Шкалы собираются за кадр и рисуются одним проходом поверх объектов.
func health_strip(p:Vector2,hp:float,cap:float,focused:=false,enemy:=false,who:Variant=null)->void:
	if hp<=0 or (hp>=cap and not focused): return
	bar_queue.append([p,clampf(hp/maxf(1,cap),0,1),1 if enemy else 0,who])


func max_hp(b:Dictionary)->float:
	return stronghold.durability(b) if stronghold!=null else 160.0*float(b.lvl)


func _queue_building_bars(x0:int,x1:int,y0:int,y1:int)->void:
	for b in buildings.values():
		if not b.done or b.x>x1 or b.x+b.sx<x0 or b.y>y1 or b.y+b.sy<y0: continue
		var picked:bool=selected.get("kind","")=="building" and is_same(selected.get("ref"),b)
		var hurt:=float(b.get("wounds",0))
		if hurt<=0 and not picked: continue
		var full:=max_hp(b)
		bar_queue.append([Vector2((b.x+b.sx*0.5)*T,(b.y+b.sy)*T+3),clampf((full-hurt)/maxf(1,full),0,1),2,"b%d"%b.id])


# На «Средней» и «Ультра» заполнение плавно догоняет настоящее значение.
func _shown_ratio(who:Variant,r:float,tier:int)->float:
	if tier==0 or who==null: return r
	var key:Variant=who if who is String else who.get_instance_id()
	var old:Array=bar_shown.get(key,[r,anim_t])
	var dt:=anim_t-float(old[1])
	var value:=r if dt>0.5 or dt<0 else move_toward(float(old[0]),r,dt*1.4)
	bar_shown[key]=[value,anim_t]
	return value


func _flush_bars()->void:
	if bar_queue.is_empty(): return
	var tier:=Skins.tier()
	var k:=clampf(1.16/camera.zoom.x,0.85,1.55) if camera!=null else 1.0
	var sheet:=Skins.bars()
	var row:=tier*32.0
	for item in bar_queue:
		var p:Vector2=item[0]
		var kind:int=item[2]
		var r:=_shown_ratio(item[3],float(item[1]),tier)
		if kind==2:
			var at:=p+Vector2(-20,-5)*k
			draw_texture_rect_region(sheet,Rect2(at,Vector2(40,10)*k),Rect2(96,row,120,30))
			draw_texture_rect_region(sheet,Rect2(at+Vector2(10.6,2.8)*k,Vector2(27.4*r,4.4)*k),Rect2(388,row,78*r,12))
		elif tier==0:
			_low_bar(p,r,kind==1,k)
		else:
			var at:=p+Vector2(-15,-4)*k
			draw_texture_rect_region(sheet,Rect2(at,Vector2(30,8)*k),Rect2(0,row,90,24))
			draw_texture_rect_region(sheet,Rect2(at+Vector2(2,1.8)*k,Vector2(26*r,4.4)*k),Rect2(306 if kind==1 else 224,row,78*r,12))
		if kind!=2 and item[3]!=null and is_same(selected.get("ref"),item[3]):
			var unit=item[3]
			var caption: String=unit.loss.caption(time_s,unit.hp,unit.hp_limit() if unit is Villager else unit.maxhp)
			var pos:=p-Vector2(75,7)*k
			var ink:=DAMAGE_INK if unit.loss.total(time_s)>0 else Color("fff3d2")
			draw_string_outline(font,pos,caption,HORIZONTAL_ALIGNMENT_CENTER,150*k,roundi(11*k),4,Color("191316"))
			draw_string(font,pos,caption,HORIZONTAL_ALIGNMENT_CENTER,150*k,roundi(11*k),ink)
	bar_queue.clear()
	if bar_shown.size()>400: bar_shown.clear()


func _low_bar(p:Vector2,r:float,enemy:bool,k:float)->void:
	var ink:=Color("e43847") if enemy else Color("27ca78")
	var shine:=Color("ff9b87") if enemy else Color("a3ffbc")
	var bar:=Rect2(p-Vector2(13,2)*k,Vector2(26,4)*k)
	draw_rect(bar.grow(1.6*k),Color("191522"))
	draw_rect(bar.grow(0.95*k),Color("b39560"))
	draw_rect(bar.grow(0.4*k),Color("241e29"))
	bar.size.x*=r
	draw_rect(bar,ink)
	draw_line(bar.position,bar.position+Vector2(bar.size.x,0),shine,k)
	draw_line(bar.end-Vector2(bar.size.x,0),bar.end,ink.darkened(0.36),k)


func _wrap_speech(raw: String, max_width: float, font_size: int) -> PackedStringArray:
	var out := PackedStringArray()
	var current := ""
	for word in raw.split(" ", false):
		var candidate := word if current.is_empty() else current + " " + word
		if not current.is_empty() and font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > max_width:
			out.append(current)
			current = word
		else:
			current = candidate
	if not current.is_empty():
		out.append(current)
	return out


func _draw_emote(v: Villager) -> void:
	if v.state == "talk" and v.say_t > 0.0:
		var alpha := smoothstep(0.0, 0.22, v.say_duration - v.say_t) * smoothstep(0.0, 0.28, v.say_t)
		for i in 3:
			var height := 2.0 + 2.7 * absf(sin(anim_t * 8.0 + i * 1.1))
			var center := v.pos + Vector2((i - 1) * 4, -30)
			draw_line(center - Vector2.DOWN * height, center + Vector2.DOWN * height, Color(1, 0.84, 0.5, alpha), 2.2)
		return
	if v.emote == "" or v.emote_t <= 0.0 or v.state == "sleep" or far_view():
		return
	var al := clampf(v.emote_t, 0.0, 0.5) * 2.0
	var c := v.pos + Vector2(10, -33 + sin(anim_t * 3.0) * 1.2)
	var wh := Color(1, 1, 1, 0.92 * al)
	draw_circle(c, 8.0, wh)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-5, 5), c + Vector2(-3, 11), c + Vector2(1, 6)]), wh)
	var dk := Color(0.15, 0.12, 0.1, al)
	match v.emote:
		"happy":
			draw_arc(c + Vector2(0, 0), 4.0, 0.3, PI - 0.3, 8, Color(0.9, 0.55, 0.05, al), 2.0)
			draw_circle(c + Vector2(-3, -3), 1.0, dk)
			draw_circle(c + Vector2(3, -3), 1.0, dk)
		"angry":
			var rd := Color(0.85, 0.15, 0.1, al)
			draw_line(c + Vector2(-5, -4), c + Vector2(-1, -2), rd, 2.0)
			draw_line(c + Vector2(5, -4), c + Vector2(1, -2), rd, 2.0)
			draw_line(c + Vector2(-3, 3), c + Vector2(3, 3), rd, 2.0)
		"hurt":
			var bl := Color(0.2, 0.4, 0.85, al)
			draw_arc(c + Vector2(0, 5), 3.5, PI + 0.4, TAU - 0.4, 8, bl, 2.0)
			draw_circle(c + Vector2(-3, -2), 1.0, dk)
			draw_circle(c + Vector2(3, -2), 1.0, dk)
		"hungry":
			var og := Color(0.9, 0.5, 0.1, al)
			draw_circle(c + Vector2(-4, 0), 1.4, og)
			draw_circle(c + Vector2(0, 0), 1.4, og)
			draw_circle(c + Vector2(4, 0), 1.4, og)
		"cold":
			var cb := Color(0.3, 0.6, 0.95, al)
			draw_line(c + Vector2(-4, 0), c + Vector2(4, 0), cb, 1.5)
			draw_line(c + Vector2(-3, -3), c + Vector2(3, 3), cb, 1.5)
			draw_line(c + Vector2(-3, 3), c + Vector2(3, -3), cb, 1.5)
		"tired":
			draw_string(font, c + Vector2(-3, 4), "z", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.3, 0.3, 0.6, al))
		_:
			var gr := Color(0.4, 0.4, 0.45, al)
			draw_circle(c + Vector2(-3.5, 0), 1.2, gr)
			draw_circle(c + Vector2(0, 0), 1.2, gr)
			draw_circle(c + Vector2(3.5, 0), 1.2, gr)


func _draw_swimmer(tex: Texture2D, src: Rect2, pos: Vector2, flip: bool, tint: Color, meter: float, sid: int, bar_y: float) -> void:
	# пловец остаётся виден целиком, вокруг расходятся круги; над головой шкала дыхания
	var bob := sin(anim_t * 5.0 + float(sid)) * 1.2
	_spr(tex, src, pos + Vector2(0, bob), flip, tint * Color(0.82, 0.92, 1.0))
	_swim_ripples(pos,meter,sid,bar_y)


func _swim_ripples(pos: Vector2, meter: float, sid: int, bar_y: float) -> void:
	draw_set_transform(pos + Vector2(0, 2), 0.0, Vector2(1, 0.38))
	for k in (0 if far_view() else 2):
		var ph := fmod(anim_t * 0.9 + float(k) * 0.5 + float(sid) * 0.13, 1.0)
		draw_arc(Vector2.ZERO, 6.0 + ph * 10.0, 0.0, TAU, 20, Color(0.82, 0.93, 1.0, 0.75 * (1.0 - ph)), 1.6)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if meter < 99.0:
		draw_rect(Rect2(pos + Vector2(-9, bar_y), Vector2(18, 3)), Color(0, 0, 0, 0.75))
		var col := Color(0.35, 0.7, 1.0) if meter > 35.0 else Color(1.0, 0.45, 0.3)
		draw_rect(Rect2(pos + Vector2(-9, bar_y), Vector2(18.0 * clampf(meter / 100.0, 0.0, 1.0), 3)), col)


func _blit(tex: Texture2D, src: Rect2, size: Vector2, bc: Vector2, flip := false, mod: Color = Color.WHITE) -> void:
	# отрицательная ширина отражает без смены матрицы и не рвёт пакет отрисовки
	var at := bc + Vector2(-size.x * 0.5, -size.y)
	draw_texture_rect_region(tex, Rect2(at, Vector2(-size.x if flip else size.x, size.y)), src, mod)


func far_view() -> bool:
	return camera != null and camera.zoom.x < 0.8


const FARM_WALK:=preload("res://assets/farm_walk.png")

func _draw_animal(a: Animal) -> void:
	if a.kind in ["goat","ram","sheep"]:
		_herd(a)
		return
	if a.kind in ["rooster","hen"]:
		var row:=0 if a.kind=="goat" else (1 if a.kind=="rooster" else 2)
		var frame:=int(a.frame*0.5)%4 if a.moving else 1
		var size:=Vector2(34,29) if row==0 else Vector2.ONE*(20 if row==1 else 18)
		var feet:=a.pos+Vector2(a.face*1.5*sin(a.attack_pose/0.18*PI),size.y*0.08)
		var wet:=in_water_px(a.pos)
		if wet:
			_swim_ripples(a.pos,a.swim,int(a.get_instance_id()%97),-32)
			feet.y+=sin(anim_t*5)*1.2
		else: _shadow(a.pos,9 if row==0 else 5)
		_blit(FARM_WALK,Rect2(frame*128,row*128,128,128),size,feet,a.face==-1,Color("cceaff") if wet else Color.WHITE)
		return
	if a.kind in province.EXTRA:
		province.draw_creature(a)
		return
	if a.enemy!="" and stronghold!=null:
		stronghold.draw_enemy(a)
		return
	var st: Dictionary = Animal.STATS[a.kind]
	var fw: int = int(st.fw)
	var fh: int = int(st.fh)
	var fr := 1 + int(a.frame) % Animal.WALK_FRAMES if a.moving else 0
	if G.settings.motion == 0 and fr > 0:
		fr = 1 + ((fr - 1) & 6)
	var wet := in_water_px(a.pos)
	var lunge := Vector2(float(a.face) * sin(a.attack_pose / 0.18 * PI) * 1.5, 1)
	if EnemyArt.has(a.kind):
		if not wet: _shadow(a.pos + Vector2(0, 1), 9.0)
		EnemyArt.draw(self, a.kind, a, wet)
		if a.commander:
			var guard:=a.hp>a.maxhp*0.5 and raiders_alive()>1
			var hue:=Color("d885ff") if guard else Color("ff773a")
			var p:=a.pos-Vector2(0,29 if not wet else 15)
			draw_texture_rect(G.tex("glow"),Rect2(p-Vector2(21,21),Vector2(42,42)),false,hue)
			if guard: draw_arc(p+Vector2(0,13),22,0,TAU,24,hue,1.3)
			draw_colored_polygon(PackedVector2Array([p+Vector2(-7,1),p+Vector2(-9,-7),p+Vector2(-3,-3),p+Vector2(0,-10),p+Vector2(3,-3),p+Vector2(9,-7),p+Vector2(7,1)]),hue)
		if wet: _swim_ripples(a.pos + Vector2(0, 1), float(a.swim), int(a.get_instance_id() % 97), -fh - 6.0)
	elif Skins.has(a.kind):
		var pad := float(Skins.Table.PAD)
		if wet:
			var bob := sin(anim_t * 5.0 + float(a.get_instance_id() % 97)) * 1.2
			_blit(Skins.atlas("fauna"), Skins.src(a.kind, fr, pad), Vector2(fw, fh), a.pos + Vector2(0, 1 + bob), a.face == -1, Color(0.82, 0.92, 1.0))
			_swim_ripples(a.pos + Vector2(0, 1), float(a.swim), int(a.get_instance_id() % 97), -fh - 6.0)
		else:
			# тень нарисована в самом кадре
			_blit(Skins.atlas("fauna"), Skins.src(a.kind, fr), Skins.size(a.kind), a.pos + lunge + Vector2(0, pad), a.face == -1)
	else:
		_shadow(a.pos + Vector2(0, 2), fw * 0.35)
		if wet:
			_draw_swimmer(G.tex(st.tex), Rect2(fr * fw, 0, fw, fh), a.pos + Vector2(0, 1), a.face == -1, Color.WHITE, float(a.swim), int(a.get_instance_id() % 97), -fh - 6.0)
		else:
			_spr(G.tex(st.tex), Rect2(fr * fw, 0, fw, fh), a.pos + lunge, a.face == -1)
	health_strip(a.pos+Vector2(0,-fh-4),a.hp,a.maxhp,a.raider or (selected.get("kind","")=="animal" and selected.ref==a),a.hostile(),a)
	if selected.get("kind", "") == "animal" and selected.ref == a:
		draw_arc(a.pos + Vector2(0, -8), 16.0, 0.0, TAU, 18, Color(1, 0.4, 0.3), 2.0)


# Зимой вместо грядок мёрзлая земля с инеем; строка листа - по набору графики.
func _farm_art() -> Array:
	return [FarmArt.sheet(), FarmArt.soil(season()==3)]

func _farm_tex(x: float, y: float, sx: int, sy: int, rot: int, mod: Color) -> void:
	var look := _farm_art()
	var src: Rect2 = look[1]
	if rot != 0:
		draw_set_transform(Vector2(x + sx * T * 0.5, y + sy * T * 0.5), rot * PI / 2.0, Vector2.ONE)
		draw_texture_rect_region(look[0], Rect2(-48, -32, 96, 64), src, mod)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_texture_rect_region(look[0], Rect2(x, y, sx * T, sy * T), src, mod)


# Доля работы фермера на этом поле: жатва или сев.
func _field_work(id: int, kind: String) -> float:
	for v in villagers:
		if v.state=="work" and v.work_kind==kind and int(v.gdata.get("bid",0))==id:
			return clampf(1.0-v.timer/maxf(0.1,v.work_tot),0.0,1.0)
	return 0.0


func _seconds_text(point: Vector2, remaining: float) -> void:
	var caption := "%d с" % ceili(remaining)
	draw_string_outline(font, point, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color.BLACK)
	draw_string(font, point, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("fff1ba"))


func _draw_pen(b: Dictionary) -> void:
	var rect := Rect2(int(b.x)*T, int(b.y)*T, int(b.sx)*T, int(b.sy)*T)
	var p := 1.0 if b.done else float(b.prog)
	# калитка открыта, только пока через неё ведут животное
	var opened: bool = b.done and villagers.any(func(v): return v.alive and v.goal=="herd_bring" and int(v.gdata.get("bid",0))==int(b.id) and v.pos.distance_to(rect.get_center())<110.0)
	PenArt.draw(self, rect, season()==3, opened, Color(1, 1, 1, 0.4 + 0.6 * p))
	if b.done:
		var front:=Vector2(rect.get_center().x,rect.end.y-5)
		if b.lvl>=2:
			var metal:=Color("c68a49") if b.lvl==2 else Color("c2d0d5")
			for side in [-1,1]:
				var post:=front+Vector2(side*(rect.size.x/2-5),0)
				draw_rect(Rect2(post-Vector2(3,17),Vector2(6,17)),Color("533726"))
				for k in 2+G.texture_slot():
					draw_rect(Rect2(post-Vector2(3,16-4*k),Vector2(6,2)),metal)
				if b.lvl>=3:
					draw_line(post-Vector2(0,12),front+Vector2(15*side,-12),metal.darkened(0.35),2)
		if night_f>0.04:
			draw_texture_rect(G.tex("glow"),Rect2(front-Vector2(15,25),Vector2(30,30)),false,Color(1,0.65,0.23,0.3*night_f))
		if b.upg>0: _seconds_text(rect.position+Vector2(8,-10),float(b.upg))
	if not b.done:
		_seconds_text(rect.position + Vector2(8, -10), site_eta(b))


# ---------------- Скот в загонах ----------------
const PEN_ROOM := 6

# Сколько голов уже в загоне или ведут к нему.
func pen_load(id: int) -> int:
	var n := 0
	for a:Animal in animals:
		if a.alive and (a.pen == id or a.pen == -id): n += 1
	return n

# Ближайший свободный домашний зверь, до которого есть смысл идти.
func find_stray(from: Vector2) -> Variant:
	var best = null
	var bd := INF
	for a:Animal in animals:
		if not a.alive or a.pen != 0 or not a.livestock(): continue
		var c := cell_of(a.pos)
		if revealed[c.y * map_w + c.x] == 0 or (c - spawn_cell).length() > (22.0 if stronghold != null else 36.0): continue
		var d := from.distance_squared_to(a.pos)
		if d < bd:
			bd = d
			best = a
	return best

# В обычном мире жители сами закладывают загон, только когда им разрешено строить самим.
func _plan_pen() -> void:
	if stronghold != null or not auto_build or not ghost.is_empty() or raid_on or villagers.size() < 5 or not can_afford("pen"): return
	if buildings.values().any(func(b): return b.type == "pen") or restore_queue().size() > 0: return
	for ring in range(4, 13):
		for offset in range(-ring, ring + 1):
			for c in [spawn_cell + Vector2i(offset, ring), spawn_cell + Vector2i(offset, -ring), spawn_cell + Vector2i(ring, offset), spawn_cell + Vector2i(-ring, offset)]:
				if can_place("pen", c) and can_place("pen", c + Vector2i(0, 1)):
					if place_building("pen", c) != null:
						msg("Жители заложили загон для скота.")
						return


var stats_target:Villager
var mill_angle:=0.0

static func mill_base(b:Dictionary)->Vector2:
	var offset:=Vector2(-18,0).rotated(int(b.get("rot",0))*PI/2)
	var center:=Vector2(b.sx,b.sy)*T/2.0
	# Blades extend 28.3 px at 45 degrees. Keep the hub inside all four edges.
	var hub:Vector2=(center+offset).clamp(Vector2(30,30),center*2-Vector2(30,30))
	return Vector2(b.x,b.y)*T+hub+Vector2(0,23)

func _windmill(base:Vector2)->void:
	var tex:=Skins.atlas("village")
	var k:=Skins.scale()
	_blit(tex,Rect2(Vector2(0,30)*k,Vector2(52,60)*k),Vector2(38,44),base)
	draw_set_transform(base-Vector2(0,23),mill_angle,Vector2.ONE)
	draw_texture_rect_region(tex,Rect2(-20,-20,40,40),Rect2(Vector2(56,30)*k,Vector2(56,56)*k))
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

func _draw_farm(b: Dictionary) -> void:
	var x := int(b.x) * T
	var y := int(b.y) * T
	var frot: int = int(b.get("rot", 0))
	var p := 1.0 if b.done else float(b.prog)
	_farm_tex(x, y, int(b.sx), int(b.sy), frot, Color(1, 1, 1, 0.4 + 0.6 * p))
	if b.done:
		if night_f>0.04:
			draw_texture_rect(G.tex("glow"),Rect2(x+2,y+2,30,30),false,Color(1,0.65,0.23,0.28*night_f))
		FarmArt.draw(self, b, 0.0, _field_work(int(b.id),"farm_plant") if int(b.stage)==0 else 0.0)
		if int(b.lvl)>=3: _windmill(mill_base(b))
		if float(b.get("upg",0))>0: _seconds_text(Vector2(x+8,y-12),float(b.upg))
	if not b.done:
		_seconds_text(Vector2(x + 8, y - 10), site_eta(b))
		draw_rect(Rect2(x + 4, y - 6, int(b.sx) * T - 8, 4), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(x + 4, y - 6, (int(b.sx) * T - 8) * p, 4), Color(0.95, 0.75, 0.25))
	if selected.get("kind", "") == "building" and selected.ref == b:
		draw_rect(Rect2(x, y, int(b.sx) * T, int(b.sy) * T), Color(1, 0.9, 0.3), false, 2.0)


# Продольный корпус: удлиняем кровлю, оставляем фасад вертикальным.
# Один и тот же контур для эскиза, стройки, улучшений и готового здания.
func _long_building(key: String, kind: String, level: int, tex: Texture2D, feet: Vector2, flip: bool, progress: float, mod: Color) -> void:
	var source := tex
	if G.classic_rich() and camera.zoom.x >= 0.85 and kind in SettlementArt.TYPES:
		source = facades.texture(key, kind, level, tex)
	var scale_px := float(source.get_width()) / tex.get_width()
	var height := tex.get_height()
	var split := height - (42 if kind == "sawmill" else 48)
	var width := T*2
	var visible_height := maxf(2.0, (height+T)*progress)
	draw_set_transform(feet.round(),0,Vector2(-1 if flip else 1,1))
	# Повторяем только ряды черепицы, чтобы двери и окна не вытягивались.
	for j in 6:
		var start := 0 if j==0 else (split if j==5 else split-8)
		var stop := height if j==5 else split
		var bottom := 0 if j==5 else split-height-(4-j)*8
		var shown := minf(stop-start, visible_height + bottom)
		if shown > 0:
			var src := Rect2(0,(stop-shown)*scale_px,tex.get_width()*scale_px,shown*scale_px)
			draw_texture_rect_region(source,Rect2(-width/2,bottom-shown,width,shown),src,mod)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)


func _art_height(kind:String,level:int,base:int)->int:
	if G.classic_rich():
		if kind=="house": return [49,51,58][level-1]
		if kind=="campfire": return 39
	return base

# [текстура, участок, размер на карте] того же рисунка, каким здание выглядит готовым
const YARDS:=[preload("res://assets/end60.webp"),preload("res://assets/end144.webp"),preload("res://assets/end306.webp")]

func _building_art(b: Dictionary, level: int, tex: Texture2D, fw: int, fh: int) -> Array:
	if b.type in ["clinic","glasshouse"]:
		# Fit the whole roof
		# to the reserved cells for preview, brick placement and the finished building.
		var room:=Vector2(b.sx*T-4,b.sy*T-4)
		var dims:=tex.get_size()
		return [tex,Rect2(Vector2.ZERO,dims),dims*minf(room.x/dims.x,room.y/dims.y)]
	if b.type=="depot":
		var yard:Texture2D=YARDS[G.texture_slot()]
		return [yard,Rect2(Vector2.ZERO,yard.get_size()),Vector2(102,68) if b.sx>=b.sy else Vector2(76,76)]
	if b.type=="wall":
		return [Skins.atlas("walls"), Skins.wall_region(level, wall_mask(Vector2i(b.x,b.y))), Vector2(32,40)]
	if b.type=="gate":
		return [Skins.atlas("walls"), Skins.gate_region(level, not gate_alarm), Vector2(36,54)]
	if G.painted(b.type):
		var art: Texture2D = tiers.tex(b.type, level)
		return [art, Rect2(Vector2.ZERO, art.get_size()), tiers.size(b.type, level, b.sx < b.sy)]
	if G.classic_rich() and G.Ultra.ART.has(b.type):
		var index: int = level - 1 if b.type == "house" else G.Ultra.ART[b.type]
		return [G.ultra.village, G.ultra.region(index), Vector2(int(b.sx) * T, _art_height(b.type, level, fh))]
	if b.sx < b.sy:
		return []
	return [tex, Rect2(0, 0, fw, fh), Vector2(fw, fh)]


static func brick_count(size: Vector2) -> Vector2i:
	return Vector2i(clampi(roundi(size.x / 9.0), 3, 14), clampi(roundi(size.y / 6.0), 4, 18))


# Кладка снизу вверх: кирпич за кирпичиком, ряд вправо, следующий влево.
func _draw_bricks(art: Texture2D, src: Rect2, size: Vector2, feet: Vector2, flip: bool, progress: float, bounded:=false) -> void:
	var reveal:=clampf(progress,0,1)
	if reveal<=0: return
	var piece:=Rect2(src.position+Vector2(0,src.size.y*(1-reveal)),Vector2(src.size.x,src.size.y*reveal))
	_blit(art,piece,Vector2(size.x,size.y*reveal),feet,flip)

func _timber(p:Vector2,q:Vector2,width:float)->void:
	draw_line(p,q,Color("4b2c20"),width,true)
	draw_line(p,q,Color("b67a46"),width*0.64,true)
	if G.texture_slot()>0: draw_line(p-Vector2(0.35,0.45),q-Vector2(0.35,0.45),Color("efb978"),width*0.17,true)

func _frame_site(base:Vector2,w:float,h:float,p:float,roof:bool)->void:
	var span:=w*0.41
	var n:=maxi(3,int(w/8))
	var x:=span*2/n
	var start:=base-Vector2(span,4)
	for i in n:
		var a:=start+Vector2(i*x,0)
		if i>p*8*n: break
		draw_rect(Rect2(a,Vector2(x,4)),Color("503e32"))
		draw_rect(Rect2(a+Vector2(0.27,0.25),Vector2(x-0.55,3.2)),Color("a69781" if i%2 else "8c7c69"))
		if G.texture_slot()>0: draw_line(a,a+Vector2(x-0.4,0),Color("ddc7a6"),0.55)
	if p<0.1 or not roof: return
	var rise:=h*0.52*smoothstep(0.1,0.42,p)
	for i in 4:
		var foot:=start+Vector2(i*span*2/3,0)
		_timber(foot,foot-Vector2(0,rise),2.6)
		if i!=3 and p>0.22: _timber(foot,foot+Vector2(span*2/3,-rise),1.35)
	var eave:=start-Vector2(0,rise)
	_timber(eave,eave+Vector2(2*span,0),2.3)
	if p>0.44:
		var peak:=eave+Vector2(span,-h*0.29*smoothstep(0.44,0.71,p))
		_timber(eave,peak,2.1)
		_timber(peak,eave+Vector2(span*2,0),2.1)


# Сколько камней и палок уже лежит при таком прогрессе стройки.
static func campfire_parts(progress: float) -> Vector2i:
	return Vector2i(clampi(ceili(progress / 0.4 * 8.0), 0, 8), clampi(floori((progress - 0.4) / 0.6 * 7.0), 0, 6))


const FIRE_BASE=preload("res://assets/fire_base.png")
const FIRE_FLAME=preload("res://assets/fire_flame.png")
const FIRE_FRAMES:=16

# Радиус тепла: один и тот же для жителей, таяния снега и свечения на земле.
func heat_radius(b: Dictionary) -> float:
	return float(72+12*(int(b.get("lvl",1))-1))*lerpf(0.63,1.0,minf(1,float(b.get("fuel",100))/20))

# [кадр, следующий кадр, доля перехода]. Пламя движется всегда, даже с выключенной анимацией мира.
func flame_frame(id: int) -> Array:
	var rate:=14.0 if G.texture_slot()>0 and G.settings.motion>0 else 9.0
	var t:=anim_t*rate+id*5.37
	var i:=int(t)%FIRE_FRAMES
	return [i,(i+1)%FIRE_FRAMES,fposmod(t,1.0)]

# Отдельный слой огня поверх неподвижных камней и дров.
func _draw_flame(at: Vector2, size: float, id: int, alpha := 1.0) -> void:
	var tier:=G.texture_slot()
	var f:=flame_frame(id)
	var dest:=Rect2(at+Vector2(-13,-33)*size,Vector2(26,39)*size)
	draw_texture_rect_region(FIRE_FLAME,dest,Rect2(int(f[0])*48,tier*72,48,72),Color(1,1,1,alpha))
	if tier>0:
		draw_texture_rect_region(FIRE_FLAME,dest,Rect2(int(f[1])*48,tier*72,48,72),Color(1,1,1,alpha*float(f[2])))

func _draw_campfire(b: Dictionary) -> void:
	var at := Vector2((b.x + b.sx * 0.5) * T, (b.y + b.sy) * T - 9).round()
	var level := clampi(int(b.get("lvl", 1)), 1, 3)
	var size := 1.0 + (level - 1) * 0.18
	var parts := Vector2i(8, 6) if b.done else campfire_parts(float(b.prog))
	var burning:bool=b.done and campfire_lit(b)
	var close:=camera==null or camera.zoom.x>0.9
	if burning:
		var warm:=heat_radius(b)
		var heart:=Vector2((b.x+0.5)*T,(b.y+0.5)*T)
		# свечение постоянной яркости: мигает только само пламя
		draw_texture_rect(G.tex("glow"),Rect2(heart-Vector2.ONE*warm,Vector2.ONE*warm*2),false,Color(1,0.55,0.14,0.22))
		var tier:=G.texture_slot()
		draw_texture_rect_region(FIRE_BASE,Rect2(at-Vector2(20,18.5)*size,Vector2(40,28)*size),Rect2(tier*80,0,80,56))
		_draw_flame(at,size,int(b.id))
		smoke_at(at-Vector2(0,19)*size,Color("98908a"),0.6)
		if tier>0 and G.settings.motion>0 and close:
			for k in 2+tier:
				var phase:=fmod(anim_t*(0.55+0.08*k)+k*0.29+b.id*0.17,1.0)
				draw_circle(at+Vector2(sin(phase*7+k*2.1)*(3+phase*6),-18-phase*30)*size,1.1*(1-phase*0.5),Color(1,0.76,0.3,1-phase))
	else:
		_shadow(at + Vector2(0, 2), 14.0 * size)
		for i in parts.x:
			var spot := at + Vector2(cos(i * TAU / 8.0) * 12.0, sin(i * TAU / 8.0) * 5.5) * size
			draw_circle(spot, 3.2 * size, Color("4b4650"))
			draw_circle(spot + Vector2(-0.6, -0.8), 2.2 * size, Color("8d8791") if level < 3 else Color("c2a15a"))
		for i in parts.y:
			var side := -1.0 if i % 2 == 0 else 1.0
			var low := at + Vector2(side * (9.0 - i), 3.0 - (i % 3) * 2.0) * size
			var high := at + Vector2(-side * (2.0 + i % 3), -7.0 - (i % 2) * 2.0) * size
			draw_line(low, high, Color("3b2317"), 4.0 * size)
			draw_line(low, high, Color("8a5a32"), 2.0 * size)
	if b.done and not burning:
		for k in 3:
			var ph := fmod(anim_t * 0.25 + k * 0.33 + b.id * 0.2, 1.0)
			draw_circle(at + Vector2(sin(ph * 6.0 + k) * 4.0, -8.0 - ph * 26.0), 2.0 + ph * 3.0, Color(0.55, 0.55, 0.6, 0.35 * (1.0 - ph)))
	if not b.done:
		_seconds_text(at + Vector2(-14, -16), site_eta(b))
		draw_rect(Rect2(at + Vector2(-16, 9), Vector2(32, 4)), Color(0, 0, 0, 0.75))
		draw_rect(Rect2(at + Vector2(-16, 9), Vector2(32.0 * float(b.prog), 4)), Color(0.95, 0.75, 0.25))
	elif float(b.upg) > 0.0:
		_seconds_text(at + Vector2(-14, -34), site_eta(b))
	if selected.get("kind", "") == "building" and selected.ref == b:
		draw_rect(Rect2(int(b.x) * T, int(b.y) * T, int(b.sx) * T, int(b.sy) * T), Color(1, 0.9, 0.3), false, 2.0)
	if stronghold != null and b.done:
		stronghold.draw_post(b, at)


func _structure_fx(b:Dictionary)->void:
	if not b.done: return
	var base:=Vector2((b.x+b.sx*0.5)*T,(b.y+b.sy)*T-2)
	var age:=anim_t-float(b.get("lit_at",-5))
	if age>=0 and age<1.2:
		draw_texture_rect(G.tex("glow"),Rect2(base-Vector2(34,53),Vector2(68,68)),false,Color(1,0.8,0.4,0.16*sin(PI*age/1.2)))
	if b.type=="house" and night_f>0.4 and is_night():
		var travel:=fmod(anim_t+int(b.id)*7,24.0)
		if travel<1.5:
			draw_rect(Rect2(base+Vector2(-14+travel*4,-21),Vector2(3,7)),Color(0.1,0.06,0.04,0.66*night_f*sin(travel*PI/1.5)))
	var wounds:=float(b.get("wounds",0))
	if wounds<=0: return
	var stage:=mini(3,int(wounds*4/maxf(1,max_hp(b))))
	for j in stage:
		var from:=base-Vector2(8-7*j,17-j*1.6)
		var prev:=from
		for n in 6:
			var end:=prev+Vector2(sin(j*11+n*4.2+1)*1.6,1.35+0.44*cos(n*2))
			var thickness:=0.86-n*0.105
			if G.texture_slot()>0: draw_line(prev+Vector2(0.35,0.2),end+Vector2(0.35,0.2),Color("ebbe8999"),thickness,true)
			draw_line(prev,end,Color("462d24e0"),thickness,true)
			if n==2 or (n==4 and G.texture_slot()==2):
				var tip:=end+Vector2(1.7 if j%2 else -1.7,0.55)
				draw_line(end,tip,Color("543828"),0.43,true)
				draw_line(tip,tip+Vector2(-0.25,1.25),Color("57382c"),0.24,true)
			prev=end
		var u:=fmod(anim_t*0.72+j*0.36,1.0)
		disc(from+Vector2(2,u*20),1.5,Color(0.53,0.45,0.37,1-u))
		if stage>=2: disc(from-Vector2(-u*8,u*34),2+4*u,Color(0.12,0.1,0.09,0.4*(1-u)))

func build_gems()->int:
	return int(stronghold.data.get("gems",0)) if stronghold!=null else wilds.dunes.gems

func boost_site(b:Dictionary)->bool:
	if not is_same(buildings.get(b.id),b) or b.has("supply") or site_eta(b)<=0: return false
	if build_gems()<3: return false
	if stronghold!=null: stronghold.data.gems-=3
	else: wilds.dunes.gems-=3
	if b.done:
		b.upg=maxf(0,b.upg-20)
		if b.upg<=0: finish_upgrade(b)
	else:
		b.prog=minf(1,b.prog+20.0/b.time)
		if b.prog>=0.9999999: finish_building(b)
	return true

func _worksite(b:Dictionary)->void:
	var box:=Rect2(b.x*T+2,b.y*T+3,b.sx*T-4,b.sy*T-6)
	var foot:=Vector2(box.get_center().x,box.end.y)
	var height:=minf(57,box.size.y+7)
	var p:=float(b.prog)
	draw_rect(box,Color("503224bc"))
	draw_rect(box.grow(-1),Color("926540"))
	for j in int(box.size.y/5):
		var a:=box.position+Vector2(2,3+j*5)
		draw_line(a,a+Vector2(box.size.x-4,0),Color("714a32"),1)
	_frame_site(foot,box.size.x,height,0.22+0.48*p,true)
	var post:=foot-Vector2(box.size.x*0.36,height)
	var beam:=post+Vector2(box.size.x*0.6,0)
	_timber(post,Vector2(post.x,foot.y),3)
	_timber(post+Vector2(0,12),post+Vector2(11,0),2)
	_timber(post-Vector2(3,0),beam,3)
	var pulley:=beam-Vector2(4,0)
	var reach:=0.42+0.21*sin(anim_t*2.6+b.id) if G.settings.motion>0 and crews.get(b.id,0)>0 else 0.41
	var hook:=pulley+Vector2(0,height*reach)
	draw_line(pulley,hook,Color("eed49a"),1)
	draw_circle(pulley,2.1,Color("352828"))
	draw_circle(pulley,1,Color("eac27a"))
	for side in [-1,1]:
		draw_line(hook,hook+Vector2(5*side,5),Color("efcf8e"),1)
	_timber(hook+Vector2(-7,5),hook+Vector2(7,5),3)
	for j in 3:
		var log_at:=foot+Vector2(-box.size.x*0.38,-3-j*3)
		_timber(log_at,log_at+Vector2(box.size.x*0.34,0),2.6)
		draw_circle(log_at,1.3,Color("ffcc83"))
	draw_rect(Rect2(foot.x-14,foot.y-1,28,5),Color("271b19"))
	draw_rect(Rect2(foot.x-13,foot.y,26*p,3),Color("ffc653"))
	if b.type not in ["wall","gate"] or is_same(selected.get("ref"),b):
		_seconds_text(foot+Vector2(-14,-height-7),site_eta(b))

func _draw_building(b: Dictionary) -> void:
	if not b.done:
		_worksite(b)
		return
	if b.done and b.type=="house": wilds.garden(self,b)
	if b.done and b.type=="sawmill" and G.settings.motion>1:
		smoke_at(Vector2((b.x+b.sx*0.5)*T,(b.y+b.sy)*T-56),Color("a4a19e"),0.4)
	if b.type == "campfire":
		_draw_campfire(b)
		return
	var info: Dictionary = G.BUILD[b.type]
	var brot: int = 0 if fixed_roof(b.type) else int(b.get("rot", 0))
	var tex_name: String = str(info.tex)
	var blv: int = mini(int(b.get("lvl", 1)), 3)
	if b.type=="gate":
		if not gate_alarm: tex_name="b_gate_open"

	if b.type == "wall":
		tex_name = "b_wall_m%d" % wall_mask(Vector2i(int(b.x), int(b.y)))
		if blv > 1:
			tex_name += "_%d" % blv
	elif blv > 1 and UPG_TEX.has(b.type):
		tex_name += "_%d" % blv
	var tex: Texture2D = G.tex(tex_name)
	var bflip: bool = brot >= 2 and b.type != "wall" and b.type != "campfire" and b.type != "farm"
	var bx := (int(b.x) + int(b.sx) * 0.5) * T
	var by := (int(b.y) + int(b.sy)) * T - 2
	var fw: int = tex.get_width()
	var fh: int = tex.get_height()
	if b.type == "campfire":
		fw = 32
	var done: bool = b.done
	var longitudinal: bool = b.sx < b.sy
	if longitudinal:
		fh += T
	if b.type in ["clinic","glasshouse"]: fh=ceili(_building_art(b,blv,tex,fw,fh)[2].y)
	if done:
		var fr := 0
		var cf_lit: bool = b.type != "campfire" or campfire_lit(b)
		if b.type == "campfire" and cf_lit:
			fr = int(anim_t * (4.0 + 2.0 * int(G.settings.motion)) + int(b.id)) % 3
		if b.type == "gate":
			_draw_gate(b, blv, Vector2(bx, by))
		elif b.type in ["wall","depot","clinic","glasshouse"]:
			var piece := _building_art(b, blv, tex, fw, fh)
			_blit(piece[0], piece[1], piece[2], Vector2(bx,by),b.type in ["depot","clinic","glasshouse"] and bflip)
		elif G.painted(b.type) and cf_lit:
			tiers.paint(self,b.type,blv,Vector2(bx,by),bflip,longitudinal)
			if b.type=="house" and G.settings.motion>1 and camera.zoom.x>=0.85:
				var dims:Vector2=tiers.size(b.type,blv,longitudinal)
				var spot:Vector2=tiers.CHIMNEY[blv-1]
				var chimney:=Vector2(bx+(spot.x-0.5)*dims.x*(-1 if bflip else 1),by-dims.y*(1-spot.y))
				for j in 4:
					var u:=fmod(anim_t*0.33+j*0.25+b.id*0.37,1.0)
					draw_circle(chimney+Vector2(sin(u*5+anim_t)*2+u*7,-u*23),1.5+u*4,Color(0.88,0.86,0.84,0.27*(1-u)))
			if night_f>0.05 and b.type=="house":
				draw_texture_rect(G.tex("glow"),Rect2(bx-19,by-37,38,38),false,Color(1,0.63,0.16,0.55*night_f))
		elif G.classic_rich() and G.Ultra.ART.has(b.type) and cf_lit:
			var index: int = blv-1 if b.type=="house" else G.Ultra.ART[b.type]
			var dims := Vector2(int(b.sx)*T,_art_height(b.type,blv,fh))
			var color := Color.WHITE if blv==1 or b.type=="house" else Color(1.0,1.0,0.93 if blv==2 else 0.83)
			G.ultra.sprite(self,index,Vector2(bx,by),dims,bflip,color)
			if b.type=="campfire":
				var radius := 9.0+sin(anim_t*9.0+b.id)*1.5
				draw_texture_rect(G.tex("glow"),Rect2(bx-radius,by-8-radius,radius*2,radius*2),false,Color(1,0.71,0.22,0.55))
			if b.type=="house" and camera.zoom.x>=0.85:
				if night_f > 0.05:
					for dx in [-19,19]:
						draw_texture_rect(G.tex("glow"),Rect2(bx+dx-16,by-31,32,32),false,Color(1,0.53,0.12,0.46*night_f))
				if G.settings.motion>1 and blv!=2:
					smoke_at(Vector2(bx+(14 if blv==3 else 10)*(-1 if bflip else 1),by-dims.y),Color("e1dbd6"),0.75)
		elif longitudinal:
			_long_building(tex_name,b.type,blv,tex,Vector2(bx,by),bflip,1.0,Color.WHITE)
		elif G.classic_rich() and camera.zoom.x >= 0.85 and b.type in SettlementArt.TYPES:
			var rich := facades.texture(tex_name, b.type, blv, tex)
			draw_set_transform(Vector2(bx,by), 0, Vector2(-1 if bflip else 1,1))
			draw_texture_rect(rich,Rect2(-fw*0.5,-fh,fw,fh),false)
			if b.type == "house" or b.type == "workshop":
				var chimney := Vector2(14 if b.type == "house" else 30, 12 if b.type == "house" else 6)
				if G.settings.motion >= 2:
					smoke_at(chimney+Vector2(0,-fh),Color("d4d4db"),0.8)
			if night_f > 0.05 and b.type == "house":
				for dx in [-20,17]:
					draw_texture_rect(G.tex("glow"),Rect2(dx-16,-34,32,32),false,Color(1,0.53,0.12,0.55*night_f))
			draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
		else:
			_spr(tex, Rect2(fr * fw, 0, fw, fh), Vector2(bx, by), bflip, Color.WHITE if cf_lit else Color(0.42, 0.4, 0.45))
		if b.type == "campfire" and not cf_lit:
			for k in 3:
				var ph := fmod(anim_t * 0.25 + float(k) * 0.33 + float(int(b.id)) * 0.2, 1.0)
				draw_circle(Vector2(bx + sin(ph * 6.0 + float(k)) * 4.0, by - 10.0 - ph * 26.0), 2.0 + ph * 3.0, Color(0.55, 0.55, 0.6, 0.35 * (1.0 - ph)))
		if b.type == "campfire" and cf_lit:
			var fbase := Vector2(bx, by - 12)
			draw_circle(fbase, 26.0 + sin(anim_t * 7.0 + int(b.id)) * 2.0, Color(1.0, 0.6, 0.2, 0.07 + 0.2 * night_f * 0.3))
			for k in int(G.settings.motion) * 2:
				var ph := fmod(anim_t * 0.8 + float(k) * 0.2 + float(int(b.id)) * 0.37, 1.0)
				var sp := fbase + Vector2(sin(ph * 9.0 + float(k) * 2.0) * 7.0, -8.0 - ph * 30.0)
				draw_circle(sp, 1.3 - ph * 0.6, Color(1.0, 0.75 - ph * 0.3, 0.2, 1.0 - ph))
	if done and b.type in ["depot","glasshouse","clinic"] and blv>1:
		# Укреплённая обвязка, медные крепления и конёк третьего уровня.
		var span:=float(b.sx*T)*0.37
		var metal:=Color("ab7645") if blv==2 else Color("c8cbd0")
		for side in [-1,1]:
			var foot:=Vector2(bx+span*side,by-5)
			draw_rect(Rect2(foot-Vector2(2,13),Vector2(4,14)),Color("493124"))
			for j in 2+G.texture_slot():
				draw_rect(Rect2(foot-Vector2(2,3*j+2),Vector2(4,2)),metal)
		if blv==3:
			draw_line(Vector2(bx-span,by-5),Vector2(bx+span,by-5),metal.darkened(0.35),2)
	if done and night_f>0.04 and b.type!="campfire":
		var power:=0.14 if b.type in ["wall","farm","pen"] else (0.62 if b.type in ["tower","clinic","townhall"] else 0.38)
		var lamp:=Vector2(bx,by-minf(26,fh*0.32))
		draw_texture_rect(G.tex("glow"),Rect2(lamp-Vector2(19,19),Vector2(38,38)),false,Color(1,0.65,0.23,power*night_f))
	if done and float(b.upg) > 0.0:
		var sch:=maxf(fh*0.8,32)
		var span:=minf(fw,b.sx*T)*0.4
		for side in [-1,1]:
			var anchor:=Vector2(bx+span*side,by)
			_timber(anchor,anchor-Vector2(0,sch),1.85)
		_timber(Vector2(bx-span-2,by-sch*0.54),Vector2(bx+span+2,by-sch*0.54),2.4)
		if time_s - float(b.upg_stamp) < 0.45 and b.upg_stamp > 0.0:
			var swing := sin(anim_t * 8.0)
			var pivot := Vector2(bx, by - sch * 0.6)
			Items.draw(self,"hammer",pivot,0.8+swing*0.65,WorkAnim.tool_size("hammer"))
		_seconds_text(Vector2(bx - 14, by - 13), site_eta(b))
		var up := 1.0 - float(b.upg) / maxf(0.1, float(b.upg_t))
		draw_rect(Rect2(bx - 16, by - 8, 32, 4), Color(0, 0, 0, 0.75))
		draw_rect(Rect2(bx - 16, by - 8, 32.0 * up, 4), Color(0.4, 0.8, 1.0))
	if selected.get("kind", "") == "building" and selected.ref == b and b.type == "tower":
		_draw_range(tower_center(b), tower_range_px(int(b.lvl)), Color(1.0, 0.4, 0.25))
	if selected.get("kind", "") == "building" and selected.ref == b:
		draw_rect(Rect2(int(b.x) * T, int(b.y) * T, int(b.sx) * T, int(b.sy) * T), Color(1, 0.9, 0.3), false, 2.0)


	if stronghold!=null and b.done: stronghold.draw_post(b,Vector2(bx,by))

func _draw_overlay() -> void:
	if stronghold!=null: stronghold.draw_rain()
	for rock in stones:
		_pebble(Flight.point(rock.a,rock.b,rock.elapsed,rock.duration))
	for s in shots:
		Flight.draw(self,s.a,s.b,s.elapsed,s.duration)
	for f in fxs:
		if f.has("impact") and f.t>1.24 and camera.zoom.x>=0.85:
			var u:float=(1.6-f.t)/0.36
			for j in 3:
				var at:Vector2=f.impact+Vector2((j-1)*8*u,-9-(4+j)*u+14*u*u)
				draw_circle(at,1.35-u*0.5,Color(0.58,0.035,0.09,1-u*u))
		var c: Color = f.c
		c.a = clampf(float(f.t) * 1.5, 0.0, 1.0)
		draw_string_outline(font, f.p, f.txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color(0, 0, 0, c.a))
		draw_string(font, f.p, f.txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, c)
	if not ghost.is_empty():
		var t: String = ghost.type
		var info: Dictionary = G.BUILD[t]
		var c: Vector2i = ghost.cell
		var grot: int = int(ghost.get("rot", 0))
		var gs := rot_size(t, grot)
		var sx: int = gs.x
		var sy: int = gs.y
		var ok:bool=ghost.get("ok",false)
		var col := Color(0.3, 1, 0.4, 0.35) if ok else Color(1, 0.3, 0.25, 0.4)
		for dy in sy:
			for dx in sx:
				draw_rect(Rect2((c.x + dx) * T, (c.y + dy) * T, T, T), col)
		if t == "tower":
			_draw_range(Vector2((c.x + 0.5) * T, (c.y - 1) * T), tower_range_px(1), Color(1.0, 0.4, 0.25))
		var level := 1
		var preview := ("b_wall_m%d" % wall_mask(c)) if t == "wall" else str(info.tex)
		if ghost.has("move"):
			var original = get_building(int(ghost.move))
			if original!=null and t=="gate": level=int(original.lvl)
			if original != null and original.lvl > 1 and UPG_TEX.has(t):
				level = int(original.lvl)
				preview += "_%d" % level
		var tex: Texture2D = G.tex(preview)
		var fw: int = 32 if t == "campfire" else tex.get_width()
		var bc := Vector2((c.x + sx * 0.5) * T, (c.y + sy) * T - 2)
		if t=="gate":
			_draw_gate({"x":c.x,"y":c.y,"id":-1},level,bc)
		elif t == "pen":
			PenArt.draw(self, Rect2(c.x*T, c.y*T, sx*T, sy*T), season()==3, false, Color(1, 1, 1, 0.6))
		elif t == "farm":
			_farm_tex(c.x * T, c.y * T, sx, sy, grot, Color(1, 1, 1, 0.6))
		elif t in ["depot","clinic","glasshouse"]:
			var yard:=_building_art({"type":t,"sx":sx,"sy":sy},level,tex,fw,tex.get_height())
			_blit(yard[0],yard[1],yard[2],bc,grot>=2,Color(1,1,1,0.72))
		elif G.painted(t):
			tiers.paint(self,t,level,bc,grot>=2,sy>sx,1.0,0.72)
		elif G.classic_rich() and G.Ultra.ART.has(t):
			var idx: int = level-1 if t=="house" else G.Ultra.ART[t]
			var height:=_art_height(t,level,tex.get_height() + (T if sy>sx else 0))
			G.ultra.sprite(self,idx,bc,Vector2(sx*T,height),grot>=2,Color(1,1,1,0.65))
		elif sx < sy:
			_long_building(preview,t,level,tex,bc,grot>=2,1.0,Color(1,1,1,0.65))
		else:
			_spr(tex, Rect2(0, 0, fw, tex.get_height()), bc, grot >= 2 and t != "wall" and t != "campfire", Color(1, 1, 1, 0.65))
		# Рамка поверх крыши и стрелка стороны подхода.
		var edge := Color("81f59b") if ok else Color("ff6858")
		for dy in sy:
			for dx in sx:
				var cell := c + Vector2i(dx, dy)
				var r := Rect2(Vector2(cell) * T, Vector2.ONE * T)
				draw_rect(r, Color(edge, 0.45), false, 1.0)
		draw_rect(Rect2(Vector2(c) * T, Vector2(sx, sy) * T), edge, false, 2.0)
		if t not in ["wall","gate"]:
			var direction: Vector2 = [Vector2.DOWN,Vector2.LEFT,Vector2.UP,Vector2.RIGHT][grot]
			var mid := (Vector2(c)+Vector2(gs)*0.5+direction*Vector2(gs)*0.5)*T
			var side := direction.orthogonal()*7
			draw_colored_polygon(PackedVector2Array([mid-side,mid+side,mid+direction*9]),edge)


# =================================================================== выбор объектов
func horse_info()->String:
	var activity:="Гуляет" if horse_moving else "Пасётся"
	if horse_rest>0: activity="Лежит · отдых %d с"%ceili(horse_rest)
	return "%s\nСкорость · 29 пикс./с    В седле · +38%%\nДо привала · %d клеток\nЕда, вода и тепло не расходуются.\n%s"%[activity,ceili(maxf(0,225-horse_walk)/T),"Доступен копейщику" if cavalry_unlocked() else "Нужна казарма 3-го уровня"]


func sleeping_horse(p:Vector2,side:float)->void:
	var breath:=sin(anim_t*2.8)*0.55
	draw_set_transform(p,0,Vector2(side,1))
	for i in [-1,1]:
		draw_line(Vector2(8*i,-4),Vector2(8*i-5,-1),Color("b9b5b5"),3.2)
		draw_line(Vector2(8*i-5,-1),Vector2(8*i+1,-1),Color("e9e3d9"),2.5)
	var lying:Rect2=Skins.src("horse1",0)
	lying.size.y=21*Skins.scale()
	draw_texture_rect_region(Skins.atlas("fauna"),Rect2(-18,-20+breath,36,19),lying)
	draw_set_transform(Vector2.ZERO)


const OLD_SITES:={5:"tower",7:"workshop",15:"well"}
const OLD_OBJECTS:={"ruin":"house","ruinwall":"wall"}

func old_pick(wp:Vector2)->Dictionary:
	var closest:=INF
	var found:={}
	for cell in wilds.decor:
		var art_id:int=wilds.decor[cell]
		if not OLD_SITES.has(art_id): continue
		var idx:int=cell.y*map_w+cell.x
		if not revealed[idx] or bgrid[idx]!=0 or (objs[idx]!=null and art_id>=12): continue
		var span:=31.0 if art_id==15 else 68.0
		var offset:=wp-center_of(cell)-Vector2(0,12-span*0.5)
		if absf(offset.x)>span*0.48 or absf(offset.y)>span*0.52 or offset.length()>=closest: continue
		closest=offset.length()
		found={"kind":"old_site","ref":{"cell":cell,"type":OLD_SITES[art_id],"art":art_id}}
	return found

func renew_site(item:Dictionary)->String:
	var scene:=item.has("art")
	var cell:Vector2i=item.cell if scene else Vector2i(item.x,item.y)
	if not in_map(cell) or not revealed[cell.y*map_w+cell.x]: return "Место не разведано"
	var kind:String
	if scene:
		if wilds.decor.get(cell)!=item.art or not OLD_SITES.has(item.art): return "Постройка больше недоступна"
		kind=OLD_SITES[item.art]
	else:
		if not is_same(obj_at(cell),item) or not OLD_OBJECTS.has(item.t) or item.amt>0: return "Сначала обыщите развалины"
		kind=OLD_OBJECTS[item.t]
	var cost:=G.build_cost(kind)
	if not can_afford(kind,cost): return "Не хватает материалов"
	var dims:=rot_size(kind,0)
	var base:=Vector2i(-1,-1)
	for y in dims.y:
		for x in dims.x:
			var corner:=cell-Vector2i(x,y)
			var clear:=true
			for dx in dims.x:
				for dy in dims.y:
					var here:=corner+Vector2i(dx,dy)
					var i:=here.y*map_w+here.x
					if not in_map(here) or not revealed[i] or tiles[i]<=G.T_SHALLOW or bgrid[i]!=0:
						clear=false
					elif (scene or here!=cell) and (objs[i]!=null or solid[i]!=0): clear=false
					elif here!=cell and wilds.decor.has(here): clear=false
			if clear:
				base=corner
				break
		if base.x>=0: break
	if base.x<0: return "Освободите и разведайте площадку %d × %d"%[dims.x,dims.y]
	var edges:=access_cells({"x":base.x,"y":base.y,"sx":dims.x,"sy":dims.y})
	if path_any(center_of(spawn_cell),edges)==null: return "Нет пути к постройке"
	if scene:
		wilds.decor.erase(cell)
		var pin:int=wilds.sites.find(cell)
		if pin in [1,3]: wilds.renewed.append(pin)
	else: remove_obj(cell)
	for key in cost: take_stock(key,cost[key])
	var site=place_building(kind,base,true)
	site.supply=cost.duplicate()
	site.issued=false
	site.carrier=0
	selected={"kind":"building","ref":site}
	return ""

func pick(wp: Vector2) -> Dictionary:
	if horse_pos!=Vector2.ZERO and wp.distance_to(horse_pos-Vector2(0,10))<21:
		return {"kind":"horse"}
	var debris = remains_at(cell_of(wp))
	if debris != null:
		return {"kind":"remains","ref":debris}
	var best = null
	var bd := 20.0
	for v in villagers:
		if v.inside:
			continue
		var d: float = v.pos.distance_to(wp + Vector2(0, 8))
		if d < bd:
			bd = d
			best = v
	if best != null:
		return {"kind": "villager", "ref": best}
	bd = 22.0
	for a:Animal in animals:
		if not a.alive:
			continue
		var c := cell_of(a.pos)
		if revealed[c.y * map_w + c.x] == 0:
			continue
		var d2: float = a.pos.distance_to(wp + Vector2(0, 8))
		if d2 < bd:
			bd = d2
			best = a
	if best != null:
		return {"kind": "animal", "ref": best}
	var old:=old_pick(wp)
	if not old.is_empty() and bgrid[cell_of(wp).y*map_w+cell_of(wp).x]==0: return old
	for k in 3:
		var c2 := cell_of(wp + Vector2(0, T * k))
		var id := bgrid[c2.y * map_w + c2.x]
		if id > 0 and buildings.has(id):
			var hit: Dictionary = buildings[id]
			if k > 0:
				# Выше основания выбирается только выступающая часть крыши.
				if hit.type in ["farm","pen","campfire"]:
					continue
				var key: String = G.BUILD[hit.type].tex
				if hit.type == "wall":
					key = "b_wall_m%d" % wall_mask(c2)
				if hit.type in UPG_TEX and int(hit.lvl) > 1:
					key += "_%d" % mini(3,int(hit.lvl))
				var height := G.tex(key).get_height() + (T if hit.sy > hit.sx else 0)
				height=_art_height(hit.type,mini(3,int(hit.lvl)),height)
				if G.painted(hit.type):
					height=tiers.size(hit.type,int(hit.lvl),hit.sy>hit.sx).y
				if wp.y < (hit.y + hit.sy)*T - height - 2:
					continue
			return {"kind": "building", "ref": hit}
	for k in 2:
		var c3 := cell_of(wp + Vector2(0, T * k))
		var o = objs[c3.y * map_w + c3.x]
		if o != null and revealed[c3.y * map_w + c3.x] == 1 and o.t != "ruinwall":
			if o.t=="ruin" and o.amt==0: return {"kind":"remains","ref":o}
			return {"kind": "obj", "ref": o}
	return {}


func make_minimap() -> Image:
	var img := Image.create(map_w, map_h, false, Image.FORMAT_RGBA8)
	for y in map_h:
		for x in map_w:
			var i := y * map_w + x
			if revealed[i] == 0:
				img.set_pixel(x, y, Color(0, 0, 0))
			else:
				var c: Color = G.TILE_COL[int(tiles[i])]
				var o = objs[i]
				if o != null and (o.t == "tree" or o.t == "dead"):
					c = c.darkened(0.3)
				elif o != null and (o.t == "ruin" or o.t == "cave"):
					c = Color(0.8, 0.6, 0.9)
				img.set_pixel(x, y, c)
	for b in buildings.values():
		for fc in footprint_cells(b):
			img.set_pixel(fc.x, fc.y, Color(0.95, 0.8, 0.5))
	for v in villagers:
		var c4 := cell_of(v.pos)
		img.set_pixel(c4.x, c4.y, Color(1, 1, 0.2))
	for i in wood_plan:
		if revealed[i]!=0: img.set_pixel(objs[i].x,objs[i].y,Color("65ffd1"))
	return img


# =================================================================== сохранение
func to_dict() -> Dictionary:
	var ol: Array = []
	for o in objs:
		if o != null:
			ol.append([o.x, o.y, o.t, o.v, o.amt, o.rg])
	var bl: Array = []
	for b in buildings.values():
		bl.append(b)
	var vl: Array = []
	for v in villagers:
		vl.append(v.to_dict())
	var al: Array = []
	for a:Animal in animals:
		if a.alive: al.append(a.to_dict())
	return {"map_w":map_w,"map_h":map_h,"wilds":wilds.save(),"story":story.duplicate(true),"dialogues":_saved_dialogues(),"dialogue_id":dialogue_id,
		"ore_version":1,"mined_cells":mined_cells.keys(),"request_res":request_res,"request_left":request_left,"difficulty":difficulty,"bear_year":bear_year,"province":province.data.duplicate(true),"endless":stronghold!=null,"fort":stronghold.data.duplicate(true) if stronghold!=null else {}, "ver": 2, "seed": seed_val, "time": time_s, "weather": weather, "weather_t": weather_t, "stock": stock,
		"tiles": Marshalls.raw_to_base64(tiles), "tvar": Marshalls.raw_to_base64(tvar), "rev": Marshalls.raw_to_base64(revealed),
		"objs": ol, "b": bl, "v": vl, "a": al, "next_bid": next_bid, "next_vid": next_vid, "craft": craft_queue,
		"stumps": stumps.map(func(st): return [st.x, st.y, st.v, st.t]), "event_t": event_t, "spawn": [spawn_cell.x, spawn_cell.y], "dead": dead_count,
		"horse": [horse_pos.x, horse_pos.y],"horse_rest":horse_rest,"horse_walk":horse_walk, "raid_wave": raid_wave, "raid_t": raid_t, "raid_cd": raid_cd, "raid_real_time": true, "snow_cover": snow_cover, "apples": true, "auto_build": auto_build, "restore_order": restore_order, "leaf_litter": leaf_litter,"melt":thaw.duplicate(), "wild_attack_cd": wild_attack_cd}


func load_dict(d: Dictionary) -> bool:
	set_dimensions(int(d.get("map_w",120))==225)
	if int(d.get("map_w",120))!=map_w or int(d.get("map_h",120))!=map_h: return false
	story={}
	if not d.get("endless",false) and d.get("story") is Dictionary and int(d.story.get("chapter",0)) in range(1,11):
		story=story_defaults()
		for key in story:
			if d.story.has(key): story[key]=d.story[key]
		story.chapter=int(story.chapter)
		story.ending=clampi(int(story.ending),0,2) if story.done else 0
		if story.done:
			story.gate_key=true
			story.crossed=true
		elif story.chapter<10:
			story.gate_key=false
			story.crossed=false
		elif not story.gate_key:
			story.crossed=false
		story.trail=clampi(int(story.trail),0,4) if story.crossed else 0
		story.branch=clampi(int(story.branch),0,2) if story.crossed else 0
		if story.done: story.trail=4
		elif story.trail in [1,2]: story.branch=story.trail
		elif story.branch==0: story.trail=0
		story.found=clampi(int(story.found),0,6)
		story.lit=clampi(int(story.lit),0,5)
		if not d.story.has("found") and story.choice!="":
			story.chapter=3
			story.note=true
			story.outcome="Решение и награда из прежнего мира сохранены."
		story.x=clampi(int(story.x),0,map_w-1)
		story.y=clampi(int(story.y),0,map_h-1)
	hint_log.clear()
	_restore_dialogues(d)
	request_goods("",0)
	drop_links()
	crews.clear()
	difficulty=clampi(int(d.get("difficulty",1)),0,2)
	won=false
	seed_val = int(d.seed)
	rng.seed = seed_val + int(d.time)
	_alloc()
	spawn_cell = Vector2i(int(d.spawn[0]), int(d.spawn[1]))
	tiles = Marshalls.base64_to_raw(str(d.tiles))
	tvar = Marshalls.base64_to_raw(str(d.tvar))
	revealed = Marshalls.base64_to_raw(str(d.rev))
	if tiles.size() != map_w * map_h or tvar.size() != map_w * map_h or revealed.size() != map_w * map_h:
		return false
	time_s = float(d.time)
	bear_year=int(d.get("bear_year",-1))
	weather = str(d.weather)
	weather_t = float(d.weather_t)
	snow_cover = clampf(float(d.get("snow_cover", 0.0)), 0.0, 1.0)
	wild_attack_cd = maxf(0.0, float(d.get("wild_attack_cd", 0.0)))
	memorials.clear()
	auto_build = bool(d.get("auto_build", false))
	restore_order = bool(d.get("restore_order", false))
	stock = {}
	for k in d.stock:
		stock[str(k)] = int(d.stock[k])
	next_bid = int(d.next_bid)
	next_vid = int(d.next_vid)
	event_t = float(d.event_t)
	dead_count = int(d.dead)
	# Old maps stored only the remaining amount. Upgrade surviving seams once.
	var old_ore:=int(d.get("ore_version",0))<1
	for cell in d.get("mined_cells",[]):
		mined_cells[int(cell)]=true
	for e in d.objs:
		var t := str(e[2])
		if G.OBJ.has(t):
			var i := int(e[1]) * map_w + int(e[0])
			var remaining:=int(e[4])
			if t in MINERALS:
				if remaining<=0 or mined_cells.has(i):
					mined_cells[i]=true
					continue
				var capacity:=int(G.OBJ[t].amt)
				remaining=capacity if old_ore and t!="crystal" else mini(capacity,remaining)
			if t=="bush" or t=="mush": regrowth_cells[i]=true
			objs[i] = {"t": t, "x": int(e[0]), "y": int(e[1]), "amt": mini(1,remaining) if t=="bush" else remaining, "v": int(e[3]), "rg": float(e[5])}
			if bool(G.OBJ[t].solid):
				solid[i] = 1
	buildings = {}
	barracks_ids.clear()
	for bd in d.b:
		if bd.type=="market":
			stock.wood=get_stock("wood")+24
			stock.stone=get_stock("stone")+8
			continue
		var b := {"hay":bool(bd.get("hay",false)),"half":bool(bd.get("half",false)),"full_hall":bool(bd.get("full_hall",false)),"price_scale":int(bd.get("price_scale",1)),"service":float(bd.get("service",12.0 if bd.type=="clinic" else 45.0)),"restoring":bool(bd.get("restoring",false)),"wounds":float(bd.get("wounds",0)),"fix":bool(bd.get("fix",false)),"id": int(bd.id), "type": str(bd.type), "x": int(bd.x), "y": int(bd.y), "sx": int(bd.sx), "sy": int(bd.sy),
			"prog": float(bd.prog), "done": bool(bd.done), "time": float(bd.time), "stage": int(bd.stage), "grow": float(bd.grow),
			"tender": 0, "users": 0, "cd": 0.0, "rot": int(bd.get("rot", 0)), "lvl": int(bd.get("lvl", 1)), "up": float(bd.get("up", 0.0)), "upg": float(bd.get("upg", 0.0)), "upg_t": float(bd.get("upg_t", 1.0)), "upg_stamp": 0.0, "pri": false, "fuel": float(bd.get("fuel", 100.0))}
		# Старые сохранения уже оплатили перестройку.
		if b.type == "townhall" and float(b.up) > 0.0:
			b.upg = b.up
			b.upg_t = float(G.HALL_UP[int(b.lvl) + 1].time)
			b.up = 0.0
		if b.type=="barracks" and b.done: b.troop_level=b.lvl
		if bd.has("delivered"): b["delivered"]=bd.delivered
		if not b.done and bd.has("supply"):
			b["supply"]=bd.supply
			# Restore the trip only after loading residents and walkable cells.
			b["carrier"]=0
			b["issued"]=false
		buildings[b.id] = b
		if b.type == "barracks":
			barracks_ids.append(int(b.id))
		for fc in footprint_cells(b):
			bgrid[fc.y * map_w + fc.x] = b.id
			if bool(G.BUILD[b.type].solid):
				solid[fc.y * map_w + fc.x] = 1
	stumps = []
	for se in d.get("stumps", []):
		stumps.append({"x": int(se[0]), "y": int(se[1]), "v": int(se[2]), "t": float(se[3])})
	craft_queue = []
	for q in d.craft:
		craft_queue.append({"id": str(q.id), "left": float(q.left), "name": str(q.name)})
	_finish_setup()
	# старые сохранения: осенью и зимой листва уже должна лежать
	var autumn_part := clampf(fmod(time_s / G.DAY_LEN, 3.0) / 2.5, 0.0, 1.0)
	leaf_litter = clampf(float(d.get("leaf_litter", autumn_part if season() == 2 else (1.0 if season() == 3 else 0.0))), 0.0, 1.0)
	for i in d.get("melt",{}): thaw[int(i)]=clampf(float(d.melt[i]),0,1)
	drop_links()
	villagers = []
	for vd in d.v:
		villagers.append(Villager.from_dict(vd, self))
	# вернуть смены в забое; если шахты нет — житель выходит наружу
	for v in villagers:
		if not v.inside or v.state=="sleep": continue
		var shaft = get_building(v.claim_b)
		if shaft!=null and shaft.done: shaft.users=int(shaft.users)+1
		else: v.interrupt()
	animals = []
	for ad in d.a:
		animals.append(Animal.from_dict(ad, self))
	stronghold=null
	if d.get("endless",false):
		stronghold=preload("res://scripts/stronghold.gd").new(self)
		stronghold.restore(d.get("fort",{}))
	raid_on = raiders_alive() > 0
	sync_gates()
	# состояние волн: у старых сохранений этих ключей нет, тогда остаются значения по умолчанию
	raid_wave = int(d.get("raid_wave", 0))
	raid_t = float(d.get("raid_t", 0.0))
	raid_cd = float(d.get("raid_cd", FIRST_RAID_DELAY))
	if not bool(d.get("raid_real_time", false)) and not raid_on:
		raid_cd = maxf(raid_cd, FIRST_RAID_DELAY if raid_wave == 0 else RAID_DELAY_MIN)
	for b in buildings.values():
		if b.done:
			_make_light(b)
	assign_homes()
	var mount_point: Array = d.get("horse", [0,0])
	horse_goal = Vector2.ZERO
	horse_wait = 0.0
	horse_pos = Vector2(mount_point[0],mount_point[1])
	horse_rest=float(d.get("horse_rest",0))
	horse_walk=float(d.get("horse_walk",0))
	_pasture()
	province.setup(self,d.get("province",{}))
	# миры из прежних версий получают яблони один раз, на свободных клетках
	if not bool(d.get("apples",false)): _plant_apples()
	if season() == 3:
		_update_snow(0)
		_winter_visitor()
	# Rebuild routes from saved positions. If a builder or route is gone,
	# the original reservation remains free for another builder.
	for saved in d.b:
		if not saved.get("issued",false) or not saved.has("supply"): continue
		var site=get_building(int(saved.id))
		if site==null or not site.has("supply"): continue
		for worker in villagers:
			if worker.id==int(saved.get("carrier",0)):
				worker.resume_cargo(site)
				break
	wilds.setup(self,d.wilds if d.get("wilds") is Dictionary else {})
	request_goods(str(d.get("request_res","")),int(d.get("request_left",0)))
	return true

func _combat_sprite(unit,human:bool)->void:
	var offset:=2.7*sin(unit.flinch*PI/0.17) if unit.flinch>0 else 0.0
	var original:Vector2=unit.pos
	if not human and unit.lod_span>0 and unit.lod_start.distance_squared_to(original)<1024:
		unit.pos=unit.lod_start.lerp(original,clampf((unit.lod_dt+sim_acc*speed)/unit.lod_span,0,1))
	elif blend<1 and unit.render_prev.distance_squared_to(original)<1024:
		unit.pos=unit.render_prev.lerp(original,blend)
	unit.pos.x+=offset*unit.recoil
	if human: _draw_villager(unit)
	else:
		_draw_animal(unit)
		if not story.is_empty() and (unit.raider or unit.enemy!=""): _mutation(unit)
	var displayed:Vector2=unit.pos
	unit.pos=original
	var p:=displayed+Vector2(0,-11)
	if offset>0.01:
		var flash:=Color(1,0.84,0.55,offset*0.31)
		draw_circle(p,7,Color(flash,flash.a*0.33))
		for i in 4:
			var ray:=Vector2.RIGHT.rotated(i*PI/2+0.6)
			draw_line(p+ray*4,p+ray*(5+offset*2),flash,1.6)
	if human and unit.swing>0 and not unit.mounted and not unit.spartan:
		var phase:float=1.0-unit.swing/0.28
		var dir:Vector2=unit.aim
		var hand:=displayed+preload("res://scripts/resident_rig.gd").attack_grip(unit)
		if unit.prof=="hunter":
			var hilt:=hand+dir*3.0
			var side:=dir.orthogonal()
			draw_line(hilt-dir*4,hilt,Color("764423"),2)
			draw_line(hilt-side*2.8,hilt+side*2.8,Color("f4b750"),1.6)
			draw_colored_polygon(PackedVector2Array([hilt-side*1.4,hilt+dir*8,hilt+side*1.4]),Color("e0f4ff"))
		elif unit.prof=="archer":
			Items.draw(self,"bow",hand,dir.angle(),15.0)
			if phase<0.45: Items.draw(self,"arrow",hand+dir*(7.0-phase*5.0),dir.angle()+PI/2,14.0)
		elif unit.prof=="spearman" or unit.tools.has("spear"):
			Items.draw(self,"spear",hand,dir.angle()+PI/2,28.0)
		else:
			var blade:=dir.rotated((phase-0.5)*2.5)
			draw_line(hand,hand+blade*14,Color("c8dfe8"),2)
			draw_line(hand+blade*3-blade.orthogonal()*3,hand+blade*3+blade.orthogonal()*3,Color("deaa54"),2)


func _draw_speech(area:Rect2)->void:
	var taken:Array[Rect2]=[]
	for v in speech_queue:
		var lines := _wrap_speech(v.say, 206.0, 12)
		var line_h := 15.0
		var box_w := 0.0
		for line in lines:
			box_w = maxf(box_w, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x)
		var box_size := Vector2(box_w + 14.0, float(lines.size()) * line_h + 10.0)
		var box_pos := Vector2(v.pos.x - box_size.x * 0.5, v.pos.y - (64.0 if v.mounted else 48.0) - box_size.y)
		if box_size.x>area.size.x or box_size.y>area.size.y: continue
		var fade := smoothstep(0.0, 0.22, v.say_duration - v.say_t) * smoothstep(0.0, 0.28, v.say_t)
		box_pos.y+=(1.0-fade)*7.0
		box_pos=box_pos.clamp(area.position,area.end-box_size)
		var available:=false
		var origin_y:=box_pos.y
		for step in range(2*taken.size()+1):
			var offset:=float((step+1)/2)*(box_size.y+8.0)*(-1 if step%2 else 1)
			box_pos.y=clampf(origin_y+offset,area.position.y,area.end.y-box_size.y)
			var candidate:=Rect2(box_pos,box_size)
			available=true
			for other in taken:
				if other.intersects(candidate):
					available=false
					break
			if available:
				taken.append(candidate.grow(6))
				break
		if not available: continue
		var bg := bubble_style.bg_color
		var border := bubble_style.border_color
		bubble_style.bg_color = Color(bg, bg.a * fade)
		bubble_style.border_color = Color(border, border.a * fade)
		draw_style_box(bubble_style, Rect2(box_pos, box_size))
		var tail_x := clampf(v.pos.x,box_pos.x+6,box_pos.x+box_size.x-6)
		draw_colored_polygon(PackedVector2Array([
			Vector2(tail_x - 5.0, box_pos.y + box_size.y - 1.0),
			Vector2(tail_x + 5.0, box_pos.y + box_size.y - 1.0),
			Vector2(tail_x,box_pos.y+box_size.y+6)
		]), bubble_style.bg_color)
		bubble_style.bg_color = bg
		bubble_style.border_color = border
		for i in lines.size():
			var line := lines[i]
			var line_size := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
			var text_pos := Vector2(box_pos.x+box_size.x*0.5 - line_size.x * 0.5, box_pos.y + 13.0 + float(i) * line_h)
			draw_string_outline(font, text_pos, line, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 2, Color(0.015, 0.02, 0.025, 0.95 * fade))
			draw_string(font, text_pos, line, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.96, 0.84, fade))

func smoke_at(p:Vector2, tint:Color, strength:float)->void:
	if smoke_budget<=0 or strength<=0 or camera==null: return
	if G.settings.motion==0 or far_view(): return
	var count:=mini(smoke_budget,2+G.texture_slot())
	smoke_budget-=count
	for i in count:
		var t:=fposmod(anim_t*0.42+p.x*0.03+float(i)/count,1.0)
		draw_circle(p+Vector2(t*6+sin(t*6+p.y)*2,-t*25),2+4*t,Color(tint,strength*(1-t)*0.38))

func supply_summary()->String:
	var rows:=PackedStringArray()
	for b in buildings.values():
		if not b.has("supply") or b.done: continue
		var state:="В пути" if b.get("issued",false) else "Резерв"
		rows.append("%s · %s №%d · %s"%[state,G.BUILD[b.type].name,b.id,materials(b.supply)])
	return "Доступно · "+materials(stock)+"\n"+("Очередь пуста" if rows.is_empty() else "\n".join(rows))

func materials(cost:Dictionary)->String:
	var parts:=PackedStringArray()
	for key in cost:
		if int(cost[key])>0: parts.append("%d %s"%[cost[key],G.RES_NAME.get(key,key)])
	return ", ".join(parts)

# Кампания хранит только значения, без ссылок на объекты сцены.
func story_defaults()->Dictionary:
	return {"ending":0,"chapter":1,"trail":0,"branch":0,"cache_taken":false,"gate_key":false,"crossed":false,"found":0,"lit":0,"battle":false,"victory":false,"flight":-1.0,"done":false,"house":false,"bread":false,"note":false,"reader":"","choice":"","x":0,"y":0,"opening":true,"outcome":""}

func begin_story()->void:
	if stronghold!=null or not story.is_empty(): return
	story=story_defaults()
	var origin:=center_of(spawn_cell)
	for radius in [7,6,5,8,4,9,3]:
		for i in 32:
			var c:=spawn_cell+Vector2i((Vector2.from_angle(i*TAU/32)*radius).round())
			if not _cell_free(c.x,c.y) or not revealed[c.y*map_w+c.x]: continue
			if path_any(origin,target_cells(c))==null: continue
			_put(c.x,c.y,"ruin",0)
			_set_blocked(c,true)
			poi.append(obj_at(c))
			story.x=c.x
			story.y=c.y
			return
	# На тесном острове письмо прибивает к костру.
	story.note=true
	story.reader="У костра"

func story_dawn()->bool:
	return time_s>=G.DAY_LEN*1.25

func story_ready()->bool:
	return not story.is_empty() and story.chapter==2 and story.house and story.bread and story.note and story_dawn() and story.choice==""

func story_decide(option:String)->bool:
	if not story_ready() or option not in ["signal","silence"]: return false
	if option=="signal":
		var shore:=land_cells_near(center_of(spawn_cell),8,12)
		if shore.is_empty(): return false
		var guest:=add_villager(shore[0],"explorer")
		guest.job_locked=true
		guest.vname="Рейнар"
		guest.bubble("Я поведу экспедицию!",4.0)
		story.outcome="Рейнар присоединился к разведчикам."
	else:
		var timber:=add_stock("wood",18)
		var meds:=add_stock("medicine",2)
		if timber<18 or meds<2:
			take_stock("wood",timber)
			take_stock("medicine",meds)
			return false
		story.outcome="Рейнар передал запасы отряда. Дерево +18, лекарства +2."
	story.choice=option
	msg(str(story.outcome))
	story.chapter=3
	campaign_site(0)
	return true

# Local coordinates in world pixels. A hoof stays planted for the stance half of each step.
func _herd(a:Animal)->void:
	var goat:=a.kind=="goat"
	var ram:=a.kind=="ram"
	var tier:=0 if far_view() else G.texture_slot()
	var phase:=a.frame*TAU/Animal.WALK_FRAMES
	var walk:=1.0 if a.moving else 0.0
	var breath:=anim_t*2.35+float(a.get_instance_id()%71)
	var wet:=in_water_px(a.pos)
	var thrust:=sin(clampf(a.attack_pose/0.18,0,1)*PI)
	var bob:=0.22*sin(breath)-absf(sin(phase))*walk*0.68
	var scale_f:=1.06 if ram else (1.0 if goat else 0.93)
	if wet: _swim_ripples(a.pos,a.swim,int(a.get_instance_id()%97),-32)
	else: _shadow(a.pos,10)
	draw_set_transform(a.pos+Vector2(a.face*thrust*1.6,sin(breath)*0.7 if wet else 0.0),0,Vector2(a.face,1)*scale_f)
	var fur:=Color("c68a54") if goat else Color("e6d4ad")
	var legs:=Color("79472d") if goat else Color("493c37")
	var ink:=Color("312528")
	var h:=-11.2+bob
	if not wet:
		for j in 4:
			var side:=1 if j%2 else -1
			var stride:=phase+j*PI*0.5
			var foot:=Vector2(side*6.2+(-1.6 if j<2 else 1.1)+sin(stride)*2.7*walk,-0.75-maxf(0,cos(stride))*2.45*walk)
			var hip:=Vector2(side*6.2,h+1)
			var knee:=hip.lerp(foot,0.54)+Vector2(side*1.25,0)
			var tint:=legs.darkened(0.26) if j<2 else legs
			draw_line(hip,knee,tint,2.7,true)
			draw_line(knee,foot,tint,1.58,true)
			draw_line(foot-Vector2(0.9,0),foot+Vector2(1.19,0),ink,1.45,true)
			if tier>0: draw_line(knee+Vector2(0.35,0),foot+Vector2(0.4,-1),Color("c29367"),0.54,true)
	var tail:=Vector2(-11.5,h+(-4 if goat else 1.5)+sin(breath*1.4)*0.8)
	draw_line(Vector2(-7,h-1),tail,fur.darkened(0.18),2.6,true)
	var back:=Vector2(-5.4,h)
	var chest:=Vector2(5.1,h-0.4)
	var radius:=4.35 if goat else 5.3
	draw_line(back,chest,fur.darkened(0.35),radius*2,true)
	for j in 5:
		var p:=back.lerp(chest,j*0.25)
		draw_circle(p,radius,fur.darkened(0.26))
		draw_circle(p-Vector2(0.25,0.9),radius-0.58,fur)
		if tier>0 and not goat:
			draw_circle(p-Vector2(0.6,3.8+0.38*sin(j*4)),2.15,Color("f7e9c9"))
			draw_arc(p+Vector2(-0.4,1.75),1.6,0.4,2.6,6,Color("b8987466"),0.56,true)
	if goat:
		draw_line(back-Vector2(0,3.4),chest-Vector2(0,3.5),Color("72412b"),1.4,true)
		draw_line(back+Vector2(0,2),chest+Vector2(0,2),Color("f6ce93"),2,true)
	if tier==2:
		for j in 13:
			var v:=back+Vector2(j-1,sin(j*3.2)*1.6)
			draw_line(v,v+Vector2(0.76,0.74),fur.lightened(0.36),0.47,true)
	var graze:=smoothstep(0.72,0.97,sin(breath*0.32))*(1-walk)
	var skull:=Vector2(10+thrust+graze*1.6,h-(4.8 if goat else 2.4)+thrust*3+graze*9+sin(breath)*0.42)
	draw_line(chest,skull,fur.darkened(0.15),6.3,true)
	draw_line(chest-Vector2(0,2),skull-Vector2(0,1.6),fur,3.6,true)
	var muzzle:=skull+Vector2(3.55,2.58)
	draw_circle(skull,3.5,legs)
	draw_line(skull,muzzle,legs,4.0,true)
	draw_circle(muzzle,1.92,ink)
	draw_line(skull-Vector2(1,1.1),skull-Vector2(5.2,0.1+sin(breath)*0.6),legs,1.9,true)
	if goat:
		draw_colored_polygon(PackedVector2Array([muzzle+Vector2(-3,0),muzzle+Vector2(-1,5),muzzle+Vector2(0,1)]),Color("543729"))
		draw_line(skull-Vector2(0,-0.8),muzzle-Vector2(0,0.5),Color("f6d7a4"),1.34,true)
		for j in 2:
			var root:=skull+Vector2(1-j*2,-2)
			for k in 6:
				var tip:=root+Vector2(-0.4-0.23*k,-1.7+0.3*k)
				draw_line(root,tip,Color("50332a"),2.45-k*0.37,true)
				if tier>0: draw_line(root-Vector2(0.18,0.32),tip-Vector2(0.18,0.32),Color("d4ac78"),0.81-k*0.12,true)
				root=tip
	elif ram:
		var center:=skull-Vector2(2.4,0.75)
		for j in 17:
			var u:=float(j)/17
			var p:=center+Vector2.from_angle(-0.45-6.55*u)*(4.2-3.1*u)
			var q:=center+Vector2.from_angle(-0.45-6.55*(u+1.0/17))*(4.2-3.1*(u+1.0/17))
			draw_line(p,q,Color("71432c"),3.4-1.6*u,true)
			draw_line(p,q,Color("edbf77" if tier==2 and j%2 else "c89052"),2.14-1.3*u,true)
	else: draw_circle(skull-Vector2(0.7,2.6),2.15,fur)
	var eye:=skull+Vector2(1.44,-0.27)
	draw_circle(eye,0.84,ink)
	if tier>0: draw_circle(eye-Vector2(0.18,0.21),0.33,Color.WHITE)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	health_strip(a.pos-Vector2(0,26),a.hp,a.maxhp,selected.get("kind")=="animal" and selected.ref==a,a.hostile(),a)


const CHAPTERS:=["Мир до забвения","Начало поселения","Искатель и пять артефактов","Предательство друга","По ту сторону мира","Пробуждение Тёмной материи","Первый защитник","День великого раскола","Последний полёт Игнара","Тот, кого не ждали"]
const REGIONS:=["Забытый лес","Морозный предел","Затонувшее королевство","Пепельные земли","Долина Безмолвия"]
const RELICS:=["жизни","времени","глубин","пламени","равновесия"]
const RECORDS:=[
	"Морвен у костра\n«Когда-то пять хранителей заперли Ноктара за каменными вратами. На этих камнях три огня. Первый вспыхивает, если кто-то по ту сторону произнесёт твоё имя».\nИз леса доносится голос Рейнара. У ворот горит уже второй огонь.",
	"Рейнар\n«Я искал тебя у старой дороги. У врат я впервые. Как ты мог слышать мой голос?»\nДо заката нужно укрыть людей и приготовить еду. Морвен остаётся у огня. Ночью он рисует на земле карту.",
	"Шахтёр ставит перед стариком ларец. Печать ещё цела.\nМорвен шепчет «Пятый оставьте в земле».\nРейнар ломает воск. Внутри пять пустых гнёзд. Откуда Морвен знал их число?",
	"Рейнар\n«Я доверил ему карту. А он выкрал ключ от храма и ушёл за пятым камнем. Я догнал его у разлома».\nМорвен опускает ключ в щель. «Ты бы тоже открыл, если бы услышал тех, кого потерял».",
	"Из дневника Морвена\n«Я шёл за собственной тенью. Под нашим поселением стоит второе. В окнах ни огонька. Ноктар вернул силу моим рукам. Теперь они открывают двери, даже когда я сжимаю кулаки».",
	"Рейнар\n«На месте Морвена мы нашли только его останки и дневник. Вчера тёмные жилы дошли до стен. Но возле каждого камня остался круг чистой земли».\nВ Храме пяти хранителей сохранилась надпись. «Сначала корни, потом годы. Волна остудит огонь. Последним вернётся равновесие».",
	"Третий огонь поднимается в небо. Над поселением расправляет крылья Игнар.\n«Я дал слово вернуться, когда загорятся все три. Поставьте дозор. Пока я держу небо, земля остаётся за вами».",
	"Из разлома выходит Крейгард. За его спиной шевелится кристаллическое войско.\n«Ваши хранители заперли дверь с нашей стороны. Сегодня Ноктар войдёт через ваши ворота».\nРейнар бьёт в колокол.",
	"Крейгард отступил. Но в расколотом небе уже видна рука Ноктара.\nИгнар опускает голову к Эйдену. «Сохрани их имена. Я удержу разлом, пока ты найдёшь дорогу».",
	"В храме остался отпечаток крыла. Камни гаснут один за другим и загораются вновь в ладони Эйдена.\nРейнар узнаёт знак последнего хранителя. «Ты знал?»\n«Нет. Я думал, кто-нибудь придёт нас спасать».",
]
const FIELD_NOTES:=[
	"Между корнями мёртвого дуба пробился зелёный побег. На коре вырезано имя Морвена.",
	"В ледяном зеркале Рейнар видит себя стариком. За спиной стоит всё тот же Морвен.",
	"Когда отступила вода, под колокольней открылась дорога к храму.",
	"В золе уцелела чешуя Игнара. Камень нагревается в ладони.",
	"Под сломанным замком лежит пятый камень. На обратной стороне ключа написано имя Ноктара.",
	"На последней странице дневника дрожащей рукой нарисован порядок светильников храма."
]
func campaign_target()->bool:
	return not story.is_empty() and not story.note and int(story.chapter) in [1,3,4,5,10] and not story.done

func campaign_site(index:int)->void:
	story.note=false
	story.reader=""
	var origin:=center_of(spawn_cell)
	for radius in [10,9,8,7,6,5,4,3,11,12]:
		for i in 32:
			var c:=spawn_cell+Vector2i((Vector2.from_angle((i+index*7)*TAU/32)*radius).round())
			if not _cell_free(c.x,c.y) or not revealed[c.y*map_w+c.x] or not settlement_area_contains(c) or path_any(origin,target_cells(c))==null: continue
			_put(c.x,c.y,"ruin",0)
			_set_blocked(c,true)
			poi.append(obj_at(c))
			story.x=c.x
			story.y=c.y
			return
	# A confined or completely built-up island can still finish the campaign.
	campaign_find("Вестник у костра")

func campaign_find(who:String)->void:
	if not campaign_target(): return
	story.note=true
	story.reader=who
	if int(story.chapter) in [3,4,5]:
		story.found=int(story.found)+1
		msg(who+" возвращается. Новая запись в дневнике.")
	else: msg(who+" нашёл знак хранителей. Откройте главу.")

func has_watch()->bool:
	for b in buildings.values():
		if b.done and b.type in ["tower","barracks"]: return true
	return false

func _crown_commander()->void:
	var leader:Animal
	var escort:Animal
	for a:Animal in animals:
		if not a.alive or not a.raider: continue
		if a.commander: return
		if a.kind=="dwarf": leader=a
		if escort==null: escort=a
	if leader==null and escort!=null:
		leader=spawn_animal("dwarf",escort.pos)
		leader.raider=true
		leader.home=escort.home
		leader.rhome=escort.rhome
	if leader!=null:
		leader.commander=true
		leader.maxhp=320.0
		leader.hp=leader.maxhp
		msg("Крейгард у стен! Сначала уничтожьте свиту, чтобы снять его щит.")

func final_route()->int:
	if story.is_empty(): return 0
	if story.done: return int(story.get("ending",0))
	if wilds.hp<=0 and wilds.dunes.hp<=0: return 2
	if story.choice=="signal" and story.branch==2: return 1
	return 0

func campaign_step()->bool:
	if story.is_empty() or story.done: return false
	var ch:=int(story.chapter)
	match ch:
		1,4,5,10:
			if not story.note: return false
		2:
			return false # Chapter II proceeds through story_decide only.
		3:
			if not story.note: return false
			if story.found<4:
				campaign_site(int(story.found))
				return true
		6:
			if story.lit!=5: return false
		7:
			if not has_watch(): return false
		8:
			if not story.victory:
				if story.battle and raid_on: return false
				if not raid_on: _start_raid()
				if not raid_on: return false
				_crown_commander()
				story.battle=true
				return true
		9:
			if story.flight<0:
				story.flight=time_s
				banner.emit("ПОСЛЕДНИЙ ПОЛЁТ ИГНАРА","win")
				return true
			if time_s-story.flight<9: return false
	if ch==10:
		if not story.crossed or not story.gate_key or not gate_ready() or story.trail!=4: return false
		story.ending=final_route()
		story.done=true
		msg("Эйден вошёл в Безмолвие. Печать восстановлена.")
		return true
	story.chapter=ch+1
	if story.chapter in [3,4,5,10]: campaign_site(int(story.found))
	msg("Глава %d. "%story.chapter+CHAPTERS[story.chapter-1])
	return true

func ignite(index:int)->bool:
	if story.is_empty() or story.chapter!=6 or story.lit>=5: return false
	if story.lit!=index:
		story.lit=0
		return false
	story.lit+=1
	return true

func _ignar()->void:
	if story.is_empty() or story.chapter not in [7,9] or camera==null: return
	var final_flight:bool=story.chapter==9
	if final_flight and story.flight<0: return
	var clock:=time_s-float(story.flight) if final_flight else fmod(time_s,28)
	if clock<0 or clock>9: return
	var u:=clock/9
	var span:=get_viewport_rect().size/camera.zoom
	var pos:=camera.get_screen_center_position()+span*Vector2(0.69-u*1.38,-0.16+sin(u*TAU)*0.065)
	var frame:int=[0,1,2,3,4,5,2,1][int(clock*10)%8]
	var extent:=Vector2(192,85)*0.75/camera.zoom
	if final_flight:
		var fire:=smoothstep(0.3,0.65,u)*(1-smoothstep(0.65,0.93,u))
		draw_texture_rect(G.tex("glow"),Rect2(pos-extent,extent*2),false,Color(1,0.56,0.16,fire))
	draw_texture_rect_region(preload("res://assets/wyvern.webp"),Rect2(pos-extent*0.5,extent),Rect2(frame%2*192,frame/2*85,192,85),Color(1,1,1,1-smoothstep(0.5,0.72,u) if final_flight else 1.0))

func _mutation(a:Animal)->void:
	var stage:=(int(story.chapter)-1)/2
	if stage<1 or story.done: return
	var root:=a.pos+Vector2(0,-10)
	var light:=Color("b1f5ff").lerp(Color("ac7af9"),0.5+0.5*sin(anim_t*4+root.x))
	draw_polyline(PackedVector2Array([root+Vector2(-6,2),root+Vector2(1,-2),root+Vector2(3,0),root+Vector2(7,-3)]),light,0.85,true)
	if stage==1: return
	for j in 2*stage-2:
		var p:=root+Vector2((j-stage+1)*3.1,sin(j*2.7)*2+3)
		var spike:=p+Vector2((j-stage)*1.6,-stage*3.1+sin(a.frame+j)*1.3-a.attack_pose*12)
		var edge:=p+Vector2(3.3,0)
		draw_colored_polygon(PackedVector2Array([p-Vector2(2.5,0),spike,edge,p+Vector2(0,4)]),Color("553685"))
		draw_colored_polygon(PackedVector2Array([p,spike,edge]),light)
		if G.texture_slot()>0: draw_line(spike,edge,Color("d4f8ff"),0.55,true)

# Story diamonds belong to the save. Deriving earnings from completed milestones
# credits old saves and avoids re-awarding diamonds when reopening the journal.
const KEY_COST:=30
const CHAPTER_GEMS:=3

func gate_ready()->bool:
	if story.is_empty() or stronghold!=null or story.chapter!=10: return false
	return story.house and story.bread and story_dawn() and story.choice in ["signal","silence"] and story.found==6 and story.lit==5 and story.victory and story.flight>=0 and time_s-story.flight>=9 and story.note

func story_gems()->int:
	if story.is_empty() or story.gate_key or story.done: return 0
	return CHAPTER_GEMS*(int(story.chapter)-1+int(gate_ready()))

func buy_gate_key()->bool:
	if not gate_ready() or story.done or story.gate_key or story_gems()<KEY_COST: return false
	story.gate_key=true
	msg("Ключ Безмолвия куплен за %d алмазов."%KEY_COST)
	return true

func enter_silence()->bool:
	if not gate_ready() or not story.gate_key or story.crossed or story.done: return false
	story.crossed=true
	return true

func atlas_cache()->bool:
	if story.is_empty() or story.cache_taken or story.chapter<3: return false
	if stock_cap()-get_stock("medicine")<2: return false
	story.cache_taken=true
	add_stock("medicine",2)
	msg("Караван в оазисе передал два лекарства.")
	return true

func atlas_travel(destination:int)->bool:
	if story.is_empty() or not story.crossed or not story.gate_key or story.done: return false
	if story.trail!=0 or destination not in [1,2]: return false
	story.trail=destination
	story.branch=destination
	return true

func atlas_relic(index:int)->bool:
	if story.is_empty() or not story.crossed or not story.gate_key or story.done: return false
	var stage:=int(story.trail)
	if stage not in [1,2,3] or index!=[-1,1,0,2][stage]: return false
	story.trail=4 if stage==3 else 3
	return true
