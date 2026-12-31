"""剧情演出用的声音 sfx/story/*.wav，全部由程序合成。python3 tools/gen_story_sfx.py [名字 ...]"""
import numpy as np, scipy.io.wavfile as w, scipy.signal as s, sys, os
R = 44100; rng = np.random.default_rng(3); O = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../sfx/story/"); ONLY = sys.argv[1:]
def out(n, x, g=.9):
    if ONLY and n not in ONLY: return
    x = np.asarray(x); x = x / np.max(np.abs(x)) * g; w.write(O + n + ".wav", R, (x * 32767).astype(np.int16))
T = lambda d: np.arange(int(R * d)) / R
F = lambda x, f, k, o=2: s.sosfilt(s.butter(o, f, k, fs=R, output="sos"), x)
lp = lambda x, f: F(x, f, "low"); bp = lambda x, a, b: F(x, [a, b], "band"); n = lambda d: rng.standard_normal(int(R * d))
def loop(x, d=.5): f = int(d * R); e = np.linspace(0, 1, f); x = x.copy(); x[:f] = x[:f] * e + x[-f:] * (1 - e); return x[:-f]
def voices(d, k, lo=130, hi=330, shout=0.0):
    """many people at once: buzzing sources through two vowel bands, each with its own rhythm"""
    t = T(d); x = np.zeros(len(t))
    for i in range(k):
        f = rng.uniform(lo, hi) * (1 + .03 * np.sin(2 * np.pi * rng.uniform(.3, 1.2) * t + rng.uniform(0, 6)) + shout * .10 * np.sin(2 * np.pi * rng.uniform(.1, .4) * t))
        ph = 2 * np.pi * np.cumsum(f) / R; v = sum(np.sin(ph * h) / h for h in range(1, 9)); a, b = rng.uniform(350, 850), rng.uniform(1000, 2300)
        v = bp(v, a * .8, a * 1.25) + .6 * bp(v, b * .85, b * 1.15); g = np.clip(np.sin(2 * np.pi * rng.uniform(1.2, 3.4) * t + rng.uniform(0, 6)) + .3 + shout, 0, 1); x += v * g * rng.uniform(.4, 1)
    return x
t = T(12.5); out("hall", loop(voices(12.5, 26) + .25 * lp(n(12.5), 500)), .42)                                        # a full hall that murmurs
t = T(4.6); e = np.minimum(1, t * 5) * np.exp(-np.maximum(0, t - 1.6) * 1.1); out("cheer", (voices(4.6, 34, 170, 460, .7) + 1.2 * bp(n(4.6), 700, 3200)) * e, .85)
t = T(3.4); e = np.minimum(1, t * 2.2) * np.exp(-np.maximum(0, t - 1.0) * 1.2); out("sigh", (voices(3.4, 26, 110, 260, .2) * 1.0 + .5 * lp(n(3.4), 700)) * e, .7)
t = T(3.0); e = np.minimum(1, t * 6) * np.exp(-np.maximum(0, t - 1.2) * 1.4); out("boo", voices(3.0, 24, 90, 170, .1) * e, .7)
x = np.zeros(int(R * 3.6)); 
for i in range(420): k = int(rng.uniform(0, 3.3) * R); m = T(.03); q = bp(rng.standard_normal(len(m)), 900, 4200) * np.exp(-m * 190); x[k:k + len(m)] += q * rng.uniform(.3, 1)
out("clap", x * np.minimum(1, T(3.6) * 3) * np.exp(-np.maximum(0, T(3.6) - 2.0) * 1.6), .7)
m = T(1.5); out("drum", np.sin(2 * np.pi * (52 + 70 * np.exp(-m * 26)) * m) * np.exp(-m * 5) + .35 * lp(n(1.5), 1600) * np.exp(-m * 30), .92)
def beat(d=.9): m = T(d); a = np.sin(2 * np.pi * 52 * m) * np.exp(-m * 17); b = np.zeros(len(m)); k = int(.24 * R); b[k:] = a[:-k] * .7; return a + b
out("heart", np.concatenate([beat(), beat(), beat(), beat()]), .8)
t = T(7); out("ring", (np.sin(2 * np.pi * 3150 * t) + .4 * np.sin(2 * np.pi * 3162 * t)) * np.minimum(1, t * 1.2) * np.minimum(1, (7 - t) / 3), .16)
m = T(.7); out("shot", (bp(n(.7), 300, 7000) * np.exp(-m * 28) + .9 * np.sin(2 * np.pi * (60 + 120 * np.exp(-m * 30)) * m) * np.exp(-m * 12)), .95)
m = T(.16); x = bp(n(.16), 1800, 8000) * np.exp(-m * 60); k = int(.075 * R); x[k:] += .8 * x[:-k]; out("shutter", x, .5)
m = T(.75); g = ((m % .37) < .23) * 1.0; out("buzz", (np.sign(np.sin(2 * np.pi * 158 * m)) * .4 + np.sin(2 * np.pi * 79 * m)) * lp(g, 60), .42)
m = T(.14); out("tap", np.sin(2 * np.pi * (900 + 500 * m) * m) * np.exp(-m * 45), .3); out("pop", np.sin(2 * np.pi * (420 + 2400 * m) * m) * np.exp(-m * 38), .34)
m = T(.55); out("cardoor", lp(n(.55), 300) * np.exp(-m * 16) + .6 * np.sin(2 * np.pi * 64 * m) * np.exp(-m * 12) + .15 * bp(n(.55), 900, 3000) * np.exp(-m * 60), .8)
t = T(5.5); f = 62 + 40 * np.minimum(1, t / 2.6); ph = 2 * np.pi * np.cumsum(f) / R; out("cargo", (sum(np.sin(ph * h) / h for h in (1, 2, 3, 5)) + 1.1 * lp(n(5.5), 420)) * np.minimum(1, t * 3) * np.exp(-np.maximum(0, t - 1.4) * .75), .55)
t = T(6.5); out("bus", (sum(np.sin(2 * np.pi * 41 * h * t + h) / h for h in (1, 2, 3, 4)) + .8 * lp(n(6.5), 260)) * np.minimum(1, t) * np.minimum(1, (6.5 - t) / 2.5) + .5 * bp(n(6.5), 1500, 6000) * np.exp(-((t - 4.6) / .28) ** 2), .5)
t = T(12); x = lp(n(12), 700) * (.35 + .2 * np.sin(2 * np.pi * .13 * t)) + .10 * np.sin(2 * np.pi * 100 * t) * .2
for i in range(9): k = int(rng.uniform(.5, 10.5) * R); m = T(.5); x[k:k + len(m)] += .05 * np.sin(2 * np.pi * rng.uniform(3600, 4300) * m) * (np.sin(2 * np.pi * 34 * m) > 0) * np.exp(-m * 5)
out("night", loop(x), .30)
m = T(.30); out("mark", bp(n(.30), 1800, 5200) * np.sin(np.pi * m / .30) * (1 + .5 * np.sin(2 * np.pi * 22 * m)), .3)
m = T(.10); out("chair", np.concatenate([lp(n(.10), 900) * np.exp(-m * 30), np.zeros(600), bp(n(.34), 200, 1300) * np.exp(-T(.34) * 11)]), .7)
def pn(f, d, a=1, k0=1.1): m = T(d); return a * sum(np.sin(2 * np.pi * f * k * m * (1 + .0004 * k * k)) * np.exp(-m * (k0 + k * .9)) / k ** 1.5 for k in range(1, 7)) * np.minimum(1, m * 200)
def place(L, items, k0=1.1):
    x = np.zeros(int(R * L))
    for at, f, a in items: q = pn(f, min(5, L - at), a, k0); i = int(at * R); x[i:i + len(q)] += q[:len(x) - i]
    r = x.copy()
    for d, g in ((.07, .3), (.13, .25), (.21, .2), (.34, .15), (.5, .1)): k = int(d * R); r[k:] += lp(x[:-k], 2600) * g
    return r
N = lambda k: 440 * 2 ** ((k - 69) / 12)
# three months: light, walking
L = 40.0; it = []; ch = [(60, 64, 67, 72), (57, 60, 64, 69), (53, 57, 60, 65), (55, 59, 62, 67)]; mel = [76, 79, 77, 76, 72, 74, 76, 72, 69, 72, 77, 76, 74, 71, 74, 79]
for b in range(20):
    c = ch[b % 4]; at = b * 2.0
    for q in range(8): it.append((at + q * .25, N(c[[0, 2, 1, 3, 2, 3, 1, 2][q]] - 0), .34 if q % 4 else .5))
    if b > 1: it += [(at, N(mel[(b * 2) % 16]), .8), (at + 1.0, N(mel[(b * 2 + 1) % 16]), .7)]
t = T(L); out("months", place(L, [i for i in it if i[0] < L - .5], 2.4) * np.minimum(1, (L - t) / 3) + .10 * np.sin(2 * np.pi * N(36) * t) * 0, .5)
# the forum: one low string and a drop now and then
t = T(24); x = sum(np.sin(2 * np.pi * N(k) * (1 + .0015 * np.sin(2 * np.pi * 4.6 * t)) * t) / h for h, k in ((1, 38), (2, 45), (3, 50))) * (.6 + .4 * np.sin(2 * np.pi * t / 12 - 1.5)); out("low", (lp(x, 500) + .55 * place(24, [(2, N(62), .5), (8.5, N(65), .45), (14, N(61), .5), (19.5, N(57), .45)])) * np.minimum(1, t / 2) * np.minimum(1, (24 - t) / 3), .45)
