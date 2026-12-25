"""特效着色器用的两张查表图（toy/fx/noise.png、cracks.png）。现场算噪声每个像素要几十次哈希，查图只要一次。
noise.png 256²：R = 格点随机数，G = 同一张图错开 (37,17)（一次采样就能插出三维噪声）。
cracks.png 512²：16×16 个可以无缝拼接的泰森多边形，存「到裂缝的距离」× 1.25。
跑法：python3 tools/gen_fx_noise.py"""
import numpy as np
from PIL import Image
r = np.random.default_rng(20261224)
a = r.integers(0, 256, (256, 256), np.uint8)
g = np.roll(a, (17, 37), (0, 1))                      # G(u) = R(u - (37,17))
Image.fromarray(np.dstack([a, g, r.integers(0, 256, (256, 256), np.uint8)])).save("toy/fx/noise.png")
C, S = 16, 512
o = r.random((C, C, 2))
y, x = np.mgrid[0:S, 0:S]
p = np.stack([x + 0.5, y + 0.5], -1) * C / S
c = np.floor(p).astype(int); f = p - c
def at(i, j):
    v = np.array([i, j]) + o[(c[..., 1] + j) % C, (c[..., 0] + i) % C] - f
    return v
md = np.full((S, S), 9.0); near = np.zeros((S, S, 2))
for j in (-1, 0, 1):
    for i in (-1, 0, 1):
        v = at(i, j); d = (v ** 2).sum(-1); m = d < md
        md = np.where(m, d, md); near[m] = v[m]
e = np.full((S, S), 9.0)
for j in range(-2, 3):
    for i in range(-2, 3):
        v = at(i, j); df = v - near; l = np.sqrt((df ** 2).sum(-1)); ok = l > 0.004
        q = (0.5 * (near + v) * df).sum(-1) / np.where(ok, l, 1)
        e = np.where(ok, np.minimum(e, q), e)
print("largest distance", e.max())
Image.fromarray(np.clip(e * 1.25 * 255, 0, 255).astype(np.uint8)).save("toy/fx/cracks.png")
