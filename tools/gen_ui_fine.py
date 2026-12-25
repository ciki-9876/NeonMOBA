"""Painted pictures for the pages of the new look (ui/fine):  python3 tools/gen_ui_fine.py -> art/ui/fine_*.png   (white + alpha; the page gives the colour)"""
import os, sys, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np, cv2, cairocffi as cairo
from gen_fx_paint import Canvas, n1, fbm, sm
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../art/ui"); os.makedirs(OUT, exist_ok=True)
def save(name, a, w=None):
    a = np.clip(a, 0, 1); im = np.full((*a.shape, 4), 255, np.uint8)
    if w is not None: im[..., :3] = (np.clip(w, 0, 1) * 255).astype(np.uint8)[..., None]
    im[..., 3] = (a * 255 + .5).astype(np.uint8); cv2.imwrite(f"{OUT}/fine_{name}.png", im)
line = lambda x0, y0, x1, y1, b=0.0: (lambda t: (x0 + (x1 - x0) * t, y0 + (y1 - y0) * t + b * np.sin(np.pi * t)))
# a wide band for titles: solid in the middle, torn at both ends
c = Canvas(1400, 260); c.brush(line(-.97, .02, .97, -.02, -.05), lambda t: .80 * np.minimum(1, .55 + 3 * t) * np.minimum(1, .45 + 2.4 * (1 - t)), 150, .30, 21, 1.0, 260)
for i in range(5): c.brush(line(-.95 + .04 * i, -.62 + .30 * i, .80 + .04 * i, -.66 + .31 * i), lambda t: .13 * np.sin(np.pi * t) ** .4, 16, .12, 30 + i, 1.0, 200)
save("band", sm(.04, .5, c.get()))
# a short stroke to underline a word
c = Canvas(900, 90); c.brush(line(-.97, .1, .97, -.1, .10), lambda t: .62 * (1 - .75 * t), 44, .28, 41, 1.0, 200); save("under", sm(.04, .5, c.get()))
# the flame of 星火, drawn with the brush: three tongues and a hollow heart
S = 1024
su = cairo.ImageSurface(cairo.FORMAT_A8, S, S); k = cairo.Context(su); k.translate(S / 2, S / 2); k.scale(S / 2.2, S / 2.2); k.set_source_rgba(1, 1, 1, 1)
k.move_to(.02, -1.02); k.curve_to(.16, -.62, .34, -.52, .38, -.72); k.curve_to(.62, -.34, .74, .02, .66, .40); k.curve_to(.58, .80, .26, .98, 0, .98); k.curve_to(-.30, .98, -.62, .78, -.66, .36)
k.curve_to(-.70, .02, -.52, -.24, -.42, -.52); k.curve_to(-.34, -.36, -.26, -.26, -.18, -.30); k.curve_to(-.06, -.44, -.10, -.76, .02, -1.02); k.close_path()
k.move_to(.02, -.10); k.curve_to(.22, .14, .36, .34, .28, .58); k.curve_to(.22, .76, .08, .82, -.02, .82); k.curve_to(-.18, .82, -.32, .70, -.32, .50); k.curve_to(-.32, .32, -.20, .26, -.14, .10); k.curve_to(-.10, .20, -.02, .10, .02, -.10); k.close_path()
k.set_fill_rule(cairo.FILL_RULE_EVEN_ODD); k.fill(); su.flush(); a = np.frombuffer(bytes(su.get_data()), np.uint8).reshape(S, su.get_stride())[:, :S].astype(np.float32) / 255
g = (fbm(S, 5, 9) - .5) * 26; g2 = (fbm(S, 8, 40) - .5) * 9; yy, xx = np.mgrid[0:S, 0:S].astype(np.float32); a = cv2.remap(a, (xx + g + g2).astype(np.float32), (yy + g2 * 1.5).astype(np.float32), cv2.INTER_LINEAR)
save("flame", a)
# sun rays from the middle for the victory page: soft wedges with different width
X, Y = np.meshgrid(np.linspace(-1, 1, S), np.linspace(-1, 1, S)); A = np.arctan2(Y, X) / (2 * np.pi) + .5; R = np.hypot(X, Y); r = np.zeros_like(A); rg = np.random.default_rng(3)
for i in range(18):
    c0 = (i + rg.random() * .5) / 18; w = .010 + .012 * rg.random(); d = np.abs((A - c0 + .5) % 1 - .5); r = np.maximum(r, sm(w, w * .72, d) * (.55 + .45 * rg.random()))
save("rays", r * sm(1.0, .25, R) * sm(.0, .12, R))
# pieces of paper that rain down are drawn in 3D; the vignette of the pages
save("shade", sm(.35, 1.25, np.hypot(X * .95, Y)))
