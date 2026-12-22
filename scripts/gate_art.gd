extends RefCounted

# One cached sprite for each position of the doors and detail setting.
static func make(tier:int,opened:bool)->Texture2D:
	var im:=Image.create(36,54,false,Image.FORMAT_RGBA8)
	var edge:=Color("261921")
	var trim:=Color("ffc971") if tier==2 else Color("c28b50")
	for x in 36:
		var dx:=absf(x-17.5)
		var top:=16-int(sqrt(maxf(0,121-dx*dx)))
		for y in 54:
			var c:=Color.TRANSPARENT
			if dx>=11:
				if y<7 or y>51: continue
				c=Color("714428") if tier==0 else Color("736562")
				if dx>16 or dx<12: c=edge
				elif tier>0:
					if y%6==0: c=Color("372f36")
					elif y%6==1: c=Color("ad9880")
					elif (x+y/6*3)%7==0: c=Color("50444a")
				if y in [8,9,44,45]: c=trim if y%2==0 else edge
			elif y>=top and y<=48 and (not opened or dx>8):
				c=Color("824529").lightened(0.04*(x%4))
				if x%4==0 or dx<1 or y==48: c=edge
				if y in [23,24,38,39]: c=Color("38303a") if y%2==0 else edge
				if tier>0 and (y==24 or y==39) and x%4==2: c=trim
				if tier==2 and absi(y-31)+dx<5: c=trim if absi(y-31)+dx>3 else Color("9e2c33")
			if dx<12 and y>=top-4 and y<top: c=trim if y==top-2 else edge
			if y>=5 and y<=10 and dx>=9: c=trim if y==8 else edge
			if tier==2:
				if dx>=11 and y>=int(absf(dx-14)*2) and y<8: c=Color("87343b") if y%3!=0 else Color("d36a47")
				if dx<3 and y<8: c=trim if dx>1 or y<2 else Color("b53d37")
				if absf(dx-14)+absi(y-20)<3: c=Color("ffdf89") if y<=20 else Color("e37d36")
			im.set_pixel(x,y,c)
	return ImageTexture.create_from_image(im)
