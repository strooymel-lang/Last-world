"""Оригинальная графика пакета «День 6». Всё рисуется кодом, чужих картинок нет.

python3 tools/make_day6_art.py   (запускать из корня проекта; нужны numpy и Pillow)

Ярус графики: 0 — «Низкая» (простые чистые формы), 1 — «Средняя» (подробная),
2 — «Ультра» (естественные объёмы, приглушённые цвета, без обводок).
"""
import math
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SS = 4  # суперсэмплинг: края без грубых пикселей


def canvas(w, h):
    return Image.new("RGBA", (w * SS, h * SS), (0, 0, 0, 0))


def shrink(img, w, h):
    return img.resize((w, h), Image.LANCZOS)


def rgb(c):
    c = c.lstrip("#")
    return tuple(int(c[i:i + 2], 16) for i in (0, 2, 4))


def shade(c, k):
    """k>0 светлее, k<0 темнее."""
    t = 255 if k > 0 else 0
    a = abs(k)
    return tuple(int(v * (1 - a) + t * a) for v in c)


def mix(a, b, k):
    return tuple(int(x * (1 - k) + y * k) for x, y in zip(a, b))


class Pen:
    def __init__(self, img):
        self.img = img

    def _layer(self, paint):
        layer = Image.new("RGBA", self.img.size, (0, 0, 0, 0))
        paint(ImageDraw.Draw(layer))
        self.img.alpha_composite(layer)

    def oval(self, x, y, rx, ry, col, a=255):
        box = [(x - rx) * SS, (y - ry) * SS, (x + rx) * SS, (y + ry) * SS]
        if a >= 255:
            ImageDraw.Draw(self.img).ellipse(box, fill=col + (255,))
        else:
            self._layer(lambda d: d.ellipse(box, fill=col + (a,)))

    def poly(self, pts, col, a=255):
        p = [(x * SS, y * SS) for x, y in pts]
        if a >= 255:
            ImageDraw.Draw(self.img).polygon(p, fill=col + (255,))
        else:
            self._layer(lambda d: d.polygon(p, fill=col + (a,)))

    def line(self, pts, col, width, a=255):
        p = [(x * SS, y * SS) for x, y in pts]
        w = max(1, int(width * SS))
        if a >= 255:
            ImageDraw.Draw(self.img).line(p, fill=col + (255,), width=w, joint="curve")
        else:
            self._layer(lambda d: d.line(p, fill=col + (a,), width=w, joint="curve"))

    def leaf(self, x, y, length, width, angle, col, a=255):
        ca, sa = math.cos(angle), math.sin(angle)
        pts = []
        for u, v in ((-1, 0), (-0.45, -0.8), (0.25, -0.72), (1, 0), (0.25, 0.72), (-0.45, 0.8)):
            px, py = u * length, v * width
            pts.append((x + px * ca - py * sa, y + px * sa + py * ca))
        self.poly(pts, col, a)


def shadow(pen, x, y, rx, ry, a=80):
    pen.oval(x, y, rx, ry, (10, 14, 10), int(a * 0.55))
    pen.oval(x, y, rx * 0.72, ry * 0.72, (10, 14, 10), int(a * 0.6))


def outline(img, col=(26, 24, 22), alpha=190, grow=1):
    """Мягкая тёмная кромка вокруг силуэта (только ярус «Средняя»)."""
    mask = img.split()[3].point(lambda v: 255 if v > 140 else 0)
    big = mask.filter(ImageFilter.MaxFilter(grow * SS * 2 + 1))
    base = Image.new("RGBA", img.size, col + (0,))
    base.putalpha(big.point(lambda v: alpha if v else 0))
    base.alpha_composite(img)
    return base


def grain(img, amount, seed):
    """Мелкая фактура поверхности."""
    a = np.array(img).astype(np.float32)
    rng = np.random.default_rng(seed)
    h, w = a.shape[:2]
    small = rng.normal(0, 1, (h // SS + 1, w // SS + 1))
    noise = np.kron(small, np.ones((SS, SS)))[:h, :w]
    a[..., :3] = np.clip(a[..., :3] + noise[..., None] * amount, 0, 255)
    return Image.fromarray(a.astype(np.uint8), "RGBA")


def snow_of(img, depth, seed, patches=0.0):
    """Снежная накладка: белые шапки по верхним кромкам."""
    a = np.array(img.split()[3]) > 150
    d = depth * SS
    down = np.zeros_like(a)
    down[d:, :] = a[:-d, :]
    top = a & ~down
    rng = random.Random(seed)
    out = Image.new("RGBA", img.size, (0, 0, 0, 0))
    m = Image.fromarray((top * 255).astype(np.uint8), "L").filter(ImageFilter.GaussianBlur(SS * 0.7))
    m = m.point(lambda v: 255 if v > 90 else 0)
    white = Image.new("RGBA", img.size, (232, 240, 250, 255))
    out.paste(white, (0, 0), m)
    if patches > 0:
        ys, xs = np.nonzero(a)
        if len(ys):
            pen = Pen(out)
            y0, y1 = ys.min(), ys.max()
            upper = [(x, y) for x, y in zip(xs[::37], ys[::37]) if y < y0 + (y1 - y0) * 0.6]
            rng.shuffle(upper)
            for x, y in upper[: int(patches)]:
                pen.oval(x / SS, y / SS, rng.uniform(1.6, 3.6), rng.uniform(1.0, 2.2), (228, 237, 249), 235)
    return out


# ---------------------------------------------------------------- кусты
def bush(tier, full, seed=11):
    w, h = 80, 72
    img = canvas(w, h)
    pen = Pen(img)
    rng = random.Random(seed)
    lobes = [(27, 49, 17, 14), (53, 49, 17, 14), (40, 40, 19, 17), (40, 53, 24, 11)]
    if tier == 0:
        for x, y, rx, ry in lobes:
            pen.oval(x, y, rx + 1.5, ry + 1.5, rgb("#2f5a2c"))
        for x, y, rx, ry in lobes:
            pen.oval(x, y, rx, ry, rgb("#4c8a3a"))
        for x, y, rx, ry in lobes[:3]:
            pen.oval(x - 3, y - 4, rx * 0.6, ry * 0.55, rgb("#69a94a"))
        body = img
    else:
        if tier == 1:
            pal = [rgb(c) for c in ("#234a25", "#2f6130", "#3f7a37", "#569440", "#74ae4c")]
            count, size = 250, (4.6, 2.7)
        else:
            pal = [rgb(c) for c in ("#232f22", "#314330", "#41573a", "#556b43", "#6d8150", "#87935f")]
            count, size = 520, (3.3, 1.8)
            for _ in range(9):
                tx, ty = rng.uniform(22, 58), rng.uniform(30, 46)
                pen.line([(40 + rng.uniform(-6, 6), 63), ((tx + 40) / 2, (ty + 63) / 2 + 2), (tx, ty)], rgb("#3d3025"), 1.3)
        for x, y, rx, ry in lobes:
            pen.oval(x, y, rx * 0.82, ry * 0.82, pal[0])
        pts = []
        for i in range(count):
            x, y, rx, ry = lobes[rng.randrange(len(lobes))]
            r, t = math.sqrt(rng.random()), rng.random() * math.tau
            pts.append((x + math.cos(t) * r * rx, y + math.sin(t) * r * ry))
        pts.sort(key=lambda p: p[1], reverse=False)
        for i, (x, y) in enumerate(pts):
            # свет сверху слева
            light = (-(x - 40) / 30.0 - (y - 46) / 17.0) * 0.5 + rng.uniform(-0.45, 0.45)
            k = max(0, min(len(pal) - 1, int((light + 1.0) / 2.0 * len(pal))))
            pen.leaf(x, y, size[0] * rng.uniform(0.75, 1.2), size[1] * rng.uniform(0.8, 1.2), rng.uniform(-math.pi, math.pi), pal[k])
        body = outline(img, (24, 36, 22), 170) if tier == 1 else grain(img, 5, seed)
    if full:
        pen2 = Pen(body)
        spots = [(27, 43), (37, 34), (50, 40), (57, 51), (33, 54), (46, 50), (22, 52), (45, 28)]
        for i, (x, y) in enumerate(spots):
            x += rng.uniform(-2, 2)
            y += rng.uniform(-2, 2)
            if tier == 0:
                pen2.oval(x, y, 3.4, 3.4, rgb("#c6283d"))
                pen2.oval(x - 1, y - 1.1, 1.1, 1.1, rgb("#ff9aa4"))
            else:
                red = rgb("#b51f3c") if tier == 1 else rgb("#8e2636")
                for dx, dy in ((0, 0), (3.6, 1.4), (1.2, 3.4)):
                    pen2.oval(x + dx, y + dy, 2.3, 2.3, shade(red, -0.35))
                    pen2.oval(x + dx - 0.3, y + dy - 0.3, 1.9, 1.9, red)
                    pen2.oval(x + dx - 0.8, y + dy - 0.9, 0.7, 0.7, shade(red, 0.55))
    final = canvas(w, h)
    shadow(Pen(final), 40, 63, 27, 6, 90)
    final.alpha_composite(body)
    return final, body


# ---------------------------------------------------------------- камни и руды
def boulder(pen, rng, cx, cy, rx, ry, col, tier, sides=9):
    """Гранёный камень: каждая грань освещена по своему наклону."""
    pts = []
    for i in range(sides):
        t = i / sides * math.tau + rng.uniform(-0.18, 0.18)
        k = rng.uniform(0.84, 1.14)
        y = cy + math.sin(t) * ry * k
        pts.append((cx + math.cos(t) * rx * k, min(y, cy + ry * 0.78)))
    top = (cx - rx * 0.18, cy - ry * 0.32)
    if tier == 0:
        pen.poly(pts, shade(col, -0.45))
        inner = [(cx + (x - cx) * 0.88, cy + (y - cy) * 0.86) for x, y in pts]
        pen.poly(inner, col)
        pen.poly([(cx + (x - cx) * 0.52 - rx * 0.16, cy + (y - cy) * 0.45 - ry * 0.22) for x, y in pts], shade(col, 0.22))
        return pts, top
    for i in range(sides):
        a, b = pts[i], pts[(i + 1) % sides]
        mx, my = (a[0] + b[0]) / 2 - top[0], (a[1] + b[1]) / 2 - top[1]
        n = math.hypot(mx, my) or 1
        light = (-mx * 0.55 - my * 0.83) / n
        k = light * (0.34 if tier == 1 else 0.28) + rng.uniform(-0.05, 0.05)
        pen.poly([top, a, b], shade(col, k))
    for _ in range(int(rx * ry * (0.10 if tier == 1 else 0.22))):
        r, t = math.sqrt(rng.random()) * 0.82, rng.random() * math.tau
        x, y = cx + math.cos(t) * r * rx, cy + math.sin(t) * r * ry * 0.8
        pen.oval(x, y, rng.uniform(0.4, 1.0), rng.uniform(0.4, 0.8), shade(col, rng.choice((-0.3, 0.25))), 170)
    if tier == 2:
        for _ in range(3):
            x, y = cx + rng.uniform(-0.6, 0.6) * rx, cy + rng.uniform(-0.5, 0.4) * ry
            pen.line([(x, y), (x + rng.uniform(-6, 6), y + rng.uniform(1, 6)), (x + rng.uniform(-8, 8), y + rng.uniform(5, 10))], shade(col, -0.45), 0.6, 150)
    return pts, top


def prism(pen, x, base, h, w, lean, col, tier):
    tip = (x + lean, base - h)
    left = (x - w + lean * 0.7, base - h * 0.74)
    right = (x + w + lean * 0.7, base - h * 0.74)
    bl, br, mid = (x - w * 0.85, base), (x + w * 0.85, base), (x + lean * 0.3, base + 1)
    cut = (x + lean * 0.75, base - h * 0.68)
    if tier == 1:
        pen.poly([(tip[0], tip[1] - 1.2), (left[0] - 1, left[1]), (bl[0] - 1, bl[1]), (br[0] + 1, br[1]), (right[0] + 1, right[1])], shade(col, -0.6))
    pen.poly([left, cut, mid, bl], shade(col, 0.12))
    pen.poly([cut, right, br, mid], shade(col, -0.28))
    pen.poly([left, tip, cut], shade(col, 0.45))
    pen.poly([tip, right, cut], shade(col, 0.05))
    if tier > 0:
        pen.line([left, bl], shade(col, 0.6), 0.6, 170)


def ore(kind, tier, seed):
    w, h = 80, 72
    body = canvas(w, h)
    pen = Pen(body)
    rng = random.Random(seed)
    muted = 0.16 if tier == 2 else 0.0

    def tone(hexc):
        c = rgb(hexc)
        g = int(sum(c) / 3)
        return mix(c, (g, g, g), muted)

    if kind == "rock":
        base = tone("#8b8f94")
        boulder(pen, rng, 31, 47, 21, 19, base, tier)
        boulder(pen, rng, 56, 55, 15, 12, shade(base, -0.1), tier, 8)
        boulder(pen, rng, 20, 60, 9, 6, shade(base, 0.05), tier, 7)
    elif kind == "iron":
        base = tone("#6f7178")
        boulder(pen, rng, 38, 46, 23, 20, base, tier, 7)
        boulder(pen, rng, 59, 56, 13, 11, shade(base, -0.12), tier, 6)
        rust = tone("#b4602c")
        for x, y, r in ((27, 40, 4.6), (44, 34, 3.6), (47, 50, 5.0), (31, 55, 3.4), (61, 54, 3.2)):
            pts = [(x + math.cos(i) * r * rng.uniform(0.6, 1.3), y + math.sin(i) * r * rng.uniform(0.4, 0.9)) for i in np.linspace(0, math.tau, 8)[:-1]]
            pen.poly(pts, rust)
            pen.oval(x - 1, y - 1, r * 0.35, r * 0.25, shade(rust, 0.4))
    elif kind == "coal":
        base = tone("#34373f")
        for x, y, rx, ry in ((28, 48, 14, 13), (50, 46, 15, 14), (39, 36, 12, 11), (20, 59, 10, 7), (59, 58, 11, 8), (40, 57, 13, 9)):
            boulder(pen, rng, x, y, rx, ry, base, tier, 6)
        for x, y in ((24, 42), (45, 39), (37, 31), (53, 52), (33, 53)):
            pen.line([(x, y), (x + 5, y - 2)], tone("#8f9bb4"), 1.1, 210)
    elif kind == "gold":
        base = tone("#8d8272")
        boulder(pen, rng, 39, 47, 24, 19, base, tier)
        boulder(pen, rng, 60, 58, 11, 8, shade(base, -0.1), tier, 7)
        gold = tone("#f0bc2f")
        for x, y, r in ((27, 41, 4.4), (43, 35, 5.2), (50, 49, 4.0), (34, 54, 3.4), (61, 57, 2.8)):
            pen.oval(x, y + 0.8, r + 0.8, r * 0.8 + 0.8, shade(gold, -0.55))
            pen.oval(x, y, r, r * 0.8, gold)
            pen.oval(x - r * 0.3, y - r * 0.3, r * 0.42, r * 0.3, shade(gold, 0.6))
    elif kind == "copper":
        base = tone("#9a5c40")
        for x, y, rx, ry in ((39, 56, 27, 9), (36, 47, 22, 9), (42, 38, 17, 9)):
            boulder(pen, rng, x, y, rx, ry, base, tier, 8)
        patina = tone("#4fa58c")
        for x, y, r in ((26, 45, 4.4), (47, 36, 3.6), (53, 54, 4.8), (33, 58, 3.0), (43, 48, 2.6)):
            pen.oval(x, y, r, r * 0.55, patina, 235)
            pen.oval(x - 1, y - 0.8, r * 0.4, r * 0.25, shade(patina, 0.45))
        for x, y in ((31, 36), (49, 44), (22, 55)):
            pen.oval(x, y, 2.2, 1.5, tone("#e79862"))
    elif kind == "emerald":
        base = tone("#565c5f")
        boulder(pen, rng, 39, 53, 25, 14, base, tier)
        green = tone("#1fae68")
        for x, b, hh, ww, lean in ((28, 52, 22, 4.6, -5), (41, 49, 31, 5.6, 1), (53, 53, 20, 4.2, 6), (35, 58, 13, 3.4, -2)):
            prism(pen, x, b, hh, ww, lean, green, tier)
        boulder(pen, rng, 22, 61, 8, 5, shade(base, -0.05), tier, 6)
    elif kind == "crystal":
        cyan, violet = tone("#57c7e8"), tone("#9b84e6")
        boulder(pen, rng, 40, 60, 22, 8, tone("#555a66"), tier)
        for x, b, hh, ww, lean, c in ((27, 58, 28, 5, -8, violet), (53, 59, 31, 5.4, 8, violet), (40, 60, 46, 7, 0, cyan), (34, 62, 22, 4, -3, cyan), (49, 63, 17, 3.6, 3, cyan)):
            prism(pen, x, b, hh, ww, lean, c, tier)
    if tier == 1:
        body = outline(body, (24, 22, 24), 150)
    elif tier == 2:
        body = grain(body, 6, seed)
    final = canvas(w, h)
    shadow(Pen(final), 40, 62, 29, 7, 100)
    final.alpha_composite(body)
    return final, body


def make_nature():
    fw, fh = 80, 72
    kinds = ["bush", "bush_empty", "bush_snow", "bush_empty_snow", "rock", "iron", "coal", "gold", "copper", "emerald", "crystal"]
    sheet = Image.new("RGBA", (fw * len(kinds), fh * 3), (0, 0, 0, 0))
    for tier in range(3):
        col = {}
        for name, full in (("bush", True), ("bush_empty", False)):
            final, body = bush(tier, full)
            col[name] = final
            col[name + "_snow"] = snow_of(body, 6, 3, 9)
        for i, name in enumerate(kinds[4:]):
            col[name] = ore(name, tier, 40 + i)[0]
        for i, name in enumerate(kinds):
            sheet.paste(shrink(col[name], fw, fh), (i * fw, tier * fh))
    sheet.save("assets/nature6.png", optimize=True)


# ---------------------------------------------------------------- яблони
def apple_tree(tier, state, seed=5):
    """state: 0 листва, 1 плоды, 2 обобранная (осенняя), 3 голая зимняя."""
    w, h = 128, 160
    img = canvas(w, h)
    pen = Pen(img)
    rng = random.Random(seed)
    bark = rgb("#5b4030") if tier != 2 else rgb("#4c3c30")
    pen.poly([(55, 148), (59, 118), (58, 96), (68, 94), (69, 118), (76, 148), (66, 144)], bark)
    pen.poly([(58, 146), (61, 116), (60, 98), (63, 97), (64, 140)], shade(bark, 0.18))
    ends = []

    def branch(x, y, ang, length, width, depth):
        x2 = x + math.cos(ang) * length
        y2 = y + math.sin(ang) * length
        pen.line([(x, y), ((x + x2) / 2 + rng.uniform(-3, 3), (y + y2) / 2 + rng.uniform(-2, 2)), (x2, y2)], bark, width)
        ends.append((x2, y2))
        if depth > 0:
            branch(x2, y2, ang - rng.uniform(0.35, 0.8), length * 0.72, width * 0.64, depth - 1)
            branch(x2, y2, ang + rng.uniform(0.35, 0.8), length * 0.72, width * 0.64, depth - 1)

    branch(63, 100, -math.pi / 2 - 0.75, 25, 6.0, 2)
    branch(63, 98, -math.pi / 2 + 0.72, 25, 6.0, 2)
    branch(63, 100, -math.pi / 2 - 0.02, 27, 5.5, 2)
    lobes = [(40, 72, 27, 23), (87, 70, 27, 24), (63, 51, 32, 27), (63, 80, 34, 20), (44, 54, 20, 18), (84, 52, 20, 18)]
    if state != 3:
        if state == 2:
            pals = {0: ("#6d6a25", "#948a2e", "#b8a53c"), 1: ("#4c4a1f", "#6f6427", "#958230", "#b39b3c", "#c9ad4a"), 2: ("#3b3a22", "#55502c", "#716433", "#8b7940", "#a18e4d")}
        else:
            pals = {0: ("#356b2e", "#4d8c38", "#6dac48"), 1: ("#27522a", "#366d32", "#4a8739", "#66a243", "#88bb52"), 2: ("#26361f", "#374b29", "#4b6034", "#64753f", "#7f8b50")}
        pal = [rgb(c) for c in pals[tier]]
        thin = 0.62 if state == 2 else 1.0
        if tier == 0:
            for x, y, rx, ry in lobes:
                pen.oval(x, y, rx * thin + 2 * thin, ry * thin + 2 * thin, shade(pal[0], -0.25))
            for x, y, rx, ry in lobes:
                pen.oval(x, y, rx * thin, ry * thin, pal[1])
            for x, y, rx, ry in (lobes[0], lobes[2], lobes[4]):
                pen.oval(x - 5, y - 6, rx * 0.55 * thin, ry * 0.5 * thin, pal[2])
        else:
            count = int((620 if tier == 1 else 1250) * (0.5 if state == 2 else 1.0))
            if state != 2:
                for x, y, rx, ry in lobes:
                    pen.oval(x, y, rx * 0.72, ry * 0.72, pal[0])
            pts = []
            for _ in range(count):
                x, y, rx, ry = lobes[rng.randrange(len(lobes))]
                r, t = rng.random() ** 0.55, rng.random() * math.tau
                pts.append((x + math.cos(t) * r * rx, y + math.sin(t) * r * ry, (x, y, rx, ry)))
            pts.sort(key=lambda p: p[1])
            for x, y, (lx, ly, rx, ry) in pts:
                light = (-(x - 63) / 55.0 - (y - 66) / 38.0) * 0.55 + (-(y - ly) / ry) * 0.35 + rng.uniform(-0.35, 0.35)
                k = max(0, min(len(pal) - 1, int((light + 1) / 2 * len(pal))))
                size = 5.0 if tier == 1 else 3.6
                pen.leaf(x, y, size * rng.uniform(0.75, 1.2), size * 0.55, rng.uniform(-math.pi, math.pi), pal[k])
    body = img
    if tier == 1:
        body = outline(img, (26, 34, 22), 160)
    elif tier == 2:
        body = grain(img, 5, seed)
    if state == 1:
        p = Pen(body)
        red = [rgb("#d6352f"), rgb("#c32d31"), rgb("#a93332")][tier]
        spots = [(31, 70), (45, 58), (58, 40), (74, 48), (90, 62), (100, 76), (80, 80), (62, 68), (46, 84), (63, 91), (36, 51), (89, 46), (70, 33), (25, 80)]
        for x, y in spots:
            x += rng.uniform(-3, 3)
            y += rng.uniform(-3, 3)
            r = 4.6 if tier == 0 else 4.0
            p.oval(x, y, r + 0.9, r + 0.9, shade(red, -0.5), 255 if tier < 2 else 190)
            p.oval(x, y, r, r * 0.96, red)
            p.oval(x + 1.0, y + 1.2, r * 0.55, r * 0.5, shade(red, -0.18))
            p.oval(x - 1.3, y - 1.4, r * 0.3, r * 0.3, shade(red, 0.6))
            if tier > 0:
                p.line([(x, y - r), (x + 1.2, y - r - 2.4)], rgb("#4a3020"), 0.9)
    final = canvas(w, h)
    shadow(Pen(final), 64, 147, 34, 9, 100)
    final.alpha_composite(body)
    return final, body


def make_apples():
    fw, fh = 128, 160
    sheet = Image.new("RGBA", (fw * 6, fh * 3), (0, 0, 0, 0))
    for tier in range(3):
        for state in range(4):
            sheet.paste(shrink(apple_tree(tier, state)[0], fw, fh), (state * fw, tier * fh))
        sheet.paste(shrink(snow_of(apple_tree(tier, 0)[1], 7, 9, 26), fw, fh), (4 * fw, tier * fh))
        sheet.paste(shrink(snow_of(apple_tree(tier, 3)[1], 3, 9), fw, fh), (5 * fw, tier * fh))
    sheet.save("assets/apple_tree.png", optimize=True)
    # значок для склада: 16×16, как остальные
    img = canvas(16, 16)
    p = Pen(img)
    p.oval(8, 9.4, 6.2, 5.8, rgb("#6f1a1c"))
    p.oval(8, 9.2, 5.3, 5.0, rgb("#d6352f"))
    p.oval(6, 7.4, 1.6, 1.4, rgb("#ffb3a8"))
    p.line([(8, 4.6), (9.2, 1.8)], rgb("#4a3020"), 1.4)
    p.leaf(11, 3.4, 3.0, 1.6, -0.5, rgb("#5aa03c"))
    shrink(img, 16, 16).save("assets/i_apples.png")


# ---------------------------------------------------------------- костёр
def fire_base(tier):
    w, h = 80, 56
    img = canvas(w, h)
    pen = Pen(img)
    rng = random.Random(21)
    stone = [rgb("#8d8791"), rgb("#85807c"), rgb("#6f6a66")][tier]
    shadow(pen, 40, 38, 32, 14, 90)
    pen.oval(40, 37, 25, 11, rgb("#2b1c16"))
    ring = [(40 + math.cos(i / 10 * math.tau) * 27, 37 + math.sin(i / 10 * math.tau) * 12) for i in range(10)]

    def stones(front):
        for x, y in ring:
            if (y >= 37) == front:
                boulder(pen, rng, x, y, 7.2, 5.6, stone, tier, 7)

    stones(False)
    for a, b in (((22, 42), (52, 27)), ((58, 42), (28, 27)), ((24, 32), (58, 36)), ((40, 46), (41, 28))):
        pen.line([a, b], rgb("#33201a"), 7.6)
        pen.line([(a[0], a[1] - 0.8), (b[0], b[1] - 0.8)], rgb("#7a4c2b") if tier < 2 else rgb("#5f4330"), 5.0)
        if tier > 0:
            pen.line([(a[0], a[1] - 2.0), (b[0], b[1] - 2.0)], rgb("#9c6a3d") if tier == 1 else rgb("#7e5c40"), 1.2)
        pen.oval(a[0], a[1] - 0.8, 2.6, 2.6, rgb("#c79660") if tier < 2 else rgb("#9f7c57"))
        pen.oval(a[0], a[1] - 0.8, 1.2, 1.2, rgb("#7a4c2b"))
    for _ in range(14 + tier * 10):
        x, y = 40 + rng.uniform(-13, 13), 36 + rng.uniform(-5, 5)
        pen.oval(x, y, rng.uniform(0.6, 1.7), rng.uniform(0.4, 1.0), rng.choice([rgb("#ff9a2e"), rgb("#e0491c"), rgb("#ffc85a")]), 200)
    stones(True)
    if tier == 1:
        img = outline(img, (28, 20, 18), 110)
    elif tier == 2:
        img = grain(img, 5, 3)
    return shrink(img, w, h)


def fire_frame(tier, i, frames=16):
    """Одна картинка пламени. Все волны имеют целое число периодов, поэтому цикл без шва."""
    w, h = 48, 72
    W, H = w * 2, h * 2
    ph = i / frames * math.tau
    ys, xs = np.mgrid[0:H, 0:W].astype(np.float32)
    u = (xs / 2 - 24) / 18.0
    v = (64 - ys / 2) / 56.0  # 0 у поленьев, 1 наверху
    total = np.zeros_like(u)
    tongues = [(0.0, 1.0, 0.62, 0.0), (-0.42, 0.66, 0.36, 2.1), (0.44, 0.60, 0.34, 4.2), (0.12, 0.80, 0.30, 1.2)]
    for k, (cx, height, width, off) in enumerate(tongues):
        hh = height * (1.0 + 0.13 * math.sin(ph * (1 + k % 2) + off * 1.7) + 0.07 * math.sin(ph * 3 + off))
        t = np.clip(v / hh, 0, 1)
        sway = (0.16 * np.sin(v * 7.0 - ph * 2 + off) + 0.07 * np.sin(v * 15.0 - ph * 3 + off * 2)) * np.clip(v * 2.2, 0, 1)
        lean = cx * (1.0 - t * 0.55)
        half = width * np.power(np.clip(1.0 - t, 0, 1), 0.72) * (0.55 + 0.45 * np.clip(v * 5 + 0.3, 0, 1))
        d = np.abs(u - lean - sway) / np.maximum(half, 0.001)
        part = np.clip(1.25 - d, 0, 1) * np.where((v >= -0.08) & (v < hh), 1.0, 0.0)
        total = np.maximum(total, part * (1.0 - 0.35 * t))
    total *= np.clip((v + 0.09) * 9, 0, 1)
    stops = [0.0, 0.22, 0.45, 0.68, 0.9, 1.0]
    if tier == 2:
        cols = [(120, 30, 10), (168, 48, 14), (222, 98, 24), (244, 156, 46), (255, 214, 120), (255, 240, 196)]
    else:
        cols = [(140, 22, 6), (206, 46, 10), (250, 112, 16), (255, 178, 34), (255, 232, 104), (255, 250, 206)]
    out = np.zeros((H, W, 4), np.float32)
    heat = np.clip(total * (1.22 - 0.35 * np.clip(v, 0, 1)), 0, 1)
    if tier == 0:
        heat = np.floor(heat * 4 + 0.35) / 4  # ровные пятна цвета, без шума
    for c in range(3):
        out[..., c] = np.interp(heat, stops, [col[c] for col in cols])
    out[..., 3] = np.clip((total - 0.04) * 3.2, 0, 1) * 255
    if tier == 2:
        out[..., 3] *= np.clip(1.08 - 0.4 * np.clip(v, 0, 1), 0, 1)
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), "RGBA").resize((w, h), Image.LANCZOS)


def make_fire():
    base = Image.new("RGBA", (80 * 3, 56), (0, 0, 0, 0))
    flame = Image.new("RGBA", (48 * 16, 72 * 3), (0, 0, 0, 0))
    for tier in range(3):
        base.paste(fire_base(tier), (tier * 80, 0))
        for i in range(16):
            flame.paste(fire_frame(tier, i), (i * 48, tier * 72))
    base.save("assets/fire_base.png", optimize=True)
    flame.save("assets/fire_flame.png", optimize=True)


# ---------------------------------------------------------------- зимнее поле
def make_winter_farm():
    src = np.array(Image.open("assets/b_farm.png").convert("RGBA")).astype(np.float32)
    h, w = src.shape[:2]
    sheet = Image.new("RGBA", (w, h * 3), (0, 0, 0, 0))
    for tier in range(3):
        rng = np.random.default_rng(70 + tier)
        a = src.copy()
        grey = a[..., :3].mean(axis=2, keepdims=True)
        frozen = a[..., :3] * 0.85 + grey * 0.15  # мёрзлая земля остаётся бурой
        a[..., :3] = frozen * np.array([1.22, 1.16, 1.14]) + np.array([24, 21, 23])
        big = Image.fromarray((rng.random((h // 5 + 2, w // 5 + 2)) * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)
        big = np.array(big).astype(np.float32) / 255.0
        frost = np.clip((big - [0.58, 0.60, 0.62][tier]) * 2.4, 0, 1) * [0.55, 0.50, 0.46][tier]
        rows = (np.arange(h)[:, None] % 10 < 2).astype(np.float32)  # иней по гребням борозд
        inner = np.zeros((h, w), np.float32)
        inner[10:h - 10, 6:w - 6] = 1
        frost = np.maximum(frost, rows * inner * np.clip(big * 1.6 - 0.25, 0, 1) * [0.34, 0.30, 0.28][tier])
        if tier > 0:
            frost = np.maximum(frost, (rng.random((h, w)) < [0, 0.012, 0.02][tier]) * 0.5)
        snow = np.array([222, 232, 246], np.float32)
        a[..., :3] = a[..., :3] * (1 - frost[..., None]) + snow * frost[..., None]
        sheet.paste(Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA"), (0, tier * h))
    sheet.save("assets/farm_winter.png", optimize=True)


# ---------------------------------------------------------------- трава
def periodic_noise(n, cells, rng):
    g = rng.random((cells, cells))
    t = np.arange(n) / n * cells
    i = t.astype(int)
    f = t - i
    f = f * f * (3 - 2 * f)
    j = (i + 1) % cells
    a = g[np.ix_(i, i)] * (1 - f)[None, :] + g[np.ix_(i, j)] * f[None, :]
    b = g[np.ix_(j, i)] * (1 - f)[None, :] + g[np.ix_(j, j)] * f[None, :]
    return a * (1 - f)[:, None] + b * f[:, None]


def grass_tile(tier, dark, winter, variant):
    """Клетка 64×64. Фон одинаков по краям у всех вариантов, рисунок внутри заворачивается."""
    n = 64
    rng = random.Random(1000 + tier * 97 + dark * 31 + winter * 17 + variant * 7)
    base_hex = {
        (0, 0): "#6f9444", (0, 1): "#47693a",
        (1, 0): "#6c8b45", (1, 1): "#405c3a",
        (2, 0): "#66773f", (2, 1): "#3d4f33",
    }[(tier, dark)]
    base = rgb(base_hex)
    if winter:
        grey = int(sum(base) / 3)
        base = mix(mix(base, (grey, grey, grey), 0.75), (170, 178, 184), 0.34 if not dark else 0.18)
    # общий низкочастотный фон: один и тот же для всех вариантов яруса, значит без швов между ними
    bg = periodic_noise(n, 4, np.random.default_rng(5 + tier + dark * 3 + winter * 9))
    amp = [0.05, 0.08, 0.10][tier]
    arr = np.array(base, np.float32)[None, None, :] * (1 + (bg - 0.5)[..., None] * amp * 2)
    img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGB").convert("RGBA")
    img = img.resize((n * SS, n * SS), Image.BICUBIC)
    pen = Pen(img)

    def wrap(fn, x, y, reach):
        for dx in (-n, 0, n):
            for dy in (-n, 0, n):
                if -reach < x + dx < n + reach and -reach < y + dy < n + reach:
                    fn(x + dx, y + dy)

    def blades(count, length, width, spread, cols):
        for _ in range(count):
            x, y = rng.uniform(0, n), rng.uniform(0, n)
            col = rng.choice(cols)
            lean = rng.uniform(-spread, spread)
            ln = length * rng.uniform(0.65, 1.3)
            wrap(lambda a, b: pen.poly([(a - width, b), (a + lean, b - ln), (a + width, b)], col), x, y, 10)

    light, deep = shade(base, 0.17), shade(base, -0.17)
    if tier == 0:
        # несколько ясных пучков на ровном фоне
        for _ in range(5 + variant % 3):
            x, y = rng.uniform(4, n - 4), rng.uniform(8, n - 4)
            col = light if rng.random() < 0.6 else deep
            for lean, ln in ((-3, 5), (0, 7), (3, 5)):
                wrap(lambda a, b: pen.poly([(a - 1.3, b), (a + lean, b - ln), (a + 1.3, b)], col), x, y, 10)
    elif tier == 1:
        blades(46, 5.5, 1.0, 2.4, [deep, shade(base, -0.08)])
        blades(52, 5.0, 0.9, 2.6, [light, shade(base, 0.08), mix(light, (203, 214, 115), 0.35 if not winter else 0.0)])
    else:
        straw = mix(base, (158, 140, 92), 0.55)
        for _ in range(70):
            x, y = rng.uniform(0, n), rng.uniform(0, n)
            col = shade(base, rng.uniform(-0.2, 0.05))
            wrap(lambda a, b: pen.oval(a, b, 1.6, 0.9, col, 150), x, y, 4)
        blades(95, 6.0, 0.7, 3.4, [deep, shade(base, -0.09), shade(base, -0.04)])
        blades(80, 5.6, 0.6, 3.6, [light, shade(base, 0.07), straw])
    if not winter and variant in (2, 5):
        for _ in range(3 if tier else 2):
            x, y = rng.uniform(6, n - 6), rng.uniform(6, n - 6)
            petal = rgb("#e9e4cf") if variant == 2 else rgb("#e8cf62")
            if tier == 2:
                petal = mix(petal, base, 0.28)
            pen.oval(x, y, 1.5, 1.3, petal)
            pen.oval(x, y, 0.55, 0.5, rgb("#c99a2e"))
    if winter:
        for _ in range(16 + 8 * tier):
            x, y = rng.uniform(0, n), rng.uniform(0, n)
            wrap(lambda a, b: pen.oval(a, b, rng.uniform(0.6, 1.8), rng.uniform(0.4, 1.0), (222, 230, 238), 170), x, y, 4)
    elif variant in (3, 6) and tier:
        for _ in range(4):
            x, y = rng.uniform(5, n - 5), rng.uniform(5, n - 5)
            pen.oval(x, y + 0.6, 1.8, 1.0, shade(base, -0.3), 170)
            pen.oval(x, y, 1.7, 1.0, mix(base, (150, 148, 138), 0.65))
    return shrink(img, n, n).convert("RGBA")


def make_grass():
    for tier in range(3):
        sheet = Image.new("RGBA", (64 * 8, 64 * 4), (0, 0, 0, 0))
        for row, (dark, winter) in enumerate(((0, 0), (1, 0), (0, 1), (1, 1))):
            for v in range(8):
                sheet.paste(grass_tile(tier, dark, winter, v), (v * 64, row * 64))
        sheet.save("assets/grass_%d.png" % tier, optimize=True)
        # уменьшенная копия для дальнего плана: без ряби и лишних выборок
        sheet.resize((sheet.width // 4, sheet.height // 4), Image.BOX).save(f"assets/grass_far_{tier}.png", optimize=True)


def make_tufts():
    """8 пучков на ярус (Средняя и Ультра): 0-3 трава, 4-7 цветы. Кадр 36×28, в мире 18×14."""
    sheet = Image.new("RGBA", (36 * 8, 28 * 2), (0, 0, 0, 0))
    for tier in (1, 2):
        greens = [["#5d8a39", "#7fa94a", "#9cc05c"], ["#4f6b35", "#6d8a43", "#8a9f54"]][tier - 1]
        flowers = [["#f2ead2", "#e8c95a", "#c9a4d8", "#e58a76"], ["#d9d2bd", "#c2a552", "#a48ab3", "#b97666"]][tier - 1]
        for v in range(8):
            rng = random.Random(400 + tier * 13 + v)
            img = Image.new("RGBA", (36 * SS, 28 * SS), (0, 0, 0, 0))
            pen = Pen(img)
            for _ in range(10 + v % 4 * 2):
                x = 18 + rng.uniform(-9, 9)
                y = 24 + rng.uniform(-3, 2)
                lean = (x - 18) * 0.45 + rng.uniform(-3, 3)
                ln = rng.uniform(7, 14)
                col = rgb(rng.choice(greens))
                pen.poly([(x - 1.0, y), (x + lean * 0.45 - 0.6, y - ln * 0.6), (x + lean, y - ln), (x + lean * 0.45 + 0.7, y - ln * 0.55), (x + 1.0, y)], col)
            if v >= 4:
                col = rgb(flowers[v - 4])
                for _ in range(3):
                    x = 18 + rng.uniform(-8, 8)
                    y = rng.uniform(9, 18)
                    pen.poly([(x - 0.5, y), (x + 0.5, y), (x + 0.8, 23), (x - 0.2, 23)], rgb(greens[0]))
                    for k in range(5):
                        ang = k * 1.2566
                        cx, cy = x + 1.7 * np.cos(ang), y + 1.5 * np.sin(ang)
                        pen.poly([(cx - 1.4, cy), (cx, cy - 1.4), (cx + 1.4, cy), (cx, cy + 1.4)], col)
                    pen.poly([(x - 0.9, y), (x, y - 0.9), (x + 0.9, y), (x, y + 0.9)], rgb("#8a6a2a"))
            sheet.paste(shrink(img, 36, 28), (v * 36, (tier - 1) * 28))
    sheet.save("assets/tufts.png", optimize=True)


# ---------------------------------------------------------------- бандит
def hsv_arrays(a):
    rgbf = a[..., :3] / 255.0
    mx, mn = rgbf.max(-1), rgbf.min(-1)
    d = mx - mn
    r, g, b = rgbf[..., 0], rgbf[..., 1], rgbf[..., 2]
    h = np.zeros_like(mx)
    m = d > 1e-5
    rr = m & (mx == r)
    gg = m & (mx == g) & ~rr
    bb = m & ~rr & ~gg
    h[rr] = ((g - b)[rr] / d[rr]) % 6
    h[gg] = (b - r)[gg] / d[gg] + 2
    h[bb] = (r - g)[bb] / d[bb] + 4
    s = np.where(mx > 1e-5, d / np.maximum(mx, 1e-5), 0)
    return h * 60, s, mx


def make_bandit():
    """Бандит собран из кадров жителя в капюшоне: тёмная одежда, красный платок на лице и мешок."""
    people = Image.open("assets/ultra_people.png").convert("RGBA").crop((0, 0, 320, 320))
    a = np.array(people).astype(np.float32)
    hue, sat, val = hsv_arrays(a)
    solid = a[..., 3] > 20
    hood = solid & (hue > 55) & (hue < 175) & (sat > 0.22)
    lum = a[..., :3].mean(-1)
    dark = np.stack([lum * 0.46 + 14, lum * 0.34 + 10, lum * 0.40 + 16], -1)
    a[..., :3] = np.where(hood[..., None], dark, a[..., :3])
    skin = solid & (hue > 12) & (hue < 45) & (sat > 0.2) & (val > 0.62)
    out = np.zeros_like(a)
    for row in range(5):
        for col in range(4):
            y0, x0 = row * 64, col * 80
            cell = a[y0:y0 + 64, x0:x0 + 80].copy()
            face = skin[y0:y0 + 64, x0:x0 + 80].copy()
            face[34:, :] = False  # руки ниже лица не трогаем
            ys, xs = np.nonzero(face)
            if len(ys) > 6:
                mouth = int(ys.min() + (ys.max() - ys.min()) * 0.55)
                cover = face.copy()
                cover[:mouth, :] = False
                lm = cell[..., :3].mean(-1)
                scarf = np.stack([lm * 0.62 + 18, lm * 0.12 + 6, lm * 0.14 + 8], -1)
                cell[..., :3] = np.where(cover[..., None], scarf, cell[..., :3])
            frame = Image.fromarray(np.clip(cell, 0, 255).astype(np.uint8), "RGBA")
            body = np.nonzero(np.array(frame)[..., 3] > 20)
            under = canvas(80, 64)
            if len(body[0]):
                top, bottom = body[0].min(), body[0].max()
                left = body[1].min()
                mid = top + (bottom - top) * 0.55
                pen = Pen(under)
                pen.oval(left + 5, mid, 8.6, 9.4, (34, 24, 18))
                pen.oval(left + 5, mid, 7.4, 8.2, (122, 92, 58))
                pen.oval(left + 3, mid - 2.5, 3.0, 3.2, (156, 122, 80))
                pen.line([(left + 3, mid - 8), (left + 14, mid - 11)], (60, 42, 28), 2.0)
            sack = shrink(under, 80, 64)
            sack.alpha_composite(frame)
            out[y0:y0 + 64, x0:x0 + 80] = np.array(sack)
    Image.fromarray(out.astype(np.uint8), "RGBA").save("assets/bandit_hd.png", optimize=True)

    low = np.array(Image.open("assets/ch_hunter_0.png").convert("RGBA")).astype(np.float32)
    hue, sat, val = hsv_arrays(low)
    solid = low[..., 3] > 20
    green = solid & (hue > 55) & (hue < 175) & (sat > 0.15)
    lum = low[..., :3].mean(-1)
    low[..., :3] = np.where(green[..., None], np.stack([lum * 0.45 + 12, lum * 0.32 + 8, lum * 0.38 + 14], -1), low[..., :3])
    skin = solid & (hue > 12) & (hue < 45) & (val > 0.62)
    for row in (0, 2, 3):
        for col in range(4):
            y0, x0 = row * 24, col * 16
            ys, _xs = np.nonzero(skin[y0:y0 + 12, x0:x0 + 16])
            if len(ys):
                mouth = y0 + int(ys.min() + (ys.max() - ys.min()) * 0.55)
                for y in range(mouth, y0 + int(ys.max()) + 1):
                    for x in range(x0, x0 + 16):
                        if skin[y, x]:
                            low[y, x, :3] = (168, 40, 44)
    Image.fromarray(np.clip(low, 0, 255).astype(np.uint8), "RGBA").save("assets/bandit_low.png")


if __name__ == "__main__":
    make_nature()
    make_apples()
    make_fire()
    make_winter_farm()
    make_grass()
    make_tufts()
    make_bandit()
    print("ok")
