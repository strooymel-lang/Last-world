"""Вороны, гном, эльф и звуки салюта. Запуск из корня репозитория: python3 tools/make_update_art.py"""
import math, wave
import numpy as np
from PIL import Image, ImageDraw

INK = (16, 13, 24, 255)

def outline(im):
    a = np.array(im)
    solid = a[:, :, 3] > 0
    near = np.zeros_like(solid)
    near[1:] |= solid[:-1]; near[:-1] |= solid[1:]
    near[:, 1:] |= solid[:, :-1]; near[:, :-1] |= solid[:, 1:]
    a[near & ~solid] = INK
    return Image.fromarray(a)

def crow(frame):
    im = Image.new("RGBA", (40, 32))
    d = ImageDraw.Draw(im)
    body, dark, shine, beak = (44, 42, 66, 255), (28, 26, 44, 255), (92, 96, 140, 255), (224, 166, 62, 255)
    peck = frame >= 8
    drop = [0, 4, 8, 4][frame - 8] if peck else 0
    # хвост
    d.polygon([(3, 16), (13, 16), (15, 22), (6, 23), (2, 21)], fill=dark)
    d.line([(4, 19), (13, 19)], fill=shine)
    if peck:
        d.line([(17, 24), (16, 29)], fill=beak); d.line([(22, 24), (23, 29)], fill=beak)
        d.line([(14, 29), (18, 29)], fill=beak); d.line([(22, 29), (26, 29)], fill=beak)
    # тело и грудка
    d.ellipse([9, 14, 28, 25], fill=body)
    d.ellipse([18, 18, 27, 24], fill=(58, 56, 86, 255))
    # голова: при клевке опускается к земле
    hx, hy = 24 + drop // 3, 9 + drop
    d.polygon([(21, 18), (hx + 1, hy + 4), (hx + 6, hy + 6), (27, 20)], fill=body)
    d.ellipse([hx, hy, hx + 9, hy + 9], fill=body)
    d.line([(hx + 2, hy + 1), (hx + 6, hy + 1)], fill=shine)
    d.polygon([(hx + 8, hy + 3), (hx + 14, hy + 6 + drop // 4), (hx + 8, hy + 7)], fill=beak)
    d.rectangle([hx + 5, hy + 3, hx + 6, hy + 4], fill=(255, 222, 120, 255))
    d.point((hx + 6, hy + 3), fill=INK)
    if peck:
        d.polygon([(11, 16), (24, 17), (19, 22), (8, 22)], fill=dark)
        d.line([(12, 18), (21, 19)], fill=shine); d.line([(11, 20), (18, 21)], fill=shine)
    else:
        lift = [-2, -10, -14, -10, -2, 6, 10, 6][frame]
        tip = (7, 16 + lift)
        d.polygon([(14, 17), (24, 17), (tip[0] + 6, tip[1] + 2), tip], fill=dark)
        d.line([(19, 17), (tip[0] + 3, tip[1] + 1)], fill=shine)
        for k in range(3):
            d.line([tip, (tip[0] - 4 + k * 2, tip[1] + (3 if lift > 0 else -3) - k)], fill=dark)
    return outline(im)

def man(kind, frame):
    w, h = (26, 30)
    im = Image.new("RGBA", (w, h))
    d = ImageDraw.Draw(im)
    step = 0 if frame == 0 else int(round(math.sin((frame - 1) / 8 * math.tau) * 3))
    bob = 0 if frame == 0 else abs(step) // 2
    skin = (222, 172, 126, 255)
    if kind == "dwarf":
        for x, s in ((8, step), (14, -step)):
            d.rectangle([x + s, 23, x + s + 3, 27], fill=(70, 48, 36, 255))
        d.rectangle([6, 14 - bob, 19, 23 - bob], fill=(122, 62, 44, 255))
        d.rectangle([6, 20 - bob, 19, 21 - bob], fill=(226, 178, 76, 255))
        d.ellipse([8, 6 - bob, 18, 15 - bob], fill=skin)
        d.polygon([(8, 12 - bob), (18, 12 - bob), (16, 20 - bob), (13, 22 - bob), (10, 20 - bob)], fill=(196, 92, 40, 255))
        d.pieslice([7, 3 - bob, 19, 15 - bob], 180, 360, fill=(132, 138, 150, 255))
        d.polygon([(7, 8 - bob), (4, 3 - bob), (9, 6 - bob)], fill=(232, 222, 190, 255))
        d.polygon([(19, 8 - bob), (22, 3 - bob), (17, 6 - bob)], fill=(232, 222, 190, 255))
        d.point((15, 10 - bob), fill=INK)
        # дубинка
        d.line([(19, 19 - bob), (21, 12 - bob)], fill=(108, 70, 42, 255), width=2)
        d.ellipse([18, 6 - bob, 24, 14 - bob], fill=(140, 94, 52, 255))
        d.point((20, 8 - bob), fill=(220, 220, 226, 255)); d.point((22, 11 - bob), fill=(220, 220, 226, 255))
    else:
        for x, s in ((9, step), (14, -step)):
            d.rectangle([x + s, 20, x + s + 2, 27], fill=(62, 74, 46, 255))
        d.polygon([(8, 11 - bob), (6, 24 - bob), (11, 21 - bob)], fill=(36, 84, 62, 255))
        d.rectangle([8, 11 - bob, 17, 20 - bob], fill=(52, 118, 80, 255))
        d.rectangle([8, 17 - bob, 17, 18 - bob], fill=(150, 108, 58, 255))
        d.ellipse([9, 3 - bob, 17, 11 - bob], fill=skin)
        d.pieslice([8, 1 - bob, 18, 11 - bob], 180, 360, fill=(236, 212, 128, 255))
        d.rectangle([8, 6 - bob, 10, 15 - bob], fill=(236, 212, 128, 255))
        d.polygon([(10, 7 - bob), (6, 4 - bob), (10, 9 - bob)], fill=skin)
        d.point((15, 7 - bob), fill=INK)
        # лук
        d.arc([14, 6 - bob, 24, 24 - bob], 270, 90, fill=(186, 130, 70, 255), width=2)
        d.line([(19, 6 - bob), (19, 24 - bob)], fill=(238, 238, 226, 255))
        d.line([(15, 14 - bob), (20, 15 - bob)], fill=skin, width=2)
    return outline(im)

def sheet(make, n, w, h, path):
    out = Image.new("RGBA", (w * n, h))
    for i in range(n):
        out.paste(make(i), (i * w, 0))
    out.save(path)

def save_wav(path, data, rate=22050):
    data = data / max(1e-6, np.abs(data).max()) * 0.85
    with wave.open(path, "wb") as f:
        f.setnchannels(1); f.setsampwidth(2); f.setframerate(rate)
        f.writeframes((data * 32767).astype("<i2").tobytes())

def sounds():
    r = 22050
    t = np.arange(int(r * 0.34)) / r
    rng = np.random.default_rng(7)
    whistle = np.sin(math.tau * (500 * t + 2100 * t * t)) * 0.5 + rng.normal(0, 0.16, t.size)
    save_wav("assets/s_fwlaunch.wav", whistle * np.minimum(1, t * 25) * np.minimum(1, (t[-1] - t) * 14))
    for k, (seed, low) in enumerate(((1, 70), (2, 95), (3, 55))):
        rng = np.random.default_rng(seed)
        t = np.arange(int(r * 0.9)) / r
        noise = rng.normal(0, 1, t.size)
        thump = np.sin(math.tau * low * t * (1 - 0.25 * t)) * np.exp(-t * 9) * 2.2
        blast = noise * np.exp(-t * 14) * 1.2
        crackle = noise * (rng.random(t.size) > 0.985) * np.exp(-t * 3.2) * 5.0
        save_wav("assets/s_fwboom%d.wav" % (k + 1), thump + blast + crackle)

sheet(crow, 12, 40, 32, "assets/crow.png")
sheet(lambda i: man("dwarf", i), 9, 26, 30, "assets/a_dwarf.png")
sheet(lambda i: man("elf", i), 9, 26, 30, "assets/a_elf.png")
sounds()
