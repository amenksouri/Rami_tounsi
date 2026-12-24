"""Synthesises every sound: card noises, chimes and a looping oud piece in maqam Hijaz."""
import os, wave
import numpy as np
SR = 44100; rng = np.random.default_rng(7)
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio"); os.makedirs(OUT, exist_ok=True)
def save(name, x, peak=.8, sr=SR):
    x = x / (np.abs(x).max() + 1e-9) * peak
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr); w.writeframes((x * 32767).astype("<i2").tobytes())
def band(x, lo, hi, sr=SR):
    f = np.fft.rfft(x); fr = np.fft.rfftfreq(len(x), 1 / sr)
    return np.fft.irfft(f * (1 / (1 + (lo / np.maximum(fr, 1)) ** 4)) * (1 / (1 + (fr / hi) ** 4)), len(x))
def noise(t, lo, hi): return band(rng.standard_normal(int(t * SR)), lo, hi)
def env(n, a, d): t = np.arange(n) / SR; return np.minimum(t / a, 1) * np.exp(-np.maximum(t - a, 0) / d)
def slide():
    x = noise(.2, 1500, 7000); return x * env(len(x), .05, .035)
def place():
    n = int(.22 * SR); t = np.arange(n) / SR
    return noise(.22, 700, 4500) * env(n, .001, .012) * .8 + np.sin(2 * np.pi * 105 * t * (1 - t)) * env(n, .002, .035) * 1.3
def pluck(f, t, sr=SR, damp=.996):
    n = int(sr / f); b = band(rng.standard_normal(n), 60, 3200, sr); out = np.zeros(int(t * sr)); m = len(out)
    # block-wise Karplus-Strong
    for i in range(0, m, n):
        e = out[i:i + n]; e[:] = b[:len(e)]; b = damp * .5 * (b + np.roll(b, 1))
    out[:int(.003 * sr)] *= np.linspace(0, 1, int(.003 * sr)); return out
save("slide", slide(), .5); save("place", place(), .75)
sh = np.zeros(int(1.5 * SR))
for k in range(34):
    p = int((.02 + k * .017 + (.32 if k > 16 else 0)) * SR); c = noise(.03, 1200, 6000) * env(int(.03 * SR), .001, .006) * rng.uniform(.6, 1); sh[p:p + len(c)] += c
b = noise(.4, 900, 5000) * env(int(.4 * SR), .2, .06) * .4; sh[int(1.0 * SR):int(1.0 * SR) + len(b)] += b
save("shuffle", sh, .6)
def seq(notes, t=1.6):
    x = np.zeros(int((notes[-1][0] + t) * SR))
    for at, f in notes: p = pluck(f, t); i = int(at * SR); x[i:i + len(p)] += p
    return x
save("turn", seq([(0, 587.3), (.11, 880)], 1), .45)
save("open", seq([(0, 293.7), (.09, 370), (.18, 440), (.27, 587.3)]), .6)
save("win", seq([(i * .11, f) for i, f in enumerate([293.7, 311.1, 370, 392, 440, 466.2, 523.3, 587.3, 740, 587.3])], 2), .7)
save("lose", seq([(0, 293.7), (.25, 233.1), (.5, 196)]), .5)
# music: 32 bars of oud over a drone and soft darbuka
sr = 22050; beat = .5; N = int(32 * 4 * beat * sr); mus = np.zeros(N + 4 * sr)
sc = [146.8, 155.6, 185.0, 196.0, 220.0, 233.1, 261.6, 293.7, 311.1, 370.0, 392.0]
def add(x, at, g): i = int(at * sr); mus[i:i + len(x)] += x * g
pos = 4
for bar in range(32):
    t0 = bar * 4 * beat
    add(pluck(73.4 if bar % 4 != 3 else 98, 2.6, sr, .998), t0, .8)
    t = 0
    while t < 4:
        L = float(rng.choice([.5, .5, 1, 1, .25, 1.5])); L = min(L, 4 - t)
        if bar % 4 == 3 and t >= 2: add(pluck(146.8 if bar % 8 == 7 else 220, 2.4, sr, .997), t0 + t * beat, 1); break
        pos = int(np.clip(pos + rng.choice([-2, -1, -1, 1, 1, 2, 0]), 0, 10))
        if rng.random() > .12: add(pluck(sc[pos], 1.6, sr, .996), t0 + (t + rng.uniform(0, .02)) * beat, rng.uniform(.6, 1))
        t += L
    for at, kind in ((0, 1), (.75, 0), (1.5, 0), (2, 1), (3, 0), (3.5, 0)):
        n = int(.18 * sr); tt = np.arange(n) / sr
        h = np.sin(2 * np.pi * 88 * tt) * np.exp(-tt / .05) if kind else band(rng.standard_normal(n), 1800, 5000, sr) * np.exp(-tt / .015) * .35
        add(h, t0 + at * beat, .5)
mus[:4 * sr] += mus[N:N + 4 * sr]; mus = mus[:N]   # tail wraps round so the loop is seamless
wet = mus.copy()
for d, g in ((.031, .3), (.047, .25), (.083, .18), (.127, .12)): wet += g * np.roll(mus, int(d * sr))
save("music", wet, .7, sr)

# second piece: bowed melody over oud and bendir in 6/8, as heard through an old 78 rpm disc
rng = np.random.default_rng(1932); e8 = .235; bars = 40; N = int(bars * 6 * e8 * sr); mus = np.zeros(N + 3 * sr)
deg = [196.0, 220.0, 233.1, 277.2, 293.7, 329.6, 349.2, 392.0, 440.0]   # Hijaz on A, with the G below
def bow(f, t):
    n = int(t * sr); tt = np.arange(n) / sr
    ph = 2 * np.pi * np.cumsum(f * (1 - .02 * np.exp(-tt / .03)) * (1 + .007 * np.sin(2 * np.pi * 5.6 * tt) * np.minimum(tt / .25, 1))) / sr
    x = sum(np.sin(k * ph) * a for k, a in ((1, 1), (2, .7), (3, .5), (4, .32), (5, .2), (6, .1)))
    return x * np.minimum(tt / .035, 1) * np.minimum((t - tt) / .06, 1)
A = [(1, 2), (2, 1), (3, 2), (2, 1), (4, 3), (3, 1), (2, 1), (1, 1), (2, 2), (3, 1), (2, 1), (1, 1), (0, 1), (1, 6)]
B = [(4, 2), (5, 1), (6, 2), (5, 1), (7, 3), (6, 1), (5, 1), (4, 1), (5, 1), (4, 1), (3, 1), (4, 1), (3, 1), (2, 1), (1, 6)]
C = [(4, 3), (4, 1), (5, 1), (4, 1), (3, 2), (4, 1), (3, 1), (2, 1), (1, 1), (2, 1), (3, 1), (2, 1), (1, 1), (2, 1), (0, 1), (1, 6)]
bar = 4
for part in (A, A, B, A, None, C, C, B, A):
    if part is None: bar += 4; continue
    t = 0
    for d, l in part:
        add(bow(deg[d], l * e8 * .96), (bar * 6 + t) * e8, .16)
        add(pluck(deg[d] / 2, 1.0, sr, .995), (bar * 6 + t) * e8, .5); t += l
    bar += 4
for b in range(bars):
    for at, kind in ((0, 1), (2, 0), (3, 1), (4, 0), (5, 0)):
        n = int(.25 * sr); tt = np.arange(n) / sr
        h = np.sin(2 * np.pi * 95 * tt) * np.exp(-tt / .07) if kind else band(rng.standard_normal(n), 900, 3200, sr) * np.exp(-tt / .02) * .3
        add(h, (b * 6 + at) * e8, .45)
    add(pluck(110, 1.6, sr, .997), b * 6 * e8, .6)
mus[:3 * sr] += mus[N:N + 3 * sr]; mus = band(mus[:N], 230, 3300, sr); mus /= np.abs(mus).max()
mus += band(rng.standard_normal(N), 500, 5000, sr) * .006
pops = np.zeros(N); pops[rng.integers(0, N, bars * 9)] = rng.uniform(-1, 1, bars * 9); mus += band(pops, 800, 6000, sr) * .25
save("music_old", np.tanh(mus * 1.4), .6, sr)
