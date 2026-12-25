#!/usr/bin/env python3
"""Загон трёх уровней графики. Лист (в пикселях мира) 128x208: загон летний, зимний, ниже калитка закрытая и открытая."""
import random
from PIL import Image, ImageDraw

PALETTE = [
    dict(ground=(134, 108, 70), straw=(196, 164, 86), wood=(136, 92, 52), dark=(72, 46, 30), light=(176, 128, 76)),
    dict(ground=(128, 101, 66), straw=(204, 170, 90), wood=(142, 98, 56), dark=(64, 40, 28), light=(190, 140, 86)),
    dict(ground=(120, 95, 62), straw=(214, 180, 96), wood=(134, 90, 52), dark=(52, 32, 22), light=(204, 154, 98)),
]

def draw_pen(d, k, tier, top, winter, rng):
    c = PALETTE[tier]
    def R(x0, y0, x1, y1, fill): d.rectangle([x0 * k, (top + y0) * k, x1 * k - 1, (top + y1) * k - 1], fill=fill)
    ground = (214, 222, 232) if winter else c["ground"]
    R(5, 10, 123, 90, ground)
    for _ in range([60, 220, 520][tier]):
        x, y = rng.uniform(7, 119), rng.uniform(13, 87)
        shade = rng.randint(-18, 18)
        col = tuple(max(0, min(255, v + shade)) for v in ground)
        R(x, y, x + [2, 1.5, 1][tier], y + [2, 1, 0.67][tier], col)
    for _ in range([14, 60, 150][tier]):
        x, y = rng.uniform(10, 112), rng.uniform(16, 84)
        col = (232, 236, 244) if winter and rng.random() < 0.5 else c["straw"]
        d.line([x * k, (top + y) * k, (x + rng.uniform(2, 6)) * k, (top + y + rng.uniform(-2, 2)) * k], fill=col, width=max(1, k // 2 + (tier == 0)))
    # кормушка с сеном
    R(14, 18, 44, 27, c["dark"]); R(15, 19, 43, 25, c["wood"])
    for i in range([5, 12, 24][tier]):
        x = 17 + i * 24.0 / [5, 12, 24][tier]
        R(x, 16 + rng.uniform(0, 3), x + [3, 2, 1][tier], 21, c["straw"])
    R(15, 27, 18, 31, c["dark"]); R(40, 27, 43, 31, c["dark"])
    # поилка
    R(94, 70, 114, 80, c["dark"]); R(96, 72, 112, 78, (196, 220, 236) if winter else (74, 138, 170))
    def post(x, y):
        R(x - 2.5, y - 14, x + 2.5, y + 2, c["dark"]); R(x - 1.5, y - 13, x + 1.5, y + 1, c["wood"])
        if tier: R(x - 1.5, y - 13, x, y + 1, c["light"])
        if winter: R(x - 2.5, y - 16, x + 2.5, y - 13, (238, 242, 250))
    def rail(x0, x1, y):
        for off in (-10, -4):
            R(x0, y + off, x1, y + off + 3, c["dark"]); R(x0, y + off, x1, y + off + 2, c["wood"])
            if tier == 2: R(x0, y + off, x1, y + off + 0.67, c["light"])
            if winter: R(x0, y + off - 1, x1, y + off, (238, 242, 250))
    rail(5, 123, 14)
    for x in range(6, 124, 19): post(x + 0.5, 14)
    for x in (5, 123):
        R(x - 1.5, 6, x + 1.5, 88, c["dark"]); R(x - 0.5, 6, x + 0.5, 88, c["wood"])
        for y in (32, 51, 70): post(x, y)
    rail(5, 48, 90); rail(80, 123, 90)
    for x in (6, 26, 47, 81, 102, 122): post(x, 90)

def gate(d, k, tier, left, top, opened):
    c = PALETTE[tier]
    def R(x0, y0, x1, y1, fill): d.rectangle([(left + x0) * k, (top + y0) * k, (left + x1) * k - 1, (top + y1) * k - 1], fill=fill)
    if opened:
        R(0, 0, 4, 18, c["dark"]); R(1, 1, 3, 17, c["light"])
        return
    for off in (6, 12): R(0, off, 32, off + 3, c["dark"]); R(0, off, 32, off + 2, c["light"])
    for x in (0, 9, 19, 29): R(x, 3, x + 3, 18, c["dark"]); R(x + 0.5, 4, x + 2, 17, c["wood"])

for tier in range(3):
    k = tier + 1
    img = Image.new("RGBA", (128 * k, 212 * k), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for n, winter in enumerate((False, True)):
        draw_pen(d, k, tier, n * 96, winter, random.Random(40 + tier))
    gate(d, k, tier, 0, 193, False)
    gate(d, k, tier, 40, 193, True)
    img.save("assets/pen_%d.png" % tier)
    if tier == 1:
        icon = img.crop((0, 0, 128 * k, 96 * k))
        g = img.crop((0, 193 * k, 32 * k, 211 * k))
        icon.alpha_composite(g, (48 * k, 74 * k))
        icon.resize((64, 48), Image.LANCZOS).save("assets/b_pen.png")
