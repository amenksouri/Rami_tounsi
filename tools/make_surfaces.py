"""Bakes the felt, wood and floor-tile textures (cheaper than doing it per pixel)."""
import os
import numpy as np
from PIL import Image
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "surfaces"); os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(3)
def noise(w, h, fx, fy):
    g = Image.fromarray((rng.random((max(2, int(fy)), max(2, int(fx)))) * 255).astype("uint8"))
    return np.asarray(g.resize((w, h), Image.BICUBIC), dtype=float) / 255
def step(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def save(c, n): Image.fromarray((np.clip(c, 0, 1) * 255).astype("uint8")).save(os.path.join(OUT, n), quality=92)
W, H = 2048, 1229; HX, HY = 7.0, 4.2
f = (noise(W, H, 1000, 260) + noise(W, H, 300, 760)) / 2; wear = noise(W, H, 10, 6) * .6 + noise(W, H, 32, 20) * .4
c = np.array([.13, .33, .235])[None, None] * ((.78 + .34 * f) * (.9 + .2 * wear))[..., None]
x = np.abs(np.linspace(-HX, HX, W))[None]; y = np.abs(np.linspace(-HY, HY, H))[:, None]
e = np.minimum(HX - x, HY - y)
l = np.clip(step(.03, .015, np.abs(e - .22)) + .6 * step(.02, .008, np.abs(e - .31)), 0, 1)[..., None] * .6
c = c * (1 - l) + np.array([.80, .64, .33]) * l
save(c * (.7 + .3 * step(0, .16, e))[..., None], "felt.jpg")
W, H = 2048, 128
yy = np.linspace(0, 1, H)[:, None]; warp = noise(W, H, 9, 3)
g = np.sin((yy * 5 + warp * 2.6) * 6.28) * .5 + .5; fine = noise(W, H, 60, 128)
t = (g * .5 + fine * .5)[..., None]
save(np.array([.22, .12, .08]) * (1 - t) + np.array([.44, .26, .165]) * t, "wood.jpg")
N = 512; p = (np.mgrid[0:N, 0:N] + .5) / N - .5; a, b = p; q = (a + b) * .7071, (a - b) * .7071
sq = lambda u, v, r: step(r + .015, r - .015, np.maximum(np.abs(u), np.abs(v)))
c = np.ones((N, N, 3)) * np.array([.74, .69, .60])
for m, col in ((np.maximum(sq(a, b, .27), sq(*q, .27)), (.20, .33, .45)), (np.maximum(sq(a, b, .13), sq(*q, .13)), (.76, .60, .34)), (step(.24, .22, np.hypot(np.abs(a) - .5, np.abs(b) - .5)), (.55, .22, .19))):
    c = c * (1 - m[..., None]) + np.array(col) * m[..., None]
c *= (1 - .4 * step(.485, .498, np.maximum(np.abs(a), np.abs(b))))[..., None]; c *= (.88 + .2 * noise(N, N, 60, 60))[..., None]
save(c, "tiles.jpg")
