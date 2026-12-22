#!/usr/bin/env python3
"""Орёл и акула: пиксель-арт в стиле жителей, покадровая анимация.
assets/eagle.png 8 кадров 48x40; assets/shark.png 10 кадров 64x36 (8 плавание, 2 укус). Смотрят вправо."""
import os, math
from PIL import Image, ImageDraw
ROOT=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT=(16,12,18,255)
def outline(im):
    a=im.load(); w,h=im.size
    edge=[(x,y) for y in range(h) for x in range(w) if a[x,y][3]<200 and any(0<=x+i<w and 0<=y+j<h and a[x+i,y+j][3]>=200 and a[x+i,y+j]!=OUT for i,j in ((1,0),(-1,0),(0,1),(0,-1)))]
    for p in edge: a[p]=OUT
    return im
def eagle(f):
    im=Image.new('RGBA',(48,40)); d=ImageDraw.Draw(im)
    s=math.sin(f/8*math.tau)            # +1 крылья вверх, -1 вниз
    bob=round(-s*1.5); cy=22+bob
    def wing(root,dx,base,mid,tipc):
        rx,ry=root
        mx,my=rx+dx*0.5-3, ry-s*9
        tx,ty=rx+dx-4, ry-s*15+(1-abs(s))*2
        d.polygon([(rx+5,ry),(mx+4,my),(tx,ty),(mx-5,my+4),(rx-6,ry+3)],fill=base)
        d.line([(rx+4,ry),(mx+3,my),(tx,ty)],fill=mid,width=2)
        for k in range(4):              # маховые перья
            px=tx+(rx-6-tx)*k/6; py=ty+(ry+3-ty)*k/6
            d.line([(px,py),(px-4-k%2,py+3-s*1.5)],fill=tipc,width=2)
    wing((27,cy-2),-3,(74,48,32,255),(108,74,46,255),(44,28,22,255))   # дальнее крыло
    d.polygon([(17,cy),(6,cy-3),(4,cy+1),(6,cy+5),(17,cy+4)],fill=(96,62,38,255))      # хвост
    for y in (-2,1,4): d.line([(5,cy+y),(11,cy+y*0.5+1)],fill=(214,196,160,255))
    d.ellipse([15,cy-4,34,cy+6],fill=(122,80,46,255))
    d.ellipse([20,cy+1,32,cy+6],fill=(196,160,112,255))
    for x in (23,26,29): d.point((x,cy+3),fill=(122,80,46,255))
    d.ellipse([29,cy-8,39,cy+1],fill=(236,230,214,255))                # голова
    d.line([(31,cy),(37,cy-1)],fill=(190,180,164,255))
    d.polygon([(38,cy-5),(44,cy-3),(42,cy),(41,cy-2),(38,cy-2)],fill=(240,186,48,255))
    d.point((36,cy-5),fill=OUT); d.line([(34,cy-7),(37,cy-6)],fill=(130,116,100,255))
    d.line([(22,cy+6),(20,cy+9)],fill=(240,186,48,255),width=1); d.line([(26,cy+6),(25,cy+9)],fill=(240,186,48,255))
    wing((23,cy-1),3,(112,74,44,255),(164,116,70,255),(58,36,24,255))   # ближнее крыло
    return outline(im)
def shark(f,bite=0):
    im=Image.new('RGBA',(64,36)); d=ImageDraw.Draw(im)
    ph=f/8*math.tau
    def yw(x): return 18+math.sin(ph+x*0.11)*3.2*max(0,(46-x)/40)   # волна идёт к хвосту
    top=[];bot=[]
    for x in range(10,59):
        u=(x-10)/48
        half=max(1.0,8.6*math.sin(math.pi*min(1,u*0.78+0.05))**0.9) if x<52 else max(1.0,(59-x)*0.82)
        top.append((x,yw(x)-half)); bot.append((x,yw(x)+half*0.82))
    ty=yw(10); sw=math.sin(ph+0.6)*2.5
    d.polygon([(12,ty-2),(2,ty-12+sw),(8,ty),(4,ty+9+sw),(13,ty+2)],fill=(62,84,104,255))  # хвост
    y=yw(31)
    d.polygon([(27,y-6),(29,y-16),(33,y-13),(40,y-7)],fill=(70,94,116,255))   # спинной плавник
    d.line([(29,y-15),(33,y-12),(38,y-8)],fill=(120,148,168,255))
    d.polygon(top+bot[::-1],fill=(92,118,140,255))
    d.polygon([(x,yw(x)+1) for x in range(14,57)]+bot[4:-2][::-1],fill=(214,222,228,255))  # брюхо
    d.line([(x,y_+2) for x,y_ in top[6:-6]],fill=(128,156,178,255))
    fl=math.sin(ph)*2
    y=yw(36); d.polygon([(34,y+3),(40,y+4),(30,y+13+fl),(29,y+10+fl)],fill=(70,94,116,255))  # грудной плавник
    y=yw(20); d.polygon([(18,y+4),(22,y+4),(17,y+8)],fill=(70,94,116,255))
    for x in (39,42,45): d.line([(x,yw(x)-3),(x-1,yw(x)+2)],fill=(52,70,90,255))
    y=yw(51); d.rectangle([50,y-4,51,y-3],fill=OUT); d.point((51,y-4),fill=(255,255,255,255))
    if bite:
        o=2+bite*2
        d.polygon([(47,y+1),(60,y-1),(55,y+o+1),(49,y+4)],fill=(122,24,34,255))
        for x in range(49,58,3):
            d.polygon([(x,y+0),(x+2,y+0),(x+1,y+2)],fill=(255,255,255,255))
            d.polygon([(x,y+o),(x+2,y+o),(x+1,y+o-2)],fill=(255,255,255,255))
    else:
        d.line([(49,y+3),(56,y+1)],fill=(52,30,40,255))
    return outline(im)
def strip(fr):
    w,h=fr[0].size; s=Image.new('RGBA',(w*len(fr),h))
    for i,f in enumerate(fr): s.paste(f,(i*w,0))
    return s
strip([eagle(i) for i in range(8)]).save(os.path.join(ROOT,'assets','eagle.png'))
strip([shark(i) for i in range(8)]+[shark(1,1),shark(3,2)]).save(os.path.join(ROOT,'assets','shark.png'))
