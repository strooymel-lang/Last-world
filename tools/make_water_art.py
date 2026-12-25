#!/usr/bin/env python3
"""Оригинальные бесшовные узоры воды для трёх уровней графики.
R — волна, G — блики/пена, B — плавный шум (неровность берега). Каждая картинка покрывает 4x4 клетки."""
import numpy as np
from PIL import Image

def noise(n, lo, hi, seed, stretch=1.0):
    r = np.random.default_rng(seed)
    f = np.fft.fft2(r.standard_normal((n, n)))
    ky = np.fft.fftfreq(n) * n
    kx = ky[None, :] / stretch
    k = np.hypot(kx, ky[:, None])
    band = np.exp(-((k - (lo + hi) / 2) / max(1.0, (hi - lo) / 2)) ** 2)
    a = np.fft.ifft2(f * band).real
    return a / (np.abs(a).max() + 1e-9)

def clip(a):
    return np.clip(a * 255, 0, 255).astype(np.uint8)

def strokes(n, count, seed, length, width):
    """Короткие дуги-гребни с переносом через края."""
    r = np.random.default_rng(seed)
    y, x = np.mgrid[0:n, 0:n].astype(float)
    out = np.zeros((n, n))
    for i in range(count):
        cx = (i % 4 + r.uniform(.15, .85)) * n / 4
        cy = (i // 4 % 4 + r.uniform(.15, .85)) * n / 4
        dx = (x - cx + n / 2) % n - n / 2
        dy = (y - cy + n / 2) % n - n / 2
        ln = length * r.uniform(.7, 1.3)
        curve = dy + (dx / ln) ** 2 * width * 3
        out = np.maximum(out, np.clip(1 - (dx / ln) ** 2, 0, 1) * np.clip(1 - np.abs(curve) / width, 0, 1))
    return out

# Низкая: ровная гладь и редкие понятные штрихи волн
n = 128
r = .5 + noise(n, 1, 3, 1) * .10 + strokes(n, 16, 2, 9, 2.2) * .38
g = strokes(n, 6, 3, 7, 1.6)
b = .5 + noise(n, 3, 6, 4) * .5
Image.fromarray(np.dstack([clip(r), clip(g), clip(b)])).save("assets/water_0.png")

# Средняя: вытянутая зыбь в два масштаба
n = 256
swell = noise(n, 3, 6, 11, 2.2) * .30 + noise(n, 8, 14, 12, 2.6) * .16 + noise(n, 1, 3, 13) * .10
r = .5 + swell
g = np.clip(1 - np.abs(noise(n, 6, 10, 14, 1.8)) * 7, 0, 1) * np.clip(noise(n, 2, 4, 15) * 2.2, 0, 1)
b = .5 + noise(n, 5, 10, 16) * .5
Image.fromarray(np.dstack([clip(r), clip(g), clip(b)])).save("assets/water_1.png")

# Ультра: мелкая рябь поверх зыби и сетка бликов на отмелях
n = 512
swell = noise(n, 3, 6, 21, 2.0) * .26 + noise(n, 9, 15, 22, 2.4) * .17 + noise(n, 22, 34, 23, 2.0) * .09
r = .5 + swell
web = np.clip(1 - np.abs(noise(n, 7, 11, 24)) * 8, 0, 1) ** 1.6
web2 = np.clip(1 - np.abs(noise(n, 12, 18, 25)) * 9, 0, 1) ** 2
g = np.clip(web * .85 + web2 * .45, 0, 1)
b = .5 + noise(n, 7, 14, 26) * .38 + noise(n, 24, 40, 27) * .14
Image.fromarray(np.dstack([clip(r), clip(g), clip(b)])).save("assets/water_2.png")
