#!/usr/bin/env python3
"""Здания из листов tools/art_src -> assets/town, грядки и стены 3 уровня."""
from PIL import Image, ImageDraw
import numpy as np, random
def key(p):
    a=np.array(Image.open(p).convert('RGB')).astype(float)
    r,g,b=a[...,0],a[...,1],a[...,2]
    m=np.minimum(r,b)-g          # насколько пиксель «пурпурный фон»
    bg=(r>200)&(b>200)&(g<90)
    al=np.where(bg,0,255)
    # убрать розовую кайму на краях
    near=bg.copy()
    for _ in range(3):
        n=near.copy(); n[1:]|=near[:-1]; n[:-1]|=near[1:]; n[:,1:]|=near[:,:-1]; n[:,:-1]|=near[:,1:]; near=n
    fr=near&~bg&(m>40)
    al=np.where(fr&(m>110),0,al)
    spill=np.where(fr,np.clip(m,0,None),0)
    a[...,0]-=spill; a[...,2]-=spill
    return Image.fromarray(np.dstack([a.clip(0,255),al]).astype('uint8'),'RGBA')
import os, colorsys
HERE=os.path.dirname(os.path.abspath(__file__)); ROOT=os.path.dirname(HERE)
def black_gold(im):
    """3-й уровень: фиолетовое -> чёрное, светящееся -> золотое."""
    a=np.array(im).astype(float)
    rgb=a[...,:3]/255.0
    r,g,b=rgb[...,0],rgb[...,1],rgb[...,2]
    mx=rgb.max(-1); mn=rgb.min(-1); d=mx-mn
    sat=np.where(mx>0,d/np.maximum(mx,1e-6),0)
    dd=np.maximum(d,1e-6)
    hue=np.where(mx==r,((g-b)/dd)%6,np.where(mx==g,(b-r)/dd+2,(r-g)/dd+4))*60
    purple=(hue>=235)&(hue<=345)&(sat>0.18)&(d>0.04)
    glow=purple&(mx>0.72)
    dark=purple&~glow
    lum=(0.3*r+0.59*g+0.11*b)
    # чёрный с лёгким тёплым отливом, рельеф черепицы сохраняется
    for i,k in enumerate((0.74,0.70,0.66)):
        rgb[...,i]=np.where(dark,np.clip(lum*k,0,1),rgb[...,i])
    for i,c in enumerate((1.0,0.78,0.30)):
        rgb[...,i]=np.where(glow,np.clip(c*(0.45+0.65*mx),0,1),rgb[...,i])
    a[...,:3]=rgb*255
    return Image.fromarray(a.astype('uint8'),'RGBA')
S=[key(os.path.join(HERE,'art_src','level%d.jpg'%n)) for n in (1,2,3)]
S[2]=black_gold(S[2])
atlas=Image.open(os.path.join(ROOT,'assets','kingdom.webp')).convert('RGBA')
ROCK=atlas.crop((0,0,313,313)); ROCK=ROCK.crop(ROCK.getbbox())
def crop(l,box):
    im=S[l].crop(box); return im.crop(im.getbbox())
B=[dict(house=(55,55,410,390),tower=(1085,55,1275,385),shed=(345,450,590,695),fire=(640,530,870,685),chest=(935,535,1080,680),banner=(1140,430,1270,685),fence=(440,95,690,390)),
   dict(house=(170,25,395,270),tower=(218,280,355,530),shed=(945,295,1175,510),fire=(175,560,390,722),chest=(590,555,755,722),banner=(1020,525,1105,728),fence=(565,45,780,270)),
   dict(house=(135,25,415,365),tower=(85,365,260,722),shed=(815,435,1110,720),fire=(305,580,520,718),chest=(590,555,760,722),banner=(1155,378,1262,722),fence=(560,40,785,278))]
logs=crop(0,(790,618,868,680))
WELL=[(80,425,278,690),(585,295,755,508),(585,295,750,528)]
def sc(im,f): return im.resize((int(im.width*f),int(im.height*f)),Image.LANCZOS)
W,H=460,420
O=(38,26,24,255)
class C:
    def __init__(s): s.im=Image.new('RGBA',(W,H))
    def put(s,im,cx,base): s.im.alpha_composite(im,(int(cx-im.width/2),int(base-im.height)))
    def draw(s,fn):
        k=3; t=Image.new('RGBA',(W*k,H*k)); d=ImageDraw.Draw(t)
        class D:
            def poly(_,p,f,w=2):
                q=[(x*k,y*k) for x,y in p]; d.polygon(q,fill=f); d.line(q+q[:2],fill=O,width=w*k,joint='curve')
            def line(_,p,f,w): d.line([(x*k,y*k) for x,y in p],fill=f,width=int(w*k),joint='curve')
            def ell(_,x,y,rx,ry,f): d.ellipse([(x-rx)*k,(y-ry)*k,(x+rx)*k,(y+ry)*k],fill=f,outline=O,width=2*k)
        fn(D()); s.im.alpha_composite(t.resize((W,H),Image.LANCZOS))
    def out(s): return s.im.crop(s.im.getbbox())
def make(l):
    P={k:crop(l,v) for k,v in B[l].items()}
    res=[]
    # ратуша
    c=C(); t=sc(P['tower'],1.0); h=sc(P['house'],1.0)
    c.put(t,300,340); c.put(h,200,390); c.put(sc(P['banner'],.6),370,400); res.append(('Ратуша',c.out()))
    # казарма
    c=C(); c.put(sc(P['house'],.95),230,350); c.put(sc(P['banner'],.7),70,370)
    def rack(d):
        d.line([(285,385),(385,335)],(112,72,42,255),8)
        for x,y in ((300,378),(322,367),(344,356),(366,345)):
            d.line([(x,y+12),(x,y-55)],(150,104,62,255),5); d.poly([(x-6,y-53),(x,y-73),(x+6,y-53)],(176,182,190,255))
    c.draw(rack); res.append(('Казарма',c.out()))
    # ферма
    c=C()
    def farm(d):
        d.poly([(40,260),(230,165),(420,260),(230,355)],(116,78,46,255),3)
        d.poly([(40,260),(230,355),(230,375),(40,280)],(86,56,36,255)); d.poly([(420,260),(230,355),(230,375),(420,280)],(70,46,30,255))
        r=random.Random(l)
        for i in range(5):
            ox,oy=40+i*34+22,260-i*17-2
            d.line([(ox,oy),(ox+150,oy+75)],(78,48,28,255),10)
            for j in range(9):
                x,y=ox+j*18,oy+j*9
                col=(214,172,58,255)
                for dx in (-5,0,5): d.line([(x,y),(x+dx*1.5,y-17-r.random()*6)],col,3)
        for a,b in (((40,260),(230,165)),((230,165),(420,260)),((40,278),(230,373)),((230,373),(420,278))):
            post=[(150,104,62,255),(178,160,138,255),(214,168,62,255)][l]
            d.line([(a[0],a[1]-18),(b[0],b[1]-18)],post,6)
            for q in range(6):
                x=a[0]+(b[0]-a[0])*q/5; y=a[1]+(b[1]-a[1])*q/5
                d.line([(x,y),(x,y-28)],O,9); d.line([(x,y-1),(x,y-26)],post,6)
    c.draw(farm); res.append(('Ферма',c.out()))
    # шахта
    c=C()
    def mine(d):
        rock=[(112,104,96,255),(140,128,112,255),(80,76,90,255)][l]
        sh=lambda f:tuple(min(255,int(v*f)) for v in rock[:3])+(255,)
        beam=[(132,86,48,255),(150,82,62,255),(46,40,44,255)][l]; trim=[(196,160,100,255),(100,104,116,255),(214,168,62,255)][l]
        d.poly([(150,372),(150,260),(190,228),(250,228),(282,262),(282,374)],(28,20,26,255))
        for x in (138,278): d.poly([(x,376),(x,245),(x+18,245),(x+18,376)],beam)
        d.poly([(128,228),(306,228),(306,252),(128,252)],beam)
        for x in (147,287): d.ell(x,240,4,4,trim)
        for x in (195,235): d.line([(x,372),(x-28,415)],(130,134,142,255),5)
        for y in (384,398,410): d.line([(188-(y-372)*.6,y),(244-(y-372)*.6,y)],(110,74,44,255),6)
        ore=[(172,178,190,255),(206,126,80,255),(240,190,60,255)][l]
        for x,y in ((330,372),(352,364),(372,376),(346,382)): d.poly([(x-13,y+8),(x-6,y-11),(x+9,y-8),(x+14,y+8)],ore)
    rock=sc(ROCK,390/ROCK.width)
    if l==2: rock=Image.merge('RGBA',[*rock.convert('RGB').point(lambda v:int(v*.6)).split(),rock.getchannel('A')])
    c.put(rock,230,385); c.draw(mine); res.append(('Шахта',c.out()))
    # лесопилка
    c=C(); c.put(sc(P['shed'],1.0),185,330)
    for x,y in ((300,385),(362,385),(331,353),(115,395)): c.put(sc(logs,1.0),x,y)
    def saw(d):
        import math
        pts=[(345+(44 if i%2==0 else 34)*math.cos(i*math.pi/14),285+(44 if i%2==0 else 34)*math.sin(i*math.pi/14)) for i in range(28)]
        d.poly(pts,(180,186,196,255)); d.ell(345,285,9,9,(96,66,40,255))
    c.draw(saw); res.append(('Лесопилка',c.out()))
    # мастерская
    c=C(); c.put(sc(P['shed'],1.0),185,320); c.put(sc(P['fire'],.7),140,395)
    def anvil(d):
        d.poly([(290,350),(345,350),(340,392),(295,392)],(110,74,44,255))
        d.poly([(270,318),(355,318),(385,326),(352,336),(338,338),(334,352),(300,352),(296,336),(276,332)],(108,112,124,255))
        d.line([(362,385),(395,330)],(132,86,48,255),7); d.poly([(380,320),(410,336),(402,350),(373,334)],(150,155,166,255))
    c.draw(anvil); res.append(('Мастерская',c.out()))
    # рынок
    c=C()
    cloth=[(226,170,50,255),(182,52,46,255),(44,38,44,255)][l]; wood=[(132,86,48,255),(150,96,60,255),(58,48,50,255)][l]
    def back(d):
        for x in (105,335): d.line([(x,355),(x,160)],O,17); d.line([(x,354),(x,161)],wood,12)
        d.poly([(95,300),(345,300),(335,372),(105,372)],wood)
        for x in range(135,335,32): d.line([(x,304),(x,368)],O,2)
        d.poly([(85,285),(355,285),(345,306),(95,306)],wood)
    c.draw(back)
    c.put(sc(P['chest'],.6),140,292)
    def goods(d):
        for i,col in enumerate(((206,62,48,255),(96,150,60,255),(232,160,50,255))):
            for j in range(9): d.ell(205+i*50+(j%5)*9,282-(j//5)*11,8,8,col)
        for i in range(8):
            a=80+i*35; col=cloth if i%2==0 else (236,224,196,255)
            d.poly([(110+i*27.5,110),(137.5+i*27.5,110),(a+35,178),(a,178)],col)
            d.poly([(a,178),(a+35,178),(a+30,195),(a+17,202),(a+5,195)],col)
    c.draw(goods); c.put(sc(P['chest'],.55),375,395); res.append(('Рынок',c.out()))
    return res

NAMES=['townhall','barracks','farm','mine','sawmill','workshop','market']
# ширина на карте в пикселях; файл вдвое крупнее
WIDTH={'house':74,'townhall':112,'tower':50,'barracks':104,'storage':98,'well':44,'campfire':46,'mine':80,'sawmill':102,'workshop':102,'market':74}
def save(kind,l,im):
    w=WIDTH[kind]*2
    im.resize((w,round(im.height*w/im.width)),Image.LANCZOS).save(os.path.join(ROOT,'assets','town','%s_%d.png'%(kind,l+1)),optimize=True)
for l in range(3):
    own={k:crop(l,B[l][k]) for k in ('house','tower','shed','fire','well' if 'well' in B[l] else 'house')}
    save('house',l,own['house']); save('tower',l,own['tower']); save('storage',l,own['shed']); save('campfire',l,own['fire'])
    save('well',l,crop(l,WELL[l]))
    for kind,(n,im) in zip(NAMES,make(l)):
        if kind!='farm' and not (kind=='market' and l>0): save(kind,l,im)
# рынок 1: готовый прилавок из атласа
m=atlas.crop((627,936,937,1236)); save('market',0,m.crop(m.getbbox()))
# стены 3 уровня: серые шипы -> золотые
import glob
for p in glob.glob(os.path.join(ROOT,'assets','b_wall*_3.png')):
    a=np.array(Image.open(p).convert('RGBA')).astype(float)
    lum=a[...,:3].mean(-1)
    m_=(lum>112)&(a[...,3]>0)
    if not m_.any(): continue
    for i,k in enumerate((1.45,1.12,0.42)): a[...,i]=np.where(m_,np.clip(lum*k,0,255),a[...,i])
    Image.fromarray(a.astype('uint8'),'RGBA').save(p)
# грядки: молодая зелень, крупная зелень, спелая жёлтая (кадры 96x96)
strip=Image.new('RGBA',(288,96))
for f,(h,col,dark) in enumerate(((34,(112,190,70),(56,110,40)),(62,(88,164,56),(44,92,32)),(76,(238,196,62),(160,116,30)))):
    d=ImageDraw.Draw(strip); r=random.Random(7+f)
    for j,x in enumerate((22,38,54,72,31,63)):
        base=90-(6 if j<4 else 0); top=base-h+r.randint(-5,5); ox=f*96+x
        d.line([(ox,base),(ox,top)],fill=dark+(255,),width=7); d.line([(ox,base),(ox,top)],fill=col+(255,),width=3)
        for side in (-1,1):
            y=base-h*0.45
            d.line([(ox,y+8),(ox+side*12,y-4)],fill=dark+(255,),width=7); d.line([(ox,y+8),(ox+side*11,y-3)],fill=col+(255,),width=4)
        if f==2:
            for k in range(3):
                for side in (-1,1):
                    d.ellipse([ox+side*5-5,top+k*9-6,ox+side*5+5,top+k*9+6],fill=(250,212,80,255),outline=dark+(255,))
strip.save(os.path.join(ROOT,'assets','c_crop.png'))
