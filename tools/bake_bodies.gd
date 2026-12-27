extends SceneTree
# godot --headless -s tools/bake_bodies.gd
# One row per trade, independent painted pieces for the foot rig. +Y runs down each bone.
const COLORS := [
	["6b4832","e7d0a4","573729","b56b30"], # builder
	["3b444f","9096a0","45424a","8d6141"], # miner
	["825237","d7c19d","544239","c49955"], # farmer
	["406077","ccb593","34434c","aa6840"], # fisher
	["31527a","536b87","2e394d","b57a3e"], # explorer
	["623c33","69453a","473536","b73528"], # hunter
	["38562d","af9846","483825","8a492c"], # archer
	["404e60","929ead","3c4152","933834"], # swordsman
	["453765","9795aa","383848","65408a"], # spearman
	["615045","a28363","463835","857150"]]
var atlas:=Image.create(32*11,32*COLORS.size(),false,Image.FORMAT_RGBA8)
var origin:Vector2i
const INK:=Color("241b20")
func box(x:int,y:int,w:int,h:int,c:Color):
	atlas.fill_rect(Rect2i(origin+Vector2i(x,y),Vector2i(w,h)),c)
func shape(x:int,y:int,w:int,h:int,c:Color,r:int=3):
	for j in h:
		var edge:=mini(j,h-1-j)
		var cut:=maxi(0,r-edge)
		box(x+cut,y+j,w-2*cut,1,INK)
		if edge==0: continue
		for i in range(cut+1,w-cut-1):
			var u:=float(i)/w
			var v:=float(j)/h
			var light:float=0.24-0.82*absf(u-0.34)-0.15*v
			light+=0.08*sin(i*1.3+j*0.84)+0.045*cos(i*0.4-j*1.8)
			if cut>0 or i==cut+1 or i==w-cut-2: light-=0.18
			if j>h-4: light-=0.24
			if j<3: light+=0.21
			if (i*43+j*31)%13<2: light-=0.09
			box(x+i,y+j,1,1,c.lightened(light) if light>0 else c.darkened(-light))
func _initialize():
	for row in COLORS.size():
		var coat:=Color(COLORS[row][0])
		var sleeve:=Color(COLORS[row][1])
		var pants:=Color(COLORS[row][2])
		var trim:=Color(COLORS[row][3])
		var steel:=row in [1,7,8]
		var leather:=Color("744528") if not steel else Color("44404a")
		var brass:=Color("dca65b")
		for col in 11:
			origin=Vector2i(col,row)*32
			match col:
				0,7:
					shape(6,5,20,23,coat,4)
					shape(5,4,22,12,coat,5)
					for j in 3:
						if steel:
							shape(7,9+j*4,18,6,sleeve.darkened(0.12*j+0.13),2)
							box(10,10+j*4,7,1,Color("c6c4b8"))
						else:
							box(7,12+j*3,17-j*2,1,coat.darkened(0.36))
							box(8,13+j*3,7-j,1,coat.lightened(0.14))
					shape(7,2,18,8,trim)
					for x in [9,21]:
						box(x,7,2,2,brass)
						box(x,7,1,1,Color("ffe4ad"))
					if col==0:
						box(13,4,6,4,INK)
						box(15,6,2,3,brass)
						for j in 12:
							box(8+j,9+j,4,1,Color("432c24"))
							box(9+j,9+j,2,1,Color("986242"))
						box(13,13,4,3,brass)
					else:
						shape(7,8,18,16,leather)
						shape(7,8,18,8,trim)
						box(15,13,3,5,brass)
					box(6,21,20,5,INK)
					box(6,22,20,2,leather.lightened(0.18))
					if col==0:
						shape(7,19,7,8,leather,2)
						box(9,22,3,1,brass)
						box(15,21,6,4,brass)
						box(16,22,4,2,INK)
						box(18,22,2,1,Color("fce0a7"))
				1:
					shape(10,4,12,24,pants)
					shape(10,18,12,10,sleeve if steel else pants.lightened(0.1))
				2:
					shape(11,3,10,26,leather)
					shape(10,5,12,7,leather.lightened(0.23),2)
					box(12,15,6,2,trim)
					box(13,15,2,2,brass)
					box(12,18,7,2,leather.darkened(0.54))
				3:
					shape(9,8,13,15,leather)
					shape(9,14,20,10,leather)
					box(10,21,18,3,INK)
					box(20,16,6,2,leather.lightened(0.45))
				4:
					shape(10,4,12,23,sleeve)
					shape(9,4,14,12,sleeve.lightened(0.08),5)
					box(11,12,10,2,sleeve.darkened(0.37))
					box(12,9,2,2,brass if steel else sleeve.lightened(0.42))
					if steel: box(13,6,6,1,Color("e7ddc3"))
					box(11,16,10,3,trim)
				5:
					shape(11,4,10,23,leather if steel or row in [5,6] else Color("bf8557"))
					box(11,16,10,4,trim)
				6:
					shape(10,10,12,12,Color("e2a16c") if not steel else sleeve)
					box(17,14,4,3,Color("f6ce94") if not steel else Color("cbd1dd"))
				8: # tied hair
					for j in 5: shape(11+(j%2)*2,3+5*j,8,8,Color("823f26"),2)
					box(11,24,8,3,brass)
				10:
					shape(9,8,14,15,leather)
					shape(8,14,16,10,leather,2)
					box(9,21,14,3,INK)
					box(11,16,6,2,leather.lightened(0.45))
				9: # rear of helmet / hood
					var cap:Color=[Color("eda832"),Color("67707e"),Color("c99246"),Color("ad7943"),Color("683a21"),Color("512f25"),Color("649533"),Color("a7afba"),Color("a7afba"),Color("78442b")][row]
					shape(5,11,22,18,Color("543326"),5)
					shape(4,4,24,18,cap,6)
					if row<4 or row>6:
						shape(2,16,28,6,cap,2)
						box(8,14,16,2,trim)
	if atlas.save_png("res://assets/npc_parts.png")!=OK: quit(1)
	else: quit()
