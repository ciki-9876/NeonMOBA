"""Sounds of the interface (ui/fine/feel.gd, ui/fine/hud_skin.gd): python3 tools/gen_ui_sfx.py -> sfx/ui_*.wav. Dry, short, a little metal: black and yellow."""
import os, wave, numpy as np
SR = 32000; OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../sfx"); rng = np.random.default_rng(4)
T = lambda s: np.arange(int(SR * s)) / SR
def env(t, a, d, p=1.0): return np.minimum(t / max(a, 1e-4), 1) * np.exp(-np.maximum(t - a, 0) / d) ** p
def tone(t, f0, f1=None, k=8.0): f1 = f1 or f0; f = f1 + (f0 - f1) * np.exp(-t * k); return np.sin(2 * np.pi * np.cumsum(f) / SR)
def noise(n, lo, hi):
    f = np.fft.rfft(rng.normal(size=n)); w = np.fft.rfftfreq(n, 1 / SR); f *= np.exp(-(np.log(np.maximum(w, 1) / np.sqrt(lo * hi)) / np.log(hi / lo) * 2) ** 2); x = np.fft.irfft(f, n); return x / np.abs(x).max()
def metal(t, f, d): return sum(np.sin(2 * np.pi * f * r * t + i) * np.exp(-t / (d / (1 + .6 * i))) / (1 + i) for i, r in enumerate((1, 1.51, 2.27, 2.98, 4.13)))
def at(x, s, n): y = np.zeros(n); i = int(SR * s); m = min(len(x), n - i); y[i:i + m] = x[:m]; return y
def save(name, x, peak=.7):
    x = x / np.abs(x).max() * peak; k = int(SR * .004); x[-k:] *= np.linspace(1, 0, k); x = np.tanh(x * 1.15) / np.tanh(1.15)
    w = wave.open(f"{OUT}/ui_{name}.wav", "wb"); w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype("<i2").tobytes()); w.close()
t = T(.035); save("hover", tone(t, 2600, 2100, 60) * env(t, .001, .008) + .3 * noise(len(t), 3000, 8000) * env(t, .0005, .004), .32)
t = T(.10); save("click", noise(len(t), 1500, 7000) * env(t, .0005, .007) + .9 * tone(t, 760, 420, 40) * env(t, .001, .022) + .25 * metal(t, 1900, .03), .55)
t = T(.36); n = len(t); save("confirm", 1.0 * tone(t, 190, 64, 26) * env(t, .001, .075) + .5 * noise(n, 1200, 6000) * env(t, .0005, .012) + at(.34 * metal(T(.3), 987, .10), .012, n) + at(.38 * metal(T(.26), 1480, .12), .075, n), .72)
t = T(.30); n = len(t); s = np.zeros(n); q = 12
for i in range(q): a, b = i * n // q, (i + 1) * n // q; m = b - a; f = 500 * (12 ** (i / q)); s[max(0, a - 200):b] += noise(b - max(0, a - 200), f, f * 2.2) * np.hanning(b - max(0, a - 200))
save("swipe", s * np.sin(np.pi * t / .30) ** .8 + .25 * tone(t, 300, 1400, 5) * env(t, .05, .08) * .3, .42)
t = T(.30); save("ready", metal(t, 1318, .10) + .5 * at(metal(T(.22), 1976, .09), .045, len(t)), .42)
t = T(.85); n = len(t); save("ult", .7 * noise(n, 400, 3000) * np.clip(t / .22, 0, 1) ** 2 * np.exp(-np.maximum(t - .22, 0) / .05) + at(tone(T(.6), 220, 62, 14) * env(T(.6), .001, .16) * 1.1, .22, n) + sum(at(metal(T(.6), f, .24) * .42, .22 + .02 * i, n) for i, f in enumerate((659, 988, 1318))), .75)
t = T(.50); n = len(t); save("stamp", 1.2 * tone(t, 170, 46, 22) * env(t, .001, .12) + .9 * noise(n, 300, 5000) * env(t, .0005, .030) + .35 * metal(t, 523, .16) + .22 * metal(t, 811, .20), .85)
t = T(.26); save("coin", metal(t, 2093, .06) + at(metal(T(.2), 2794, .09), .055, len(t)), .40)
t = T(.07); save("tick", tone(t, 1500, 1100, 50) * env(t, .0005, .012) + .5 * noise(len(t), 2000, 7000) * env(t, .0005, .004), .5)
t = T(.18); save("hurt", tone(t, 210, 80, 24) * env(t, .001, .05) + .5 * noise(len(t), 500, 2500) * env(t, .0005, .02), .5)
# 禁选、对阵 (ui/fine/draft.gd, versus.gd): a hero is locked in, taken out, looked at; the two teams meet
t = T(.62); n = len(t); save("lock", 1.1 * tone(t, 150, 52, 24) * env(t, .001, .10) + .7 * noise(n, 900, 6500) * env(t, .0005, .010) + at(.8 * noise(int(SR * .03), 2000, 8000) * env(T(.03), .0005, .006), .055, n) + sum(at(metal(T(.5), f, .20) * .36, .06 + .012 * i, n) for i, f in enumerate((494, 740, 988))), .80)
t = T(.50); n = len(t); save("ban", .9 * noise(n, 1500, 7000) * np.clip(t / .035, 0, 1) ** 2 * np.exp(-np.maximum(t - .035, 0) / .030) + at(1.1 * tone(T(.42), 128, 40, 18) * env(T(.42), .001, .10), .05, n) + at(.4 * metal(T(.4), 311, .13) + .3 * metal(T(.4), 329, .13), .05, n), .78)
t = T(.16); save("swap", noise(len(t), 700, 3000) * np.sin(np.pi * t / .16) ** 2 + .35 * tone(t, 240, 620, 9) * env(t, .02, .04), .30)
t = T(1.25); n = len(t); save("slam", .6 * noise(n, 250, 2600) * np.clip(t / .30, 0, 1) ** 3 * np.exp(-np.maximum(t - .30, 0) / .03) + at(1.5 * tone(T(.9), 120, 34, 12) * env(T(.9), .001, .24) + .9 * noise(int(SR * .9), 200, 4000) * env(T(.9), .0005, .06), .30, n) + sum(at(metal(T(.9), f, .34) * .34, .30 + .01 * i, n) for i, f in enumerate((330, 494, 659, 988))), .88)
# the player's own basic attack lands (match.gd own_hit): a dry knock with a bright edge, short enough for four hits a second
def save_raw(name, x, peak): save("__t", x, peak); os.replace(f"{OUT}/ui___t.wav", f"{OUT}/{name}.wav")
t = T(.13); n = len(t); save_raw("ahit_own", 1.0 * tone(t, 230, 92, 34) * env(t, .0008, .030) + .85 * noise(n, 1400, 6500) * env(t, .0004, .009) + .30 * metal(t, 1244, .035), .85)
t = T(.22); n = len(t); save_raw("ahit_crit", 1.2 * tone(t, 200, 60, 26) * env(t, .0008, .050) + .9 * noise(n, 1200, 7000) * env(t, .0004, .013) + .42 * metal(t, 1480, .075) + .25 * metal(t, 2217, .06), .92)
