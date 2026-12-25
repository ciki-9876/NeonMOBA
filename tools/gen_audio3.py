"""技能音效：18 个英雄的右键、Q、R 各一个（名字 = 英雄_技能），外加几种材质的命中声。程序合成，numpy + scipy。
python3 tools/gen_audio3.py [输出目录，默认 sfx]"""
import os, sys, wave
import numpy as np
from scipy.signal import butter, sosfilt

SR = 32000
OUT = sys.argv[1] if len(sys.argv) > 1 else 'sfx'
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(23)

def T(d): return np.arange(int(SR * d)) / SR
def N(d): return rng.uniform(-1, 1, int(SR * d))
def E(d, a=0.003, c=3.0):
    t = T(d); return np.clip(t / a, 0, 1) * np.clip(1 - t / d, 0, 1) ** c
def bell(d, c=2.0): return np.sin(np.linspace(0, np.pi, int(SR * d))) ** c
def sw(a, b, d, c=1.0): return a * (b / a) ** ((T(d) / d) ** c)
def osc(f, d, k='sin', fm=0, fr=2.0):
    n = int(SR * d); f = np.full(n, float(f)) if np.ndim(f) == 0 else f[:n]
    ph = np.cumsum(f) / SR
    if fm: ph = ph + fm * np.sin(2 * np.pi * fr * ph) / (2 * np.pi)
    if k == 'saw': return 2 * (ph % 1) - 1
    if k == 'sq': return np.tanh(6 * np.sin(2 * np.pi * ph))
    if k == 'tri': return 2 * np.abs(2 * (ph % 1) - 1) - 1
    return np.sin(2 * np.pi * ph)
def flt(x, kind, fc, order=2): return sosfilt(butter(order, np.array(fc) / (SR / 2), kind, output='sos'), x)
def lp(x, f): return flt(x, 'low', f)
def hp(x, f): return flt(x, 'high', f)
def bp(x, a, b): return flt(x, 'band', [a, b])
def sweepband(d, f0, f1, w=0.5, c=1.0, steps=24):     # noise whose band moves: whooshes, water, wind
    x = N(d); n = len(x); out = np.zeros(n); L = n // steps + 1
    for i in range(steps + 1):
        f = f0 * (f1 / f0) ** ((i / steps) ** c); y = bp(x, f * (1 - w * 0.6), min(f * (1 + w), SR * 0.48))
        win = np.clip(1 - np.abs(np.arange(n) - i * L) / L, 0, 1); out += y * win
    return out
def mix(d, *parts):
    y = np.zeros(int(SR * d))
    for at, g, x in parts:
        i = int(at * SR); x = x[:len(y) - i]; y[i:i + len(x)] += g * x
    return y
def room(x, wet=0.22, tail=0.35):                       # a short hall so that the sounds sit in one place
    n = int(SR * tail); ir = rng.normal(0, 1, n) * np.exp(-np.arange(n) / (SR * tail * 0.28)); ir = lp(ir, 5200)
    ir /= np.sqrt(np.sum(ir ** 2)); y = np.convolve(np.concatenate([x, np.zeros(n)]), ir)[:len(x) + n]
    return np.concatenate([x, np.zeros(n)]) + wet * y
def sat(x, g=1.5): return np.tanh(x * g) / np.tanh(g)
def save(name, x, gain=0.85, wet=0.2):
    x = room(np.asarray(x, float), wet); x = x - np.mean(x); x = x / (np.max(np.abs(x)) or 1) * gain
    k = int(SR * 0.02); x[-k:] *= np.linspace(1, 0, k)
    last = np.nonzero(np.abs(x) > 0.004)[0]; x = x[:min(len(x), last[-1] + 400)] if len(last) else x
    with wave.open(os.path.join(OUT, name + '.wav'), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((np.clip(x, -1, 1) * 32767).astype('<i2').tobytes())
    made.append(name)
made = []

# building blocks
def boom(d=0.9, f=95, body=1.0): return sat(osc(sw(f, 30, d, .4), d) * E(d, c=2.2) * 1.3 * body + lp(N(d), 1100) * E(d, c=4) * 0.9 + hp(N(d), 3500) * E(d, c=12) * 0.35, 1.8)
def crackle(d, rate=60, f=2500):
    y = np.zeros(int(SR * d))
    for _ in range(int(rate * d)):
        i = rng.integers(0, len(y) - 400); y[i:i + 260] += rng.uniform(.2, 1) * rng.uniform(-1, 1, 260) * np.exp(-np.arange(260) / 40)
    return hp(y, f)
def whoosh(d, a, b, w=.6, peak=1.6): return sweepband(d, a, b, w) * bell(d, peak)
def chime(freqs, d=0.9, gap=0.05, k='sin', c=2.2):
    L = d + gap * len(freqs); y = np.zeros(int(SR * L))
    for i, f in enumerate(freqs):
        x = (osc(f, d, k) + 0.35 * osc(f * 2.01, d) + 0.16 * osc(f * 3.98, d)) * E(d, a=0.004, c=c); j = int(i * gap * SR); y[j:j + len(x)] += x
    return y
def zap(d, a=3200, b=400): 
    f = sw(a, b, d, .5) * (1 + 0.35 * np.repeat(rng.uniform(-1, 1, int(d * 90) + 2), SR // 90 + 1)[:int(SR * d)])
    return (osc(f, d, 'saw') * .6 + hp(N(d), 2500) * .5) * E(d, c=2.5) * (0.55 + 0.45 * (np.repeat(rng.random(int(d * 60) + 2), SR // 60 + 1)[:int(SR * d)] > .35))
def clang(f=420, d=0.8): return sum(g * osc(f * r, d) * E(d, a=.001, c=c) for r, g, c in [(1, 1, 3), (2.76, .7, 4), (5.4, .45, 6), (8.9, .3, 9), (1.48, .5, 3.5)]) + hp(N(d), 3000) * E(d, c=25) * .8
def ice(d=0.5, n=9, lo=2200): return mix(d, *[(rng.uniform(0, d * .6), rng.uniform(.3, 1), osc(rng.uniform(lo, lo * 2.6), .16) * E(.16, a=.001, c=5)) for _ in range(n)]) + hp(N(d), 5000) * E(d, c=8) * .5
def splash(d=0.7, hi=2600): return sweepband(d, hi, 500, .9) * E(d, a=.02, c=2) + mix(d, *[(rng.uniform(.05, d * .8), .35, osc(sw(rng.uniform(400, 900), rng.uniform(1000, 1900), .06), .06) * bell(.06)) for _ in range(12)])
def rocks(d=0.7, n=14): return mix(d, *[(rng.uniform(0, d * .75), rng.uniform(.3, 1), lp(N(.09), rng.uniform(500, 1900)) * E(.09, c=4) * 2 + osc(rng.uniform(90, 190), .09) * E(.09, c=3)) for _ in range(n)])
def shot(d=0.5, f=160): return sat(hp(N(d), 1800) * E(d, a=.0008, c=14) + lp(N(d), 1500) * E(d, a=.001, c=7) + osc(sw(f, 42, d, .35), d) * E(d, a=.001, c=5), 2.2)
def pad(fs, d, a=.12, c=1.6): return sum(osc(f * (1 + .004 * np.sin(2 * np.pi * 5 * T(d) + i)), d, 'tri') + .4 * osc(f * 2.003, d) for i, f in enumerate(fs)) * E(d, a=a, c=c)
def horn(fs, d): 
    vib = 1 + .006 * np.sin(2 * np.pi * 5.5 * T(d)); att = np.clip(T(d) / .05, 0, 1)
    return sum(lp(osc(f * vib * (0.94 + 0.06 * att), d, 'saw'), 700 + 2600 * .7) for f in fs) * np.clip(T(d) / .03, 0, 1) * np.clip((d - T(d)) / .12, 0, 1)

# ---- 坦克
save('aegis_w', mix(.7, (0, .7, whoosh(.18, 400, 1400)), (.04, 1, clang(310, .6)), (.04, .9, boom(.5, 110))))
save('aegis_q', mix(.9, (0, .5, clang(880, .5)), (.05, .7, chime([660, 990, 1320], .5, .06))), .6)
save('aegis_r', mix(1.1, (0, 1, sat(lp(osc(sw(150, 95, .9), .9, 'saw', 3, .5) + .5 * osc(sw(226, 140, .9), .9, 'saw'), 1500) * bell(.9, .6), 2.5)), (0, .5, boom(.7, 70)), (.02, .35, sweepband(.8, 700, 1600, .8) * bell(.8, 1))), .8)
save('anchor_w', mix(.6, (0, .8, whoosh(.3, 500, 1900)), *[(.03 + .035 * i, .35, clang(1500 + 260 * (i % 3), .09)) for i in range(12)]), .7)
save('anchor_w2', mix(.6, (0, 1, clang(240, .55)), (0, .8, boom(.35, 120))), .8)
save('anchor_q', mix(.9, (0, 1, boom(.8, 85)), (.03, .6, rocks(.7)), (0, .3, clang(180, .5))))
save('anchor_r1', mix(.8, (0, .9, whoosh(.75, 1900, 300, .7, 1.1)), (0, .6, splash(.7, 1500) * np.linspace(.3, 1, int(SR * .7)))), .6)
save('anchor_r', mix(1.5, (0, 1.2, boom(1.1, 70)), (0, .7, clang(150, 1.2)), (.03, .8, splash(1.0, 3200)), (.05, .4, rocks(.8))), .95)
save('frost_w', mix(.55, (0, .8, whoosh(.3, 900, 3800)), (.05, .7, ice(.45, 10))), .65)
save('frost_q', mix(.9, (0, .9, ice(.7, 16, 1700)), (0, .5, chime([523, 784], .7, .08)), (0, .5, boom(.4, 120) * .6)), .7)
save('frost_r', mix(1.5, (0, 1, boom(.8, 90)), (.02, 1, ice(1.1, 34, 1900)), (.1, .7, crackle(1.0, 90, 3000)), (0, .5, whoosh(.7, 4200, 800))), .95)
save('rail_w', mix(.8, (0, .7, osc(sw(120, 900, .28, 1.6), .28, 'saw') * bell(.28, .8) * .6), (.1, .9, zap(.5)), (.18, .9, boom(.5, 100))))
save('rail_q', mix(.8, (0, .8, osc(sw(900, 130, .5, .7), .5, 'saw') * bell(.5, .8) * .5), (.1, .8, zap(.5, 2400, 300)), (.3, .6, boom(.4, 90))), .75)
save('rail_r', mix(1.4, (0, .8, lp(osc(62, 1.3, 'saw') + osc(93.3, 1.3, 'saw'), 900) * E(1.3, a=.12, c=1.3)), (0, .7, zap(.8, 2800, 500)), (0, .7, boom(.6, 80))), .8)
save('breakwater_w', mix(1.0, (0, .7, rocks(.4, 7)), (.08, .9, boom(.5, 85)), (.05, .6, splash(.8, 1700))), .8)
save('breakwater_q', mix(1.0, (0, .6, whoosh(.3, 400, 1400)), (.22, 1, splash(.75, 3000)), (.22, .9, boom(.6, 90))), .85)
save('breakwater_r', mix(1.5, (0, 1, boom(1.0, 72)), (0, 1, splash(1.2, 2600)), (.06, .5, clang(200, .7)), (.1, .4, rocks(.7))), .95)
save('bedrock_w', mix(.9, (0, .8, boom(.4, 110)), (.03, 1, rocks(.75, 20))), .85)
save('bedrock_q', mix(.8, (0, .9, rocks(.5, 11)), (.12, .8, boom(.5, 95)), (.12, .3, clang(260, .3))), .8)
save('bedrock_r', mix(1.8, (0, 1.3, boom(1.4, 60)), (.02, .9, rocks(1.4, 44)), (0, .6, lp(N(1.4), 260) * E(1.4, a=.02, c=1.4) * 2)), .98)
# ---- 输出
save('ember_w', mix(.7, (0, 1, whoosh(.45, 260, 1500, .9, .9)), (0, .5, crackle(.55, 90, 1800)), (0, .5, boom(.3, 130))), .75)
save('ember_q', mix(1.1, (0, 1, boom(.9, 92)), (0, .8, sweepband(.8, 1800, 260, .9) * E(.8, a=.01, c=2)), (.05, .5, crackle(.9, 80, 1800))), .92)
save('ember_r1', mix(1.05, (0, 1, sweepband(1.0, 2600, 300, .7) * np.linspace(.1, 1, SR) ** 1.7), (0, .5, osc(sw(900, 130, 1.0), 1.0, 'saw') * np.linspace(0, .6, SR) ** 2)), .65)
save('ember_r', mix(1.9, (0, 1.4, boom(1.6, 62)), (0, .9, sweepband(1.3, 1500, 160, .9) * E(1.3, a=.01, c=1.8)), (.05, .6, crackle(1.6, 90, 1500)), (.02, .5, rocks(1.0, 16))), .98)
save('cinderline_w', mix(.6, (0, .8, whoosh(.22, 600, 3600, .7, 1)), (.13, .9, hp(N(.12), 2200) * E(.12, a=.001, c=6) * 1.6), (.08, .5, crackle(.45, 90))), .75)
save('cinderline_q', mix(1.0, (0, .9, boom(.7, 100)), (0, .7, whoosh(.5, 1700, 400)), (.05, .6, crackle(.8, 110))), .9)
save('cinderline_r', mix(1.3, (0, 1, shot(.6, 130)), (0, .9, whoosh(.9, 3000, 300, .8, .8)), (.02, .5, osc(sw(1300, 240, .7), .7, 'saw') * E(.7, c=2) * .5)), .92)
save('falcon_w', mix(.7, (0, 1.1, shot(.45, 190)), (.02, .35, whoosh(.5, 5200, 1500, .5, 1))), .85, .3)
save('falcon_q', mix(.9, (0, 1, boom(.6, 120)), (0, .6, hp(N(.4), 3200) * E(.4, c=5)), (.02, .35, osc(3100, .7) * E(.7, c=2.4))), .88)
save('falcon_r', mix(1.7, (0, 1.4, shot(1.1, 120)), (0, .8, boom(1.0, 78)), (.05, .55, osc(sw(2900, 1700, .6, .8) * (1 + .03 * np.sin(2 * np.pi * 17 * T(.6))), .6, 'tri') * bell(.6, .8)), (.03, .4, whoosh(1.2, 4600, 500, .6, .8))), .98, .4)
save('downpour_w', mix(.6, (0, .8, whoosh(.2, 700, 2600)), *[(.14 + .05 * i, .7, shot(.13, 260)) for i in range(4)]), .7)
save('downpour_q', mix(.65, *[(.045 * i, rng.uniform(.7, 1), shot(.15, 230 + 18 * (i % 3))) for i in range(9)]), .8)
save('downpour_r', mix(3.1, *[(.085 * i + rng.uniform(0, .02), rng.uniform(.45, .9), shot(.14, 240 + 30 * (i % 4))) for i in range(34)], (0, .5, sweepband(3.0, 2600, 2300, .9) * bell(3.0, .4))), .62)
save('drift_w', mix(.7, (0, 1, osc(sw(1900, 260, .5, .5), .5, 'saw', 2.0, 1.5) * E(.5, c=1.8)), (0, .6, zap(.4)), (0, .5, boom(.3, 150))), .8)
save('drift_q', mix(.8, (0, .7, osc(sw(300, 2400, .16, 1.6), .16, 'tri') * bell(.16, .7)), (.13, .9, zap(.5, 3600, 300)), (.13, .8, boom(.5, 105))), .85)
save('drift_r1', mix(3.0, (0, 1, lp(osc(sw(48, 118, 2.95, 1.7), 2.95, 'saw') + osc(sw(48.6, 119.5, 2.95, 1.7), 2.95, 'saw'), 620) * np.minimum(1, T(2.95) / .25) * (.65 + .35 * np.sin(2 * np.pi * np.cumsum(sw(3, 14, 2.95)) / SR))), (0, .4, sweepband(2.95, 300, 2400, .6, 1.6) * np.linspace(.1, 1, int(SR * 2.95)) ** 2)), .7, .1)
save('drift_r', mix(1.8, (0, 1.3, boom(1.5, 58)), (0, .8, osc(sw(1600, 60, .9, .4), .9, 'saw', 2, .5) * E(.9, c=2)), (.03, .6, zap(.8, 4200, 260))), .98)
save('blade_w', mix(.5, (0, 1, whoosh(.16, 1200, 6500, .6, 1)), (.09, .6, osc(sw(5200, 3300, .32), .32) * E(.32, a=.002, c=3) * .6), (.09, .5, hp(N(.1), 4000) * E(.1, c=5))), .7)
save('blade_q', mix(.9, (0, .8, osc(sw(180, 330, .7), .7, 'saw', 1, .5) * bell(.7, .9) * .5), (.05, .5, clang(1250, .7)), (0, .5, whoosh(.6, 400, 1600))), .65)
save('blade_r', mix(1.0, (0, .8, whoosh(.3, 900, 5200)), *[(.05 + .03 * i, .5, clang(900 + 170 * i, .5)) for i in range(7)]), .75)
save('blade_r2', mix(.32, (0, 1, whoosh(.12, 1800, 7200, .6, 1)), (.05, .7, osc(sw(4600, 2900, .2), .2) * E(.2, a=.001, c=4) * .6)), .6, .12)
save('blade_e', mix(.8, (0, 1, boom(.4, 130)), (0, .9, whoosh(.14, 6500, 1500, .6, 1)), (.03, .7, clang(560, .6)), (.07, .7, whoosh(.14, 6500, 1500, .6, 1))), .85)
# ---- 辅助
save('lumen_w', mix(1.2, (0, 1, chime([784, 988, 1175, 1568], .8, .055)), (0, .3, pad([392, 494], .9))), .6)
save('lumen_q', mix(1.2, (0, .9, boom(.5, 120)), (0, .9, chime([1175, 1480, 1760], .9, .02)), (0, .5, whoosh(.4, 5200, 1200))), .8)
save('lumen_r', mix(2.4, (0, 1, pad([262, 330, 392, 523, 659], 2.0, .15, 1.2)), (.1, .8, chime([1047, 1319, 1568, 2093], 1.2, .11))), .8, .45)
save('seer_w', mix(.8, (0, .8, chime([1568, 1976, 2489], .45, .04, 'tri')), (0, .5, whoosh(.35, 800, 3000))), .6)
save('seer_q', mix(1.0, (0, 1, chime([880, 1109, 1319, 1760], .6, .045, 'tri')), (0, .4, pad([440, 554], .7))), .6)
save('seer_r', mix(2.2, (0, .9, pad([220, 277, 330, 415], 2.0, .2, 1.1)), (0, .6, osc(sw(500, 2600, .9), .9, 'sin', 4, .25) * bell(.9, .8) * .6), (.2, .6, chime([1661, 2217, 1976, 2637, 2217], .8, .14))), .75, .45)
save('tide_w', mix(1.1, (0, .9, splash(.6, 2200) * .9), (.05, .8, chime([659, 880, 1109], .7, .06))), .6)
save('tide_q', mix(1.6, (0, 1, sweepband(1.5, 380, 1100, .8) * E(1.5, a=.2, c=1) * (.7 + .3 * np.sin(2 * np.pi * 3.2 * T(1.5)))), (0, .3, splash(.8, 1500))), .6)
save('tide_r', mix(2.0, (0, 1.2, sweepband(1.7, 300, 2600, .95, .6) * E(1.7, a=.22, c=1.5)), (.1, .8, boom(1.0, 60)), (.25, .5, chime([659, 880, 1109, 1319], .9, .08)), (.2, .6, splash(1.2, 3000))), .92, .35)
save('echo_w', mix(1.0, (0, 1, chime([659, 988], .7, .0, 'tri')), (.09, .8, chime([740, 1109], .6, .0, 'tri')), (.18, .5, chime([880, 1319], .6, .0, 'tri'))), .55, .4)
save('echo_q', mix(.7, (0, 1, osc(sw(740, 620, .5), .5, 'sq', 0) * E(.5, a=.01, c=1.8) * (.55 + .45 * np.sin(2 * np.pi * 28 * T(.5)))), (0, .4, whoosh(.35, 900, 2600))), .55)
save('echo_r', mix(2.4, (0, 1, pad([196, 247, 294, 370, 494], 2.1, .05, 1.4)), (0, .7, boom(.6, 75)), (.12, .6, chime([988, 1175, 1480, 988], 1.0, .16, 'tri'))), .8, .45)
save('harborlight_w', mix(1.4, (0, 1, chime([698, 1047], 1.2, .10)), (0, .35, pad([349, 440, 523], .9))), .6, .35)
save('harborlight_q', mix(.8, (0, .9, whoosh(.35, 500, 2300)), (.05, .7, chime([1047, 1397], .5, .05, 'tri'))), .6)
save('harborlight_r', mix(2.3, (0, 1, pad([175, 220, 262, 349, 440], 2.0, .15, 1.2)), (0, .7, sweepband(1.6, 400, 1700, .9, .7) * E(1.6, a=.25, c=1.5)), (.1, .6, chime([698, 880, 1047, 1397], 1.2, .15))), .8, .45)
save('banner_w', mix(.9, (0, .7, whoosh(.16, 1600, 500)), (.12, 1, boom(.4, 120)), (.16, .6, sweepband(.55, 500, 1000, .9) * bell(.55, 1) * (.6 + .4 * np.sin(2 * np.pi * 13 * T(.55)))), (.12, .3, clang(700, .4))), .75)
save('banner_q', mix(.8, (0, 1, horn([294, 441], .5)), (0, .4, boom(.3, 120))), .7, .3)
save('banner_r', mix(1.9, (0, .9, horn([294, 370], .22)), (.24, .9, horn([294, 370], .14)), (.40, 1, horn([392, 494, 587], 1.0)), (.40, .8, boom(.8, 80))), .85, .4)
# ---- 命中和护盾
save('hit_fire', mix(.4, (0, 1, boom(.3, 140)), (0, .6, crackle(.35, 90, 1600))), .6)
save('hit_ice', ice(.35, 9), .5)
save('hit_stone', mix(.35, (0, 1, rocks(.3, 6)), (0, .5, boom(.2, 130))), .6)
save('hit_bullet', mix(.3, (0, 1, hp(N(.1), 1500) * E(.1, a=.0008, c=6)), (0, .7, osc(sw(320, 90, .16), .16) * E(.16, c=3)), (.01, .3, clang(1900, .2))), .55)
save('hit_star', chime([2093, 2637], .3, .02, 'tri'), .45)
save('hit_sound', mix(.4, (0, 1, osc(sw(600, 300, .3), .3, 'sq') * E(.3, c=3)), (0, .5, boom(.2, 140))), .5)
save('hit_horn', mix(.4, (0, 1, boom(.3, 130)), (0, .4, horn([587], .18))), .6)
save('shield_up', mix(.5, (0, 1, chime([740, 1109], .4, .03, 'tri')), (0, .4, whoosh(.25, 1200, 3200))), .4)
save('shield_break', mix(.5, (0, 1, ice(.4, 14, 1500)), (0, .7, clang(980, .3)), (0, .5, hp(N(.2), 3000) * E(.2, c=5))), .6)
save('swing', whoosh(.17, 900, 2800, .7, 1.2), .5, .08)
print(' '.join(made)); print(len(made), 'sounds')
