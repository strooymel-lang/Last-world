"""Оригинальные звери, птицы, рыбы, заборы, ворота и рамки шкал трёх уровней графики.

python3 tools/make_fauna_art.py   (из корня проекта; нужны numpy и Pillow)

Ярус 0 «Низкая»: прежние простые пиксельные листы (в стиле жителей 16x24), собранные в общий атлас.
Ярус 1 «Средняя»: подробные фигуры x2, три тона и тонкий контур.
Ярус 2 «Ультра»: x3, мягкие объёмы, шерсть, приглушённые цвета.
"""
import math
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SS = 4          # суперсэмплинг
SCALE = [1, 2, 3]
PAD = 4         # место под тень у наземных зверей, в игровых точках
OUT = "assets"


def rgb(c):
    c = c.lstrip("#")
    return tuple(int(c[i:i + 2], 16) for i in (0, 2, 4))


class Art:
    """Холст в игровых точках: fw x fh, рисуется в k раз крупнее."""

    def __init__(self, fw, fh, tier, seed=1):
        self.tier = tier
        self.s = SCALE[tier]
        self.k = self.s * SS
        self.w, self.h = fw * self.s, fh * self.s
        self.img = Image.new("RGBA", (self.w * SS, self.h * SS), (0, 0, 0, 0))
        self.rng = random.Random(seed)

    def _mask(self, kind, pts, width=1.0):
        m = Image.new("L", self.img.size, 0)
        d = ImageDraw.Draw(m)
        k = self.k
        if kind == "oval":
            x, y, rx, ry = pts
            d.ellipse([(x - rx) * k, (y - ry) * k, (x + rx) * k, (y + ry) * k], fill=255)
        elif kind == "poly":
            d.polygon([(x * k, y * k) for x, y in pts], fill=255)
        else:  # линия с круглыми концами
            p = [(x * k, y * k) for x, y in pts]
            r = width * k / 2.0
            d.line(p, fill=255, width=max(1, int(width * k)), joint="curve")
            for x, y in (p[0], p[-1]):
                d.ellipse([x - r, y - r, x + r, y + r], fill=255)
        return m

    def _put(self, mask, col, alpha=255, volume=1.0):
        box = mask.getbbox()
        if box is None:
            return
        a = np.asarray(mask, np.float32) / 255.0
        h, w = a.shape
        c = np.empty((h, w, 3), np.float32)
        c[:] = col
        if volume > 0 and self.tier > 0:
            d = max(1, int((1.3 if self.tier == 1 else 1.7) * self.k))
            up = np.zeros_like(a)
            up[d:, :] = a[:-d, :]          # сдвиг вниз: чего не накрыл - верхняя кромка
            dn = np.zeros_like(a)
            dn[:-d, :] = a[d:, :]
            light = np.clip(a - up, 0, 1)
            dark = np.clip(a - dn, 0, 1)
            if self.tier == 2:
                blur = ImageFilter.GaussianBlur(self.k * 0.8)
                light = np.asarray(Image.fromarray((light * 255).astype(np.uint8)).filter(blur), np.float32) / 255.0
                dark = np.asarray(Image.fromarray((dark * 255).astype(np.uint8)).filter(blur), np.float32) / 255.0
                y0, y1 = box[1], box[3]
                grad = np.clip((np.arange(h, dtype=np.float32) - y0) / max(1, y1 - y0), 0, 1)[:, None]
                c *= (1.10 - 0.22 * grad)[..., None]
                lk, dk = 0.42 * volume, 0.46 * volume
            else:
                lk, dk = 0.24 * volume, 0.28 * volume
            c += (255 - c) * (light * lk)[..., None]
            c *= (1 - dark * dk)[..., None]
        layer = np.dstack([np.clip(c, 0, 255), a * alpha]).astype(np.uint8)
        self.img.alpha_composite(Image.fromarray(layer, "RGBA"))

    def oval(self, x, y, rx, ry, col, alpha=255, volume=1.0):
        self._put(self._mask("oval", (x, y, rx, ry)), col, alpha, volume)

    def poly(self, pts, col, alpha=255, volume=1.0):
        self._put(self._mask("poly", pts), col, alpha, volume)

    def line(self, pts, col, width, alpha=255, volume=0.7):
        self._put(self._mask("line", pts, width), col, alpha, volume)

    def fur(self, n, length=1.6, strength=34, angle=0.35):
        """Штрихи шерсти/перьев только по уже нарисованному телу."""
        if self.tier == 0:
            return
        base = np.asarray(self.img, np.uint8)
        ys, xs = np.nonzero(base[..., 3] > 200)
        if len(xs) == 0:
            return
        lay = Image.new("RGBA", self.img.size, (0, 0, 0, 0))
        d = ImageDraw.Draw(lay)
        n = n if self.tier == 2 else n // 3
        for _ in range(n):
            i = self.rng.randrange(len(xs))
            x, y = int(xs[i]), int(ys[i])
            r, g, b = (int(v) for v in base[y, x, :3])
            delta = self.rng.choice((-strength, strength))
            col = tuple(int(max(0, min(255, v + delta))) for v in (r, g, b)) + (110 if self.tier == 2 else 170,)
            ln = length * self.k * self.rng.uniform(0.5, 1.0)
            d.line([x, y, x - ln * math.cos(angle), y + ln * math.sin(angle)], fill=col, width=max(1, int(self.k * 0.33)))
        clip = np.asarray(lay).copy()
        clip[..., 3] = (clip[..., 3] * (base[..., 3] / 255.0)).astype(np.uint8)
        self.img.alpha_composite(Image.fromarray(clip, "RGBA"))

    def done(self):
        im = self.img
        if self.tier > 0:
            # тонкий контур: на «Средней» заметный, на «Ультра» - едва мягкая кромка
            a = im.getchannel("A")
            grow = a.filter(ImageFilter.MaxFilter(int(self.k * 0.55) // 2 * 2 + 1))
            ink = Image.new("RGBA", im.size, (28, 20, 24, 0))
            ink.putalpha(grow.point(lambda v: int(v * (0.82 if self.tier == 1 else 0.45))))
            ink.alpha_composite(im)
            im = ink
        return im.resize((self.w, self.h), Image.LANCZOS)


# ------------------------------------------------------------------ четвероногие
# Размеры в игровых точках исходного кадра; зверь смотрит вправо.
BEASTS = {
    "bear": dict(fw=40, fh=30, body="#5b3d2b", belly="#6f4b34", head="#62412d", muzzle="#a67c57", leg="#4a3124",
                 bx=17, by=17, rx=13.5, ry=8.6, hx=31.5, hy=14, hr=6.4, snout=(5.0, 3.0), ears="round", tail="stub", legw=5.4, hump=True),
    "polar": dict(fw=40, fh=30, body="#e6e4da", belly="#f4f1e6", head="#e9e6db", muzzle="#f6f2e8", leg="#cfd1d0",
                  bx=17, by=17, rx=13.5, ry=8.2, hx=32, hy=13, hr=5.8, snout=(5.4, 2.8), ears="round", tail="stub", legw=5.2, hump=False),
    "boar": dict(fw=32, fh=22, body="#4f3b2f", belly="#66503e", head="#4a372c", muzzle="#9a776b", leg="#33261f",
                 bx=13, by=12, rx=10.6, ry=6.8, hx=23.5, hy=12.5, hr=5.2, snout=(5.0, 2.6), ears="small", tail="curl", legw=2.9, tusk=True, bristle=True),
    "deer": dict(fw=32, fh=28, body="#96633a", belly="#d9bd92", head="#9c6a40", muzzle="#c49a6e", leg="#6c4527",
                 bx=13, by=16, rx=9.4, ry=5.4, hx=24.5, hy=8, hr=3.7, snout=(4.2, 2.0), ears="point", tail="white", legw=2.2, neck=True, antlers=True),
    "fox": dict(fw=28, fh=16, body="#d5691f", belly="#f0e1c8", head="#dc7226", muzzle="#f2e6d2", leg="#3a2319",
                bx=13, by=9, rx=7.6, ry=3.8, hx=22, hy=7, hr=3.4, snout=(4.0, 1.5), ears="point", tail="brush", legw=1.8),
    "rabbit": dict(fw=16, fh=12, body="#94826a", belly="#d9cdb8", head="#9b8970", muzzle="#e6dcc9", leg="#77674f",
                   bx=6.6, by=7.6, rx=4.6, ry=3.3, hx=11.3, hy=6, hr=2.7, snout=(1.4, 1.2), ears="long", tail="puff", legw=1.6, hop=True),
    "ram": dict(fw=28, fh=22, body="#c9c0ac", belly="#ded6c4", head="#6b5646", muzzle="#8d7663", leg="#3d3029",
                bx=12, by=11.6, rx=9.4, ry=6.6, hx=21.8, hy=9, hr=4.2, snout=(3.2, 2.4), ears="side", tail="stub", legw=2.6, wool=True, horns=True),
    "sheep": dict(fw=24, fh=20, body="#eae6da", belly="#f6f3ea", head="#453832", muzzle="#6b5a50", leg="#342a26",
                  bx=10.4, by=10.8, rx=8.4, ry=6.0, hx=18.8, hy=9.4, hr=3.6, snout=(2.6, 2.1), ears="side", tail="stub", legw=2.3, wool=True),
    "wolf": dict(fw=32, fh=22, body="#55565f", belly="#9a98a0", head="#5b5c66", muzzle="#a7a4a8", leg="#34343c",
                 bx=14, by=11.5, rx=9.6, ry=4.8, hx=24.5, hy=8.4, hr=4.1, snout=(5.0, 2.0), ears="point", tail="bushy", legw=2.4, neck=True, eye="#f5c43a"),
}
BEAST_ORDER = ["bear", "polar", "boar", "deer", "fox", "rabbit", "ram", "sheep", "wolf"]


def muted(c, tier):
    """«Ультра» - природные приглушённые цвета."""
    if tier != 2:
        return c
    g = sum(c) / 3.0
    return tuple(int(v * 0.86 + g * 0.14) for v in c)


def beast_frame(name, f, tier):
    p = BEASTS[name]
    a = Art(p["fw"], p["fh"], tier, seed=sum(map(ord, name)))
    col = lambda key: muted(rgb(p[key]), tier)
    dark = lambda c, k=0.72: tuple(int(v * k) for v in c)
    ground = p["fh"] - 0.7
    moving = f > 0
    ph = 2 * math.pi * (f - 1) / 8.0 if moving else 0.0
    hop = max(0.0, math.sin(ph)) * 2.2 if p.get("hop") and moving else 0.0
    bob = (-abs(math.sin(ph)) * 0.6 if moving else 0.0) - hop
    bx, by, rx, ry = p["bx"], p["by"] + bob, p["rx"], p["ry"]
    hx, hy, hr = p["hx"], p["hy"] + bob * 0.8, p["hr"]

    def leg(x0, off, far):
        amp = min(3.2, rx * 0.26)
        dx = math.sin(ph + off) * amp if moving else 0.0
        lift = max(0.0, math.cos(ph + off)) * min(2.2, (ground - by) * 0.22) if moving else 0.0
        if p.get("hop"):
            dx = math.sin(ph) * 1.6 if moving else 0.0
            lift = hop
        top = (x0, by + ry * 0.35)
        foot = (x0 + dx, ground - lift - p["legw"] * 0.3)
        knee = ((top[0] + foot[0]) / 2 + (-0.6 if x0 < bx else 0.5), (top[1] + foot[1]) / 2)
        c = dark(col("leg"), 0.68) if far else col("leg")
        a.line([top, knee], c, p["legw"])
        a.line([knee, foot], c, p["legw"] * 0.78)
        a.oval(foot[0] + p["legw"] * 0.18, foot[1] + p["legw"] * 0.12, p["legw"] * 0.52, p["legw"] * 0.34, dark(c, 0.7), volume=0.4)

    front, back = bx + rx * 0.62, bx - rx * 0.64
    leg(front + 1.2, math.pi, True)
    leg(back + 1.2, 0.0, True)

    # хвост
    tx, ty = bx - rx * 0.92, by - ry * 0.2
    wag = math.sin(ph) * 0.8 if moving else 0.0
    t = p["tail"]
    if t == "brush":
        a.line([(tx + 1, ty), (tx - 4, ty - 0.5 + wag), (tx - 8, ty - 1.5 + wag)], col("body"), 3.6)
        a.oval(tx - 8.2, ty - 1.6 + wag, 2.1, 1.7, col("belly"))
    elif t == "bushy":
        a.line([(tx + 1, ty), (tx - 3, ty + 1.4 + wag), (tx - 5.6, ty + 4.2 + wag)], col("body"), 3.2)
    elif t == "curl":
        a.line([(tx + 0.5, ty), (tx - 1.6, ty - 1.4), (tx - 0.6, ty - 2.6 + wag)], col("body"), 1.0)
    elif t == "puff":
        a.oval(tx - 0.2, ty + 0.6, 1.8, 1.7, col("belly"))
    elif t == "white":
        a.oval(tx - 0.3, ty - 0.6, 2.0, 2.4, col("belly"))
    else:
        a.oval(tx + 0.3, ty + 0.4, 2.2, 1.9, col("body"))

    # туловище
    if p.get("neck"):
        a.poly([(bx + rx * 0.35, by - ry * 0.75), (hx - hr * 0.8, hy - hr * 0.5), (hx + hr * 0.3, hy + hr * 0.7),
                (bx + rx * 0.95, by + ry * 0.35)], col("body"), volume=0.6)
    if p.get("wool"):
        a.oval(bx, by, rx * 0.96, ry * 0.94, col("body"))
        r = random.Random(7)
        for i in range(16):
            ang = i / 16.0 * 2 * math.pi
            a.oval(bx + math.cos(ang) * rx * 0.76, by + math.sin(ang) * ry * 0.72, r.uniform(2.0, 2.8), r.uniform(1.8, 2.4),
                   col("body"), volume=0.85)
        a.oval(bx + 0.5, by - 0.4, rx * 0.7, ry * 0.66, col("belly"), volume=0.25)
    else:
        a.oval(bx, by, rx, ry, col("body"))
        a.oval(bx - rx * 0.5, by - ry * 0.08, rx * 0.52, ry * 0.96, col("body"))
        a.oval(bx + rx * 0.5, by - ry * 0.1, rx * 0.52, ry * 0.98, col("body"))
        if p.get("hump"):
            a.oval(bx + rx * 0.3, by - ry * 0.62, rx * 0.42, ry * 0.52, col("body"))
        a.oval(bx + rx * 0.05, by + ry * 0.52, rx * 0.72, ry * 0.42, col("belly"), alpha=210, volume=0.2)
    if p.get("bristle"):
        for i in range(9):
            x = bx - rx * 0.55 + i * rx * 0.15
            y = by - ry * (1.0 - abs(i - 4) * 0.02)
            a.poly([(x - 1.1, y + 1.2), (x - 0.6, y - 1.6), (x + 1.1, y + 0.8)], dark(col("body"), 0.6), volume=0.3)
    if name == "deer":
        for sx, sy in ((-4, -2), (-1, -3), (2, -2.4), (-6, 0)):
            a.oval(bx + sx, by + sy, 0.55, 0.45, col("belly"), alpha=190, volume=0.0)
    if name == "wolf":
        a.line([(bx - rx * 0.6, by - ry * 0.72), (bx + rx * 0.55, by - ry * 0.9)], dark(col("body"), 0.65), 2.0, alpha=220)

    leg(front - 1.0, 0.0, False)
    leg(back - 1.0, math.pi, False)

    # голова
    far_ear = dark(col("head"), 0.7)

    def ears(dx, c):
        e = p["ears"]
        if e == "round":
            a.oval(hx - hr * 0.45 + dx, hy - hr * 0.85, hr * 0.34, hr * 0.34, c)
            a.oval(hx - hr * 0.45 + dx, hy - hr * 0.82, hr * 0.17, hr * 0.17, dark(c, 0.62), volume=0)
        elif e == "point":
            x = hx - hr * 0.35 + dx
            a.poly([(x - hr * 0.42, hy - hr * 0.55), (x - hr * 0.1, hy - hr * 1.75), (x + hr * 0.42, hy - hr * 0.6)], c)
            a.poly([(x - hr * 0.16, hy - hr * 0.72), (x - hr * 0.08, hy - hr * 1.35), (x + hr * 0.14, hy - hr * 0.74)], dark(c, 0.55), volume=0)
        elif e == "long":
            x = hx - hr * 0.3 + dx
            flop = math.sin(ph) * 0.5
            a.line([(x, hy - hr * 0.6), (x - 1.2 - flop, hy - hr * 2.0)], c, 1.35)
            a.line([(x - 0.1, hy - hr * 0.9), (x - 1.0 - flop, hy - hr * 1.8)], muted(rgb("#c99a92"), tier), 0.45, volume=0)
        elif e == "small":
            x = hx - hr * 0.4 + dx
            a.poly([(x - 1.4, hy - hr * 0.6), (x - 0.4, hy - hr * 1.4), (x + 1.3, hy - hr * 0.7)], c)
        else:
            a.line([(hx - hr * 0.55 + dx, hy - hr * 0.4), (hx - hr * 1.3 + dx, hy - hr * 0.05)], c, 1.7)

    ears(1.7, far_ear)
    if p.get("antlers"):
        for dx, c in ((1.6, muted(rgb("#9c8463"), tier)), (-0.4, muted(rgb("#d8bf94"), tier))):
            base = (hx - 0.8 + dx, hy - hr * 0.75)
            top = (base[0] - 1.6, base[1] - 4.6)
            a.line([base, (base[0] - 1.2, base[1] - 2.6), top], c, 0.95)
            a.line([(base[0] - 0.6, base[1] - 1.4), (base[0] + 1.8, base[1] - 3.2)], c, 0.8)
            a.line([(base[0] - 1.3, base[1] - 2.9), (base[0] - 3.6, base[1] - 3.9)], c, 0.75)
    a.oval(hx, hy, hr, hr * 0.92, col("head"))
    sl, sh = p["snout"]
    a.poly([(hx + hr * 0.3, hy - sh * 0.62), (hx + hr * 0.45 + sl, hy + hr * 0.12 - sh * 0.3),
            (hx + hr * 0.45 + sl, hy + hr * 0.12 + sh * 0.55), (hx + hr * 0.2, hy + hr * 0.82)], col("muzzle"), volume=0.7)
    nose = (hx + hr * 0.45 + sl, hy + hr * 0.12 - sh * 0.02)
    a.oval(nose[0] - 0.25, nose[1], max(0.55, sh * 0.34), max(0.5, sh * 0.34), rgb("#1d1416"), volume=0.3)
    if p.get("tusk"):
        a.line([(hx + hr * 0.7, hy + hr * 0.6), (hx + hr * 1.15, hy + hr * 0.2)], rgb("#efe6cf"), 0.9)
    ears(0.0, col("head"))
    if p.get("horns"):
        c = muted(rgb("#b99c6c"), tier)
        cx, cy = hx - hr * 0.25, hy - hr * 0.35
        pts = []
        for i in range(12):
            ang = -math.pi * 0.55 - i / 11.0 * math.pi * 1.55
            rad = hr * (0.95 - i * 0.045)
            pts.append((cx + math.cos(ang) * rad, cy + math.sin(ang) * rad))
        a.line(pts[:7], c, 1.9)
        a.line(pts[6:], c, 1.25)
        for i in (2, 4, 6, 8):
            a.oval(pts[i][0], pts[i][1], 0.45, 0.45, dark(c, 0.6), alpha=200, volume=0)
    eye = rgb(p.get("eye", "#140d10"))
    ex, ey = hx + hr * 0.32, hy - hr * 0.18
    er = max(0.5, hr * 0.14)
    a.oval(ex, ey, er, er, eye, volume=0)
    if tier > 0 and hr > 3:
        a.oval(ex + er * 0.3, ey - er * 0.35, er * 0.34, er * 0.34, rgb("#fff6e0"), volume=0)
    a.fur(int(rx * ry * 6), length=1.3 if not p.get("wool") else 0.6, strength=28)
    return a.done()


# ------------------------------------------------------------------ конь
def horse_frame(row, i, tier):
    a = Art(36, 30, tier, seed=5)
    coat = muted(rgb("#e9e5da"), tier)
    mane = muted(rgb("#8e9bb4"), tier)
    far = muted(rgb("#b7b2ac"), tier)
    hoof = rgb("#2a2126")
    walking = row == 0
    ph = 2 * math.pi * i / 4.0
    bob = -abs(math.sin(ph)) * 0.7 if walking else 0.0
    by = 17.0 + bob
    down = 0.0 if walking or i == 0 else (0.35 if i == 1 else 1.0)
    chew = 0.6 if (not walking and i == 3) else 0.0

    def leg(x, off, c):
        dx = math.sin(ph + off) * 2.6 if walking else 0.0
        lift = max(0.0, math.cos(ph + off)) * 2.0 if walking else 0.0
        knee = (x + dx * 0.4, (by + 28.4) / 2 + 0.6 - lift * 0.4)
        foot = (x + dx, 28.2 - lift)
        a.line([(x, by + 1), knee], c, 2.9)
        a.line([knee, foot], c, 2.0)
        a.oval(foot[0] + 0.3, foot[1] + 0.3, 1.45, 0.9, hoof, volume=0.4)

    leg(21.5, math.pi, far)
    leg(10.5, 0.0, far)
    sway = math.sin(ph) * 0.8 if walking else (0.5 if i == 3 else 0.0)
    a.line([(7.5, by - 3), (4.2, by - 0.5 + sway), (3.6, by + 6 + sway)], mane, 3.6)
    a.oval(15, by, 9.0, 5.6, coat)
    a.oval(9.8, by - 0.6, 4.6, 5.4, coat)
    a.oval(20.4, by - 0.4, 4.4, 5.5, coat)
    leg(19.6, 0.0, coat)
    leg(8.6, math.pi, coat)
    # шея и голова: чем больше down, тем ниже морда
    hx = 27.4 + down * 2.2
    hy = 6.6 + bob + down * 15.4 + chew
    a.poly([(18.5, by - 4.6), (hx - 2.6, hy - 1.8), (hx + 0.6, hy + 2.6), (23.8, by + 1.6)], coat, volume=0.6)
    a.line([(19.6, by - 5.2), ((19.6 + hx) / 2 - 0.6, (by - 5.2 + hy) / 2 - 1.2), (hx - 2.0, hy - 3.0)], mane, 2.6)
    a.poly([(hx - 1.9, hy - 2.4), (hx - 1.2, hy - 5.6), (hx + 0.4, hy - 2.6)], coat)
    a.oval(hx, hy, 3.3, 3.0, coat)
    nx, ny = hx + 4.6 - down * 2.4, hy + 2.4 + down * 2.4
    a.poly([(hx - 0.4, hy - 2.8), (nx + 1.0, ny - 1.4), (nx - 0.2, ny + 1.6), (hx - 1.6, hy + 2.2)], coat, volume=0.7)
    a.oval(nx, ny, 1.9, 1.6, muted(rgb("#d4b9b4"), tier))
    a.oval(nx + 0.6, ny - 0.3, 0.45, 0.45, hoof, volume=0)
    a.oval(hx + 1.1, hy - 0.7, 0.6, 0.65, hoof, volume=0)
    a.poly([(hx + 0.2, hy - 2.9), (hx + 0.9, hy - 5.9), (hx + 2.0, hy - 2.4)], coat)
    a.fur(360, length=1.0, strength=20)
    return a.done()


# ------------------------------------------------------------------ птицы
def crow_frame(f, tier):
    a = Art(40, 32, tier, seed=11)
    body = muted(rgb("#27233c"), tier)
    wing = muted(rgb("#34305a"), tier)
    sheen = muted(rgb("#5a5f92"), tier)
    beak = muted(rgb("#d99b35"), tier)
    stand = f >= 8
    peck = f in (9, 10)
    cy = 20.0 if stand else 19.0
    hx, hy = (27.0, 16.0) if stand else (27.5, 16.5)
    if peck:
        hx, hy = 29.5, 22.0 if f == 10 else 20.5
    # хвост
    a.poly([(12, cy - 1), (2.5, cy - 3.4), (3.5, cy + 1.6), (12, cy + 2.6)], body)
    if stand:
        for x in (17.5, 22.5):
            a.line([(x, cy + 3), (x + 0.3, 27.6)], beak, 1.15)
            a.line([(x - 1.2, 28.2), (x + 2.2, 28.2)], beak, 1.0)
    up = [-0.35, -1.0, -0.7, 0.15, 0.6, 1.0, 0.5, -0.1][f] if not stand else 0.0

    def wing_shape(dx, col, k):
        sx, sy = 19.0 + dx, cy - 1.5
        tip = (sx - 8.0, sy - up * 12.0 * k + 0.5)
        a.poly([(sx + 4.5, sy), (sx + 0.5, sy - up * 7 * k - 1.0), tip, (tip[0] + 1.0, tip[1] + 2.2),
                (sx - 3.0, sy - up * 4 * k + 3.0), (sx - 3.5, sy + 2.4)], col)
        a.line([(sx + 1.5, sy - up * 3 * k), (tip[0] + 2.0, tip[1] + 1.0)], sheen, 0.8, alpha=190)

    if not stand:
        wing_shape(2.6, tuple(int(v * 0.72) for v in wing), 0.8)
    a.oval(18.5, cy, 9.2, 5.0, body)
    a.oval(23.5, cy - 0.8, 4.6, 4.2, body)
    a.oval(hx, hy, 4.4, 4.1, body)
    a.poly([(hx + 3.0, hy - 1.6), (hx + 9.0, hy + 0.9), (hx + 3.0, hy + 1.8)], beak)
    a.oval(hx + 1.4, hy - 0.8, 0.95, 0.95, rgb("#f3d468"), volume=0)
    a.oval(hx + 1.65, hy - 0.8, 0.45, 0.45, rgb("#171018"), volume=0)
    if stand:
        a.poly([(23, cy - 3.2), (13, cy - 2.4), (7, cy + 0.6), (13.5, cy + 2.6), (22, cy + 1.6)], wing)
        a.line([(21, cy - 1.4), (10, cy - 0.2)], sheen, 0.8, alpha=190)
        a.line([(20, cy + 0.4), (12, cy + 1.2)], sheen, 0.7, alpha=150)
    else:
        wing_shape(0.0, wing, 1.0)
    a.fur(150, length=1.6, strength=18, angle=0.15)
    return a.done()


def eagle_frame(f, tier):
    a = Art(48, 40, tier, seed=13)
    body = muted(rgb("#6d4428"), tier)
    wing = muted(rgb("#7b4f2e"), tier)
    tipc = muted(rgb("#3a2418"), tier)
    white = muted(rgb("#efe9d9"), tier)
    yellow = muted(rgb("#e2ac2e"), tier)
    cy = 23.0
    up = [0.05, 0.55, 1.0, 0.6, 0.0, -0.55, -0.95, -0.5][f]
    a.poly([(14, cy - 1.5), (4, cy - 3.4), (3.4, cy + 2.6), (14, cy + 3.0)], muted(rgb("#d9c9a6"), tier))
    for y in (-1.6, 0.6):
        a.line([(5, cy + y), (12, cy + y * 0.6)], body, 0.8, alpha=190)

    def wing_shape(dx, c, ct, k):
        sx, sy = 25.0 + dx, cy - 1.5
        tip = (sx - 9.0, sy - up * 16.0 * k + 1.0)
        mid = (sx - 3.0, sy - up * 9.0 * k - 1.6)
        a.poly([(sx + 5.0, sy), mid, tip, (tip[0] - 1.5, tip[1] + 3.0), (sx - 9.0, sy - up * 7.0 * k + 3.4),
                (sx - 4.0, sy + 3.0)], c)
        for i in range(3):
            a.line([(tip[0] + 2.5, tip[1] + 1.0 + i * 0.3), (tip[0] - 2.8 + i * 1.3, tip[1] - up * 2.0 + i * 1.7)], ct, 1.3)

    wing_shape(3.0, tuple(int(v * 0.7) for v in wing), tipc, 0.75)
    a.oval(23.5, cy, 10.5, 5.6, body)
    a.oval(26.5, cy + 1.6, 6.0, 3.6, muted(rgb("#a87b4c"), tier), volume=0.4)
    for x in (22, 27):
        a.line([(x, cy + 4.4), (x + 1.0, cy + 7.0)], yellow, 1.3)
    a.oval(34.0, cy - 3.6, 4.8, 4.4, white)
    a.oval(31.0, cy - 1.4, 3.6, 3.4, white, volume=0.4)
    a.poly([(37.2, cy - 5.4), (43.4, cy - 3.4), (42.4, cy - 0.6), (41.0, cy - 2.2), (37.6, cy - 1.8)], yellow)
    a.oval(35.6, cy - 4.6, 0.95, 0.95, rgb("#2a1a10"), volume=0)
    a.line([(33.6, cy - 6.6), (37.0, cy - 5.6)], tipc, 0.8)
    wing_shape(0.0, wing, tipc, 1.0)
    a.fur(220, length=1.8, strength=22, angle=0.2)
    return a.done()


# ------------------------------------------------------------------ море
def shark_frame(f, tier):
    a = Art(64, 36, tier, seed=17)
    back = muted(rgb("#52708a"), tier)
    fin = muted(rgb("#405a73"), tier)
    belly = muted(rgb("#d8e0e4"), tier)
    swim = f < 8
    sw = math.sin(2 * math.pi * f / 8.0) * 3.4 if swim else 0.0
    cy = 19.0
    # хвост качается вверх-вниз, как на виде сбоку
    a.poly([(16, cy - 1.6), (5, cy - 11.5 + sw), (10.5, cy - 1 + sw * 0.6), (5.5, cy + 8 + sw), (16, cy + 2.2)], fin)
    a.poly([(28, cy - 5), (31.5, cy - 15.5), (37, cy - 6)], fin)
    top = [(11, cy - 1.4 + sw * 0.35), (20, cy - 4.6), (30, cy - 7.2), (42, cy - 7.0), (52, cy - 4.4), (60.5, cy - 0.4)]
    bot = [(56, cy + 2.6), (46, cy + 6.2), (33, cy + 6.6), (22, cy + 4.4), (12, cy + 1.4 + sw * 0.35)]
    a.poly(top + bot, back)
    a.poly([(18, cy + 2.0), (32, cy + 2.6), (46, cy + 1.6), (57, cy + 1.6), (47, cy + 5.9), (33, cy + 6.3), (22, cy + 4.2)], belly, volume=0.35)
    a.poly([(36, cy + 3.4), (29, cy + 13.0), (27, cy + 11.6), (31, cy + 3.6)], fin)
    a.poly([(22, cy + 4.0), (18, cy + 7.6), (25, cy + 5.2)], fin)
    for i in range(3):
        a.line([(43.0 - i * 2.6, cy - 2.8), (42.0 - i * 2.6, cy + 1.6)], fin, 0.75, alpha=230)
    if swim:
        a.line([(50, cy + 2.6), (56.5, cy + 1.6)], rgb("#2b2b38"), 0.8)
    else:
        deep = 4.6 if f == 9 else 3.0
        a.poly([(47, cy + 1.2), (59.5, cy - 0.2), (56.5, cy + deep), (50, cy + deep + 0.6)], rgb("#7a1622"), volume=0.2)
        for i in range(5):
            x = 49.0 + i * 2.1
            a.poly([(x - 0.8, cy + 1.0 - i * 0.2), (x, cy + 2.8 - i * 0.2), (x + 0.8, cy + 0.85 - i * 0.2)], rgb("#f4f4ee"), volume=0)
            a.poly([(x - 0.3, cy + deep + 0.3), (x + 0.5, cy + deep - 1.4), (x + 1.2, cy + deep)], rgb("#f4f4ee"), volume=0)
    a.oval(51.8, cy - 2.2, 1.15, 1.1, rgb("#111018"), volume=0)
    a.oval(52.2, cy - 2.6, 0.4, 0.4, rgb("#eef6ff"), volume=0)
    a.line([(18, cy - 3.0), (34, cy - 5.6), (48, cy - 4.6)], muted(rgb("#8fb0c6"), tier), 0.7, alpha=150)
    return a.done()


def fish_frame(f, tier):
    a = Art(28, 18, tier, seed=19)
    body = muted(rgb("#ea9140"), tier)
    fin = muted(rgb("#c6682c"), tier)
    belly = muted(rgb("#f6cf8c"), tier)
    sw = math.sin(2 * math.pi * f / 8.0) * 1.7
    cy = 9.0
    a.poly([(8, cy), (2.2, cy - 5.0 + sw), (4.4, cy + sw * 0.6), (2.6, cy + 5.0 + sw)], fin)
    a.poly([(10, cy - 3.6), (14, cy - 7.4), (18, cy - 3.8)], fin)
    a.poly([(11, cy + 3.4), (13, cy + 6.8 + sw * 0.2), (17, cy + 3.8)], fin)
    a.poly([(6.5, cy - 0.8 + sw * 0.3), (11, cy - 4.0), (17, cy - 5.0), (22, cy - 3.6), (25.6, cy - 0.2),
            (22, cy + 3.4), (16, cy + 4.6), (10, cy + 3.4), (6.5, cy + 0.8 + sw * 0.3)], body)
    a.poly([(10, cy + 1.6), (18, cy + 1.8), (23.5, cy + 1.4), (19, cy + 4.0), (12, cy + 3.6)], belly, volume=0.3)
    a.line([(18.4, cy - 2.8), (17.4, cy), (18.4, cy + 2.6)], fin, 0.65)
    a.poly([(15.2, cy + 0.2), (11.6, cy + 2.6 + sw * 0.2), (15.4, cy + 2.2)], fin)
    a.oval(21.6, cy - 1.4, 1.35, 1.35, rgb("#f6f2e6"), volume=0)
    a.oval(22.0, cy - 1.4, 0.72, 0.72, rgb("#19121a"), volume=0)
    if tier > 0:
        for x, y in ((11, -1.2), (13.4, -2.4), (13.2, 0.4), (15.6, -1.0)):
            a.line([(x, cy + y - 0.8), (x - 0.7, cy + y), (x, cy + y + 0.8)], belly, 0.35, alpha=150, volume=0)
    return a.done()


def dolphin_frame(f, tier):
    a = Art(56, 32, tier, seed=23)
    back = muted(rgb("#557fae"), tier)
    fin = muted(rgb("#456a94"), tier)
    belly = muted(rgb("#c9dded"), tier)
    sw = math.sin(2 * math.pi * f / 8.0) * 2.6
    cy = 18.0
    a.poly([(12, cy), (3, cy - 6.5 + sw), (8, cy + sw * 0.8), (3.5, cy + 6.5 + sw), (12, cy + 2)], fin)
    a.poly([(24, cy - 6.0), (26.5, cy - 13.5), (30, cy - 12.0), (34, cy - 6.4)], fin)
    top = [(9, cy - 0.6 + sw * 0.4), (17, cy - 4.6), (27, cy - 7.4), (37, cy - 7.0), (43, cy - 4.4), (45.5, cy - 1.6), (53.5, cy + 0.2)]
    bot = [(53, cy + 1.8), (44, cy + 2.6), (37, cy + 5.4), (26, cy + 5.4), (16, cy + 3.2), (9, cy + 1.6 + sw * 0.4)]
    a.poly(top + bot, back)
    a.poly([(14, cy + 1.8), (27, cy + 1.6), (40, cy + 0.8), (52, cy + 1.3), (44, cy + 2.4), (37, cy + 5.1), (26, cy + 5.1), (16, cy + 3.0)], belly, volume=0.3)
    a.poly([(33, cy + 3.0), (28, cy + 11.0 - sw * 0.3), (26.5, cy + 9.8), (28.5, cy + 3.6)], fin)
    a.oval(43.0, cy - 2.0, 0.95, 0.95, rgb("#14121c"), volume=0)
    a.oval(43.3, cy - 2.3, 0.32, 0.32, rgb("#eef6ff"), volume=0)
    a.line([(45.0, cy + 1.0), (52.5, cy + 1.0)], fin, 0.5)
    a.line([(16, cy - 3.4), (30, cy - 6.0), (40, cy - 4.8)], muted(rgb("#9cc4e4"), tier), 0.8, alpha=170)
    return a.done()


# ------------------------------------------------------------------ атлас зверей
# имя: (ширина кадра, высота, кадров, запас под тень, функция кадра, прежний лист для «Низкой»)
def sheet_specs():
    specs = []
    for n in BEAST_ORDER:
        p = BEASTS[n]
        specs.append((n, p["fw"], p["fh"], 9, PAD, lambda f, t, n=n: beast_frame(n, f, t), "a_" + n))
    specs.append(("horse0", 36, 30, 4, 0, lambda f, t: horse_frame(0, f, t), "a_horse"))
    specs.append(("horse1", 36, 30, 4, 0, lambda f, t: horse_frame(1, f, t), "a_horse"))
    specs.append(("crow", 40, 32, 12, 0, crow_frame, "crow"))
    specs.append(("eagle", 48, 40, 8, 0, eagle_frame, "eagle"))
    specs.append(("shark", 64, 36, 10, 0, shark_frame, "shark"))
    specs.append(("fish", 28, 18, 8, 0, fish_frame, "sea_fish"))
    specs.append(("dolphin", 56, 32, 8, 0, dolphin_frame, "sea_dolphin"))
    return specs


def old_sheet(name, src):
    """Прежний пиксельный лист для «Низкой»; белый медведь - та же перекраска, что делала игра."""
    if src == "a_polar":
        im = np.asarray(Image.open(f"{OUT}/a_bear.png").convert("RGBA")).copy()
        fur = {28: "#647b91", 56: "#adcadb", 88: "#e5eff0", 122: "#fffbea", 138: "#c8cbd2"}
        red = im[..., 0].copy()
        vis = im[..., 3] > 0
        for r, c in fur.items():
            sel = vis & (red == r)
            im[sel, :3] = rgb(c)
        return Image.fromarray(im, "RGBA")
    im = Image.open(f"{OUT}/{src}.png").convert("RGBA")
    if name == "horse0":
        return im.crop((0, 0, 144, 30))
    if name == "horse1":
        return im.crop((0, 30, 144, 60))
    return im


def shadow_blot(fw, fh, s):
    k = s * SS
    im = Image.new("RGBA", (fw * k, (fh + PAD) * k), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    cx, cy, rx, ry = fw / 2.0, fh, fw * 0.36, 2.6
    d.ellipse([(cx - rx) * k, (cy - ry) * k, (cx + rx) * k, (cy + ry) * k], fill=(5, 8, 6, 72))
    return im.resize((fw * s, (fh + PAD) * s), Image.LANCZOS)


def make_fauna():
    specs = sheet_specs()
    table = {}
    y = 0
    for n, fw, fh, count, pad, fn, src in specs:
        table[n] = (y, fw, fh + pad, count)
        y += fh + pad + 1        # пустая строка между рядами, чтобы кадры не подтекали
    total_w = max(fw * count for n, fw, fh, count, pad, fn, src in specs)
    for tier in range(3):
        s = SCALE[tier]
        atlas = Image.new("RGBA", (total_w * s, y * s), (0, 0, 0, 0))
        for n, fw, fh, count, pad, fn, src in specs:
            oy = table[n][0] * s
            old = old_sheet(n, src) if tier == 0 else None
            blot = shadow_blot(fw, fh, s) if pad else None
            for f in range(count):
                cell = Image.new("RGBA", (fw * s, (fh + pad) * s), (0, 0, 0, 0))
                if blot is not None:
                    cell.alpha_composite(blot)
                art = old.crop((f * fw, 0, (f + 1) * fw, fh)) if tier == 0 else fn(f, tier)
                cell.alpha_composite(art)
                atlas.paste(cell, (f * fw * s, oy))
        atlas.save(f"{OUT}/fauna_{tier}.png", optimize=True)
        print("fauna", tier, atlas.size)
    lines = ["# Создано tools/make_fauna_art.py. Ряды атласа зверей в игровых точках: [y, ширина кадра, высота, кадров].",
             "extends RefCounted", "", "const ROWS := {"]
    for n, row in table.items():
        lines.append('\t"%s": [%d, %d, %d, %d],' % ((n,) + row))
    lines += ["}", "const PAD := %d" % PAD, "const SCALE := [1, 2, 3]", ""]
    open("scripts/fauna_table.gd", "w").write("\n".join(lines))


# ------------------------------------------------------------------ заборы и ворота
# Кадр стены 32x40 (клетка - нижние 32x32), ворот 36x54. Геометрия соединений как у прежних b_wall_m*.
WOOD = ["#7c4a2a", "#86532f", "#6f4125", "#80502e"]
STONE = ["#6d6f7a", "#787985", "#62636f", "#72737f"]


def log(a, x, base, height, width, tone, tier):
    c = muted(rgb(WOOD[tone % len(WOOD)]), tier)
    top = base - height
    tip = muted(rgb("#b98a55"), tier)
    a.poly([(x - width / 2, base), (x - width / 2, top + 3.2), (x, top), (x + width / 2, top + 3.2), (x + width / 2, base)], c, volume=0.0)
    a.poly([(x - width / 2, top + 3.2), (x, top), (x + width / 2, top + 3.2), (x, top + 4.4)], tip, volume=0.25)
    a.line([(x - width * 0.3, top + 5.5), (x - width * 0.3, base - 1)], tuple(min(255, int(v * 1.3)) for v in c), width * 0.2, alpha=200, volume=0)
    a.line([(x + width * 0.34, top + 4.5), (x + width * 0.34, base - 0.5)], tuple(int(v * 0.62) for v in c), width * 0.26, alpha=230, volume=0)
    a.line([(x - width / 2, top + 4), (x - width / 2, base)], (38, 22, 18), 0.45, alpha=190, volume=0)
    if tier == 2:
        r = random.Random(int(x * 31 + base * 7))
        for _ in range(4):
            y = r.uniform(top + 7, base - 2)
            a.line([(x + r.uniform(-1.4, 1.0), y), (x + r.uniform(-1.0, 1.4), y + r.uniform(1.5, 4))], (50, 30, 20), 0.3, alpha=150, volume=0)


def blocks(a, x0, y0, x1, y1, tier, seed, rowh=4.6, bw=6.5):
    r = random.Random(seed)
    mortar = muted(rgb("#33343e"), tier)
    a.poly([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], mortar, volume=0)
    y = y0
    row = 0
    while y < y1 - 0.6:
        h = min(rowh, y1 - y)
        x = x0 - (bw / 2 if row % 2 else 0)
        while x < x1:
            u0, u1 = max(x0, x + 0.35), min(x1, x + bw - 0.35)
            if u1 - u0 > 0.8:
                c = muted(rgb(r.choice(STONE)), tier)
                a.poly([(u0, y + 0.35), (u1, y + 0.35), (u1, y + h - 0.35), (u0, y + h - 0.35)], c, volume=0.75)
                if tier == 2 and r.random() < 0.18:
                    a.oval(r.uniform(u0, u1), y + h - 0.8, 1.3, 0.55, muted(rgb("#5d7047"), tier), alpha=170, volume=0)
            x += bw
        y += h
        row += 1


def wall_piece(mask, level, tier):
    a = Art(32, 40, tier, seed=100 + mask)
    n, e, s, w = mask & 1, mask & 2, mask & 4, mask & 8
    a.oval(16, 36.6, 10 if not (e or w) else 15, 3.0, (6, 10, 6), alpha=80, volume=0)
    if level <= 2:
        h = 29.0
        if n:
            for i, base in enumerate((22.0, 28.5)):
                log(a, 16.0, base, 21.0, 6.4, i + 1, tier)
        xs = []
        if w:
            xs += [(2.6, 25.0), (7.4, 27.0)]
        xs += [(11.4, 29.0), (16.0, h + 3), (20.6, 29.0)]
        if e:
            xs += [(24.8, 27.0), (29.4, 25.0)]
        for i, (x, hh) in enumerate(xs):
            log(a, x, 36.5, hh, 5.2 if x != 16.0 else 5.6, i, tier)
        # поперечные брусья
        left, right = (0.0 if w else 9.0), (32.0 if e else 23.4)
        for y in (22.5, 30.5):
            a.poly([(left, y), (right, y), (right, y + 2.7), (left, y + 2.7)], muted(rgb("#4d2f22"), tier), volume=0.9)
            x = left + 2.4
            while x < right - 1:
                a.oval(x, y + 1.35, 0.6, 0.6, muted(rgb("#b4afa8" if level == 2 else "#c99b66"), tier), volume=0.3)
                x += 4.6
        if s:
            log(a, 16.0, 40.0, 20.0, 6.6, 2, tier)
        if level == 2:
            blocks(a, left + 0.2, 30.0, right - 0.2, 37.6, tier, 200 + mask, rowh=3.8, bw=6.0)
            if s:
                blocks(a, 12.0, 34.0, 20.0, 40.0, tier, 300 + mask, rowh=3.0, bw=5.0)
            iron = muted(rgb("#8c919e"), tier)
            for x in ([3.0] if w else []) + ([29.0] if e else []) + [11.4, 20.6]:
                a.line([(x, 13.0), (x, 30.0)], iron, 1.5)
                a.oval(x, 14.0, 1.1, 1.1, iron)
    else:
        if n:
            blocks(a, 11.0, 4.0, 21.0, 30.0, tier, 400, rowh=4.4, bw=5.5)
            for x in (11.0, 17.4):
                blocks(a, x, 1.0, x + 3.6, 4.2, tier, 401, rowh=3.2, bw=3.6)
        left, right = (0.0 if w else 9.0), (32.0 if e else 23.0)
        if w:
            blocks(a, 0.0, 17.0, 9.4, 37.0, tier, 410 + mask)
            for x in (0.6, 5.6):
                blocks(a, x, 13.4, x + 3.6, 17.2, tier, 411, rowh=3.8, bw=3.6)
        if e:
            blocks(a, 22.6, 17.0, 32.0, 37.0, tier, 420 + mask)
            for x in (23.6, 28.4):
                blocks(a, x, 13.4, x + 3.4, 17.2, tier, 421, rowh=3.8, bw=3.4)
        blocks(a, 9.0, 9.0, 23.0, 37.4, tier, 430 + mask)
        for x in (9.0, 14.2, 19.4):
            blocks(a, x, 4.6, x + 3.6, 9.2, tier, 431, rowh=4.6, bw=3.6)
        if s:
            blocks(a, 10.6, 37.0, 21.4, 40.0, tier, 440, rowh=3.0, bw=5.4)
        a.poly([(9.0, 9.0), (23.0, 9.0), (23.0, 10.6), (9.0, 10.6)], muted(rgb("#9a9ca8"), tier), volume=0.4)
        a.poly([(14.8, 17.0), (17.2, 17.0), (17.2, 23.0), (14.8, 23.0)], (26, 22, 28), volume=0)
    a.fur(90, length=1.6, strength=16, angle=1.45)
    return a.done()


def gate_piece(level, opened, tier):
    a = Art(36, 54, tier, seed=60 + level)
    wood = muted(rgb(["#8a5128", "#7e4a2b", "#6b3f2a"][level - 1]), tier)
    iron = muted(rgb("#5b5864"), tier)
    trim = muted(rgb(["#c9a06a", "#aab0bc", "#e0b457"][level - 1]), tier)
    a.oval(18, 50.6, 18, 3.0, (6, 10, 6), alpha=80, volume=0)
    # проём и створки
    if not opened:
        a.poly([(7, 50), (7, 22), (11, 15), (18, 12.4), (25, 15), (29, 22), (29, 50)], wood, volume=0.4)
        for x in (10.6, 14.2, 21.8, 25.4):
            a.line([(x, 17), (x, 49.6)], tuple(int(v * 0.58) for v in wood), 0.6, volume=0)
            a.line([(x + 0.9, 19), (x + 0.9, 49)], tuple(min(255, int(v * 1.28)) for v in wood), 0.45, alpha=170, volume=0)
        a.line([(18, 13), (18, 50)], (32, 20, 20), 1.0, volume=0)
        for y in (24.0, 39.0):
            a.poly([(7, y), (29, y), (29, y + 2.4), (7, y + 2.4)], iron)
            for x in (9.4, 13.4, 22.6, 26.6):
                a.oval(x, y + 1.2, 0.7, 0.7, trim, volume=0.3)
        for x in (15.4, 20.6):
            a.oval(x, 32.5, 1.5, 1.5, trim)
            a.oval(x, 32.5, 0.7, 0.7, wood, volume=0)
    else:
        a.poly([(7, 50), (7, 22), (11, 15), (18, 12.4), (25, 15), (29, 22), (29, 50)], (30, 22, 24), alpha=95, volume=0)
        for x0, x1 in ((7.0, 11.0), (29.0, 25.0)):
            a.poly([(x0, 20), (x1, 17), (x1, 46), (x0, 50)], wood, volume=0.6)
            for y in (25.0, 39.0):
                a.line([(x0, y + 1.5), (x1, y)], iron, 1.6)
    # столбы
    for x0 in (0.4, 28.6):
        if level == 1:
            log(a, x0 + 3.5, 51.0, 41.0, 6.6, 0, tier)
            for y in (20.0, 41.0):
                a.poly([(x0, y), (x0 + 7, y), (x0 + 7, y + 2.2), (x0, y + 2.2)], muted(rgb("#4d2f22"), tier))
        elif level == 2:
            log(a, x0 + 3.5, 42.0, 32.0, 6.4, 1, tier)
            blocks(a, x0, 36.0, x0 + 7.0, 51.0, tier, 500 + int(x0), rowh=4.0, bw=4.6)
            for y in (18.0, 30.0):
                a.poly([(x0 + 0.2, y), (x0 + 6.8, y), (x0 + 6.8, y + 2.0), (x0 + 0.2, y + 2.0)], iron)
        else:
            blocks(a, x0, 10.0, x0 + 7.0, 51.0, tier, 520 + int(x0), rowh=4.6, bw=4.8)
            for u in (0.0, 4.2):
                blocks(a, x0 + u, 5.6, x0 + u + 2.8, 10.2, tier, 521, rowh=4.6, bw=2.8)
    # перекладина
    if level == 3:
        blocks(a, 6.6, 7.6, 29.4, 14.0, tier, 540, rowh=3.2, bw=5.0)
        a.oval(18, 11.0, 3.0, 3.0, trim)
        a.oval(18, 11.0, 1.6, 1.6, muted(rgb("#8c2b33"), tier))
    else:
        beam = muted(rgb("#5c3724" if level == 1 else "#4a2e22"), tier)
        a.poly([(3, 8.4), (33, 8.4), (33, 13.0), (3, 13.0)], beam)
        a.line([(4, 9.4), (32, 9.4)], tuple(min(255, int(v * 1.5)) for v in beam), 0.6, alpha=200, volume=0)
        for x in (8, 18, 28):
            a.oval(x, 10.8, 0.9, 0.9, trim, volume=0.3)
        if level == 2:
            a.poly([(14.5, 13.0), (21.5, 13.0), (18, 17.8)], muted(rgb("#8c2b33"), tier))
    a.fur(120, length=1.5, strength=16, angle=1.45)
    return a.done()


def make_walls():
    for tier in range(3):
        s = SCALE[tier]
        cw, ch = 34 * s, 42 * s
        # ряды 0..2 - стены уровней 1..3, ряд 3 - ворота (закрыты/открыты по уровням, ячейка 38x56)
        atlas = Image.new("RGBA", (16 * cw, 3 * ch + 56 * s), (0, 0, 0, 0))
        for level in (1, 2, 3):
            for mask in range(16):
                if tier == 0:
                    suffix = "" if level == 1 else "_%d" % level
                    art = Image.open(f"{OUT}/b_wall_m{mask}{suffix}.png").convert("RGBA")
                else:
                    art = wall_piece(mask, level, tier)
                atlas.paste(art, (mask * cw, (level - 1) * ch))
            for opened in (0, 1):
                art = gate_piece(level, bool(opened), 1 if tier == 0 else tier)
                if tier == 0:
                    # «Низкая»: те же простые формы, что и стены, в 1x
                    art = art.resize((36, 54), Image.BOX)
                    al = np.asarray(art.getchannel("A"))
                    art.putalpha(Image.fromarray(np.where(al > 110, 255, np.where(al > 40, 90, 0)).astype(np.uint8)))
                atlas.paste(art, (((level - 1) * 2 + opened) * 38 * s, 3 * ch))
        atlas.save(f"{OUT}/walls_{tier}.png", optimize=True)
        print("walls", tier, atlas.size)


# ------------------------------------------------------------------ рамки шкал
# Атлас 3x: ряд = ярус. Слева рамка существа 30x8, дальше рамка постройки 40x10, затем заливки 26x4.
def bar_frame(w, h, tier, building):
    a = Art(w, h, 2, seed=3)   # всегда 3x
    a.tier = 1 if tier < 2 else 2
    edge = rgb("#191522")
    if building:
        x0 = 9.0
        metal = rgb(["#8d8f9c", "#9ea3b1", "#c9a557"][tier])
        a.poly([(x0, 1.2), (w - 0.4, 1.2), (w - 0.4, h - 1.2), (x0, h - 1.2)], edge, volume=0)
        a.poly([(x0 + 0.7, 1.9), (w - 1.1, 1.9), (w - 1.1, h - 1.9), (x0 + 0.7, h - 1.9)], metal, volume=1.0 if tier else 0)
        a.poly([(x0 + 1.6, 2.8), (w - 2.0, 2.8), (w - 2.0, h - 2.8), (x0 + 1.6, h - 2.8)], rgb("#241e29"), volume=0)
        # значок молотка на квадратной плашке
        a.poly([(0.4, 0.3), (9.6, 0.3), (9.6, h - 0.3), (0.4, h - 0.3)], edge, volume=0)
        a.poly([(1.1, 1.0), (8.9, 1.0), (8.9, h - 1.0), (1.1, h - 1.0)], rgb(["#4a4552", "#4f4a5c", "#5a3f2a"][tier]), volume=1.0 if tier else 0)
        a.line([(3.0, 7.8), (6.4, 3.8)], rgb("#c58a4e"), 1.15, volume=0.4 if tier else 0)
        a.poly([(3.9, 2.0), (5.4, 1.5), (8.2, 4.4), (7.0, 5.6)], rgb("#e4e7ee"), volume=0.6 if tier else 0)
        if tier == 2:
            for x in (12.0, w - 3.0):
                a.oval(x, 2.3, 0.55, 0.55, rgb("#fff0b0"), volume=0)
                a.oval(x, h - 2.3, 0.55, 0.55, rgb("#8c6a2a"), volume=0)
    else:
        metal = rgb("#b39560" if tier < 2 else "#d5b468")
        a.poly([(1.6, 0.2), (w - 1.6, 0.2), (w - 0.2, h / 2), (w - 1.6, h - 0.2), (1.6, h - 0.2), (0.2, h / 2)], edge, volume=0)
        a.poly([(2.0, 0.9), (w - 2.0, 0.9), (w - 1.0, h / 2), (w - 2.0, h - 0.9), (2.0, h - 0.9), (1.0, h / 2)], metal, volume=1.0)
        a.poly([(2.0, 1.8), (w - 2.0, 1.8), (w - 2.0, h - 1.8), (2.0, h - 1.8)], rgb("#241e29"), volume=0)
        if tier == 2:
            for x in (1.9, w - 1.9):
                a.oval(x, h / 2, 1.25, 1.25, rgb("#7b2633"), volume=0.6)
                a.oval(x - 0.3, h / 2 - 0.4, 0.4, 0.4, rgb("#ffd9c8"), volume=0)
    im = a.img.resize((a.w, a.h), Image.LANCZOS)
    return im


def bar_fill(color, tier):
    w, h = 26 * 3, 4 * 3
    base = np.array(rgb(color), np.float32)
    y = np.linspace(0, 1, h)[:, None]
    c = np.ones((h, w, 3), np.float32) * base
    k = 1.0 if tier == 2 else 0.6
    c += (255 - c) * (np.clip(0.42 - y, 0, 1) * 1.5 * k)[..., None]
    c *= (1 - np.clip(y - 0.6, 0, 1) * 0.9 * k)[..., None]
    if tier == 2:
        x = np.arange(w)
        c *= np.where((x % 13) == 0, 0.72, 1.0)[None, :, None]
        c[2:4, 2:-2] = c[2:4, 2:-2] * 0.6 + 255 * 0.4
    return Image.fromarray(np.dstack([np.clip(c, 0, 255), np.full((h, w), 255)]).astype(np.uint8), "RGBA")


def make_bars():
    # ряд яруса (высота 32 px): существо x=0..90, постройка x=96..216, заливки x=224, 306 (зелёная, красная), 388 (янтарная)
    atlas = Image.new("RGBA", (472, 96), (0, 0, 0, 0))
    for tier in range(3):
        y = tier * 32
        atlas.paste(bar_frame(30, 8, max(tier, 1), False), (0, y))
        atlas.paste(bar_frame(40, 10, tier, True), (96, y))
        for i, color in enumerate(("#27ca78", "#e43847", "#e8a23a")):
            atlas.paste(bar_fill(color, tier), (224 + i * 82, y))
    atlas.save(f"{OUT}/bars.png", optimize=True)
    print("bars", atlas.size)


if __name__ == "__main__":
    make_fauna()
    make_walls()
    make_bars()
