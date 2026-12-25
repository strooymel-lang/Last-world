#!/usr/bin/env python3
"""Поля трёх уровней графики: почва (лето и мёрзлая), всходы, колосья, стерня и сено.
Единицы — пиксели мира; лист 192x160: почвы 96x64, ниже восемь кустиков 24x32."""
import math, random
from PIL import Image, ImageDraw

SCALE = [1, 2, 3]
SS = 4

class Pen:
    def __init__(self, tier):
        self.t = tier
        self.k = SCALE[tier] * SS
        self.im = Image.new("RGBA", (192 * self.k, 160 * self.k))
        self.d = ImageDraw.Draw(self.im)
        self.o = (0, 0)
    def at(self, p):
        return ((p[0] + self.o[0]) * self.k, (p[1] + self.o[1]) * self.k)
    def rect(self, x, y, w, h, c):
        self.d.rectangle([self.at((x, y)), (self.at((x + w, y + h))[0] - 1, self.at((x + w, y + h))[1] - 1)], fill=c)
    def line(self, pts, c, w):
        self.d.line([self.at(p) for p in pts], fill=c, width=max(1, int(w * self.k)), joint="curve")
    def oval(self, x, y, rx, ry, c):
        a, b = self.at((x - rx, y - ry)), self.at((x + rx, y + ry))
        self.d.ellipse([a, b], fill=c)
    def leaf(self, a, b, w, c):
        mx, my = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2
        dx, dy = b[0] - a[0], b[1] - a[1]
        n = math.hypot(dx, dy) or 1
        px, py = -dy / n * w, dx / n * w
        self.d.polygon([self.at(a), self.at((mx + px, my + py)), self.at(b), self.at((mx - px, my - py))], fill=c)

def soil(p, winter):
    t, rnd = p.t, random.Random(41)
    edge = (74, 48, 34, 255)
    base = (112, 78, 52, 255) if not winter else (128, 117, 112, 255)
    dark = (83, 56, 39, 255) if not winter else (103, 96, 98, 255)
    light = (141, 102, 68, 255) if not winter else (188, 191, 200, 255)
    p.rect(1, 3, 94, 59, edge)
    p.rect(3, 5, 90, 55, base)
    for row in range(4):
        y = 9 + row * 14
        p.rect(3, y + 5, 90, 4, dark)
        p.rect(3, y + 2, 90, 1.5 if t else 2, light)
    grain = [0, 260, 620][t]
    for i in range(grain):
        x, y = rnd.uniform(4, 92), rnd.uniform(6, 59)
        c = rnd.choice([dark, light, (96, 66, 45, 255) if not winter else (150, 150, 160, 255)])
        p.oval(x, y, rnd.uniform(.4, 1.3 if t == 1 else 1.1), rnd.uniform(.3, .9), c)
    if winter:
        snow = (226, 232, 240, 255)
        for i in range([14, 34, 70][t]):
            row = rnd.randrange(4)
            p.oval(rnd.uniform(8, 88), 11 + row * 14 + rnd.uniform(-1, 1.5), rnd.uniform(2, 6), rnd.uniform(.7, 1.8), snow)
    # низкая изгородь по краям
    post, hi = (120, 80, 46, 255), (176, 124, 74, 255)
    for x in range(4, 96, 11):
        for y in (1, 57):
            p.rect(x - 1.5, y, 3, 6, post)
            if t:
                p.rect(x - 1.5, y, 1, 6, hi)
            if winter:
                p.oval(x, y, 2.4, 1.4, (232, 238, 246, 255))
    for y in (3, 59):
        p.rect(2, y, 92, 1.6, post)

GREEN = [(63, 122, 48, 255), (96, 158, 58, 255), (139, 192, 78, 255)]
TURN = [(128, 134, 48, 255), (171, 164, 58, 255), (212, 196, 82, 255)]
GOLD = [(158, 112, 36, 255), (214, 164, 52, 255), (250, 213, 105, 255)]

def plant(p, stage):
    t = p.t
    rnd = random.Random(7 + stage)
    base = 30
    if stage == 0:  # посеянные зёрна в лунках
        for x, y in ((7, 29), (12, 30.5), (17, 29), (10, 27), (15, 27.5))[: [3, 4, 5][t]]:
            p.oval(x, y + .5, 2.2, 1.1, (70, 46, 32, 255))
            p.oval(x, y, 1.3, 1.0, (222, 190, 112, 255))
        return
    count = [3, 5, 8][t]
    height = [0, 6, 13, 19, 23][stage]
    pal = [GREEN, GREEN, GREEN, TURN, GOLD][stage]
    for i in range(count):
        u = (i + .5) / count * 2 - 1
        x0 = 12 + u * 4.5 + rnd.uniform(-.8, .8)
        h = height * rnd.uniform(.82, 1.08)
        lean = u * (2.5 + stage * .5) + rnd.uniform(-1.2, 1.2)
        tip = (x0 + lean, base - h)
        c = pal[1 if i % 2 else 0]
        if stage == 1:
            p.leaf((x0, base), tip, [1.5, 1.2, 1.0][t], pal[1 + i % 2])
            continue
        p.line([(x0, base), (x0 + lean * .35, base - h * .6), tip], c, [1.7, 1.25, .85][t])
        if t:
            p.leaf((x0 + lean * .2, base - h * .3), (x0 + lean * .2 + (4 if i % 2 else -4), base - h * .55), 1.0, pal[0])
        if stage >= 3:
            ear = 5.0 if stage == 3 else 7.0
            top = (tip[0] + lean * .12, tip[1] - ear * .35)
            bottom = (tip[0] - lean * .06, tip[1] + ear * .65)
            p.leaf(bottom, top, [2.0, 1.7, 1.35][t], pal[1])
            if t:
                for k in range(3 if t == 1 else 4):
                    q = (k + .5) / (3 if t == 1 else 4)
                    y = bottom[1] + (top[1] - bottom[1]) * q
                    xx = bottom[0] + (top[0] - bottom[0]) * q
                    for side in (-1, 1):
                        p.oval(xx + side * .9, y, .8, 1.1, pal[2])
            if t == 2 and stage == 4:
                for side in (-1, 0, 1):
                    p.line([top, (top[0] + side * 2.6, top[1] - 4)], pal[2], .35)

def stubble(p):
    rnd = random.Random(3)
    for i in range([5, 9, 15][p.t]):
        x = rnd.uniform(5, 19)
        y = rnd.uniform(27, 31)
        p.line([(x, y), (x + rnd.uniform(-1, 1), y - rnd.uniform(3, 6))], rnd.choice(GOLD[:2]), [1.6, 1.2, .9][p.t])

def hay(p, snow):
    t, rnd = p.t, random.Random(11)
    p.oval(12, 30, 9, 2.4, (58, 40, 26, 110))
    p.d.polygon([p.at(q) for q in ((3, 30), (6, 19), (9, 13), (12, 11), (15, 13), (18, 19), (21, 30))], fill=GOLD[1])
    for i in range([5, 16, 36][t]):
        x = rnd.uniform(5, 19)
        y = rnd.uniform(16, 29)
        p.line([(x, y), (x + (x - 12) * .25, y + rnd.uniform(2, 4))], rnd.choice([GOLD[0], GOLD[2]]), [1.3, .9, .6][t])
    p.line([(6, 22), (12, 23.5), (18, 22)], (126, 74, 38, 255), 1.8)
    if t:
        for dx in (-3, 0, 3):
            p.line([(12, 12), (12 + dx * 1.6, 8 - abs(dx) * -.3)], GOLD[2], .7)
    if snow:
        p.oval(12, 14, 5.5, 3, (233, 239, 247, 255))
        p.oval(12, 30, 8, 1.8, (233, 239, 247, 255))

for tier in range(3):
    p = Pen(tier)
    soil(p, False)
    p.o = (0, 64)
    soil(p, True)
    for i in range(8):
        p.o = (i * 24, 128)
        if i < 5:
            plant(p, i)
        elif i == 5:
            stubble(p)
        else:
            hay(p, i == 7)
    out = p.im.resize((192 * SCALE[tier], 160 * SCALE[tier]), Image.LANCZOS)
    out.save("assets/farm_%d.png" % tier)
