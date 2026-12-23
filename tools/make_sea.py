"""Pixel-art fish and dolphin sheets (8 swim frames, facing right). Run from project root."""
import math
import numpy as np
from PIL import Image,ImageDraw
INK=(30,30,44,255)

def outline(im):
    a=np.array(im)
    m=a[...,3]>0
    p=np.pad(m,1)
    ring=(p[:-2,1:-1]|p[2:,1:-1]|p[1:-1,:-2]|p[1:-1,2:])&~m
    a[ring]=INK
    return Image.fromarray(a)

def fish(k):
    im=Image.new('RGBA',(28,18));d=ImageDraw.Draw(im)
    w=round(2*math.sin(k/8*math.tau))
    d.polygon([(8,9),(2,4+w),(4,9+w//2),(2,14+w)],fill=(214,122,52,255))
    d.polygon([(12,6),(15,2),(19,6)],fill=(214,122,52,255))
    d.ellipse((6,5,24,13),fill=(240,156,66,255))
    d.line([(9,11),(20,12)],fill=(250,214,150,255),width=2)
    d.line([(9,6),(20,6)],fill=(190,100,50,255))
    d.line([(14,7),(13,9),(14,11)],fill=(190,100,50,255))
    d.polygon([(14,10),(11,14+w//2),(16,12)],fill=(214,122,52,255))
    d.rectangle((19,7,20,8),fill=(255,255,255,255));d.point((20,8),fill=INK)
    d.point((23,10),fill=INK)
    return outline(im)

def dolphin(k):
    im=Image.new('RGBA',(56,32));d=ImageDraw.Draw(im)
    w=round(3*math.sin(k/8*math.tau))
    body=(104,146,190,255);dark=(72,108,152,255);belly=(206,226,238,255)
    d.polygon([(13,16+w//2),(3,9+w),(7,17+w),(3,24+w),(13,20+w//2)],fill=dark)
    d.polygon([(10,16+w//2),(20,11),(32,9),(41,12),(46,16),(53,19),(52,21),(44,22),(32,25),(20,23),(10,20+w//2)],fill=body)
    d.polygon([(25,10),(28,3),(31,5),(34,10)],fill=dark)
    d.polygon([(14,20),(24,21),(34,21),(46,20),(52,20),(44,22),(32,25),(20,23)],fill=belly)
    d.line([(16,15),(28,11),(38,12)],fill=(150,190,224,255),width=2)
    d.polygon([(31,20),(27,28+w//3),(37,23)],fill=dark)
    d.rectangle((42,16,43,17),fill=INK);d.point((42,16),fill=(255,255,255,255))
    d.line([(46,20),(51,20)],fill=dark)
    return outline(im)

for name,fn,w,h in (('sea_fish',fish,28,18),('sea_dolphin',dolphin,56,32)):
    sheet=Image.new('RGBA',(w*8,h))
    for k in range(8): sheet.paste(fn(k),(k*w,0))
    sheet.save('assets/'+name+'.png')
