"""地板接缝：每个设施自带一块地板，等级不同，落在上面的光也不同，和大厅地板的交界会露出一条线。
烘焙完跑一次：把每块地板靠边 45 厘米的光照，慢慢过渡到大厅地板在那里的光。只改 art/cafe/<区域><等级>_n.png / _d.png。
   /tmp/bv/bin/python tools/cafe3d/seams.py"""
import json, os, struct, sys
import numpy as np, cv2, imageio.v3 as iio
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../art/cafe"); CELL = 0.03; X0, Z0 = -7.6, -5.1; GW, GH = 507, 340; WIDE = 0.45

def glb(name):
    b = open(f"{OUT}/{name}.glb", "rb").read(); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); bin_ = b[20 + n + 8:]
    T = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}; K = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}
    def acc(i):
        a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; o = v.get("byteOffset", 0) + a.get("byteOffset", 0); k = K[a["type"]]; assert "byteStride" not in v or v["byteStride"] == k * np.dtype(T[a["componentType"]]).itemsize
        return np.frombuffer(bin_, T[a["componentType"]], a["count"] * k, o).reshape(-1, k)
    for m in j["meshes"]:
        for p in m["primitives"]:
            if j["materials"][p["material"]]["name"].startswith("x_wood"): yield acc(p["attributes"]["POSITION"]), acc(p["attributes"]["TEXCOORD_1"]), acc(p["indices"]).reshape(-1, 3).astype(int)

def floor_tris(name):
    P, U = [], []
    for pos, uv, ix in glb(name):
        t = pos[ix]; n = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]); up = n[:, 1] / np.maximum(np.linalg.norm(n, axis=1), 1e-9); ok = (np.abs(t[:, :, 1]).max(1) < 0.003) & (up > 0.9); P.append(t[ok][:, :, [0, 2]]); U.append(uv[ix][ok])
    return np.concatenate(P), np.concatenate(U)

def where(name, n):
    """world x, z of every texel that lies on the floor boards"""
    P, U = floor_tris(name); pos = np.zeros((n, n, 2), np.float32); m = np.zeros((n, n), bool)
    for p, u in zip(P, U):
        q = u * n - 0.5; A = np.c_[q, np.ones(3)]
        if abs(np.linalg.det(A)) < 1e-4: continue
        c = np.linalg.solve(A, p); a = np.floor(q.min(0)).astype(int) - 2; b = np.ceil(q.max(0)).astype(int) + 3; a = np.clip(a, 0, n); b = np.clip(b, 0, n)
        if (b <= a).any(): continue
        k = np.zeros((b[1] - a[1], b[0] - a[0]), np.uint8); cv2.fillConvexPoly(k, ((q - a) * 16).round().astype(np.int32), 1, shift=4); k = cv2.dilate(k, np.ones((5, 5), np.uint8)) > 0
        yy, xx = np.nonzero(k); w = np.c_[xx + a[0], yy + a[1], np.ones(len(xx))] @ c; free = ~m[yy + a[1], xx + a[0]]; pos[yy[free] + a[1], xx[free] + a[0]] = w[free]; m[yy + a[1], xx + a[0]] = True
    lo = P.reshape(-1, 2).min(0); hi = P.reshape(-1, 2).max(0); return pos, m, lo, hi

def light(f): v = iio.imread(f)[..., :3].astype(np.float32) / 255; return v * v * 4
PATCH = ((-2.7, -1.75, 2.7, 2.5), (3.7, -0.5, 7.0, 4.5), (-7.0, -0.25, -3.85, 4.5), (-7.0, -4.5, -3.85, -1.25))      # room.py PATCH, z towards the player
def save(a, m, f):
    v = np.sqrt(np.clip(a / 4, 0, 1)) * 255; v[m] += (np.random.default_rng(1).random(v[m].shape) - 0.5) * 0.9; iio.imwrite(f, np.clip(v + 0.5, 0, 255).astype(np.uint8), compress_level=9)
def pick(g, p):                                             # bilinear
    q = np.clip((p - [X0, Z0]) / CELL, 0, [GW - 1.001, GH - 1.001]); i = q.astype(int); f = (q - i)[..., None]; x, y = i[:, 0], i[:, 1]; fx, fy = f[:, 0], f[:, 1]
    return (g[y, x] * (1 - fx) + g[y, x + 1] * fx) * (1 - fy) + (g[y + 1, x] * (1 - fx) + g[y + 1, x + 1] * fx) * fy
def run():
    base = {}; pos, m, _, _ = where("room", 2048)
    for md in "nd":
        a = light(f"{OUT}/room_{md}.png")[m]; g = ((pos[m] - [X0, Z0]) / CELL).round().astype(int); ok = (g[:, 0] >= 0) & (g[:, 0] < GW) & (g[:, 1] >= 0) & (g[:, 1] < GH); g = g[ok]; a = a[ok]
        s = np.zeros((GH, GW, 3), np.float32); c = np.zeros((GH, GW), np.float32); np.add.at(s, (g[:, 1], g[:, 0]), a); np.add.at(c, (g[:, 1], g[:, 0]), 1); full = c > 0; s[full] /= c[full][:, None]
        kn = np.ones((9, 9), np.uint8); up = cv2.dilate(s, kn); fu = cv2.dilate(full.astype(np.uint8), kn) > 0; up[~fu] = 9e9; dn = cv2.erode(up, kn); s[full] = dn[full]; kb = np.ones((13, 13), np.uint8); lo_ = np.where(full[..., None], s, 9e9).astype(np.float32); lo_ = cv2.erode(lo_, kb); hi_ = cv2.dilate(np.where(lo_ < 1e9, lo_, 0).astype(np.float32), kb); s[full] = np.minimum(s, hi_)[full]; shut = cv2.morphologyEx(full.astype(np.uint8), cv2.MORPH_CLOSE, np.ones((3, 3), np.uint8)); full = full & (cv2.erode(shut, np.ones((11, 11), np.uint8)) > 0)      # the joints of the boards are dark: only the light between them counts
        for _ in range(26):                                 # grows inwards, where the zones lie
            k = full.astype(np.float32); b = cv2.blur(s * k[..., None], (5, 5)); w = cv2.blur(k, (5, 5)); new = ~full & (w > 0.01); s[new] = b[new] / w[new][:, None]; full |= new
        base[md] = cv2.GaussianBlur(s, (0, 0), 2.5)
    near = np.full(len(pos[m]), 9.0); pw = pos[m]                # the hall's own boards beside a patch take the same smooth light: both sides of the border agree
    for x0, z0, x1, z1 in PATCH: near = np.minimum(near, np.hypot(np.maximum(np.maximum(x0 - pw[:, 0], pw[:, 0] - x1), 0), np.maximum(np.maximum(z0 - pw[:, 1], pw[:, 1] - z1), 0)))
    k = np.clip(near / WIDE, 0, 1); k = k * k * (3 - 2 * k)
    for md in "nd":
        f = f"{OUT}/room_{md}.png"; a = light(f); a[m] = pick(base[md], pw) * (1 - k)[:, None] + a[m] * k[:, None]; save(a, m, f)
    for z in ("gym", "lounge", "data", "studio"):
        for lv in range(4):
            n = z + str(lv)
            try: pos, m, lo, hi = where(n, 1024)
            except ValueError: continue
            if not m.any(): continue
            p = pos[m]; d = np.full(len(p), 9.0)
            for e, wall, sign, ax in ((lo[0], -7.0, 1, 0), (hi[0], 7.0, -1, 0), (lo[1], -4.5, 1, 1), (hi[1], 4.5, -1, 1)):
                if abs(e - wall) > 0.25: d = np.minimum(d, (p[:, ax] - e) * sign)
            k = np.clip(d / WIDE, 0, 1); k = k * k * (3 - 2 * k)
            for md in "nd":
                f = f"{OUT}/{n}_{md}.png"; a = light(f); t = pick(base[md], p); was = a[m]; a[m] = t * (1 - k)[:, None] + was * k[:, None]; save(a, m, f)
            e = d < 0.06; print(n, "patch %s..%s" % (lo.round(2), hi.round(2)), "border was off by %.0f %%" % (100 * np.abs(was[e].mean(1) / np.maximum(t[e].mean(1), 1e-3) - 1).mean() if e.any() else 0), flush=True)
if __name__ == "__main__": run()
