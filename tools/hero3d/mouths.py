"""剧情里会动的嘴：在每个人的贴图上找到嘴的位置，画出 平 / 说 / 张 / 笑 / 撇 五种小贴片，存进 ui/story/mouths/，位置在 pos.json。
   python3 tools/hero3d/mouths.py"""
import json, math, os, struct, sys
import numpy as np, scipy.ndimage as nd
from PIL import Image, ImageDraw
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../.."); H3 = ROOT + "/art/hero3d/"; OUT = ROOT + "/ui/story/mouths/"; os.makedirs(OUT, exist_ok=True)
WHO = ["p_me0", "p_chen", "p_guwb", "p_prince", "p_bear0", "p_fish0", "p_tang", "p_shen", "p_hero_pc", "p_bear", "p_fish"]
MZ = 1.500                                                                  # how high the mouth sits on the model
def mesh(name):
    b = open(H3 + name + ".glb", "rb").read(); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); o = 20 + n + 8
    def acc(i):
        a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; t = {5126: "<f4", 5123: "<u2", 5125: "<u4"}[a["componentType"]]; k = {"VEC3": 3, "VEC2": 2, "SCALAR": 1}[a["type"]]
        return np.frombuffer(b, t, a["count"] * k, o + v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, k)
    q = max((p for m in j["meshes"] for p in m["primitives"]), key=lambda p: j["accessors"][p["attributes"]["POSITION"]]["count"]); return acc(q["attributes"]["POSITION"]), acc(q["attributes"]["TEXCOORD_0"]), acc(q["indices"]).reshape(-1, 3).astype(int)
def uv_at(P, U, F, x, y):
    T = P[F]; a, b, c = T[:, 0, :2], T[:, 1, :2], T[:, 2, :2]; d = (b[:, 0] - a[:, 0]) * (c[:, 1] - a[:, 1]) - (c[:, 0] - a[:, 0]) * (b[:, 1] - a[:, 1]); d = np.where(abs(d) < 1e-12, 1e9, d)
    u = ((x - a[:, 0]) * (c[:, 1] - a[:, 1]) - (c[:, 0] - a[:, 0]) * (y - a[:, 1])) / d; v = ((b[:, 0] - a[:, 0]) * (y - a[:, 1]) - (x - a[:, 0]) * (b[:, 1] - a[:, 1])) / d; ok = (u >= -1e-6) & (v >= -1e-6) & (u + v <= 1 + 1e-6)
    z = T[:, 0, 2] * (1 - u - v) + T[:, 1, 2] * u + T[:, 2, 2] * v; i = np.argmax(np.where(ok, z, -9)); w = np.array([1 - u[i] - v[i], u[i], v[i]]); return w @ U[F[i]]
pos = {}; sheet = Image.new("RGB", (6 * 160, len(WHO) * 160))
for r, name in enumerate(WHO):
    P, U, F = mesh(name); im = Image.open(H3 + name + "_col.png").convert("RGB"); N = im.width; m = uv_at(P, U, F, 0, MZ) * N; e = 0.05
    X = (uv_at(P, U, F, e, MZ) - uv_at(P, U, F, -e, MZ)) * N / (2 * e); Y = (uv_at(P, U, F, 0, MZ + .02) - uv_at(P, U, F, 0, MZ - .02)) * N / .04                       # pixels per metre: to his left, up
    S = int(72 * N / 1024); x0, y0 = int(m[0] - S / 2), int(m[1] - S / 2); c = np.array([m[0] - x0, m[1] - y0]); p = np.array(im.crop((x0, y0, x0 + S, y0 + S))).astype(float)
    yy, xx = np.mgrid[:S, :S]; I = np.linalg.inv(np.stack([X, Y], 1)); q = np.stack([xx + .5 - c[0], yy + .5 - c[1]], -1) @ I.T; lum = p.sum(2); near = (abs(q[..., 0]) < .105) & (q[..., 1] > -.05) & (q[..., 1] < .072) & (np.hypot(q[..., 0], q[..., 1] - .085) > .034)
    bad = nd.binary_dilation((lum < np.median(lum[near]) - 45) & near, iterations=max(1, int(2 * S / 64)))  & (np.hypot(q[..., 0], q[..., 1] - .085) > .030); w = (~bad).astype(float); f = p.copy()
    for k in range(3): f[..., k] = nd.gaussian_filter(p[..., k] * w, 4 * S / 64) / np.maximum(nd.gaussian_filter(w, 4 * S / 64), 1e-6)
    base = Image.fromarray(np.where(bad[..., None], f, p).clip(0, 255).astype("uint8")); K = 8; sheet.paste(im.crop((x0, y0, x0 + S, y0 + S)).resize((160, 160)), (0, r * 160))
    at = lambda a, b: tuple((c + X * a + Y * b) * K); u = np.linalg.norm(X) * K
    for i, kind in enumerate(("flat", "talk", "open", "smile", "sad")):
        o = base.resize((S * K, S * K), Image.BICUBIC); d = ImageDraw.Draw(o); ink = (124, 46, 46)
        if kind in ("flat", "smile", "sad"):
            bend, lift = {"flat": (.004, 0), "smile": (.020, -.010), "sad": (-.018, .008)}[kind]
            for s in np.linspace(-1, 1, 61): rad = .0068 * (1 - .45 * s * s) * u; x, y = at(s * .046, bend * s * s + lift); d.ellipse([x - rad, y - rad, x + rad, y + rad], fill=ink)
        else:
            a, h = (.034, .016) if kind == "talk" else (.028, .030); ring = np.linspace(0, 2 * math.pi, 40); d.polygon([at(a * math.cos(t), h * math.sin(t)) for t in ring], fill=(96, 30, 36)); d.polygon([at(a * .62 * math.cos(t), h * .42 * math.sin(t) - h * .42) for t in ring], fill=(214, 104, 100))
        o = o.resize((S, S), Image.LANCZOS); o.save(OUT + f"{name}_{kind}.png"); sheet.paste(o.resize((160, 160)), ((i + 1) * 160, r * 160))
    pos[name] = [x0, y0]
json.dump(pos, open(OUT + "pos.json", "w")); sheet.save("/tmp/mouths.png"); print(pos)
