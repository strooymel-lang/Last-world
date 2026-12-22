#!/usr/bin/env python3
"""Генератор звуков и музыки для «Последний мир». Запуск: python3 tools/gen_sounds.py
Нужен только numpy. Результат -> assets/*.wav (22050 Гц, моно, 16 бит)."""
import os, math, wave
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "assets")
os.makedirs(OUT, exist_ok=True)
SR = 22050
RNG = np.random.default_rng(11)


def wav(name, data, vol=0.9):
    data = np.asarray(data, dtype=np.float64)
    pk = np.max(np.abs(data)) + 1e-9
    if pk > 1.0:
        data = data / pk
    data = np.clip(data * vol, -1, 1)
    pcm = (data * 32767).astype(np.int16)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())


def tt(sec):
    return np.arange(int(SR * sec)) / SR


def env(n, a=0.005, d=0.15):
    t = np.arange(n) / SR
    return np.minimum(t / a, 1) * np.exp(-t / d)


def fade(x, a=0.01, b=0.02):
    n = len(x)
    na = max(1, int(SR * a))
    nb = max(1, int(SR * b))
    x = x.copy()
    x[:na] *= np.linspace(0, 1, na)
    x[-nb:] *= np.linspace(1, 0, nb)
    return x


def bandnoise(sec, lo, hi, slope=0.0, seed=None):
    """Шум в полосе lo..hi. Период = sec, поэтому зацикливается без щелчка."""
    rng = np.random.default_rng(seed) if seed is not None else RNG
    n = int(SR * sec)
    X = np.fft.rfft(rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1.0 / SR)
    m = np.ones_like(f)
    m *= 1.0 / np.maximum(f, 40.0) ** slope
    m *= 1.0 / (1.0 + np.exp(-(f - lo) / max(lo * 0.15, 5.0)))
    m *= 1.0 / (1.0 + np.exp((f - hi) / max(hi * 0.15, 5.0)))
    m[0] = 0.0
    y = np.fft.irfft(X * m, n)
    return y / (np.std(y) + 1e-9)


def lfo(sec, lo, hi, seed=None):
    """Медленная периодическая модуляция 0..1."""
    y = bandnoise(sec, lo, hi, 0.0, seed)
    y = y / (np.max(np.abs(y)) + 1e-9)
    return 0.5 + 0.5 * y


def pitch(freq_hz):
    return 440.0 * 2 ** ((freq_hz - 69) / 12)


# ---------------------------------------------------------------- окружение
def make_ambient():
    # дождь: ровный шум без щелчков, лёгкая медленная модуляция
    r = bandnoise(8, 350, 7500, 0.45, 1) * 0.7 + bandnoise(8, 90, 350, 0.0, 2) * 0.25
    r *= 0.88 + 0.12 * lfo(8, 0.15, 0.9, 3)
    wav("s_rain", r * 0.22)
    # ливень/гроза: гуще
    r2 = bandnoise(8, 250, 9000, 0.35, 4) * 0.8 + bandnoise(8, 60, 300, 0.0, 5) * 0.4
    wav("s_storm", r2 * 0.26)
    # ветер
    w = bandnoise(10, 70, 650, 1.0, 6) * (0.35 + 0.65 * lfo(10, 0.1, 0.5, 7))
    w += bandnoise(10, 600, 1800, 1.0, 8) * 0.18 * lfo(10, 0.1, 0.4, 9)
    wav("s_wind", w * 0.2)
    # лес: шелест листвы
    l = bandnoise(10, 1500, 6000, 0.6, 10) * (0.3 + 0.7 * lfo(10, 0.15, 0.6, 11))
    wav("s_leaves", l * 0.08)
    # вода
    wt = bandnoise(8, 350, 3200, 0.5, 12) * (0.6 + 0.4 * lfo(8, 1.0, 6.0, 13))
    wav("s_water", wt * 0.18)
    # сверчки ночью
    t = tt(6)
    n = len(t)
    cr = np.zeros(n)
    for k, f0 in enumerate((4200, 4650, 3900)):
        ph = RNG.random()
        gate = (np.sin(2 * np.pi * (1.0 / 1.5) * t + ph * 6.28) > 0.2).astype(float)
        gate = np.convolve(gate, np.ones(200) / 200, mode="same")
        trill = (np.sin(2 * np.pi * 38 * t) > 0).astype(float)
        trill = np.convolve(trill, np.ones(8) / 8, mode="same")
        cr += np.sin(2 * np.pi * f0 * t) * gate * trill
    wav("s_cricket", cr * 0.09)
    # костёр: ровное потрескивание
    fire = bandnoise(6, 80, 900, 0.8, 14) * 0.35
    pops = np.zeros(len(fire))
    for _ in range(26):
        p = int(RNG.random() * (len(fire) - SR // 3))
        m = int(SR * RNG.uniform(0.01, 0.04))
        burst = RNG.standard_normal(m) * np.exp(-np.arange(m) / (m / 4.0))
        pops[p:p + m] += burst * RNG.uniform(0.2, 0.9)
    wav("s_fire", fire * 0.5 + pops * 0.7, 0.6)

    # птицы: несколько песенок
    def chirp(f0, f1, dur, vib=0.0, vf=30.0):
        t = tt(dur)
        f = f0 + (f1 - f0) * (t / dur) ** 0.8 + vib * np.sin(2 * np.pi * vf * t)
        ph = 2 * np.pi * np.cumsum(f) / SR
        return (np.sin(ph) + 0.3 * np.sin(2 * ph)) * np.sin(np.pi * t / dur) ** 0.6

    def phrase(notes, gap=0.07):
        parts = []
        for (f0, f1, d, v) in notes:
            parts.append(chirp(f0, f1, d, v))
            parts.append(np.zeros(int(SR * gap)))
        return np.concatenate(parts)
    wav("s_bird1", phrase([(3200, 4400, 0.12, 0), (4400, 3000, 0.1, 0), (3300, 4600, 0.12, 0), (4600, 3200, 0.14, 0), (3500, 3500, 0.2, 200)]), 0.35)
    wav("s_bird2", phrase([(2600, 3100, 0.18, 120), (3100, 2400, 0.2, 100), (2500, 3300, 0.16, 150)], 0.1), 0.35)
    wav("s_bird3", phrase([(4800, 5600, 0.05, 0), (5600, 4800, 0.05, 0)] * 4, 0.045), 0.3)
    wav("s_bird4", phrase([(1900, 2800, 0.25, 90), (2800, 1900, 0.3, 90), (2100, 2900, 0.2, 60)], 0.14), 0.35)
    # сова/ночная птица
    t = tt(0.5)
    ow = np.sin(2 * np.pi * 380 * t + 3 * np.sin(2 * np.pi * 5 * t)) * np.sin(np.pi * t / 0.5) ** 1.5
    ow = np.concatenate([ow, np.zeros(int(SR * 0.25)), ow * 0.8])
    wav("s_owl", ow, 0.3)
    # вой волка
    t = tt(2.8)
    f = 330 + 240 * np.sin(np.pi * np.minimum(t / 1.8, 1) * 0.5) - 120 * np.clip((t - 1.9) / 0.9, 0, 1)
    f += 6 * np.sin(2 * np.pi * 5.5 * t)
    ph = 2 * np.pi * np.cumsum(f) / SR
    h = np.sin(ph) + 0.5 * np.sin(2 * ph) + 0.25 * np.sin(3 * ph)
    h += bandnoise(2.8, 800, 2500, 0.0, 15) * 0.05
    wav("s_howl", h * np.sin(np.pi * t / 2.8) ** 0.8, 0.5)


# ---------------------------------------------------------------- работа, бой
def impact_wood(seed, base=170, dur=0.32):
    rng = np.random.default_rng(seed)
    n = int(SR * dur)
    t = np.arange(n) / SR
    thock = np.sin(2 * np.pi * (base + 80 * np.exp(-t * 30)) * t) * np.exp(-t / 0.05)
    crack = bandnoise(dur, 700, 3200, 0.0, seed)[:n] * np.exp(-t / 0.018)
    body = bandnoise(dur, 120, 700, 0.0, seed + 50)[:n] * np.exp(-t / 0.06)
    return (thock * 0.8 + crack * 0.7 + body * 0.5) * np.minimum(t / 0.001, 1)


def impact_stone(seed, dur=0.35):
    n = int(SR * dur)
    t = np.arange(n) / SR
    rng = np.random.default_rng(seed)
    f1 = 1100 + 500 * rng.random()
    ring = (np.sin(2 * np.pi * f1 * t) * 0.5 + np.sin(2 * np.pi * f1 * 2.31 * t) * 0.3) * np.exp(-t / 0.05)
    crack = bandnoise(dur, 1500, 6500, 0.0, seed)[:n] * np.exp(-t / 0.012)
    thud = np.sin(2 * np.pi * 95 * t) * np.exp(-t / 0.05)
    return ring * 0.6 + crack * 0.8 + thud * 0.5


def make_work():
    for i in (1, 2, 3):
        name = "s_chop" if i == 1 else "s_chop%d" % i
        wav(name, impact_wood(20 + i, 150 + i * 25), 0.9)
        name = "s_mine" if i == 1 else "s_mine%d" % i
        wav(name, impact_stone(30 + i), 0.9)
    # падение дерева: скрип, треск, удар, шелест
    dur = 2.2
    n = int(SR * dur)
    t = np.arange(n) / SR
    creak = bandnoise(dur, 180, 900, 0.3, 40) * (0.5 + 0.5 * np.sin(2 * np.pi * 14 * t)) * np.clip(t / 0.5, 0, 1) * (t < 0.75)
    crack = bandnoise(dur, 500, 4000, 0.0, 41) * np.exp(-((t - 0.7) / 0.03) ** 2) * 2.0
    leaves = bandnoise(dur, 1800, 7000, 0.3, 42) * np.clip((t - 0.5) / 0.4, 0, 1) * np.exp(-(t - 0.9) / 0.5) * (t > 0.5)
    tm = np.clip(t - 1.05, 0, None)
    thud = (np.sin(2 * np.pi * (70 - 20 * np.minimum(tm, 0.3)) * tm) * np.exp(-tm / 0.18) + bandnoise(dur, 60, 400, 0.0, 43) * np.exp(-tm / 0.1) * 0.6) * (t > 1.05)
    wav("s_treefall", creak * 0.5 + crack * 0.8 + leaves * 0.3 + thud * 1.2, 0.9)
    # стройка: молоток
    b = impact_wood(60, 260, 0.2)
    k2 = np.concatenate([b, np.zeros(int(SR * 0.16)), b * 0.8])
    wav("s_build", k2, 0.8)
    n = int(SR * 0.07)
    t = np.arange(n) / SR
    wav("s_click", np.sin(2 * np.pi * 760 * t) * env(n, 0.002, 0.02), 0.5)
    # сбор ягод / урожай — шелест
    wav("s_pick", bandnoise(0.25, 1500, 5000, 0.0, 61) * np.sin(np.pi * tt(0.25) / 0.25) * 0.4, 0.6)
    # разрушение здания
    dur = 1.6
    n = int(SR * dur)
    t = np.arange(n) / SR
    rumble = bandnoise(dur, 40, 500, 0.5, 62) * np.exp(-t / 0.7)
    cr = np.zeros(n)
    for p in (0.02, 0.15, 0.32, 0.5, 0.75):
        i0 = int(p * SR)
        cr[i0:] += impact_wood(63 + int(p * 100), 120 + 60 * p, 1.6 - 0.001)[: n - i0] * 0.5
    wav("s_collapse", rumble * 0.9 + cr, 0.8)


def swish(dur, lo, hi, seed):
    n = int(SR * dur)
    t = np.arange(n) / SR
    return bandnoise(dur, lo, hi, 0.0, seed)[:n] * np.sin(np.pi * t / dur) ** 2


def make_combat():
    # меч по металлу / телу
    for i in (1, 2):
        dur = 0.5
        n = int(SR * dur)
        t = np.arange(n) / SR
        fs = (1180, 1870, 2760, 3490) if i == 1 else (980, 1640, 2480, 3300)
        ring = sum(np.sin(2 * np.pi * f * t) * a for f, a in zip(fs, (0.5, 0.35, 0.25, 0.15))) * np.exp(-t / 0.12)
        hit = bandnoise(dur, 1000, 7000, 0.0, 70 + i)[:n] * np.exp(-t / 0.01)
        sw = np.concatenate([swish(0.12, 1500, 6000, 72 + i), np.zeros(n)])[: n + int(SR * 0.12)]
        sig = np.concatenate([np.zeros(int(SR * 0.12)), ring * 0.6 + hit * 0.9])
        sig[: len(sw)] += sw[: len(sig)] * 0.4
        name = "s_sword" if i == 1 else "s_sword2"
        wav(name, sig, 0.8)
    # копьё: свист и глухой удар
    sw = swish(0.15, 1200, 5000, 75)
    th = impact_wood(76, 110, 0.25)
    wav("s_spear", np.concatenate([sw * 0.5, th * 0.9]), 0.8)
    # удар по телу
    dur = 0.28
    n = int(SR * dur)
    t = np.arange(n) / SR
    body = bandnoise(dur, 100, 900, 0.0, 77)[:n] * np.exp(-t / 0.05) + np.sin(2 * np.pi * 85 * t) * np.exp(-t / 0.07)
    wav("s_hit", body * 0.9, 0.8)
    # лук: тетива + полёт стрелы
    dur = 0.45
    n = int(SR * dur)
    t = np.arange(n) / SR
    tw = (np.sin(2 * np.pi * 210 * t) + 0.5 * np.sin(2 * np.pi * 420 * t) + 0.3 * np.sin(2 * np.pi * 630 * t)) * np.exp(-t / 0.07)
    tw += bandnoise(dur, 1800, 7000, 0.0, 78)[:n] * np.exp(-t / 0.015) * 0.6
    sw = np.zeros(n)
    sw[int(SR * 0.05):] = swish(dur - 0.05, 2500, 7000, 79)[: n - int(SR * 0.05)] * 0.2
    wav("s_bow", tw * 0.8 + sw, 0.8)
    # попадание стрелы
    dur = 0.2
    n = int(SR * dur)
    t = np.arange(n) / SR
    thk = np.sin(2 * np.pi * 150 * t) * np.exp(-t / 0.03) + bandnoise(dur, 600, 3000, 0.0, 80)[:n] * np.exp(-t / 0.012) * 0.7
    wav("s_arrowhit", thk, 0.8)
    # лечение: мягкие колокольчики
    parts = []
    for i, f in enumerate((660, 880, 1320)):
        t = tt(0.7)
        x = (np.sin(2 * np.pi * f * t) + 0.3 * np.sin(2 * np.pi * f * 2.01 * t)) * np.exp(-t / 0.25)
        pad = np.zeros(int(SR * 1.1))
        i0 = int(i * 0.12 * SR)
        pad[i0:i0 + len(x)] += x
        parts.append(pad)
    wav("s_heal", sum(parts) * 0.4, 0.6)
    # рык
    dur = 0.9
    n = int(SR * dur)
    t = np.arange(n) / SR
    f = 85 + 12 * np.sin(2 * np.pi * 7 * t)
    ph = 2 * np.pi * np.cumsum(f) / SR
    saw = 2 * ((ph / (2 * np.pi)) % 1.0) - 1
    g = saw * (0.6 + 0.4 * np.sign(np.sin(2 * np.pi * 28 * t))) + bandnoise(dur, 200, 1500, 0.0, 81)[:n] * 0.5
    wav("s_growl", g * np.sin(np.pi * t / dur) ** 0.7, 0.55)
    # визг животного
    dur = 0.45
    t = tt(dur)
    f = 900 + 500 * np.exp(-t * 6) - 300 * t
    ph = 2 * np.pi * np.cumsum(f) / SR
    wav("s_yelp", (np.sin(ph) + 0.4 * np.sin(2 * ph)) * np.sin(np.pi * t / dur) ** 0.5 * np.exp(-t / 0.3), 0.5)
    # топот кабана/хрюканье
    dur = 0.35
    t = tt(dur)
    g = (2 * ((np.cumsum(np.full(len(t), 120.0)) / SR) % 1.0) - 1) * (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * 22 * t)))
    wav("s_grunt", (g + bandnoise(dur, 200, 900, 0.0, 82) * 0.4) * np.sin(np.pi * t / dur), 0.5)
    # блеяние овцы
    dur = 0.8
    t = tt(dur)
    f = 420 + 40 * np.sin(2 * np.pi * 30 * t) + 60 * np.sin(np.pi * t / dur)
    ph = 2 * np.pi * np.cumsum(f) / SR
    wav("s_sheep", (np.sin(ph) + 0.5 * np.sin(2 * ph) + 0.3 * np.sin(3 * ph)) * np.sin(np.pi * t / dur) ** 0.7 * (0.7 + 0.3 * np.sign(np.sin(2 * np.pi * 30 * t))), 0.4)
    # звон колокола (тревога)
    t = tt(1.6)
    bl = sum(np.sin(2 * np.pi * f * t) * a for f, a in zip((520, 1310, 2180, 3100), (0.6, 0.35, 0.25, 0.12))) * np.exp(-t / 0.5)
    wav("s_bell", bl, 0.6)
    # монеты
    t = tt(0.35)
    c = (np.sin(2 * np.pi * 2400 * t) + np.sin(2 * np.pi * 3200 * t) * 0.7) * np.exp(-t / 0.05)
    c2 = np.concatenate([np.zeros(int(SR * 0.09)), c])[: len(c)]
    wav("s_coin", c + c2 * 0.8, 0.5)


# ---------------------------------------------------------------- голоса
FORM = {"a": (800, 1200, 2600), "e": (500, 1900, 2600), "i": (320, 2300, 3000), "o": (500, 950, 2600), "u": (350, 800, 2500)}


def syllable(f0, vowel, dur, rng, drift=0.0):
    n = int(SR * dur)
    t = np.arange(n) / SR
    u = t / dur
    f = f0 * (1 + drift * (u - 0.5) + 0.06 * np.sin(np.pi * u)) * (1 + 0.013 * np.sin(2 * np.pi * 4.7 * t))
    f *= 1 + rng.normal(0, 0.006, n)
    ph = np.cumsum(f) / SR % 1.0
    # smooth asymmetric glottal waveform instead of a harsh saw.
    src = np.where(ph < 0.56, np.sin(np.pi * ph / 0.56) ** 2, 0.0)
    src = np.gradient(src)
    src -= src.mean()
    fr = np.fft.rfftfreq(n, 1.0 / SR)
    F = FORM[vowel]
    H = 0.025 + sum(a * np.exp(-((fr - fc) / bw) ** 2) for fc, bw, a in zip(F, (145, 210, 290), (1.0, 0.58, 0.22)))
    voice = np.fft.irfft(np.fft.rfft(src) * H, n)
    voice /= np.max(np.abs(voice)) + 1e-9
    breath = bandnoise(dur, 900, 4500, 0.6, int(rng.integers(0, 1 << 30)))[:n]
    breath /= np.max(np.abs(breath)) + 1e-9
    envelope = np.minimum(t / 0.026, 1) * np.minimum((dur - t) / 0.045, 1) * (0.55 + 0.45 * np.sin(np.pi * u))
    return (voice * 0.9 + breath * 0.055) * envelope


def voice(f0, seed, nsyl, vowels="aeoiu"):
    rng = np.random.default_rng(seed)
    parts = []
    for k in range(nsyl):
        v = vowels[int(rng.integers(0, len(vowels)))]
        d = rng.uniform(0.09, 0.17)
        parts.append(syllable(f0 * rng.uniform(0.9, 1.15), v, d, rng, rng.uniform(-0.15, 0.15)))
        parts.append(np.zeros(int(SR * rng.uniform(0.02, 0.07))))
    x = np.concatenate(parts)
    return x / (np.max(np.abs(x)) + 1e-9)


def voice_c(f0, seed, nsyl, vowels="aeoiu", contour="flat"):
    rng = np.random.default_rng(seed)
    parts = []
    for k in range(nsyl):
        v = vowels[int(rng.integers(0, len(vowels)))]
        d = rng.uniform(0.08, 0.18)
        drift = rng.uniform(-0.12, 0.12)
        fk = f0 * rng.uniform(0.92, 1.12)
        last = k == nsyl - 1
        if contour == "q" and last:
            drift, fk, d = 0.5, fk * 1.1, d * 1.5
        if contour == "e":
            drift = -0.25
            fk *= 1.08
        parts.append(syllable(fk, v, d, rng, drift))
        parts.append(np.zeros(int(SR * rng.uniform(0.015, 0.06))))
    x = np.concatenate(parts)
    return x / (np.max(np.abs(x)) + 1e-9)


def laugh(f0, seed):
    rng = np.random.default_rng(seed)
    parts = []
    for k in range(5):
        x = syllable(f0 * 1.25 * (1 - 0.03 * k), "a", 0.1, rng, -0.1) * (1.0 - 0.15 * k)
        parts.append(x)
        parts.append(np.zeros(int(SR * 0.07)))
    x = np.concatenate(parts)
    return x / (np.max(np.abs(x)) + 1e-9)


def hum(f0, seed):
    rng = np.random.default_rng(seed)
    n = int(SR * 0.55)
    t = np.arange(n) / SR
    f = f0 * 0.85 * (1 + 0.08 * np.sin(np.pi * t / 0.55))
    ph = np.cumsum(f) / SR
    src = 2 * (ph % 1.0) - 1
    X = np.fft.rfft(src - np.mean(src))
    fr = np.fft.rfftfreq(n, 1.0 / SR)
    H = 0.02 + np.exp(-((fr - 280) / 90) ** 2) + 0.5 * np.exp(-((fr - 1000) / 160) ** 2)
    y = np.fft.irfft(X * H, n) * np.sin(np.pi * t / 0.55) ** 0.8
    return y / (np.max(np.abs(y)) + 1e-9)


def sigh(seed):
    n = int(SR * 0.7)
    t = np.arange(n) / SR
    y = bandnoise(0.7, 500, 3500, 0.5, seed)[:n] * np.sin(np.pi * t / 0.7) ** 1.5
    return y / (np.max(np.abs(y)) + 1e-9)


def make_voices():
    male = [(100, "aeo"), (112, "aoi"), (122, "eiu"), (105, "oua"), (118, "aei"), (96, "aou"), (126, "eoi"), (108, "iae")]
    fem = [(200, "aei"), (215, "eio"), (230, "aoe"), (208, "iua"), (222, "aei"), (195, "oae"), (238, "eiu"), (212, "aoi")]
    for i in range(8):
        wav("s_vm%d" % (i + 1), voice_c(male[i][0], 90 + i, 3 + (i % 4), male[i][1]), 0.55)
        wav("s_vf%d" % (i + 1), voice_c(fem[i][0], 190 + i, 3 + (i % 4), fem[i][1]), 0.55)
    for i in (1, 2):
        wav("s_vm_q%d" % i, voice_c(112 + i * 6, 300 + i, 4, "aei", "q"), 0.55)
        wav("s_vf_q%d" % i, voice_c(215 + i * 8, 310 + i, 4, "aei", "q"), 0.55)
    wav("s_vm_exc", voice_c(125, 320, 3, "ao", "e"), 0.65)
    wav("s_vf_exc", voice_c(235, 321, 3, "ae", "e"), 0.65)
    wav("s_vm_laugh", laugh(110, 330), 0.55)
    wav("s_vf_laugh", laugh(220, 331), 0.55)
    wav("s_vm_hm", hum(110, 340), 0.5)
    wav("s_vf_hm", hum(215, 341), 0.5)
    wav("s_vm_sigh", sigh(350), 0.35)
    wav("s_vf_sigh", sigh(351), 0.35)
    wav("s_vm_angry", voice_c(95, 99, 4, "ao", "e"), 0.65)
    wav("s_vf_angry", voice_c(190, 100, 4, "ae", "e"), 0.65)
    # Brief, non-graphic reaction cues, not prolonged screams.
    for tag, f0 in (("m", 155), ("f", 280)):
        for i, (vowel, dur, contour) in enumerate((("a", .23, -.28), ("e", .19, -.12), ("a", .26, -.4)), 1):
            rng = np.random.default_rng(800 + i + (0 if tag == "m" else 10))
            x = syllable(f0 * (0.98 + 0.04 * i), vowel, dur, rng, contour)
            wav("s_hurt_%s%d" % (tag, i), fade(x / (np.max(np.abs(x)) + 1e-9), .01, .04), .55)
    # A soft bell with a slowly fading tail.
    t = tt(2.4)
    x = sum(a * np.sin(2 * np.pi * f * t) * np.exp(-t / decay) for f, a, decay in ((330, .46, 1.1), (661, .23, .75), (984, .11, .42), (1532, .06, .3)))
    wav("s_memorial", fade(x, .012, .3), .48)


# ---------------------------------------------------------------- музыка
def pluck(freq, dur, bright=1.0):
    t = tt(dur)
    s = np.zeros(len(t))
    for k in range(1, 8):
        s += np.sin(2 * np.pi * freq * k * t + k * 0.3) / (k ** 1.3) * np.exp(-t * (1.8 + k * 1.6 / bright))
    return s * np.minimum(t / 0.004, 1)


def bell(freq, dur):
    t = tt(dur)
    s = (np.sin(2 * np.pi * freq * t) + 0.5 * np.sin(2 * np.pi * freq * 2.76 * t) * np.exp(-t * 3) + 0.25 * np.sin(2 * np.pi * freq * 5.4 * t) * np.exp(-t * 6))
    return s * np.exp(-t / 1.1) * np.minimum(t / 0.003, 1)


def flute(freq, dur):
    t = tt(dur)
    vib = 1 + 0.004 * np.sin(2 * np.pi * 5.2 * t) * np.minimum(t / 0.4, 1)
    ph = 2 * np.pi * np.cumsum(freq * vib) / SR
    s = np.sin(ph) + 0.22 * np.sin(2 * ph) + 0.05 * np.sin(3 * ph)
    br = bandnoise(dur, 2000, 5500, 0.0, int(freq))[: len(t)] * 0.025
    e = np.minimum(t / 0.09, 1) * np.minimum((dur - t) / 0.2, 1)
    return (s + br) * np.clip(e, 0, 1)


def padnote(freq, dur, att=1.2, rel=1.5):
    t = tt(dur)
    s = np.zeros(len(t))
    for det in (-0.004, 0.0, 0.004):
        f = freq * (1 + det)
        s += np.sin(2 * np.pi * f * t) + 0.3 * np.sin(4 * np.pi * f * t) + 0.1 * np.sin(6 * np.pi * f * t)
    e = np.minimum(t / att, 1) * np.minimum((dur - t) / rel, 1)
    return s / 3.0 * np.clip(e, 0, 1)


def reverb(x, sec=1.4, mix=0.3, seed=5):
    n = int(SR * sec)
    rng = np.random.default_rng(seed)
    ir = rng.standard_normal(n) * np.exp(-np.arange(n) / (n / 4.0))
    ir = np.convolve(ir, np.ones(4) / 4, mode="same")
    size = 1
    while size < len(x) + n:
        size *= 2
    y = np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(ir, size), size)[: len(x)]
    y *= np.max(np.abs(x)) / (np.max(np.abs(y)) + 1e-9)
    return x * (1 - mix) + y * mix


def add(buf, sig, start):
    s = int(start * SR)
    if s >= len(buf):
        return
    e = min(len(buf), s + len(sig))
    buf[s:e] += sig[: e - s]


def build_track(name, chords, bpm, scale, mel_kind, seed, bass_oct=-24, arp="pluck", bars=16, melody_density=0.5):
    rng = np.random.default_rng(seed)
    beat = 60.0 / bpm
    bar = beat * 4
    total = bar * bars
    buf = np.zeros(int(SR * (total + 2.0)))
    for b in range(bars):
        ch = chords[b % len(chords)]
        t0 = b * bar
        # пэд
        for nt in ch:
            add(buf, padnote(pitch(nt - 12), bar + 0.6) * 0.07, t0)
        # бас
        add(buf, pluck(pitch(ch[0] + bass_oct + 12), bar * 0.9, 0.6) * 0.25, t0)
        # арпеджио
        pat = [0, 1, 2, 1, 2, 1, 0, 1] if arp != "bell" else [2, 1, 0, 2, 1, 0, 2, 1]
        for st in range(8):
            note = ch[pat[st]] + (12 if st % 4 == 2 else 0)
            if arp == "pluck":
                add(buf, pluck(pitch(note), beat * 2.0) * 0.17, t0 + st * beat * 0.5)
            else:
                if rng.random() < 0.7:
                    add(buf, bell(pitch(note + 12), beat * 3.0) * 0.10, t0 + st * beat * 0.5)
        # мелодия
        if b % 4 >= 1 and mel_kind != "none":
            pos = 0.0
            while pos < bar - beat * 0.6:
                if rng.random() < melody_density:
                    note = scale[int(rng.integers(0, len(scale)))]
                    d = float(rng.choice([beat, beat * 1.5, beat * 2]))
                    d = min(d, bar - pos)
                    if mel_kind == "flute":
                        add(buf, flute(pitch(note + 12), d + 0.1) * 0.14, t0 + pos)
                    else:
                        add(buf, bell(pitch(note + 12), d + 1.0) * 0.12, t0 + pos)
                    pos += d
                else:
                    pos += beat
    buf = reverb(buf, 1.6, 0.35, seed)
    buf = buf[: int(SR * total)]
    buf = fade(buf, 0.4, 0.8)
    wav(name, buf * 0.9, 0.7)


def make_music():
    # (аккорды как MIDI-тройки, темп, гамма для мелодии)
    build_track("m_t1", [(57, 60, 64), (53, 57, 60), (48, 52, 55), (55, 59, 62)], 72, [57, 60, 62, 64, 67, 69], "flute", 1)
    build_track("m_t2", [(50, 54, 57, 61), (47, 50, 54), (55, 59, 62, 66), (57, 61, 64)], 66, [62, 64, 66, 69, 71, 74], "flute", 2, arp="bell", melody_density=0.55)
    build_track("m_t3", [(52, 55, 59), (48, 52, 55), (55, 59, 62), (50, 54, 57)], 76, [52, 55, 57, 59, 62, 64], "bell", 3)
    build_track("m_t4", [(53, 57, 60, 64), (55, 59, 62, 65), (57, 60, 64, 67), (52, 55, 59, 62)], 60, [65, 67, 69, 72, 74, 76], "flute", 4, arp="bell", melody_density=0.4)
    build_track("m_t5", [(57, 60, 64), (55, 59, 62), (50, 53, 57), (57, 60, 64)], 62, [57, 60, 62, 64, 67, 69, 72], "bell", 5, melody_density=0.35)


# ---------------------------------------------------------------- джинглы
def _tone(freq, dur, harm, att=0.004, dec=0.25, vib=0.0):
    t = tt(dur)
    f = freq * (1 + vib * np.sin(2 * np.pi * 5.5 * t))
    ph = 2 * np.pi * np.cumsum(f) / SR
    sig = sum(a * np.sin(ph * (i + 1)) for i, a in enumerate(harm))
    e = np.minimum(t / att, 1) * np.exp(-t / dec)
    return sig * e


def _mix(buf, sig, start):
    i = int(start * SR)
    n = min(len(sig), len(buf) - i)
    if n > 0:
        buf[i:i + n] += sig[:n]


def make_jingles():
    hz = lambda m: 440.0 * 2 ** ((m - 69) / 12)
    # дом построен: короткая весёлая «та-да-динь» (мотив завершения стройки в мобильных стратегиях)
    out = np.zeros(int(SR * 1.5))
    for i, m in enumerate((72, 76, 79, 84)):
        _mix(out, _tone(hz(m), 0.5, (1.0, 0.45, 0.2, 0.1), 0.003, 0.18) * 0.7, i * 0.085)
    _mix(out, _tone(hz(84), 0.9, (1.0, 0.5, 0.3), 0.002, 0.4) * 0.8, 0.34)
    _mix(out, _tone(hz(88), 0.9, (1.0, 0.3), 0.002, 0.45) * 0.5, 0.36)
    _mix(out, _tone(hz(96), 0.6, (1.0,), 0.002, 0.25) * 0.25, 0.4)
    knock = np.random.default_rng(3).normal(0, 1, int(SR * 0.05)) * np.exp(-tt(0.05) / 0.012)
    _mix(out, knock * 0.5, 0.0)
    wav("s_done", fade(out, 0.002, 0.2), 0.7)
    # победа в волне: фанфара
    out = np.zeros(int(SR * 2.6))
    seq = [(0.0, 67, 0.22), (0.22, 72, 0.22), (0.44, 76, 0.22), (0.66, 79, 0.9)]
    for st, m, d in seq:
        _mix(out, _tone(hz(m), d + 0.5, (1.0, 0.7, 0.5, 0.35, 0.2, 0.1), 0.03, d * 1.6, 0.006) * 0.5, st)
        _mix(out, _tone(hz(m - 12), d + 0.5, (1.0, 0.5, 0.25), 0.04, d * 1.6) * 0.35, st)
    for m in (72, 76, 79, 84):
        _mix(out, _tone(hz(m), 1.4, (1.0, 0.6, 0.4, 0.25, 0.12), 0.05, 0.9, 0.005) * 0.3, 1.0)
    _mix(out, _tone(hz(91), 1.2, (1.0, 0.3), 0.002, 0.5) * 0.25, 1.05)
    wav("s_victory", fade(out, 0.004, 0.4), 0.75)
    # подсказка: два тихих «пинь»
    out = np.zeros(int(SR * 0.9))
    _mix(out, _tone(hz(88), 0.5, (1.0, 0.3), 0.002, 0.18), 0.0)
    _mix(out, _tone(hz(93), 0.6, (1.0, 0.3), 0.002, 0.22), 0.14)
    wav("s_hint", fade(out, 0.002, 0.1), 0.5)
    # тревога волны: низкий рог
    out = np.zeros(int(SR * 2.2))
    for st in (0.0, 0.9):
        _mix(out, _tone(hz(46), 0.8, (1.0, 0.8, 0.6, 0.4, 0.25), 0.12, 0.5, 0.004) * 0.6, st)
        _mix(out, _tone(hz(53), 0.8, (1.0, 0.6, 0.3), 0.12, 0.5, 0.004) * 0.35, st)
    wav("s_alarm", fade(out, 0.01, 0.3), 0.7)


if __name__ == "__main__":
    import sys
    if len(sys.argv) > 1:
        for fn in sys.argv[1:]:
            globals()[fn]()
        raise SystemExit
    make_ambient()
    make_work()
    make_combat()
    make_voices()
    make_music()
    make_jingles()
    print("sounds ok:", len([f for f in os.listdir(OUT) if f.endswith(".wav")]))
