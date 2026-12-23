"""Многослойный салют (стерео): пуск, удар, эхо, треск. Запуск из корня: python3 tools/make_fireworks.py"""
import math, subprocess, wave, os
import numpy as np

R = 44100

def lowpass(x, hz):
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(x.size, 1 / R)
    return np.fft.irfft(spec / (1 + (f / hz) ** 4), x.size)

def add(mix, sound, at, gain=1.0, pan=0.0):
    i = int(at * R)
    n = min(sound.size, mix.shape[0] - i)
    if n <= 0:
        return
    mix[i:i + n, 0] += sound[:n] * gain * math.sqrt((1 - pan) / 2)
    mix[i:i + n, 1] += sound[:n] * gain * math.sqrt((1 + pan) / 2)

def launch(rng):
    t = np.arange(int(R * 0.3)) / R
    hiss = lowpass(rng.normal(0, 1, t.size), 3800) - lowpass(rng.normal(0, 1, t.size), 900)
    tone = np.sin(math.tau * (rng.uniform(600, 800) * t + 1500 * t * t)) * 0.12
    return (hiss * 0.35 + tone) * np.minimum(1, t * 12) * np.minimum(1, (t[-1] - t) * 12)

def boom(rng):
    t = np.arange(int(R * 1.1)) / R
    low = rng.uniform(46, 72)
    thump = np.sin(math.tau * low * (t - 0.18 * t * t)) * np.exp(-t * 6.5) * 1.5
    crack = rng.normal(0, 1, t.size) * np.exp(-t * 90) * 1.1
    body = lowpass(rng.normal(0, 1, t.size), 1100) * np.exp(-t * 7) * 2.6
    air = lowpass(rng.normal(0, 1, t.size), 260) * np.exp(-t * 2.4) * 2.0
    return np.tanh((thump + crack + body + air) * 1.1) * np.minimum(1, t * 900)

def crackle(rng):
    out = np.zeros(int(R * 1.3))
    for _ in range(rng.integers(90, 160)):
        at = int(rng.beta(1.6, 3.0) * (out.size - 400))
        n = int(rng.integers(60, 260))
        pop = rng.normal(0, 1, n) * np.exp(-np.arange(n) / (n / 6))
        out[at:at + n] += pop * rng.uniform(0.15, 0.8) * (1 - at / out.size)
    return out - lowpass(out, 1200)

def burst(mix, rng, at, gain, pan, sparks=True):
    add(mix, launch(rng), at, gain * 0.55, pan)
    bang = boom(rng)
    hit = at + 0.25
    add(mix, bang, hit, gain, pan)
    # эхо от домов и леса: глуше, тише и с другой стороны
    for delay, level, side in ((0.17, 0.32, -0.7), (0.34, 0.2, 0.8), (0.61, 0.12, -0.4), (0.95, 0.07, 0.3)):
        add(mix, lowpass(bang, 1400 - delay * 900), hit + delay, gain * level, side)
    if sparks:
        add(mix, crackle(rng), hit + rng.uniform(0.12, 0.3), gain * 0.38, -pan * 0.6)

def save(name, mix):
    mix = mix / max(1e-6, np.abs(mix).max()) * 0.92
    tail = int(R * 0.25)
    mix[-tail:] *= np.linspace(1, 0, tail)[:, None]
    with wave.open("tmp_fw.wav", "wb") as f:
        f.setnchannels(2); f.setsampwidth(2); f.setframerate(R)
        f.writeframes((mix * 32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", "tmp_fw.wav", "-c:a", "libvorbis", "-q:a", "5", "assets/%s.ogg" % name], check=True)
    os.remove("tmp_fw.wav")

for k in range(1, 5):
    rng = np.random.default_rng(k * 11)
    mix = np.zeros((int(R * 2.4), 2))
    burst(mix, rng, 0.0, 1.0, (k - 2.5) * 0.25, k != 2)
    save("fw_burst%d" % k, mix)

# залп на всё село: 36 ракет в такт картинке (каждые 0.16 с) и финал
rng = np.random.default_rng(2027)
mix = np.zeros((int(R * 9.0), 2))
for i in range(36):
    burst(mix, rng, i * 0.16, rng.uniform(0.45, 0.85), rng.uniform(-0.85, 0.85), i % 3 == 0)
for j, at in enumerate((5.95, 6.1, 6.2, 6.45)):
    burst(mix, rng, at, 1.25, (-0.6, 0.6, -0.2, 0.2)[j])
save("fw_show", np.tanh(mix * 0.75))
