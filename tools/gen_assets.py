#!/usr/bin/env python3
"""Генератор пиксель-арт спрайтов и звуков для «Последний мир».
Запуск: python3 tools/gen_assets.py  (нужны Pillow и numpy). Результат -> assets/
"""
import os, math, random, wave
import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "assets")
os.makedirs(OUT, exist_ok=True)


def C(h, a=255):
    h = h.lstrip('#')
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
OUTLINE = (16, 12, 18, 255)


def sidx(lum, x, y, n):
    t = lum + ((BAYER[y % 4][x % 4] / 15.0) - 0.5) * 0.30
    return max(0, min(n - 1, int(t * n)))


def new(w, h):
    return Image.new("RGBA", (w, h), (0, 0, 0, 0))


def save(img, name):
    img.save(os.path.join(OUT, name + ".png"))


def outline(img, col=OUTLINE):
    a = np.array(img)
    solid = a[..., 3] >= 200
    p = np.pad(solid, 1)
    nb = p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:]
    edge = nb & ~solid
    a[edge] = col
    return Image.fromarray(a)


def shadow(img, cx, cy, rx, ry, alpha=80):
    d = ImageDraw.Draw(img)
    d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=(0, 0, 0, alpha))


def blob(img, cx, cy, rx, ry, pal, rng, light=(-0.55, -0.8), noise=0.0, amb=0.0):
    w, h = img.size
    px = img.load()
    for y in range(h):
        for x in range(w):
            dx = (x + 0.5 - cx) / rx
            dy = (y + 0.5 - cy) / ry
            d = dx * dx + dy * dy + (rng.random() - 0.5) * noise
            if d <= 1.0:
                lum = 0.5 - 0.5 * (dx * light[0] + dy * light[1]) * 0.9 - 0.15 * d + amb
                px[x, y] = pal[sidx(lum, x, y, len(pal))]


def rect(img, x0, y0, x1, y1, c):
    px = img.load()
    w, h = img.size
    for y in range(max(0, y0), min(h, y1 + 1)):
        for x in range(max(0, x0), min(w, x1 + 1)):
            px[x, y] = c


def shaded_rect(img, x0, y0, x1, y1, pal, rng, brick=False, plank=False, lightx=True):
    px = img.load()
    w, h = img.size
    n = len(pal)
    for y in range(max(0, y0), min(h, y1 + 1)):
        for x in range(max(0, x0), min(w, x1 + 1)):
            u = (x - x0) / max(1, x1 - x0)
            v = (y - y0) / max(1, y1 - y0)
            lum = 0.62 - (u * 0.3 if lightx else 0) - v * 0.12 + (rng.random() - 0.5) * 0.18
            c = pal[sidx(lum, x, y, n)]
            if brick:
                row = (y - y0) // 4
                off = 4 if row % 2 else 0
                if (y - y0) % 4 == 3 or (x - x0 + off) % 8 == 7:
                    c = pal[max(0, sidx(lum, x, y, n) - 1)]
            if plank:
                if (x - x0) % 6 == 5:
                    c = pal[0]
            px[x, y] = c


def fill_poly(img, pts, fn):
    m = Image.new("L", img.size, 0)
    ImageDraw.Draw(m).polygon(pts, fill=255)
    mm = np.array(m)
    px = img.load()
    ys, xs = np.nonzero(mm)
    for y, x in zip(ys, xs):
        px[int(x), int(y)] = fn(int(x), int(y))


def line(img, p0, p1, c, w=1):
    ImageDraw.Draw(img).line([p0, p1], fill=c, width=w)


# ---------------- палитры ----------------
TRUNK = [C('#22150f'), C('#3a2515'), C('#573720'), C('#7a5230')]
PINE = [C('#0c1d16'), C('#12281b'), C('#1b3a25'), C('#274d30'), C('#376340')]
LEAF_G = [C('#13261a'), C('#1d3a22'), C('#2b5230'), C('#3d6c3a'), C('#5a8c48')]
LEAF_O = [C('#3e170d'), C('#6b2c12'), C('#9a4818'), C('#c87525'), C('#e8a43a')]
LEAF_R = [C('#2f0f10'), C('#551a16'), C('#7f2a1c'), C('#a9461f'), C('#cf6a2a')]
STONE = [C('#1e1f25'), C('#2f3139'), C('#454854'), C('#636774'), C('#8a8e9b')]
MOSS = [C('#1f2c1b'), C('#2e4228'), C('#41603a')]
WOOD = [C('#2b1b12'), C('#43291a'), C('#5f3d24'), C('#815633'), C('#a37446')]
PLASTER = [C('#4b4136'), C('#6b5e4d'), C('#8c7d68'), C('#b0a186'), C('#cdbf9f')]
THATCH = [C('#3c2c14'), C('#5c4420'), C('#7f6230'), C('#a58444'), C('#c8a95c')]
SHINGLE = [C('#1f1a1f'), C('#2f2630'), C('#46384a'), C('#5f4c63'), C('#7a6580')]
REDROOF = [C('#3a1612'), C('#5a231a'), C('#7c3320'), C('#a04a2a'), C('#c06a38')]


def tile(base, accents, rng, tuft=None, n=1):
    img = Image.new("RGBA", (32, 32), base)
    px = img.load()
    for y in range(32):
        for x in range(32):
            r = rng.random()
            if r < 0.22:
                px[x, y] = accents[rng.randrange(len(accents))]
    if tuft:
        for _ in range(8):
            x, y = rng.randrange(2, 30), rng.randrange(4, 30)
            c = tuft[rng.randrange(len(tuft))]
            px[x, y] = c
            px[x, y - 1] = c
            if rng.random() < 0.5:
                px[x + 1, y - 2] = c
    return img


def strip(frames):
    w = sum(f.size[0] for f in frames)
    h = max(f.size[1] for f in frames)
    s = new(w, h)
    x = 0
    for f in frames:
        s.paste(f, (x, 0))
        x += f.size[0]
    return s


# ---------------- земля ----------------
def make_terrain():
    rng = random.Random(1)
    grass = [tile(C('#31502e'), [C('#2a4628'), C('#3a5c34'), C('#284022')], random.Random(10 + i),
                  tuft=[C('#4c7440'), C('#223a1f'), C('#5a8248')]) for i in range(4)]
    save(strip(grass), "t_grass")
    dark = [tile(C('#1f3522'), [C('#192c1b'), C('#27412a'), C('#142218')], random.Random(20 + i),
                 tuft=[C('#30502f'), C('#12201a')]) for i in range(4)]
    save(strip(dark), "t_dark")
    sand = [tile(C('#8d7b55'), [C('#9c8a62'), C('#7c6b49'), C('#a89670')], random.Random(30 + i)) for i in range(4)]
    save(strip(sand), "t_sand")
    dirt = [tile(C('#4d3a27'), [C('#5a4630'), C('#3f2f1f'), C('#654f36')], random.Random(40 + i),
                 tuft=[C('#6a5a2d')]) for i in range(4)]
    save(strip(dirt), "t_dirt")
    stn = [tile(C('#3a3c44'), [C('#464954'), C('#2d2f37'), C('#52566a')], random.Random(50 + i)) for i in range(4)]
    save(strip(stn), "t_stone")
    cob = []
    for i in range(4):
        t = Image.new("RGBA", (32, 32), C('#2c2b2e'))
        r = random.Random(60 + i)
        px = t.load()
        for by in range(0, 32, 8):
            off = 8 if (by // 8) % 2 else 0
            for bx in range(-8, 32, 16):
                x0 = bx + off
                col = [C('#4a4850'), C('#3e3c44'), C('#55525c'), C('#47453d')][r.randrange(4)]
                for yy in range(by + 1, by + 7):
                    for xx in range(x0 + 1, x0 + 15):
                        if 0 <= xx < 32:
                            px[xx, yy] = col if yy > by + 1 else C('#6a6872')
        for _ in range(30):
            px[r.randrange(32), r.randrange(32)] = MOSS[r.randrange(3)]
        cob.append(t)
    save(strip(cob), "t_cobble")
    # вода: 4 кадра волн
    for name, base, hi, lo in (("t_deep", C('#122a3f'), C('#2a5878'), C('#0c1d2e')),
                               ("t_shallow", C('#245a6c'), C('#5aa0a8'), C('#1b4658'))):
        frames = []
        for f in range(4):
            t = Image.new("RGBA", (32, 32), base)
            px = t.load()
            r = random.Random(77)
            for _ in range(10):
                x, y, ln = r.randrange(32), r.randrange(32), r.randrange(3, 7)
                x = (x + f * 8) % 32
                for k in range(ln):
                    px[(x + k) % 32, y] = hi
                    if r.random() < 0.5:
                        px[(x + k) % 32, (y + 1) % 32] = lo
            frames.append(t)
        save(strip(frames), name)
    # декор
    fl = []
    for i in range(4):
        t = new(16, 16)
        r = random.Random(90 + i)
        cols = [C('#d9c46a'), C('#b04a8a'), C('#d8d8e0'), C('#c85a3a')][i]
        for _ in range(3):
            x, y = r.randrange(3, 13), r.randrange(6, 14)
            t.putpixel((x, y), cols)
            t.putpixel((x, y + 1), C('#2a5a2e'))
        fl.append(t)
    save(strip(fl), "d_flowers")
    tf = []
    for i in range(4):
        t = new(16, 16)
        r = random.Random(100 + i)
        for _ in range(5):
            x, y = r.randrange(3, 13), r.randrange(8, 15)
            c = [C('#4f7c42'), C('#3a6234'), C('#668f50')][r.randrange(3)]
            for k in range(r.randrange(3, 6)):
                t.putpixel((x + (k // 3), y - k), c)
        tf.append(t)
    save(strip(tf), "d_tuft")


# ---------------- деревья и объекты природы ----------------
def tri(img, cx, top, base, hw, pal, rng):
    px = img.load()
    w, h = img.size
    n = len(pal)
    for y in range(top, base + 1):
        t = (y - top) / max(1, base - top)
        half = hw * t + (1.5 if (y - top) % 6 == 5 else 0)
        for x in range(int(cx - half - 1), int(cx + half + 2)):
            if 0 <= x < w and 0 <= y < h and abs(x + 0.5 - cx) <= half + (rng.random() - 0.5) * 0.9:
                dx = (x + 0.5 - cx) / max(hw, 1)
                lum = 0.52 - dx * 0.5 + 0.18 * (0.5 - t) + (rng.random() - 0.5) * 0.12
                px[x, y] = pal[sidx(lum, x, y, n)]


def make_trees():
    frames = []
    for v in range(3):
        rng = random.Random(200 + v)
        img = new(40, 64)
        shadow(img, 20, 59, 11, 3)
        shaded_rect(img, 18, 46, 22, 60, TRUNK, rng)
        layers = 4
        for i in range(layers):
            top = 4 + i * 10 + (v % 2)
            tri(img, 20, top, top + 20, 7 + i * 3, PINE, rng)
        frames.append(outline(img))
    save(strip(frames), "o_pine")

    frames = []
    for v, pal in enumerate((LEAF_G, LEAF_O, LEAF_R)):
        rng = random.Random(300 + v)
        img = new(48, 64)
        shadow(img, 24, 59, 13, 3)
        shaded_rect(img, 21, 34, 27, 60, TRUNK, rng)
        rect(img, 18, 56, 20, 60, TRUNK[1]); rect(img, 28, 56, 30, 60, TRUNK[1])
        for (bx, by, rx, ry, amb) in ((14, 30, 11, 10, -0.12), (34, 30, 11, 10, -0.18), (24, 16, 15, 13, -0.02),
                                      (17, 20, 10, 9, 0.02), (31, 22, 10, 9, -0.06), (24, 28, 12, 9, 0.0)):
            blob(img, bx, by, rx, ry, pal, rng, noise=0.5, amb=amb)
        frames.append(outline(img))
    save(strip(frames), "o_oak")

    frames = []
    for v in range(2):
        rng = random.Random(400 + v)
        img = new(40, 56)
        shadow(img, 20, 52, 9, 3)
        shaded_rect(img, 18, 24, 22, 52, [C('#1a1613'), C('#2c2620'), C('#413830'), C('#5a4f44')], rng)
        for (p0, p1, w) in (((20, 30), (8, 16), 2), ((20, 26), (32, 10), 2), ((10, 18), (6, 8), 1),
                            ((31, 12), (35, 4), 1), ((20, 38), (30, 30), 1), ((20, 36), (11, 31), 1)):
            if v == 1:
                p1 = (p1[0] + 2, p1[1] + 2)
            line(img, p0, p1, C('#3a3128'), w)
        frames.append(outline(img))
    save(strip(frames), "o_dead")


def poly_rock(img, cx, cy, rx, ry, pal, rng, verts=9):
    pts = []
    off = rng.random() * 6
    for i in range(verts):
        a = (i / verts) * math.tau + off
        r = 0.78 + rng.random() * 0.3
        pts.append((cx + math.cos(a) * rx * r, cy + math.sin(a) * ry * r * 0.9))
    n = len(pal)

    def fn(x, y):
        dx = (x - cx) / rx
        dy = (y - cy) / ry
        lum = 0.55 - (dx * -0.55 + dy * -0.8) * 0.45 + (rng.random() - 0.5) * 0.15
        return pal[sidx(lum, x, y, n)]
    fill_poly(img, pts, fn)


def make_rocks():
    def rock_sheet(name, extra, count=3, seed=500):
        frames = []
        for v in range(count):
            rng = random.Random(seed + v)
            img = new(32, 28)
            shadow(img, 16, 24, 12, 3)
            poly_rock(img, 16, 16, 12, 9, STONE, rng)
            if v % 2:
                poly_rock(img, 8, 20, 6, 4, STONE, rng)
            extra(img, rng)
            line(img, (14, 11), (17, 17), STONE[0])
            frames.append(outline(img))
        save(strip(frames), name)

    rock_sheet("o_rock", lambda i, r: None, 3, 500)

    def iron(img, rng):
        for _ in range(7):
            x, y = rng.randrange(8, 25), rng.randrange(9, 22)
            if img.getpixel((x, y))[3] > 200:
                for dx, dy, c in ((0, 0, C('#c0602a')), (1, 0, C('#e08a3c')), (0, 1, C('#8a3f1c')), (1, 1, C('#a04e22'))):
                    if img.getpixel((x + dx, y + dy))[3] > 200:
                        img.putpixel((x + dx, y + dy), c)
    rock_sheet("o_iron", iron, 2, 520)

    def coal(img, rng):
        for _ in range(8):
            x, y = rng.randrange(8, 24), rng.randrange(9, 21)
            if img.getpixel((x, y))[3] > 200:
                for dx, dy, c in ((0, 0, C('#0e0e12')), (1, 0, C('#1a1a20')), (0, 1, C('#08080a')), (1, 1, C('#2c2c36'))):
                    if img.getpixel((x + dx, y + dy))[3] > 200:
                        img.putpixel((x + dx, y + dy), c)
    rock_sheet("o_coal", coal, 2, 540)

    frames = []
    for v in range(2):
        rng = random.Random(560 + v)
        img = new(32, 32)
        shadow(img, 16, 27, 11, 3)
        poly_rock(img, 16, 22, 10, 6, STONE, rng)
        for (x, hgt, w) in ((10, 16, 3), (16, 22, 4), (22, 14, 3), (13, 12, 2)):
            pts = [(x - w, 24), (x, 26 - hgt), (x + w, 24)]
            fill_poly(img, pts, lambda xx, yy, x=x: [C('#1d6f86'), C('#2aa0b8'), C('#6fe0ee'), C('#bff8ff')][(0 if xx < x - 1 else (2 if xx == x else 1)) + (1 if (yy % 5 == 0) else 0)])
        frames.append(outline(img))
    save(strip(frames), "o_crystal")


def make_plants():
    frames = []
    for berries in (True, False):
        rng = random.Random(600)
        img = new(32, 24)
        shadow(img, 16, 20, 11, 3)
        blob(img, 11, 13, 9, 7, LEAF_G, rng, noise=0.5)
        blob(img, 21, 13, 9, 7, LEAF_G, rng, noise=0.5, amb=-0.08)
        blob(img, 16, 9, 9, 7, LEAF_G, rng, noise=0.5, amb=0.04)
        if berries:
            for _ in range(11):
                x, y = rng.randrange(6, 26), rng.randrange(6, 18)
                if img.getpixel((x, y))[3] > 200:
                    img.putpixel((x, y), C('#c8283a'))
                    img.putpixel((x + 1, y), C('#8a1424'))
                    img.putpixel((x, y - 1), C('#ff6a7a'))
        frames.append(outline(img))
    save(strip(frames), "o_bush")

    frames = []
    for full in (True, False):
        rng = random.Random(610)
        img = new(24, 16)
        shadow(img, 12, 13, 8, 2, 60)
        if full:
            for (x, y, r, cap) in ((6, 10, 3, '#a8321e'), (12, 8, 4, '#c0452a'), (17, 11, 3, '#7a4a28')):
                rect(img, x - 1, y, x, y + 3, C('#d8cfb0'))
                blob(img, x, y - 1, r + 1, r - 1, [C(cap), C(cap), C(cap)], rng)
                img.putpixel((x - 1, y - 2), C('#f4ecd8'))
                img.putpixel((x + 1, y - 1), C('#f4ecd8'))
        else:
            for x in (7, 14):
                rect(img, x, 11, x, 13, C('#5a5040'))
        frames.append(outline(img))
    save(strip(frames), "o_mush")


def make_ruins():
    frames = []
    for v in range(2):
        rng = random.Random(700 + v)
        img = new(64, 56)
        shadow(img, 32, 50, 26, 4)
        # стены с рваным верхом
        for x in range(6, 58):
            top = 22 + int(abs(math.sin(x * 0.45 + v)) * 12) + (0 if 14 < x < 50 else 10)
            if 24 < x < 36 and v == 0:
                top += 12
            shaded_rect(img, x, top, x, 50, STONE, rng, brick=True)
        # тёмный проём
        rect(img, 26, 34, 36, 50, C('#0c0b10'))
        # балки
        line(img, (8, 24), (30, 12), TRUNK[1], 2)
        line(img, (30, 12), (44, 22), TRUNK[2], 2)
        for _ in range(26):
            x, y = rng.randrange(6, 58), rng.randrange(26, 50)
            if img.getpixel((x, y))[3] > 200:
                img.putpixel((x, y), MOSS[rng.randrange(3)])
        frames.append(outline(img))
    save(strip(frames), "o_ruin")

    frames = []
    for v in range(3):
        rng = random.Random(720 + v)
        img = new(32, 32)
        shadow(img, 16, 28, 12, 3)
        for x in range(4, 28):
            top = 14 + int(abs(math.sin(x * 0.7 + v * 2)) * 8)
            shaded_rect(img, x, top, x, 28, STONE, rng, brick=True)
        for _ in range(10):
            x, y = rng.randrange(4, 28), rng.randrange(14, 28)
            if img.getpixel((x, y))[3] > 200:
                img.putpixel((x, y), MOSS[rng.randrange(3)])
        frames.append(outline(img))
    save(strip(frames), "o_ruinwall")

    rng = random.Random(730)
    img = new(48, 40)
    shadow(img, 24, 36, 20, 3)
    poly_rock(img, 24, 22, 22, 16, STONE, rng, verts=11)
    fill_poly(img, [(14, 36), (16, 20), (24, 14), (32, 20), (34, 36)], lambda x, y: C('#07060a') if y > 20 else C('#14121a'))
    for x in (13, 35):
        line(img, (x, 36), (x, 18), TRUNK[1], 2)
    line(img, (13, 18), (35, 18), TRUNK[2], 2)
    save(outline(img), "o_cave") if False else save(outline(img), "o_cave")


# ---------------- здания ----------------
def roof_poly(img, x0, x1, ytop, ybot, inset, pal, rng, rows=4):
    pts = [(x0, ybot), (x0 + inset, ytop), (x1 - inset, ytop), (x1, ybot)]
    n = len(pal)

    def fn(x, y):
        r = (y - ytop) // rows
        lum = 0.6 - ((x - x0) / max(1, x1 - x0)) * 0.3 + (0.08 if (y - ytop) % rows == 0 else -0.06 * ((y - ytop) % rows))
        lum += (rng.random() - 0.5) * 0.12 + (0.04 if r % 2 else 0)
        return pal[sidx(lum, x, y, n)]
    fill_poly(img, pts, fn)


def window(img, x, y, w=5, h=6, glow=True):
    rect(img, x - 1, y - 1, x + w, y + h, WOOD[1])
    rect(img, x, y, x + w - 1, y + h - 1, C('#e8b84a') if glow else C('#1a2430'))
    rect(img, x, y, x + w - 1, y, C('#c8902a'))
    rect(img, x + w // 2, y, x + w // 2, y + h - 1, WOOD[1])
    rect(img, x - 1, y + h, x + w, y + h, WOOD[3])


def door(img, x, ybot, w=8, h=13):
    rect(img, x - 1, ybot - h - 1, x + w, ybot, WOOD[0])
    shaded_rect(img, x, ybot - h, x + w - 1, ybot, WOOD, random.Random(5), plank=True)
    img.putpixel((x + w - 2, ybot - h // 2), C('#d8c060'))


def cottage(w, h, wall, roof, seed, wins=2, wallh=20, roofh=18, chimney=True, timber=True, brick=False, plank=False, door_x=None):
    rng = random.Random(seed)
    img = new(w, h)
    gy = h - 4
    shadow(img, w // 2, gy + 1, w // 2 - 4, 4, 90)
    wy = gy - wallh
    shaded_rect(img, 6, wy, w - 7, gy, wall, rng, brick=brick, plank=plank)
    if timber:
        for x in (6, w - 7, w // 2):
            rect(img, x - 1, wy, x, gy, WOOD[1])
        rect(img, 5, wy, w - 6, wy + 1, WOOD[1])
        rect(img, 5, gy - 2, w - 6, gy, STONE[2])
    if chimney:
        shaded_rect(img, w - 22, wy - roofh - 8, w - 16, wy - roofh + 6, STONE, rng, brick=True)
    roof_poly(img, 1, w - 2, wy - roofh, wy + 3, roofh // 2 + 2, roof, rng)
    dx = door_x if door_x is not None else w // 2 - 4
    door(img, dx, gy, 8, 13 if wallh > 16 else 10)
    wx = [10, w - 17, w // 2 + 8, 22]
    for i in range(wins):
        x = wx[i] if wx[i] + 5 < dx or wx[i] > dx + 9 else wx[i] + 14
        if x + 6 < w - 7:
            window(img, x, wy + 5)
    return img


def make_buildings():
    # костёр (3 кадра)
    frames = []
    for f in range(3):
        rng = random.Random(800)
        img = new(32, 32)
        shadow(img, 16, 26, 11, 3)
        for a in range(8):
            ang = a / 8 * math.tau
            x, y = 16 + math.cos(ang) * 9, 25 + math.sin(ang) * 4
            blob(img, x, y, 3, 2.4, STONE, rng)
        line(img, (9, 24), (23, 21), TRUNK[2], 3)
        line(img, (9, 21), (23, 24), TRUNK[3], 3)
        fl = [(C('#c8321a'), 9, 12), (C('#f08020'), 7, 10), (C('#ffd040'), 4, 6)]
        sway = [0, 1, -1][f]
        for (c, h, w) in fl:
            pts = [(16 - w // 2 - 1, 23), (16 + sway * 1.5, 23 - h - (f == 1)), (16 + w // 2 + 1, 23)]
            fill_poly(img, pts, lambda x, y, c=c: c)
        frames.append(outline(img))
    save(strip(frames), "b_campfire")

    save(outline(cottage(64, 64, PLASTER, THATCH, 810, wins=2, wallh=20, roofh=20)), "b_house")
    save(outline(cottage(96, 72, WOOD, SHINGLE, 820, wins=1, wallh=26, roofh=22, plank=True, timber=False, door_x=38)), "b_storage")
    # мастерская: кирпич + красная крыша + дымоход
    img = cottage(96, 72, PLASTER, REDROOF, 830, wins=2, wallh=26, roofh=22, brick=False)
    rect(img, 10, 52, 22, 66, STONE[1])
    rect(img, 12, 54, 20, 58, C('#c85a1a'))
    save(outline(img), "b_workshop")
    # ратуша: большое здание с колокольней и флагом
    img = cottage(96, 104, PLASTER, REDROOF, 860, wins=3, wallh=40, roofh=26, chimney=False, timber=True)
    rect(img, 44, 2, 45, 22, WOOD[1])
    fill_poly(img, [(46, 3), (58, 7), (46, 11)], lambda x, y: C('#b02830'))
    shaded_rect(img, 38, 18, 53, 34, STONE, random.Random(861), brick=True)
    rect(img, 43, 22, 48, 30, C('#2a2420'))
    rect(img, 45, 25, 46, 28, C('#e0b840'))
    save(outline(img), "b_townhall")
    # казарма
    img = cottage(96, 72, STONE, SHINGLE, 840, wins=2, wallh=28, roofh=20, brick=True, timber=False, chimney=False)
    for bx in (14, 76):
        rect(img, bx, 24, bx + 5, 44, C('#8a1c24'))
        rect(img, bx, 44, bx + 5, 46, C('#5a1018'))
        rect(img, bx + 2, 30, bx + 3, 36, C('#d8c060'))
    save(outline(img), "b_barracks")
    # лесопилка: навес + брёвна + пила
    rng = random.Random(850)
    img = new(96, 64)
    shadow(img, 48, 58, 42, 4, 90)
    for x in (8, 86):
        shaded_rect(img, x, 22, x + 3, 58, WOOD, rng)
    roof_poly(img, 2, 94, 8, 28, 10, SHINGLE, rng)
    shaded_rect(img, 20, 44, 70, 52, WOOD, rng, plank=True)
    for i in range(4):
        blob(img, 18 + i * 9, 56 - (i % 2) * 5, 5, 4, WOOD, rng)
        blob(img, 18 + i * 9, 56 - (i % 2) * 5, 1.6, 1.4, [WOOD[4]] * 3, rng)
    blob(img, 48, 42, 10, 10, [C('#6a7078'), C('#8a9098'), C('#b0b8c0')], rng)
    save(outline(img), "b_sawmill")
    # ферма: земля с грядками и забор
    rng = random.Random(860)
    img = new(96, 64)
    shaded_rect(img, 4, 8, 91, 59, [C('#241810'), C('#34231a'), C('#46301f')], rng, lightx=False)
    for y in range(14, 56, 8):
        for x in range(8, 88):
            img.putpixel((x, y), C('#1a110b'))
            img.putpixel((x, y + 1), C('#523a26'))
    for x in range(4, 92, 8):
        shaded_rect(img, x, 4, x + 1, 14, WOOD, rng)
        shaded_rect(img, x, 52, x + 1, 62, WOOD, rng)
    rect(img, 4, 8, 91, 9, WOOD[3]); rect(img, 4, 58, 91, 59, WOOD[3])
    save(outline(img), "b_farm")
    # посевы: 3 стадии
    frames = []
    for st in range(3):
        img = new(16, 16)
        if st == 0:
            for x in (3, 8, 12):
                img.putpixel((x, 13), C('#4f7c42'))
        else:
            for x in (3, 8, 12):
                hgt = 4 if st == 1 else 9
                for k in range(hgt):
                    img.putpixel((x, 14 - k), C('#6a9a48') if st == 1 else C('#c8a63c'))
                if st == 2:
                    img.putpixel((x - 1, 14 - hgt), C('#e8c860'))
                    img.putpixel((x + 1, 14 - hgt + 1), C('#e8c860'))
        frames.append(img)
    pass  # c_crop теперь делает tools/make_town.py
    # колодец
    rng = random.Random(870)
    img = new(32, 40)
    shadow(img, 16, 35, 11, 3)
    shaded_rect(img, 7, 22, 24, 33, STONE, rng, brick=True)
    rect(img, 9, 20, 22, 23, C('#102838'))
    for x in (7, 23):
        shaded_rect(img, x, 6, x + 1, 24, WOOD, rng)
    roof_poly(img, 3, 29, 2, 10, 6, SHINGLE, rng, 3)
    line(img, (16, 10), (16, 19), C('#c8b890'))
    rect(img, 14, 19, 18, 22, WOOD[2])
    save(outline(img), "b_well")
    # стена (частокол)
    rng = random.Random(880)
    img = new(32, 40)
    shadow(img, 16, 34, 15, 3)
    for i, x in enumerate(range(2, 30, 6)):
        top = 8 + (i % 2) * 3
        shaded_rect(img, x, top, x + 4, 34, WOOD, rng)
        fill_poly(img, [(x, top), (x + 2, top - 5), (x + 4, top)], lambda xx, yy: WOOD[3])
    rect(img, 1, 20, 30, 22, WOOD[1]); rect(img, 1, 28, 30, 29, WOOD[1])
    save(outline(img), "b_wall")
    # стена, вид вдоль (вертикальный участок)
    rng = random.Random(881)
    img = new(32, 40)
    shadow(img, 16, 34, 9, 3)
    shaded_rect(img, 12, 14, 19, 34, WOOD, rng)
    fill_poly(img, [(12, 14), (15, 6), (19, 14)], lambda xx, yy: WOOD[3])
    rect(img, 10, 20, 21, 22, WOOD[1]); rect(img, 10, 27, 21, 28, WOOD[1])
    shaded_rect(img, 4, 18, 8, 34, WOOD, rng)
    fill_poly(img, [(4, 18), (6, 12), (8, 18)], lambda xx, yy: WOOD[3])
    shaded_rect(img, 23, 18, 27, 34, WOOD, rng)
    fill_poly(img, [(23, 18), (25, 12), (27, 18)], lambda xx, yy: WOOD[3])
    save(outline(img), "b_wall_v")
    # башня
    rng = random.Random(890)
    img = new(40, 96)
    shadow(img, 20, 90, 15, 4)
    for x in (8, 29):
        shaded_rect(img, x, 36, x + 3, 90, WOOD, rng)
    shaded_rect(img, 10, 44, 29, 52, WOOD, rng, plank=True)
    for y in (58, 74):
        line(img, (9, y), (30, y + 14), WOOD[1], 2)
        line(img, (30, y), (9, y + 14), WOOD[1], 2)
    shaded_rect(img, 4, 28, 35, 38, WOOD, rng, plank=True)
    for x in (4, 12, 20, 28):
        rect(img, x, 22, x + 3, 28, WOOD[2])
    roof_poly(img, 2, 37, 6, 22, 14, SHINGLE, rng, 3)
    rect(img, 9, 40, 12, 44, C('#e8b84a'))
    save(outline(img), "b_tower")
    # шахта
    rng = random.Random(900)
    img = new(64, 56)
    shadow(img, 32, 50, 27, 4)
    poly_rock(img, 32, 30, 29, 22, STONE, rng, verts=11)
    fill_poly(img, [(18, 50), (20, 28), (32, 22), (44, 28), (46, 50)], lambda x, y: C('#07060a'))
    for x in (17, 45):
        shaded_rect(img, x, 24, x + 2, 50, WOOD, rng)
    shaded_rect(img, 15, 22, 49, 26, WOOD, rng)
    line(img, (22, 50), (42, 50), C('#4a4a52'), 1)
    save(outline(img), "b_mine")
    # леса
    rng = random.Random(910)
    img = new(64, 48)
    for x in (4, 30, 58):
        shaded_rect(img, x, 4, x + 2, 44, WOOD, rng)
    for y in (12, 26, 40):
        shaded_rect(img, 2, y, 62, y + 2, WOOD, rng)
    line(img, (4, 40), (58, 12), WOOD[2], 1)
    save(outline(img), "b_scaffold")


# ---------------- персонажи ----------------
SKINS = [C('#e0b890'), C('#c8956a'), C('#9a6a48')]
HAIRS = [C('#2a1a10'), C('#7a4a22'), C('#c8a050')]
PROFS = {
    "none": (C('#8a7a5a'), C('#4a3c2c'), "none"),
    "builder": (C('#b8782a'), C('#4a3a2a'), "cap"),
    "hunter": (C('#3a5a34'), C('#3a2c20'), "hood"),
    "farmer": (C('#8a4a3a'), C('#3a4660'), "straw"),
    "miner": (C('#5a5e68'), C('#2c2c34'), "helm"),
    "fisher": (C('#2a5a8a'), C('#3a3a2c'), "cap"),
    "explorer": (C('#a8322a'), C('#3a3030'), "hood"),
    "gatherer": (C('#6a9a44'), C('#4a4030'), "none"),
    "guard": (C('#7a8494'), C('#3a3e4a'), "helm"),
}


def draw_char(prof, hair_i, direction, frame, working=False):
    shirt, pants, hat = PROFS[prof]
    skin = SKINS[hair_i % 3]
    hair = HAIRS[hair_i]
    img = new(16, 24)
    px = img.load()

    def r(x0, y0, x1, y1, c):
        rect(img, x0, y0, x1, y1, c)
    bob = 1 if (frame % 2 == 1 and not working) else 0
    step = [0, 1, 0, -1][frame % 4]
    # ноги
    ly = 16 + bob
    if direction == 2:
        r(6 + step, ly, 8 + step, 21, pants); r(8 - step, ly, 10 - step, 21, darken(pants))
    else:
        r(5, ly, 7, 21 + (1 if step > 0 else 0) - (1 if step < 0 else 0), pants)
        r(9, ly, 11, 21 + (1 if step < 0 else 0) - (1 if step > 0 else 0), darken(pants))
    r(5, 21, 7, 21, C('#2a1c12')); r(9, 21, 11, 21, C('#2a1c12'))
    # тело
    by = 9 + bob
    r(5, by, 10, by + 7, shirt)
    r(5, by, 6, by + 7, lighten(shirt))
    r(5, by + 6, 10, by + 6, C('#3a2a1a'))
    # руки
    if working:
        up = [0, -3, -5, -2][frame % 4]
        r(4, by + 1, 4, by + 5, shirt); r(11, by + 1 + up, 11, by + 4 + up, shirt)
        tool = TOOLCOL.get(prof)
        if tool:
            line(img, (11, by + up), (13, by - 4 + up), tool, 1)
            r(12, by - 5 + up, 14, by - 4 + up, C('#aab0b8'))
    else:
        sw = step
        r(4, by + 1 + max(0, sw), 4, by + 5, shirt); r(11, by + 1 + max(0, -sw), 11, by + 5, shirt)
        px[4, by + 6] = skin; px[11, by + 6] = skin
    # голова
    hy = 2 + bob
    r(5, hy, 10, hy + 6, skin)
    if direction == 1:
        r(5, hy, 10, hy + 6, hair)
    else:
        r(5, hy, 10, hy + 1, hair)
        if direction == 0:
            r(5, hy + 2, 5, hy + 3, hair); r(10, hy + 2, 10, hy + 3, hair)
            px[6, hy + 3] = C('#1a1418'); px[9, hy + 3] = C('#1a1418')
        else:
            r(8, hy + 2, 10, hy + 5, hair) if direction == 2 else None
            px[6, hy + 3] = C('#1a1418')
    # головные уборы
    if hat == "cap":
        r(5, hy - 1, 10, hy, C('#4a3a2a'))
    elif hat == "straw":
        r(3, hy, 12, hy, C('#d8c070')); r(5, hy - 2, 10, hy - 1, C('#e8d080'))
    elif hat == "helm":
        r(5, hy - 1, 10, hy + 1, C('#8a8e9a')); r(5, hy - 1, 6, hy, C('#c0c4cc'))
    elif hat == "hood":
        r(4, hy - 1, 11, hy + 1, shirt); r(4, hy + 2, 4, hy + 5, shirt); r(11, hy + 2, 11, hy + 5, shirt)
    if prof == "explorer" and direction != 0:
        r(5, by, 10, by + 5, C('#6a4a2a'))
    if prof == "gatherer" and direction == 0:
        r(10, by + 3, 13, by + 7, C('#a07a3a'))
    return outline(img)


TOOLCOL = {"builder": C('#7a5230'), "miner": C('#7a5230'), "hunter": C('#7a5230'), "fisher": C('#8a6a3a'),
           "farmer": C('#7a5230'), "guard": C('#9aa0a8'), "gatherer": None, "explorer": None, "none": None}


def darken(c):
    return (int(c[0] * 0.7), int(c[1] * 0.7), int(c[2] * 0.7), 255)


def lighten(c):
    return (min(255, int(c[0] * 1.25) + 8), min(255, int(c[1] * 1.25) + 8), min(255, int(c[2] * 1.25) + 8), 255)


def make_chars():
    for prof in PROFS:
        for hi in range(3):
            sheet = new(16 * 4, 24 * 4)
            for row, (d, wk) in enumerate(((0, False), (1, False), (2, False), (0, True))):
                for f in range(4):
                    sheet.paste(draw_char(prof, hi, d, f, wk), (f * 16, row * 24))
            save(sheet, "ch_%s_%d" % (prof, hi))


# ---------------- животные ----------------
def gait_leg(img, x, y, ground, f, leg, col, width=2, swing=3):
    # f=0 is stationary. For animated frames, diagonal pairs have opposite phases.
    phase = 0.0 if f == 0 else (f - 1) / 8 * math.tau + (math.pi if leg in (1, 2) else 0.0)
    dx = 0 if f == 0 else round(math.sin(phase) * swing)
    lift = 0 if f == 0 else round(max(0, math.cos(phase)) * 2)
    knee = (x + round(dx * 0.35), (y + ground) // 2 - lift // 2)
    foot = (x + dx, ground - lift)
    line(img, (x, y), knee, col, width)
    line(img, knee, foot, col, width)
    rect(img, foot[0], foot[1], foot[0] + width - 1, foot[1], col)


def animal_frame(kind, f):
    rng = random.Random(1000)
    if kind == "deer":
        img = new(32, 28)
        step = 0 if f == 0 else round(math.sin((f - 1) / 8 * math.tau) * 2)
        body = [C('#3a2418'), C('#5a3a22'), C('#7a5230'), C('#9a6a3c')]
        for j, lx in enumerate((9, 12, 19, 22)):
            gait_leg(img, lx, 17, 25, f, j, body[0], 2, 3)
        blob(img, 16, 15, 10, 5.5, body, rng)
        blob(img, 25, 9, 3.4, 3, body, rng)
        rect(img, 22, 10, 24, 14, body[1])
        rect(img, 28, 10, 29, 11, C('#1a1210'))
        for (x0, y0, x1, y1) in ((24, 7, 23, 2), (26, 7, 28, 2), (23, 4, 21, 2), (28, 4, 30, 2)):
            line(img, (x0, y0), (x1, y1), C('#cdbf9f'), 1)
        rect(img, 5, 12, 6, 13, C('#d8cfb0'))
        return outline(img)
    if kind == "wolf":
        img = new(32, 22)
        step = 0 if f == 0 else round(math.sin((f - 1) / 8 * math.tau) * 2)
        body = [C('#16161c'), C('#2a2a34'), C('#44454f'), C('#686a76')]
        for j, lx in enumerate((8, 11, 19, 22)):
            gait_leg(img, lx, 12, 19, f, j, body[0], 2, 3)
        blob(img, 15, 11, 10, 5, body, rng)
        blob(img, 25, 8, 4, 3.4, body, rng)
        fill_poly(img, [(24, 6), (25, 2), (27, 6)], lambda x, y: body[1])
        rect(img, 28, 9, 30, 10, body[0])
        rect(img, 27, 7, 27, 7, C('#e8d040'))
        line(img, (5, 9), (1, 12 + step // 2), body[1], 2)
        return outline(img)
    if kind == "bear":
        img = new(40, 30)
        step = 0 if f == 0 else round(math.sin((f - 1) / 8 * math.tau) * 2)
        body = [C('#1c120c'), C('#38241a'), C('#583a28'), C('#7a5238')]
        for j, lx in enumerate((9, 14, 24, 29)):
            gait_leg(img, lx, 18, 27, f, j, body[0], 3, 3)
        blob(img, 19, 15, 14, 9, body, rng)
        blob(img, 31, 12, 6, 5.5, body, rng)
        rect(img, 33, 12, 37, 15, C('#8a6a4a'))
        rect(img, 37, 12, 38, 13, C('#0a0808'))
        rect(img, 32, 10, 32, 10, C('#e8d040'))
        rect(img, 29, 6, 30, 7, body[1]); rect(img, 33, 6, 34, 7, body[1])
        return outline(img)
    if kind == "boar":
        img = new(32, 22)
        step = 0 if f == 0 else round(math.sin((f - 1) / 8 * math.tau) * 2)
        body = [C('#1e1612'), C('#3a2a20'), C('#5a4232'), C('#7a5e48')]
        for j, lx in enumerate((8, 11, 20, 23)):
            gait_leg(img, lx, 13, 19, f, j, body[0], 2, 2)
        blob(img, 15, 11, 10, 6, body, rng)
        blob(img, 25, 11, 4.5, 4, body, rng)
        rect(img, 28, 11, 30, 13, C('#8a6a5a'))
        line(img, (27, 14), (29, 12), C('#e8e0c0'), 1)
        rect(img, 26, 9, 26, 9, C('#d8c040'))
        fill_poly(img, [(23, 7), (24, 4), (26, 7)], lambda x, y: body[1])
        line(img, (5, 8), (3, 6), body[1], 1)
        for x in range(8, 22, 2):
            rect(img, x, 5, x, 6, body[0])
        return outline(img)
    if kind == "fox":
        img = new(28, 16)
        step = 0 if f == 0 else round(math.sin((f - 1) / 8 * math.tau) * 2)
        body = [C('#6a2a0c'), C('#a84a14'), C('#d8681c'), C('#f08a34')]
        for j, lx in enumerate((7, 9, 16, 18)):
            gait_leg(img, lx, 9, 14, f, j, C('#2a1208'), 1, 2)
        blob(img, 12, 8, 7, 3.6, body, rng)
        blob(img, 20, 6, 3.2, 2.8, body, rng)
        fill_poly(img, [(19, 4), (20, 0), (22, 4)], lambda x, y: body[1])
        rect(img, 23, 7, 25, 8, C('#2a1208'))
        rect(img, 21, 5, 21, 5, C('#101010'))
        rect(img, 15, 9, 20, 10, C('#f4ece0'))
        blob(img, 4, 8, 4, 2.4, body, rng)
        rect(img, 0, 8, 2, 9, C('#f4ece0'))
        return outline(img)
    if kind == "sheep" or kind == "ram":
        big = kind == "ram"
        img = new(28 if big else 24, 22 if big else 20)
        step = 0 if f == 0 else round(math.sin((f - 1) / 8 * math.tau) * 2)
        wool = [C('#8e8a80'), C('#b4b0a4'), C('#d0ccc0'), C('#ece8dc')] if big else [C('#a8a8a0'), C('#cfcfc6'), C('#e8e8e0'), C('#fafaf4')]
        cx = 13 if big else 12
        for j, lx in enumerate((cx - 5, cx - 3, cx + 3, cx + 5)):
            gait_leg(img, lx, 14 if big else 13, 20 if big else 18, f, j, C('#2a2420'), 1, 2)
        blob(img, cx, 12 if big else 10, 8.5 if big else 7.5, 6 if big else 5.5, wool, rng, noise=0.3)
        head = [C('#201a16'), C('#3a302a'), C('#524438'), C('#6a5848')]
        blob(img, cx + 8, 11 if big else 9, 3.6 if big else 3, 3.2 if big else 2.8, head, rng)
        rect(img, cx + 9, 10 if big else 8, cx + 9, 10 if big else 8, C('#f0f0e0'))
        if big:
            for (x0, y0, x1, y1) in ((cx + 6, 8, cx + 4, 6), (cx + 4, 6, cx + 5, 4), (cx + 9, 8, cx + 11, 6), (cx + 11, 6, cx + 10, 4)):
                line(img, (x0, y0), (x1, y1), C('#cdbf9f'), 1)
        return outline(img)
    img = new(16, 12)
    hop = 0 if f == 0 else -round(max(0, math.sin((f - 1) / 8 * math.tau)))
    body = [C('#3a3028'), C('#6a5a48'), C('#8a7a64'), C('#b0a088')]
    blob(img, 7, 8 + hop, 5, 3.4, body, rng)
    blob(img, 12, 6 + hop, 2.6, 2.4, body, rng)
    rect(img, 11, 1 + hop, 11, 4 + hop, body[2]); rect(img, 13, 1 + hop, 13, 4 + hop, body[1])
    rect(img, 13, 6 + hop, 13, 6 + hop, C('#101010'))
    rect(img, 2, 8 + hop, 3, 9 + hop, C('#e8e4dc'))
    return outline(img)


def make_animals():
    for k in ("deer", "wolf", "bear", "rabbit", "boar", "fox", "sheep", "ram"):
        save(strip([animal_frame(k, f) for f in range(9)]), "a_" + k)


def make_winter():
    tiles = []
    for v in range(4):
        rng = random.Random(901 + v)
        img = Image.new("RGBA", (32, 32), C('#cbdce3'))
        d = ImageDraw.Draw(img)
        for _ in range(40):
            x, y = rng.randrange(32), rng.randrange(32)
            col = rng.choice([C('#b8ccd7'), C('#e6edf0'), C('#d6e5ea')])
            d.line([(x, y), (min(31, x + rng.randrange(1, 5)), y)], fill=col)
        tiles.append(img)
    save(strip(tiles), "t_snow")
    img = new(32, 16)
    d = ImageDraw.Draw(img)
    d.ellipse([1, 6, 30, 15], fill=C('#92afc1', 135))
    d.polygon([(1, 11), (6, 8), (12, 2), (19, 1), (25, 5), (31, 11), (26, 14), (8, 14)], fill=C('#b5cdd9'))
    d.polygon([(4, 10), (12, 3), (19, 2), (24, 6), (17, 7), (12, 10)], fill=C('#edf4f7'))
    save(img, "d_snowdrift")
    img = new(24, 28)
    d = ImageDraw.Draw(img)
    d.ellipse([2, 23, 22, 27], fill=C('#8aaabd', 145))
    d.ellipse([4, 13, 20, 26], fill=C('#abc4d3'))
    d.ellipse([5, 13, 17, 24], fill=C('#e6eff2'))
    d.ellipse([7, 5, 17, 15], fill=C('#c2d4e0'))
    d.ellipse([7, 5, 15, 13], fill=C('#f3f6f7'))
    d.line([(6, 16), (1, 11)], fill=C('#78503a'), width=2)
    d.line([(19, 15), (23, 10)], fill=C('#78503a'), width=2)
    d.rectangle([8, 3, 16, 5], fill=C('#414453'))
    d.rectangle([10, 1, 14, 4], fill=C('#414453'))
    d.line([(8, 14), (16, 14), (16, 19)], fill=C('#a6433f'), width=2)
    d.point([(11, 8), (15, 8), (12, 19), (12, 23)], fill=C('#3d4652'))
    d.polygon([(13, 10), (17, 10), (13, 12)], fill=C('#dc9148'))
    save(img, "d_snowman")


def make_ui_icons():
    def ic(name, fn):
        img = new(24, 24)
        d = ImageDraw.Draw(img)
        fn(d)
        save(outline(img), "u_" + name)

    def hammer(d):
        d.line([(6, 19), (16, 9)], fill=C('#8a5a2c'), width=3)
        d.polygon([(11, 3), (20, 8), (17, 12), (8, 7)], fill=C('#c0c4cc'))
        d.polygon([(11, 3), (20, 8), (19, 9), (10, 5)], fill=C('#e8ecf2'))
    ic("build", hammer)

    def people(d):
        for (cx, col) in ((8, '#e0b080'), (16, '#d09870')):
            d.ellipse([cx - 3, 4, cx + 3, 10], fill=C(col))
            d.polygon([(cx - 6, 20), (cx - 4, 12), (cx + 4, 12), (cx + 6, 20)], fill=C('#4a78c0' if cx == 8 else '#c05a3a'))
    ic("people", people)

    def bag(d):
        d.polygon([(5, 20), (4, 11), (8, 8), (16, 8), (20, 11), (19, 20)], fill=C('#b8864a'))
        d.polygon([(5, 20), (4, 11), (8, 8), (9, 20)], fill=C('#d8a868'))
        d.rectangle([8, 6, 16, 8], fill=C('#6a4220'))
        d.line([(9, 9), (15, 9)], fill=C('#3a2410'), width=1)
    ic("bag", bag)

    def mapi(d):
        d.polygon([(3, 6), (9, 4), (15, 6), (21, 4), (21, 18), (15, 20), (9, 18), (3, 20)], fill=C('#d8c490'))
        d.line([(9, 4), (9, 18)], fill=C('#a89460'), width=1)
        d.line([(15, 6), (15, 20)], fill=C('#a89460'), width=1)
        d.line([(11, 9), (14, 14)], fill=C('#c03020'), width=2)
        d.line([(14, 9), (11, 14)], fill=C('#c03020'), width=2)
    ic("map", mapi)

    def menu(d):
        for y in (6, 11, 16):
            d.rectangle([4, y, 20, y + 2], fill=C('#e8e0d0'))
    ic("menu", menu)

    def chat(d):
        d.rounded_rectangle([3, 4, 21, 16], radius=3, fill=C('#f0e8f8'))
        d.polygon([(7, 16), (7, 21), (12, 16)], fill=C('#f0e8f8'))
        for x in (8, 12, 16):
            d.rectangle([x, 9, x + 1, 10], fill=C('#7a4a90'))
    ic("chat", chat)


SLATE = [C('#181c24'), C('#242a36'), C('#363e50'), C('#4a5570'), C('#62708c')]
GOLD = C('#e8c24a')
SILVER = C('#b8c0cc')


def _dark_line(d, pts, col, w=1):
    d.line(pts, fill=(16, 12, 18, 255), width=w + 2)
    d.line(pts, fill=col, width=w)


def upgrade_generic(img, level):
    from PIL import ImageEnhance
    w, h = img.size
    rgb = img.convert("RGB")
    a = img.split()[3]
    rgb = ImageEnhance.Color(rgb).enhance(1.12 + 0.08 * level)
    rgb = ImageEnhance.Contrast(rgb).enhance(1.06 + 0.05 * level)
    base = rgb.convert("RGBA")
    base.putalpha(a)
    out = new(w, h + 16)
    out.paste(base, (0, 16))
    d = ImageDraw.Draw(out)
    trim = SILVER if level == 2 else GOLD
    for y in (h + 16 - 9, h + 16 - 8):
        for x in range(4, w - 4):
            if out.getpixel((x, y))[3] > 0:
                out.putpixel((x, y), trim)
    px = w - 10
    top = 16
    for y in range(16, h + 16):
        if out.getpixel((px, y))[3] > 0:
            top = y
            break
    _dark_line(d, [(px, top - 13), (px, top)], C('#d8d0c0'))
    flag = C('#3a6ad0') if level == 2 else C('#c02a34')
    d.polygon([(px + 1, top - 13), (px + 11, top - 10), (px + 1, top - 7)], fill=flag, outline=(16, 12, 18, 255))
    if level == 3:
        d.rectangle([px - 1, top - 15, px + 1, top - 14], fill=GOLD)
        lx = 6
        d.rectangle([lx, h + 16 - 22, lx + 3, h + 16 - 18], fill=C('#ffd860'), outline=(16, 12, 18, 255))
    return out


def upgrade_campfire(level):
    src = Image.open(os.path.join(OUT, "b_campfire.png")).convert("RGBA")
    frames = []
    for f in range(3):
        fr = src.crop((f * 32, 0, f * 32 + 32, 32))
        d = ImageDraw.Draw(fr)
        for (x0, x1) in ((8, 16), (24, 16)):
            _dark_line(d, [(x0, 26), (x1, 10)], C('#4a3020'))
        d.ellipse([11, 11, 21, 17], fill=C('#2a2a32'), outline=(16, 12, 18, 255))
        d.rectangle([12, 12, 20, 13], fill=C('#6a6a78'))
        if level == 3:
            for (bx, by) in ((1, 24), (21, 24)):
                shaded_rect(fr, bx, by, bx + 9, by + 4, WOOD, random.Random(5 + bx))
            d.polygon([(16, 14 - f), (13, 22), (19, 22)], fill=C('#ffd040'))
            d.ellipse([3, 27, 29, 31], outline=SILVER)
        frames.append(fr)
    return strip(frames)


def upgrade_wall(vertical, level):
    name = "b_wall_v" if vertical else "b_wall"
    src = Image.open(os.path.join(OUT, name + ".png")).convert("RGBA")
    rng = random.Random(900 + level)
    img = src.copy()
    if level == 2:
        x0, x1 = (3, 28) if not vertical else (3, 28)
        shaded_rect(img, x0, 27, x1, 35, STONE, rng, brick=True)
        for x in range(4, 28, 6):
            rect(img, x, 14, x + 1, 26, C('#6a6e7c'))
    else:
        img = new(32, 40)
        shadow(img, 16, 36, 15, 3)
        if vertical:
            shaded_rect(img, 9, 10, 22, 35, STONE, rng, brick=True)
            for x in (9, 14, 19):
                shaded_rect(img, x, 6, x + 3, 10, STONE, rng)
        else:
            shaded_rect(img, 1, 14, 30, 35, STONE, rng, brick=True)
            for x in (1, 8, 15, 22):
                shaded_rect(img, x, 9, x + 6, 14, STONE, rng)
        for x in (4, 12, 20, 27):
            fill_poly(img, [(x, 14), (x + 1, 8), (x + 2, 14)], lambda xx, yy: C('#8a8e9b'))
        img = outline(img)
        return img
    return img


def make_upgrades():
    # дома и большие здания: заново с другими материалами
    r = random.Random(1)
    # дом
    img = cottage(64, 68, PLASTER, REDROOF, 812, wins=3, wallh=24, roofh=20)
    for x in (12, 40):
        rect(img, x, 40, x + 7, 41, C('#7a4a2a'))
        for fx in (x + 1, x + 3, x + 5):
            rect(img, fx, 39, fx, 39, C('#e04a6a'))
    save(outline(img), "b_house_2")
    img = cottage(64, 80, STONE, SLATE, 813, wins=3, wallh=38, roofh=22, brick=True)
    for x in (11, 40):
        window(img, x, 80 - 4 - 38 + 17)
    rect(img, 16, 59, 18, 63, C('#ffd860'))
    rect(img, 2, 53, 62, 54, SILVER)
    save(outline(img), "b_house_3")
    # склад
    img = cottage(96, 76, WOOD, REDROOF, 822, wins=2, wallh=28, roofh=22, plank=True, timber=False, door_x=38)
    for x in (12, 76):
        rect(img, x, 40, x + 2, 68, C('#6a6e7c'))
    save(outline(img), "b_storage_2")
    img = cottage(96, 84, STONE, SLATE, 823, wins=2, wallh=36, roofh=24, brick=True, timber=False, door_x=38)
    rect(img, 34, 56, 52, 78, C('#6a4220'))
    rect(img, 42, 58, 43, 78, GOLD)
    rect(img, 4, 78, 92, 79, GOLD)
    save(outline(img), "b_storage_3")
    # мастерская
    img = cottage(96, 76, PLASTER, SLATE, 832, wins=3, wallh=30, roofh=22)
    rect(img, 8, 50, 22, 70, STONE[2]); rect(img, 12, 54, 20, 58, C('#e0742a'))
    save(outline(img), "b_workshop_2")
    img = cottage(96, 84, STONE, SLATE, 833, wins=3, wallh=36, roofh=24, brick=True)
    rect(img, 8, 56, 22, 78, STONE[2]); rect(img, 12, 60, 20, 66, C('#ff9a30'))
    rect(img, 4, 78, 92, 79, GOLD)
    save(outline(img), "b_workshop_3")
    # казарма
    img = cottage(96, 78, STONE, REDROOF, 842, wins=2, wallh=32, roofh=22, brick=True, timber=False, chimney=False)
    for bx in (14, 76):
        rect(img, bx, 30, bx + 6, 52, C('#2a3a8a')); rect(img, bx + 2, 36, bx + 3, 44, GOLD)
    save(outline(img), "b_barracks_2")
    img = cottage(96, 86, STONE, SLATE, 843, wins=3, wallh=40, roofh=24, brick=True, timber=False, chimney=False)
    for bx in (12, 78):
        rect(img, bx, 34, bx + 6, 60, C('#8a1c24')); rect(img, bx + 2, 40, bx + 3, 52, GOLD)
    rect(img, 4, 82, 92, 83, GOLD)
    save(outline(img), "b_barracks_3")
    # остальные — по общей схеме
    for base in ("sawmill", "mine", "well", "tower", "townhall"):
        src = Image.open(os.path.join(OUT, "b_%s.png" % base)).convert("RGBA")
        for lv in (2, 3):
            save(upgrade_generic(src, lv), "b_%s_%d" % (base, lv))
    for lv in (2, 3):
        save(upgrade_campfire(lv), "b_campfire_%d" % lv)
        save(upgrade_wall(False, lv), "b_wall_%d" % lv)
        save(upgrade_wall(True, lv), "b_wall_v_%d" % lv)
    make_wall_masks()


# ---------------- заборы: 16 вариантов соединений x 3 уровня ----------------
def wall_mask_img(mask, level):
    """mask: N=1 E=2 S=4 W=8. Забор сам соединяется с соседними заборами.
    Горизонтальные участки: частокол в фас. Вертикальные: непрерывная балка с зубцами,
    она доходит до границы клетки, поэтому стыки с соседями сплошные."""
    N, E, S, Wm = 1, 2, 4, 8
    rng = random.Random(950 + mask * 7 + level)
    img = new(32, 40)
    horiz = bool(mask & (E | Wm))
    vert = bool(mask & (N | S))
    shadow(img, 16, 36, 15 if horiz else 9, 3)
    stone = level == 3
    pal = STONE if stone else WOOD

    def picket(x, top, bot=34, w=4):
        shaded_rect(img, x, top, x + w, bot, pal, rng, brick=stone)
        if not stone:
            fill_poly(img, [(x, top), (x + w // 2, top - 5), (x + w, top)], lambda xx, yy: WOOD[3])

    def rails(x0, x1):
        c = STONE[2] if stone else WOOD[1]
        rect(img, x0, 20, x1, 22, c)
        rect(img, x0, 28, x1, 29, c)

    # вертикальная балка (север/юг), сплошная до края клетки
    if vert:
        top = 8 if (mask & N) else 22
        bot = 40 if (mask & S) else 30
        if stone:
            shaded_rect(img, 10, top, 21, bot, STONE, rng, brick=True)
            for r in range(top + 2, bot - 3, 9):
                shaded_rect(img, 10, r, 12, r + 4, STONE, rng)
                shaded_rect(img, 19, r, 21, r + 4, STONE, rng)
        else:
            shaded_rect(img, 12, top, 19, bot, WOOD, rng)
            rect(img, 12, top, 12, bot, WOOD[1])
            rect(img, 19, top, 19, bot, WOOD[1])
            for r in range(top + 6, bot, 8):
                picket(14, r - 7, r, 3)
            if level == 2:
                shaded_rect(img, 9, top, 11, bot, STONE, rng, brick=True)
                shaded_rect(img, 20, top, 22, bot, STONE, rng, brick=True)
    # вправо и влево
    for bit, x0, x1 in ((E, 20, 31), (Wm, 0, 11)):
        if not mask & bit:
            continue
        if stone:
            shaded_rect(img, x0, 17, x1, 35, STONE, rng, brick=True)
            for xx in range(x0, x1 - 2, 5):
                shaded_rect(img, xx, 12, xx + 3, 17, STONE, rng)
        else:
            rails(x0, x1)
            xs = range(22, 30, 5) if bit == E else range(2, 10, 5)
            for i, x in enumerate(xs):
                picket(x, 11 + (i % 2) * 3)
            rails(x0, x1)
    # стойка
    if stone:
        shaded_rect(img, 9, 9, 22, 35, STONE, rng, brick=True)
        for x in (9, 14, 19):
            shaded_rect(img, x, 5, x + 3, 9, STONE, rng)
    elif horiz or not vert:
        rails(9, 22)
        for i, x in enumerate((10, 14, 18)):
            picket(x, 7 + (i % 2) * 3)
        if level == 2:
            shaded_rect(img, 8, 27, 23, 35, STONE, rng, brick=True)
    else:
        picket(13, 6, 34, 5)
        rect(img, 11, 22, 20, 23, WOOD[1])
        if level == 2:
            shaded_rect(img, 11, 28, 20, 35, STONE, rng, brick=True)
    if level == 2 and horiz:
        for bit, x0, x1 in ((E, 22, 31), (Wm, 0, 9)):
            if mask & bit:
                shaded_rect(img, x0, 27, x1, 35, STONE, rng, brick=True)
                for x in range(x0 + 2, x1 - 1, 5):
                    rect(img, x, 14, x + 1, 26, C('#6a6e7c'))
    return outline(img)


def make_wall_masks():
    for lv in (1, 2, 3):
        for m in range(16):
            save(wall_mask_img(m, lv), "b_wall_m%d" % m + ("" if lv == 1 else "_%d" % lv))


# ---------------- иконки ----------------
def make_icons():
    def icon(name, fn):
        img = new(16, 16)
        fn(img, ImageDraw.Draw(img))
        save(outline(img), "i_" + name)

    def wood(i, d):
        for y, c in ((4, WOOD[2]), (8, WOOD[3]), (11, WOOD[2])):
            d.rectangle([2, y, 12, y + 2], fill=c)
            d.rectangle([11, y, 13, y + 2], fill=WOOD[4])
    icon("wood", wood)

    def stone(i, d):
        d.polygon([(2, 12), (4, 5), (9, 3), (14, 8), (13, 13)], fill=STONE[3])
        d.polygon([(4, 5), (9, 3), (8, 8)], fill=STONE[4])
        d.polygon([(2, 12), (8, 8), (13, 13)], fill=STONE[2])
    icon("stone", stone)

    def iron(i, d):
        stone(i, d)
        for (x, y) in ((6, 8), (10, 9), (8, 5)):
            d.rectangle([x, y, x + 1, y + 1], fill=C('#e08a3c'))
    icon("iron", iron)

    def coal(i, d):
        d.polygon([(2, 12), (4, 5), (9, 3), (14, 8), (13, 13)], fill=C('#1a1a20'))
        d.polygon([(4, 5), (9, 3), (8, 7)], fill=C('#3a3a46'))
    icon("coal", coal)

    def berries(i, d):
        for (x, y) in ((4, 8), (8, 6), (7, 10), (10, 9)):
            d.ellipse([x, y, x + 3, y + 3], fill=C('#c8283a'))
        d.rectangle([7, 2, 8, 5], fill=C('#3d6c3a'))
    icon("berries", berries)

    def mush(i, d):
        d.pieslice([2, 3, 13, 12], 180, 360, fill=C('#b8381e'))
        d.rectangle([6, 8, 9, 13], fill=C('#d8cfb0'))
        d.rectangle([5, 5, 6, 6], fill=C('#f4ecd8'))
    icon("mushrooms", mush)

    def meat(i, d):
        d.ellipse([2, 3, 12, 11], fill=C('#b8402a'))
        d.ellipse([4, 4, 9, 8], fill=C('#d86a48'))
        d.rectangle([11, 9, 14, 13], fill=C('#e8e0c8'))
    icon("meat", meat)

    def fish(i, d):
        d.ellipse([2, 5, 11, 11], fill=C('#7aa0b8'))
        d.polygon([(10, 8), (14, 4), (14, 12)], fill=C('#5a80a0'))
        d.rectangle([4, 7, 5, 8], fill=C('#101820'))
    icon("fish", fish)

    def grain(i, d):
        for x in (4, 7, 10):
            d.line([x, 14, x, 5], fill=C('#c8a63c'))
            d.rectangle([x - 1, 3, x + 1, 6], fill=C('#e8c860'))
    icon("grain", grain)

    def plank(i, d):
        for y in (3, 7, 11):
            d.rectangle([1, y, 14, y + 2], fill=WOOD[4])
            d.line([1, y + 2, 14, y + 2], fill=WOOD[2])
    icon("plank", plank)

    def axe(i, d):
        d.line([4, 14, 11, 3], fill=WOOD[3], width=2)
        d.polygon([(8, 2), (14, 4), (12, 9), (9, 6)], fill=C('#aab0b8'))
    icon("axe", axe)

    def pick(i, d):
        d.line([3, 14, 11, 4], fill=WOOD[3], width=2)
        d.arc([2, 1, 14, 9], 200, 340, fill=C('#aab0b8'), width=2)
    icon("pickaxe", pick)

    def spear(i, d):
        d.line([2, 14, 12, 3], fill=WOOD[3], width=2)
        d.polygon([(12, 1), (15, 2), (13, 6)], fill=C('#cdd2d8'))
    icon("spear", spear)

    def crystal(i, d):
        d.polygon([(8, 1), (13, 6), (8, 14), (3, 6)], fill=C('#2aa0b8'))
        d.polygon([(8, 1), (8, 14), (3, 6)], fill=C('#6fe0ee'))
    icon("crystal", crystal)

    def bread(i, d):
        d.ellipse([2, 5, 14, 12], fill=C('#b8822c'))
        d.ellipse([4, 5, 12, 9], fill=C('#d8a248'))
    icon("bread", bread)

    def med(i, d):
        d.rectangle([4, 4, 11, 13], fill=C('#d8d8e0'))
        d.rectangle([7, 6, 8, 11], fill=C('#c8283a')); d.rectangle([5, 8, 10, 9], fill=C('#c8283a'))
        d.rectangle([6, 2, 9, 3], fill=WOOD[3])
    icon("medicine", med)

    def food(i, d):
        berries(i, d)
        d.ellipse([8, 9, 13, 13], fill=C('#b8402a'))
    icon("food", food)

    for nm, col in (("hp", '#c8283a'), ("hunger", '#c8883a'), ("thirst", '#3a8ac8'), ("energy", '#e8d040'), ("warm", '#e8683a')):
        icon(nm, lambda i, d, col=col: (d.ellipse([3, 3, 12, 12], fill=C(col)), d.ellipse([5, 5, 8, 8], fill=(255, 255, 255, 120))))


def make_misc():
    # свет для PointLight2D
    n = 128
    yy, xx = np.mgrid[0:n, 0:n]
    d = np.sqrt((xx - n / 2 + 0.5) ** 2 + (yy - n / 2 + 0.5) ** 2) / (n / 2)
    v = np.clip(1 - d, 0, 1) ** 1.6
    a = np.zeros((n, n, 4), dtype=np.uint8)
    a[..., 0] = (v * 255).astype(np.uint8); a[..., 1] = a[..., 0]; a[..., 2] = a[..., 0]; a[..., 3] = 255
    Image.fromarray(a).save(os.path.join(OUT, "fx_light.png"))
    # иконка приложения
    img = Image.new("RGBA", (192, 192), C('#0e1420'))
    d = ImageDraw.Draw(img)
    for i in range(192):
        d.line([(0, i), (192, i)], fill=lerp((14, 20, 32, 255), (60, 30, 24, 255), i / 192))
    d.ellipse([56, 20, 136, 100], fill=C('#d8a860'))
    d.ellipse([70, 26, 140, 96], fill=C('#0e1420'))
    d.polygon([(0, 150), (40, 110), (80, 140), (120, 100), (192, 150), (192, 192), (0, 192)], fill=C('#141018'))
    for x, h in ((30, 40), (60, 56), (130, 50), (160, 38)):
        d.polygon([(x - 14, 160), (x, 160 - h - 10), (x + 14, 160)], fill=C('#1b3a25'))
    d.rectangle([84, 118, 112, 160], fill=C('#46301f'))
    d.polygon([(76, 120), (98, 94), (120, 120)], fill=C('#7c3320'))
    d.rectangle([94, 132, 102, 160], fill=C('#e8b84a'))
    if not os.path.exists(os.path.join(HERE, "..", "icon.png")):
        img.save(os.path.join(HERE, "..", "icon.png"))


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(4))


# ---------------- звуки ----------------
SR = 22050


def wav(name, data, vol=0.9):
    data = np.clip(data * vol, -1, 1)
    pcm = (data * 32767).astype(np.int16)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(pcm.tobytes())


def env(n, a=0.005, d=0.15):
    t = np.arange(n) / SR
    return np.minimum(t / a, 1) * np.exp(-t / d)


def make_sounds():
    rng = np.random.default_rng(5)
    n = int(SR * 0.22)
    t = np.arange(n) / SR
    wav("s_chop", (rng.standard_normal(n) * 0.5 + np.sin(2 * np.pi * 110 * t)) * env(n, 0.002, 0.06))
    n = int(SR * 0.3)
    t = np.arange(n) / SR
    wav("s_mine", (np.sin(2 * np.pi * 1500 * t) * 0.5 + np.sin(2 * np.pi * 2300 * t) * 0.3 + rng.standard_normal(n) * 0.15) * env(n, 0.001, 0.05))
    n = int(SR * 0.4)
    t = np.arange(n) / SR
    k = (np.sin(2 * np.pi * 180 * t) + rng.standard_normal(n) * 0.3) * env(n, 0.002, 0.04)
    k2 = np.roll(k, int(SR * 0.18)); k2[:int(SR * 0.18)] = 0
    wav("s_build", k + k2 * 0.8)
    n = int(SR * 0.07)
    t = np.arange(n) / SR
    wav("s_click", np.sin(2 * np.pi * 760 * t) * env(n, 0.002, 0.02), 0.6)
    # дождь: шум с низкочастотным фильтром
    n = SR * 3
    x = rng.standard_normal(n)
    y = np.convolve(x, np.ones(6) / 6, mode="same")
    fade = np.minimum(np.arange(n) / 2000, 1) * np.minimum((n - np.arange(n)) / 2000, 1)
    wav("s_rain", y * fade * 0.5)
    # музыка: Am - F - C - G, арпеджио и пэд
    chords = [(57, 60, 64), (53, 57, 60), (48, 52, 55), (55, 59, 62)]
    beat = 0.5
    total = int(SR * beat * 8 * len(chords))
    out = np.zeros(total)

    def hz(m):
        return 440.0 * 2 ** ((m - 69) / 12)
    for ci, ch in enumerate(chords):
        base = int(ci * 8 * beat * SR)
        for step in range(8):
            note = ch[[0, 1, 2, 1, 2, 1, 0, 1][step]] + (12 if step % 4 == 2 else 0)
            s = base + int(step * beat * SR)
            m = int(SR * 1.1)
            tt = np.arange(m) / SR
            tone = (2 / math.pi) * np.arcsin(np.sin(2 * np.pi * hz(note) * tt)) * env(m, 0.01, 0.35)
            out[s:s + m] += tone[:max(0, min(m, total - s))] * 0.22 if s + m <= total else tone[:total - s] * 0.22
        m = int(SR * beat * 8)
        tt = np.arange(m) / SR
        padenv = np.minimum(tt / 1.5, 1) * np.minimum((m / SR - tt) / 1.5, 1)
        for nt in ch:
            out[base:base + m] += np.sin(2 * np.pi * hz(nt - 12) * tt) * padenv * 0.07
    out *= np.minimum(np.arange(total) / 400, 1) * np.minimum((total - np.arange(total)) / 400, 1)
    wav("m_theme", out, 0.8)


def make_glove():
    """Белая перчатка с поднятым пальцем: указывает на подсказки в чате."""
    rows = [
        "......KKK.......",
        ".....KWWWK......",
        ".....KWWWK......",
        ".....KWWWK......",
        ".....KWWWK......",
        "...KKKWWWKKK....",
        "..KWWKWWWKWWKK..",
        "..KWWKWWWKWWKWK.",
        "..KWWWWWWWWWWWK.",
        "..KWWWWWWWWWWWK.",
        "..KGWWWWWWWWWGK.",
        "...KWWWWWWWWWK..",
        "...KGWWWWWWWGK..",
        "....KWWWWWWWK...",
        "....KKKKKKKKK...",
        "....KBBBBBBBK...",
        "....KBBBBBBBK...",
        "....KKKKKKKKK...",
    ]
    col = {"K": (24, 20, 30, 255), "W": (250, 250, 250, 255), "G": (190, 195, 210, 255), "B": (70, 120, 220, 255)}
    img = new(16, 18)
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch in col:
                img.putpixel((x, y), col[ch])
    save(img, "u_glove")


# ---------------- конь в стиле жителей: плоские цвета и тёмный контур ----------------
def draw_horse(pose, f):
    img = new(36, 30)
    d = ImageDraw.Draw(img)
    coat, shade, far, light = C('#e9e4da'), C('#c3bcb4'), C('#a8a19e'), C('#fbf8f1')
    mane, mane2, hoof, nose, eye = C('#8f98ab'), C('#b6bdcb'), C('#2b2430'), C('#c2a6a2'), C('#1a1418')
    a_dx, a_up = [2, 0, -2, 0][f], [0, 0, 0, 1][f]
    b_dx, b_up = [-2, 0, 2, 0][f], [0, 1, 0, 0][f]
    if pose != "walk":
        a_dx = a_up = b_dx = b_up = 0

    def leg(x, dx, up, col):
        fx, fy = x + dx, 27 - up * 2
        for y in range(17, fy - 1):  # ровные ноги по строкам: без разрывов над копытом
            px = x + round(dx * (y - 17) / max(1, fy - 19))
            d.rectangle([px, y, px + 1, y], fill=col)
        d.rectangle([fx, fy - 1, fx + 1, fy], fill=hoof)

    bob = 1 if (pose == "walk" and f % 2 == 1) else 0
    leg(10, b_dx, b_up, far)
    leg(19, a_dx, a_up, far)
    d.polygon([(7, 11 + bob), (3, 13), (2, 17), (2, 22), (4, 23), (5, 18), (7, 15)], fill=mane)
    d.line([(4, 15), (3, 21)], fill=mane2)
    d.ellipse([5, 10 + bob, 14, 19 + bob], fill=coat)
    d.ellipse([17, 10 + bob, 25, 20 + bob], fill=coat)
    d.rectangle([9, 11 + bob, 21, 19 + bob], fill=coat)
    d.line([(8, 19 + bob), (22, 19 + bob)], fill=shade)
    d.line([(10, 18 + bob), (17, 18 + bob)], fill=shade)
    d.line([(8, 11 + bob), (13, 11 + bob)], fill=light)
    leg(7, a_dx, a_up, coat)
    leg(22, b_dx, b_up, coat)
    if pose == "walk" or (pose == "graze" and f == 0):
        o = bob
        d.polygon([(18, 12 + o), (24, 4 + o), (29, 5 + o), (25, 14 + o)], fill=coat)
        d.polygon([(24, 3 + o), (29, 3 + o), (33, 8 + o), (33, 10 + o), (30, 11 + o), (26, 8 + o)], fill=coat)
        d.line([(18, 11 + o), (24, 3 + o)], fill=mane, width=2)
        d.line([(19, 11 + o), (23, 6 + o)], fill=mane2)
        d.rectangle([24, 1 + o, 25, 3 + o], fill=coat)
        d.rectangle([28, 1 + o, 28, 3 + o], fill=shade)
        d.rectangle([31, 8 + o, 33, 10 + o], fill=nose)
        img.putpixel((32, 9 + o), eye)
        img.putpixel((28, 6 + o), eye)
    elif pose == "graze" and f == 1:
        d.polygon([(19, 12), (27, 9), (30, 13), (24, 17)], fill=coat)
        d.polygon([(27, 8), (31, 9), (34, 14), (33, 16), (30, 16), (27, 12)], fill=coat)
        d.line([(19, 11), (27, 8)], fill=mane, width=2)
        d.rectangle([27, 6, 28, 8], fill=coat)
        d.rectangle([31, 13, 33, 15], fill=nose)
        img.putpixel((30, 11), eye)
    else:
        c = 1 if f == 3 else 0  # жуёт
        d.polygon([(19, 12), (25, 12), (31, 19), (27, 22)], fill=coat)
        d.polygon([(27, 18), (31, 18), (34, 23 - c), (34, 25 - c), (31, 26 - c), (28, 23)], fill=coat)
        d.line([(19, 12), (25, 12), (31, 19)], fill=mane, width=2)
        d.rectangle([27, 15, 28, 18], fill=coat)
        d.rectangle([32, 23 - c, 34, 25 - c], fill=nose)
        img.putpixel((30, 21), eye)
    return outline(img)


def make_horse():
    sheet = new(36 * 4, 30 * 2)
    for f in range(4):
        sheet.paste(draw_horse("walk", f), (f * 36, 0))
        sheet.paste(draw_horse("graze", f), (f * 36, 30))
    save(sheet, "a_horse")


# ---------------- снег на старых деревьях и кустах: отдельный слой поверх спрайта ----------------
def snow_layer(name, frame_w, flecks):
    src = np.array(Image.open(os.path.join(OUT, name + ".png")).convert("RGBA"))
    h, w = src.shape[:2]
    out = np.zeros_like(src)
    rng = np.random.default_rng(sum(map(ord, name)))
    ink = np.array(OUTLINE[:3])
    body = (src[..., 3] >= 200) & (np.abs(src[..., :3].astype(int) - ink).sum(axis=2) > 6)
    white, blue = np.array(C('#eef5fb')), np.array(C('#b9cde0'))
    for x in range(w):
        for y in range(1, h - 1):
            if body[y, x] and not body[y - 1, x]:
                out[y, x] = white
                if body[y + 1, x] and rng.random() < 0.55:
                    out[y + 1, x] = white if rng.random() < 0.4 else blue
    for fx in range(0, w, frame_w):
        rows = np.where(body[:, fx:fx + frame_w].any(axis=1))[0]
        if len(rows) == 0:
            continue
        top, span = rows[0], rows[-1] - rows[0] + 1
        for y in range(top, int(top + span * 0.68)):
            for x in range(fx, fx + frame_w - 1):
                if body[y, x] and body[y, x + 1] and rng.random() < flecks * (1.0 - (y - top) / span):
                    out[y, x] = white
                    out[y, x + 1] = blue
    save(Image.fromarray(out), name + "_snow")


def make_snow_layers():
    snow_layer("o_pine", 40, 0.11)
    snow_layer("o_oak", 48, 0.13)
    snow_layer("o_dead", 40, 0.0)
    snow_layer("o_bush", 32, 0.14)


if __name__ == "__main__":
    import sys
    if len(sys.argv) > 1:
        for fn in sys.argv[1:]:
            globals()[fn]()
        raise SystemExit
    make_terrain(); make_trees(); make_rocks(); make_plants(); make_ruins()
    make_buildings(); make_upgrades(); make_chars(); make_animals(); make_winter(); make_icons(); make_misc(); make_glove(); make_horse(); make_snow_layers()
    print("assets:", len(os.listdir(OUT)))
