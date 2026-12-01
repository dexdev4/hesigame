"""The sky's cloud noise: assets/textures/sky/cloud_noise.png, 256x256, tiles seamlessly.
R: billowy fbm (the shapes of the clouds), G: finer fbm (their edges and texture), B: ridged noise (wisps of cirrus).
    python3 tools/make_sky_noise.py
"""
import numpy as np
from PIL import Image

N = 256
rng = np.random.default_rng(1234)


def value_noise(cells):
    # tileable smooth value noise over N pixels with `cells` cells
    g = rng.random((cells, cells))
    x = np.arange(N) * cells / N
    i0 = np.floor(x).astype(int) % cells
    i1 = (i0 + 1) % cells
    f = x - np.floor(x)
    f = f * f * f * (f * (f * 6 - 15) + 10)
    a = g[i0][:, i0] * (1 - f)[None, :] + g[i0][:, i1] * f[None, :]
    b = g[i1][:, i0] * (1 - f)[None, :] + g[i1][:, i1] * f[None, :]
    return a * (1 - f)[:, None] + b * f[:, None]


def fbm(base, octaves, gain=0.5, billow=False, ridged=False):
    acc = np.zeros((N, N))
    amp = 1.0
    tot = 0.0
    cells = base
    for _ in range(octaves):
        n = value_noise(cells)
        if billow:
            n = np.abs(n * 2 - 1)
        if ridged:
            n = 1 - np.abs(n * 2 - 1)
            n = n * n
        acc += n * amp
        tot += amp
        amp *= gain
        cells *= 2
        if cells > N:
            break
    acc /= tot
    lo, hi = np.percentile(acc, 1), np.percentile(acc, 99)
    return np.clip((acc - lo) / (hi - lo), 0, 1)


r = fbm(4, 6, 0.52)
r = 1 - fbm(4, 6, 0.5, billow=True) * 0.45 + r * 0.45 - 0.45 * 0.5
r = np.clip((r - r.min()) / (r.max() - r.min()), 0, 1)
g = fbm(16, 5, 0.55)
b = fbm(8, 5, 0.5, ridged=True)
img = np.stack([r, g, b, np.ones_like(r)], -1)
Image.fromarray((img * 255 + 0.5).astype(np.uint8), "RGBA").save("assets/textures/sky/cloud_noise.png")
print("wrote assets/textures/sky/cloud_noise.png")
