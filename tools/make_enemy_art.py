#!/usr/bin/env python3
"""Противники трёх уровней графики. Кадр 48x48 игровых точек, ноги в (24,44), смотрят вправо.
Кадры: 0 стоит, 1..8 шаг, 9 замах, 10 удар. Ряды: elf, dwarf, bow, pike, rider, giant, bandit.
Низкая - крупные плоские формы 1x; Средняя - 2x, два тона и детали; Ультра - 3x, объём, фактура, блики."""
import math
from PIL import Image, ImageDraw

FW, FH, FX, FY = 48, 48, 24, 44
KINDS = ["elf", "dwarf", "bow", "pike", "rider", "giant", "bandit"]
FRAMES = 11
OUTLINE = (26, 18, 18, 255)

def shade(c, k):
    return tuple(max(0, min(255, int(v * k))) for v in c[:3]) + (255,)

def col(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,)

class Pen:
    def __init__(self, tier):
        self.tier = tier
        self.s = tier + 1
        self.ss = 1 if tier == 0 else 4
        self.k = self.s * self.ss
        self.img = Image.new("RGBA", (FW * self.k, FH * self.k), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.img)

    def P(self, pts):
        return [((FX + x) * self.k, (FY + y) * self.k) for x, y in pts]

    def poly(self, pts, c, volume=True):
        self.d.polygon(self.P(pts), fill=c)
        if self.tier and volume:
            xs = [p[0] for p in pts]; mid = (min(xs) + max(xs)) / 2
            dark = [(max(x, mid + (max(xs) - mid) * 0.35), y) for x, y in pts]
            self.d.polygon(self.P(dark), fill=shade(c, 0.78))
            if self.tier == 2:
                light = [(min(x, min(xs) + (mid - min(xs)) * 0.45), y) for x, y in pts]
                self.d.polygon(self.P(light), fill=shade(c, 1.18))

    def rect(self, x0, y0, x1, y1, c, volume=True):
        self.poly([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], c, volume)

    def oval(self, x, y, rx, ry, c, volume=True):
        box = [(FX + x - rx) * self.k, (FY + y - ry) * self.k, (FX + x + rx) * self.k, (FY + y + ry) * self.k]
        self.d.ellipse(box, fill=c)
        if self.tier and volume:
            self.d.chord(box, -60, 110, fill=shade(c, 0.8))
            if self.tier == 2:
                self.d.ellipse([(FX + x - rx * 0.65) * self.k, (FY + y - ry * 0.7) * self.k, (FX + x - rx * 0.1) * self.k, (FY + y - ry * 0.15) * self.k], fill=shade(c, 1.22))

    def line(self, pts, c, w):
        self.d.line(self.P(pts), fill=c, width=max(1, int(round(w * self.k))), joint="curve")

    def done(self):
        img = self.img
        if self.ss > 1:
            img = img.resize((FW * self.s, FH * self.s), Image.LANCZOS)
        a = img.split()[3].point(lambda v: 255 if v > 110 else 0)
        out = Image.new("RGBA", img.size, (0, 0, 0, 0))
        r = 1 if self.tier < 2 else 2
        for dx in range(-r, r + 1):
            for dy in range(-r, r + 1):
                if dx * dx + dy * dy <= r * r + 0.5 and (dx or dy):
                    out.paste(Image.new("RGBA", img.size, OUTLINE), (dx, dy), a)
        solid = img.copy(); solid.putalpha(a)
        out.alpha_composite(solid)
        return out

def legs(p, step, c, boot, h=9, w=3.4, spread=2.6):
    for side, phase in ((-1, 0.0), (1, math.pi)):
        sw = 0 if step is None else math.sin(step + phase)
        lift = 0 if step is None else max(0, math.cos(step + phase)) * 2.0
        hip = (side * spread * 0.7, -h)
        foot = (side * spread * 0.5 + sw * 3.6, -lift)
        p.line([hip, foot], c, w)
        p.rect(foot[0] - 1.8, foot[1] - 2.2, foot[0] + 2.6, foot[1], boot, False)

def face(p, x, y, r, skin):
    p.oval(x, y, r, r, skin)
    p.rect(x + r * 0.25, y - r * 0.2, x + r * 0.25 + (1.0 if p.tier < 2 else 0.8), y + r * 0.2, col("2a1c18"), False)

def bow(p, x, y, pull, c):
    p.line([(x, y - 9), (x + 3.5, y - 5), (x + 4.5, y), (x + 3.5, y + 5), (x, y + 9)], c, 1.6)
    p.line([(x, y - 9), (x - pull, y), (x, y + 9)], col("eae6da"), 0.55)
    if pull > 1:
        p.line([(x - pull, y), (x + 7, y)], col("caa46a"), 1.0)
        p.poly([(x + 7, y - 1.8), (x + 10, y), (x + 7, y + 1.8)], col("c9d2dc"), False)

def elf(p, step, attack, bob):
    y = bob
    if p.tier: p.poly([(-5, -20 + y), (-9, -6 + y), (-2, -8 + y)], col("23553c"))
    legs(p, step, col("3f4a30"), col("5a3d26"), 9, 3.0)
    p.poly([(-4.5, -20 + y), (4.5, -20 + y), (5, -8 + y), (-5, -8 + y)], col("37764d"))
    p.rect(-5, -12 + y, 5, -10 + y, col("8a6434"))
    if p.tier:
        p.line([(-3.5, -20 + y), (3, -11 + y)], col("6b4a28"), 1.2)
        for i in range(3): p.line([(-6 + i, -23 + y), (-8 + i, -28 + y)], col("e8e0c8"), 0.8)
    face(p, 0.5, -25 + y, 4.6, col("edc59a"))
    p.poly([(-5, -27 + y), (-1, -31.5 + y), (5, -28.5 + y), (1, -27 + y), (-2, -21 + y), (-6, -18 + y)], col("e6d07a"))
    p.poly([(-4.6, -26 + y), (-9, -28.5 + y), (-4, -23.5 + y)], col("edc59a"), False)
    if p.tier == 2:
        p.line([(-4, -28 + y), (3, -29.5 + y)], col("7fbf6a"), 1.1)
        for i in range(4): p.line([(-4 + i, -28 + y), (-6 + i, -20 + y)], col("fff0a8"), 0.35)
    pull = 0 if attack is None else (7 if attack == 0 else 1)
    bow(p, 6.5, -15 + y, pull, col("8c5a2c"))
    p.line([(1, -18 + y), (7 - pull * 0.6, -15 + y)], col("edc59a"), 2.0)

def dwarf(p, step, attack, bob):
    y = bob
    legs(p, step, col("4a3426"), col("2e2018"), 6, 4.0, 3.2)
    p.poly([(-7, -16 + y), (7, -16 + y), (7.5, -5 + y), (-7.5, -5 + y)], col("7c4634"))
    p.rect(-7.5, -8 + y, 7.5, -6 + y, col("d8a840"))
    face(p, 1, -19 + y, 5.2, col("e3ab80"))
    p.poly([(-4, -18 + y), (7, -18 + y), (5, -12 + y), (2, -6.5 + y), (-2, -11 + y)], col("c4622a"))
    if p.tier:
        for i in range(4): p.line([(-2 + i * 2, -17 + y), (0 + i * 1.5, -10 + y)], col("e58a46"), 0.6)
    p.oval(1, -23 + y, 6.2, 4.4, col("8d939f"))
    p.rect(-6, -23 + y, 8, -21 + y, col("666c78"))
    for sx in (-1, 1):
        p.poly([(1 + sx * 5, -24 + y), (1 + sx * 10, -28 + y), (1 + sx * 8, -22 + y)], col("e8dcc0"), False)
    if p.tier == 2:
        for i in range(-4, 7, 3): p.oval(i, -22 + y, 0.7, 0.7, col("ffe8a0"), False)
        p.line([(-7, -15 + y), (7, -15 + y)], col("a8703c"), 0.6)
    hand = (6, -11 + y)
    head = (11, -21 + y) if attack is None else ((-6, -30 + y) if attack == 0 else (15, -5 + y))
    p.line([hand, head], col("6e4420"), 2.4)
    p.oval(head[0], head[1], 4.0, 4.0, col("8a5a2e"))
    if p.tier:
        for dx, dy in ((-2, -1), (2, 1), (0, 2.5)): p.oval(head[0] + dx, head[1] + dy, 0.8, 0.8, col("d5d8de"), False)
    p.oval(hand[0], hand[1], 2.0, 2.0, col("e3ab80"))

def soldier_body(p, y, tunic, trim):
    p.poly([(-5, -20 + y), (5, -20 + y), (6, -8 + y), (-6, -8 + y)], tunic)
    p.rect(-6, -11 + y, 6, -9 + y, col("3a2a1e"))
    if p.tier:
        p.poly([(-6, -20 + y), (-1, -21 + y), (-2, -16 + y), (-6.5, -15 + y)], trim)
        p.line([(0, -20 + y), (0, -12 + y)], trim, 0.8)
    if p.tier == 2:
        for i in range(5):
            p.line([(-5, -18 + y + i * 1.6), (5, -18 + y + i * 1.6)], shade(tunic, 0.62), 0.35)

def bow_man(p, step, attack, bob):
    y = bob
    if p.tier:
        p.rect(-9, -21 + y, -5, -10 + y, col("5c3b22"))
        for i in range(3): p.line([(-8.5 + i * 1.4, -21 + y), (-9.5 + i * 1.4, -26 + y)], col("d9d0bc"), 0.8)
    legs(p, step, col("34303a"), col("241a14"))
    soldier_body(p, y, col("7a2f34"), col("b8a070"))
    face(p, 0.5, -25 + y, 4.6, col("d8a880"))
    p.poly([(-5.5, -22 + y), (-5, -29 + y), (0, -32.5 + y), (5.5, -28.5 + y), (3, -27.5 + y), (-1.5, -27 + y)], col("8c3138"))
    if p.tier: p.rect(-1, -23.5 + y, 5, -21.5 + y, col("3c2a2a"))
    pull = 0 if attack is None else (7 if attack == 0 else 1)
    bow(p, 7, -15 + y, pull, col("5a3418"))
    p.line([(2, -18 + y), (7.5 - pull * 0.7, -15 + y)], col("d8a880"), 2.0)

def pike_man(p, step, attack, bob):
    y = bob
    legs(p, step, col("2c2c34"), col("201812"))
    soldier_body(p, y, col("575d6c"), col("9aa3b4"))
    face(p, 0.5, -25 + y, 4.6, col("d8a880"))
    p.oval(0.3, -28 + y, 5.6, 3.6, col("8a92a2"))
    p.rect(-6, -28 + y, 6.6, -26.4 + y, col("606878"))
    if p.tier:
        p.line([(0.3, -31.6 + y), (0.3, -34 + y)], col("b23c36"), 1.8)
        p.rect(1.6, -27 + y, 2.6, -22.5 + y, col("8a92a2"), False)
    reach = 0 if attack is None else (-6 if attack == 0 else 8)
    a, b = (-10 + reach, -9 + y), (16 + reach, -20 + y)
    if attack == 1: a, b = (-4, -13 + y), (22, -14 + y)
    p.line([a, b], col("7a522c"), 1.7)
    dx, dy = b[0] - a[0], b[1] - a[1]; n = math.hypot(dx, dy); ux, uy = dx / n, dy / n
    p.poly([(b[0] - uy * 2.4, b[1] + ux * 2.4), (b[0] + ux * 6, b[1] + uy * 6), (b[0] + uy * 2.4, b[1] - ux * 2.4)], col("d3dae4"), p.tier > 0)
    p.oval(3, -13 + y, 2.0, 2.0, col("d8a880"))
    p.oval(-5, -14 + y, 5.0, 6.4, col("6a2c2c"))
    p.oval(-5, -14 + y, 1.7, 1.9, col("c8b070"))
    if p.tier == 2:
        for i in range(6):
            t = i * math.pi / 3
            p.oval(-5 + math.cos(t) * 3.6, -14 + math.sin(t) * 4.8, 0.6, 0.6, col("e6e0cc"), False)

def rider(p, step, attack, bob):
    y = bob
    horse, mane = col("3a302c"), col("17110f")
    for x, phase in ((-10, 0.0), (-6, math.pi), (7, math.pi * 0.5), (11, math.pi * 1.5)):
        sw = 0 if step is None else math.sin(step + phase)
        lift = 0 if step is None else max(0, math.cos(step + phase)) * 2.6
        p.line([(x, -13), (x + sw * 3.8, -lift)], horse, 2.8)
        p.rect(x + sw * 3.8 - 1.8, -2 - lift, x + sw * 3.8 + 2.0, -lift, mane, False)
    p.poly([(-13, -18 + y), (-19, -12 + y), (-17, -6 + y), (-13, -13 + y)], mane)
    p.oval(-1, -15 + y, 13.5, 7.0, horse)
    p.poly([(7, -20 + y), (14, -31 + y), (18, -29 + y), (13, -14 + y)], horse)
    p.poly([(13, -33 + y), (19, -32 + y), (23, -25 + y), (19, -23 + y), (13, -28 + y)], horse)
    p.poly([(14, -32 + y), (15, -36 + y), (17, -32 + y)], horse, False)
    p.line([(7, -21 + y), (14, -33 + y)], mane, 2.6)
    p.rect(19, -29 + y, 20, -28 + y, col("d84830"), False)
    if p.tier:
        p.poly([(-9, -20 + y), (5, -20 + y), (7, -10 + y), (-10, -10 + y)], col("5c2028"))
        p.line([(-10, -10 + y), (7, -10 + y)], col("c8a050"), 1.0)
        p.line([(19, -26 + y), (4, -24 + y)], col("8a6030"), 0.8)
    if p.tier == 2:
        for i in range(5): p.line([(9 + i * 1.2, -24 - i * 2 + y), (6 + i * 1.2, -21 - i * 2 + y)], mane, 0.8)
    p.line([(-1, -20 + y), (2, -11 + y)], col("26222a"), 3.2)
    p.poly([(-6, -32 + y), (3, -32 + y), (4, -20 + y), (-6, -20 + y)], col("23222c"))
    if p.tier: p.poly([(-5, -31 + y), (-12, -22 + y), (-6, -20 + y)], col("4a1c24"))
    p.oval(-1, -36 + y, 4.6, 4.8, col("3c404c"))
    p.rect(0, -37 + y, 3.6, -35.4 + y, col("e0603c"), False)
    if p.tier:
        p.poly([(-4, -40 + y), (-1, -44 + y), (1, -40 + y)], col("8a2c30"))
    tip = (13, -44 + y) if attack is None else ((-8, -46 + y) if attack == 0 else (22, -16 + y))
    p.line([(1, -26 + y), tip], col("c4ccd8"), 1.8)
    p.oval(1, -26 + y, 2.0, 2.0, col("c89878"))
    p.line([(-1, -28 + y), (3, -24 + y)], col("8a6a30"), 1.2)

def giant(p, step, attack, bob):
    y = bob
    legs(p, step, col("5a3a2a"), col("2a1c14"), 11, 6.0, 5.0)
    p.poly([(-12, -28 + y), (12, -28 + y), (11, -9 + y), (-11, -9 + y)], col("8a5a48"))
    p.rect(-11, -14 + y, 11, -11 + y, col("4a3020"))
    p.oval(0, -12.5 + y, 2.6, 2.4, col("d8a840"))
    for sx in (-1, 1): p.oval(sx * 12, -25 + y, 5.0, 4.4, col("737985"))
    face(p, 2, -32 + y, 6.6, col("d89870"))
    p.poly([(-5, -31 + y), (10, -31 + y), (8, -22 + y), (3, -15 + y), (-2, -22 + y)], col("b85420"))
    p.oval(2, -37 + y, 7.6, 4.6, col("777d89"))
    for sx in (-1, 1): p.poly([(2 + sx * 6, -38 + y), (2 + sx * 13, -43 + y), (2 + sx * 10, -35 + y)], col("ded2b8"), False)
    if p.tier:
        for i in range(5): p.line([(-3 + i * 2.4, -29 + y), (0 + i * 1.6, -20 + y)], col("de7c38"), 0.8)
        for sx in (-1, 1):
            p.oval(sx * 12, -25 + y, 1.2, 1.2, col("d8dce4"), False)
            p.line([(sx * 3, -26 + y), (sx * 10, -16 + y)], col("5c4030"), 1.4)
    if p.tier == 2:
        for i in range(-8, 9, 4): p.oval(i, -12.5 + y, 0.8, 0.8, col("ffe8a8"), False)
        for i in range(4): p.line([(-10, -24 + y + i * 2.4), (10, -24 + y + i * 2.4)], col("6e4434"), 0.5)
    hand = (10, -17 + y)
    head = (17, -34 + y) if attack is None else ((-12, -40 + y) if attack == 0 else (19, -6 + y))
    p.line([hand, head], col("6a4020"), 3.2)
    p.rect(head[0] - 5.5, head[1] - 4.5, head[0] + 5.5, head[1] + 4.5, col("8b909c"))
    if p.tier:
        p.rect(head[0] - 5.5, head[1] - 1.2, head[0] + 5.5, head[1] + 1.2, col("5a606c"), False)
    if p.tier == 2:
        p.line([(head[0] - 4.5, head[1] - 3.4), (head[0] + 3, head[1] - 3.4)], col("dfe4ee"), 0.6)
    p.oval(hand[0], hand[1], 3.0, 3.0, col("d89870"))

def bandit(p, step, attack, bob):
    y = bob
    if p.tier: p.oval(-8, -15 + y, 5.0, 6.0, col("9a7a4a"))
    legs(p, step, col("2a2830"), col("1c140e"))
    p.poly([(-5, -20 + y), (4, -20 + y), (7, -5 + y), (-7, -5 + y)], col("3c3648"))
    p.rect(-6, -11 + y, 6, -9 + y, col("6a4a28"))
    face(p, 1, -24.5 + y, 4.6, col("d0a078"))
    p.poly([(-3, -23.5 + y), (6, -23.5 + y), (4, -19.5 + y)], col("7a2a2a"))
    p.poly([(-6, -20 + y), (-5, -29 + y), (0, -32.5 + y), (6, -28 + y), (2, -27 + y), (-2, -26 + y)], col("2c2838"))
    if p.tier == 2:
        p.line([(-4, -18 + y), (4, -8 + y)], col("b89050"), 0.9)
        p.oval(-9, -18 + y, 1.4, 1.4, col("ffd860"), False)
    hand = (6, -14 + y) if attack is None else ((-6, -26 + y) if attack == 0 else (10, -16 + y))
    p.line([(1, -18 + y), hand], col("3c3648"), 2.8)
    p.oval(hand[0], hand[1], 2.4, 2.4, col("b83820"))
    p.line([(hand[0], hand[1] - 2), (hand[0] + 2, hand[1] - 5)], col("ffd050"), 0.9)

DRAW = {"elf": elf, "dwarf": dwarf, "bow": bow_man, "pike": pike_man, "rider": rider, "giant": giant, "bandit": bandit}

for tier in range(3):
    s = tier + 1
    sheet = Image.new("RGBA", (FW * FRAMES * s, FH * len(KINDS) * s), (0, 0, 0, 0))
    for row, kind in enumerate(KINDS):
        for f in range(FRAMES):
            p = Pen(tier)
            step = (f - 1) * math.tau / 8 if 1 <= f <= 8 else None
            attack = 0 if f == 9 else (1 if f == 10 else None)
            bob = 0 if step is None else -abs(math.sin(step)) * 1.0
            DRAW[kind](p, step, attack, bob)
            sheet.alpha_composite(p.done(), (f * FW * s, row * FH * s))
    sheet.save("assets/enemies_%d.png" % tier)
    print(tier, sheet.size)
