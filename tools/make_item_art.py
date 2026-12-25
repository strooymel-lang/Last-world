#!/usr/bin/env python3
"""Оригинальные предметы для трёх уровней графики: кирка, топор, копьё, лук, стрела, молоток.
Все предметы нарисованы «вверх»: рукоять внизу, рабочая часть наверху. Холст в единицах 64x64."""
import random
from PIL import Image, ImageDraw, ImageFilter

SS = 4
NAMES = ["pickaxe", "axe", "spear", "bow", "arrow", "hammer"]
CELL = [16, 32, 64]

class Pen:
    def __init__(self, tier):
        self.tier = tier
        self.k = SS * CELL[tier] / 64.0
        self.im = Image.new("RGBA", (CELL[tier] * SS,) * 2)
        self.d = ImageDraw.Draw(self.im)
    def pts(self, p):
        return [(x * self.k, y * self.k) for x, y in p]
    def poly(self, p, c):
        self.d.polygon(self.pts(p), fill=c)
    def line(self, p, c, w):
        # на маленьком наборе тонкие детали утолщаются, чтобы силуэт читался
        w = w * (1.7 if self.tier == 0 else 1.0)
        q = self.pts(p)
        self.d.line(q, fill=c, width=max(1, int(w * self.k)), joint="curve")
        for x, y in (q[0], q[-1]):
            r = w * self.k / 2
            self.d.ellipse([x - r, y - r, x + r, y + r], fill=c)
    def done(self):
        im = self.im
        # тёмный контур
        a = im.getchannel("A")
        grow = a.filter(ImageFilter.MaxFilter(2 * int([1.0, 0.85, 0.7][self.tier] * SS) + 1))
        out = Image.new("RGBA", im.size, (38, 24, 20, 0))
        out.putalpha(grow.point(lambda v: int(v * 0.92)))
        out.alpha_composite(im)
        return out.resize((CELL[self.tier],) * 2, Image.LANCZOS)

WOOD = (156, 103, 54, 255)
WOOD_D = (104, 66, 36, 255)
WOOD_L = (201, 147, 86, 255)
IRON = (176, 190, 200, 255)
IRON_D = (105, 118, 132, 255)
IRON_L = (232, 242, 248, 255)
WRAP = (126, 52, 36, 255)
GOLD = (219, 171, 76, 255)

def shaft(p, a, b, w=6.0):
    p.line([a, b], WOOD, w)
    if p.tier >= 1:
        p.line([(a[0] + w * .22, a[1]), (b[0] + w * .22, b[1])], WOOD_D, w * .3)
        p.line([(a[0] - w * .24, a[1]), (b[0] - w * .24, b[1])], WOOD_L, w * .2)
    if p.tier == 2:
        rnd = random.Random(int(a[1]))
        for i in range(9):
            t = rnd.random()
            x = a[0] + (b[0] - a[0]) * t + rnd.uniform(-1.4, 1.4)
            y = a[1] + (b[1] - a[1]) * t
            p.line([(x, y), (x + rnd.uniform(-.4, .4), y + rnd.uniform(2, 5))], WOOD_D, .7)

def grip(p, y0, y1, x=32):
    if p.tier == 0:
        return
    y = y0
    while y < y1:
        p.line([(x - 3.6, y + 2), (x + 3.6, y)], WRAP, 2.6)
        y += 3.6

def pickaxe(p):
    shaft(p, (32, 60), (32, 14))
    grip(p, 46, 58)
    head = [(5, 27), (12, 17), (22, 11), (32, 9), (42, 11), (52, 17), (59, 27), (49, 21), (40, 18), (32, 18), (24, 18), (15, 21)]
    p.poly(head, IRON)
    if p.tier >= 1:
        p.line([(10, 21), (22, 13), (32, 11), (42, 13), (54, 21)], IRON_L, 1.8)
        p.line([(16, 20), (32, 17), (48, 20)], IRON_D, 1.8)
        p.poly([(27, 8), (37, 8), (37, 20), (27, 20)], IRON_D)
    if p.tier == 2:
        for x in (29.5, 34.5):
            p.line([(x, 14), (x, 14)], GOLD, 2.4)

def axe(p):
    shaft(p, (30, 61), (33, 8))
    grip(p, 46, 59, 30.6)
    p.poly([(33, 10), (44, 8), (53, 5), (58, 17), (57, 29), (51, 36), (44, 28), (32, 25)], IRON)
    p.poly([(33, 11), (24, 13), (24, 23), (33, 24)], IRON_D)
    if p.tier >= 1:
        p.line([(53, 7), (57, 18), (56, 29), (51, 34)], IRON_L, 2.6)
        p.line([(34, 23), (44, 26), (50, 33)], IRON_D, 1.8)
    if p.tier == 2:
        p.line([(38, 14), (47, 17), (40, 21), (38, 14)], IRON_D, 1.1)
        p.line([(29, 17), (29, 17)], GOLD, 3)

def spear(p):
    shaft(p, (32, 63), (32, 18), 4.6)
    p.poly([(32, 0), (40, 13), (35, 21), (29, 21), (24, 13)], IRON)
    if p.tier >= 1:
        p.poly([(32, 0), (32, 21), (29, 21), (24, 13)], IRON_L)
        p.line([(32, 4), (32, 19)], IRON_D, 1.2)
        grip(p, 21, 27)
    if p.tier == 2:
        p.poly([(29, 27), (19, 36), (23, 29), (29, 24)], (168, 46, 40, 255))
        p.line([(28.5, 21.5), (35.5, 21.5)], GOLD, 2.2)
        grip(p, 40, 50)

def bow(p):
    limb = [(27, 3), (37, 9), (43, 19), (44, 32), (43, 45), (37, 55), (27, 61)]
    p.line(limb, WOOD, 5.6)
    p.line([(27, 3), (24, 32), (27, 61)], (233, 225, 204, 255), 1.3)
    if p.tier >= 1:
        p.line([(x + 1.4, y) for x, y in limb], WOOD_D, 1.6)
        p.line([(x - 1.5, y) for x, y in limb[1:-1]], WOOD_L, 1.1)
        p.line([(44, 26), (44, 38)], WRAP, 6.6)
    if p.tier == 2:
        for y in (28, 32, 36):
            p.line([(41, y + 1.4), (47, y - .6)], GOLD, 1)
        for end in (limb[0], limb[-1]):
            p.line([end, end], IRON_L, 4)

def arrow(p):
    p.line([(32, 58), (32, 12)], WOOD_L, 3.4)
    p.poly([(32, 1), (38, 14), (32, 11), (26, 14)], IRON)
    red = (188, 58, 46, 255)
    feather = (236, 232, 222, 255)
    p.poly([(32, 44), (41, 54), (40, 63), (32, 55)], feather)
    p.poly([(32, 44), (23, 54), (24, 63), (32, 55)], red if p.tier else feather)
    if p.tier >= 1:
        p.line([(32, 1), (32, 11)], IRON_L, 1.2)
        p.line([(33, 56), (33, 14)], WOOD_D, 1)
    if p.tier == 2:
        p.line([(29, 15), (35, 15)], WRAP, 2.4)
        for y in (50, 54, 58):
            p.line([(32, y - 4), (39, y)], (170, 160, 150, 255), .7)
            p.line([(32, y - 4), (25, y)], (120, 30, 26, 255), .7)

def hammer(p):
    shaft(p, (32, 61), (32, 18))
    grip(p, 47, 59)
    p.poly([(14, 8), (48, 8), (50, 10), (50, 24), (48, 26), (14, 26)], IRON)
    p.poly([(9, 10), (15, 10), (15, 24), (9, 24)], IRON_D)
    if p.tier >= 1:
        p.line([(16, 11), (47, 11)], IRON_L, 2.4)
        p.line([(16, 23), (47, 23)], IRON_D, 2.6)
        p.line([(32, 9), (32, 25)], IRON_D, 5)
    if p.tier == 2:
        for x in (22, 42):
            p.line([(x, 17), (x, 17)], GOLD, 3)

for tier in range(3):
    sheet = Image.new("RGBA", (CELL[tier] * len(NAMES), CELL[tier]))
    for i, name in enumerate(NAMES):
        pen = Pen(tier)
        globals()[name](pen)
        sheet.paste(pen.done(), (i * CELL[tier], 0))
    sheet.save("assets/items_%d.png" % tier)
