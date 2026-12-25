"""Shapes as signed distance fields: every function takes points (N, 3) and returns distances (N,).
Axes as in Blender: x = the hero's left, -y = forward, z = up. Soft unions give the seams and bevels of a sculpt."""
import numpy as np
from skimage import measure

A = np.asarray
def V(*a): return np.array(a, dtype=np.float32)
def ln(v): return np.sqrt((v * v).sum(-1))

# ---------------------------------------------------------------- shapes
def ell(c, r):
    c, r = A(c, float), A(r, float)
    def f(p):
        q = (p - c) / r
        k = ln(q)
        g = ln(q / r)
        return np.where(k > 1e-6, k * (k - 1.0) / np.maximum(g, 1e-9), -r.min())
    return f

def sph(c, r):
    c = A(c, float)
    return lambda p: ln(p - c) - r

def rbox(c, h, r):
    c, h = A(c, float), A(h, float)
    def f(p):
        q = np.abs(p - c) - (h - r)
        return ln(np.maximum(q, 0)) + np.minimum(q.max(-1), 0) - r
    return f

def cone(a, b, ra, rb):
    """round cone from a to b"""
    a, b = A(a, float), A(b, float)
    def f(p):
        d = b - a
        t = np.clip(((p - a) @ d) / (d @ d), 0, 1)
        return ln(p - a - t[:, None] * d) - (ra + (rb - ra) * t)
    return f

def path(pts, rad, k=0.0, flat=None):
    """a chain of round cones; flat = (axis, factor): squeezed along that axis"""
    pts = [A(q, float) for q in pts]
    if flat is None:
        fs = [cone(pts[i], pts[i + 1], rad[i], rad[i + 1]) for i in range(len(pts) - 1)]
        return U(*fs, k=k) if len(fs) > 1 else fs[0]
    ax, fac = A(flat[0], float), flat[1]
    ax = ax / np.linalg.norm(ax)
    fs = []
    for i in range(len(pts) - 1):
        def g(p, a=pts[i], b=pts[i + 1], ra=rad[i], rb=rad[i + 1]):
            d = b - a
            t = np.clip(((p - a) @ d) / (d @ d), 0, 1)
            v = p - a - t[:, None] * d
            s = v @ ax
            v = v + np.outer(s * (1.0 / fac - 1.0), ax)
            return (ln(v) - (ra + (rb - ra) * t)) * min(1.0, fac * 1.6)
        fs.append(g)
    return U(*fs, k=k) if len(fs) > 1 else fs[0]

def cyl(c, r, h, rd=0.02, axis=2):
    c = A(c, float)
    o = [i for i in range(3) if i != axis]
    def f(p):
        q = p - c
        a = np.sqrt(q[:, o[0]] ** 2 + q[:, o[1]] ** 2) - r + rd
        b = np.abs(q[:, axis]) - h + rd
        return np.minimum(np.maximum(a, b), 0) + np.sqrt(np.maximum(a, 0) ** 2 + np.maximum(b, 0) ** 2) - rd
    return f

def torus(c, R, r, axis=2, sq=(1, 1)):
    c = A(c, float)
    o = [i for i in range(3) if i != axis]
    def f(p):
        q = p - c
        a = np.sqrt((q[:, o[0]] / sq[0]) ** 2 + (q[:, o[1]] / sq[1]) ** 2) - R
        return np.sqrt(a * a + q[:, axis] ** 2) - r
    return f

def lathe(prof, c=(0, 0, 0), sq=(1, 1), rd=0.0):
    """solid of revolution round z: prof = [(radius, z)...] from top to bottom, closed to the axis; sq = squash in x, y"""
    pr = A([(0.0, prof[0][1])] + list(prof) + [(0.0, prof[-1][1])], float)
    c = A(c, float)
    def f(p):
        q = p - c
        x = np.stack([np.sqrt((q[:, 0] / sq[0]) ** 2 + (q[:, 1] / sq[1]) ** 2), q[:, 2]], -1)
        return poly2(x, pr) * min(sq) - rd
    return f

def poly2(x, v):
    """signed distance to a closed 2D polygon"""
    v = A(v, float)
    d = np.full(len(x), 1e9)
    s = np.ones(len(x))
    n = len(v)
    for i in range(n):
        a, b = v[i], v[i - 1]
        e = b - a
        w = x - a
        if e @ e < 1e-12: continue
        t = np.clip((w @ e) / (e @ e), 0, 1)
        k = w - t[:, None] * e
        d = np.minimum(d, (k * k).sum(-1))
        c1 = x[:, 1] >= a[1]; c2 = x[:, 1] < b[1]; c3 = e[0] * w[:, 1] > e[1] * w[:, 0]
        s = np.where((c1 & c2 & c3) | (~c1 & ~c2 & ~c3), -s, s)
    return s * np.sqrt(d)

def smooth_poly(pts, n=2):
    p = A(pts, float)
    for _ in range(n):
        q = np.roll(p, -1, 0)
        p = np.stack([p * 0.75 + q * 0.25, p * 0.25 + q * 0.75], 1).reshape(-1, 2)
    return p

def plate(poly, y, h, rd, bulge=0.0, c=(0, 0, 0)):
    """a plate in the xz plane (its outline seen from the front), half thickness h, rounded by rd; bulge bends the middle forward"""
    c = A(c, float); poly = A(poly, float)
    ext = np.abs(poly).max()
    def f(p):
        q = p - c
        a = poly2(q[:, [0, 2]], poly) + rd
        yy = q[:, 1] - y + bulge * (1 - (q[:, 0] ** 2 + 0.5 * q[:, 2] ** 2) / ext ** 2)
        b = np.abs(yy) - h + rd
        return (np.minimum(np.maximum(a, b), 0) + np.sqrt(np.maximum(a, 0) ** 2 + np.maximum(b, 0) ** 2) - rd) * 0.9
    return f

# ---------------------------------------------------------------- operations
def smin(a, b, k):
    if k <= 0: return np.minimum(a, b)
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * k * 0.25

def U(*fs, k=0.0):
    def f(p):
        d = fs[0](p)
        for g in fs[1:]: d = smin(d, g(p), k)
        return d
    return f

def S(a, *bs, k=0.0):
    def f(p):
        d = a(p)
        for b in bs: d = -smin(-d, b(p), k)
        return d
    return f

def I(*fs, k=0.0):
    def f(p):
        d = fs[0](p)
        for g in fs[1:]: d = -smin(-d, -g(p), k)
        return d
    return f

def shell(a, t): return lambda p: np.abs(a(p)) - t
def off(a, r): return lambda p: a(p) - r
def half(n, d):
    """points with n·p < d"""
    n = A(n, float); n = n / np.linalg.norm(n)
    return lambda p: p @ n - d
def mir(a):
    def f(p):
        q = p.copy(); q[:, 0] = np.abs(q[:, 0]); return a(q)
    return f
def flipx(a):
    def f(p):
        q = p.copy(); q[:, 0] = -q[:, 0]; return a(q)
    return f
def rot(a, axis, deg, c=(0, 0, 0)):
    """the shape turned by deg about an axis through c"""
    t = np.deg2rad(-deg); c = A(c, float); co, si = np.cos(t), np.sin(t)
    i, j = [(1, 2), (2, 0), (0, 1)][axis]
    def f(p):
        q = p - c; r = q.copy()
        r[:, i] = co * q[:, i] - si * q[:, j]
        r[:, j] = si * q[:, i] + co * q[:, j]
        return a(r + c)
    return f
def mv(a, d):
    d = A(d, float); return lambda p: a(p - d)
def warp(a, g): return lambda p: a(g(p))

# ---------------------------------------------------------------- to a mesh
def mesh(f, lo, hi, step=0.012):
    lo, hi = A(lo, float) - step * 2, A(hi, float) + step * 2
    n = np.ceil((hi - lo) / step).astype(int) + 1
    ax = [lo[i] + np.arange(n[i]) * step for i in range(3)]
    g = np.stack(np.meshgrid(*ax, indexing="ij"), -1).reshape(-1, 3)
    d = np.concatenate([f(g[i:i + 400000]) for i in range(0, len(g), 400000)]).reshape(n)
    v, t, _, _ = measure.marching_cubes(d, 0.0, spacing=(step,) * 3)
    return v + lo, t

def normals(f, v, e=0.004):
    n = np.zeros_like(v)
    for i in range(3):
        d = np.zeros(3); d[i] = e
        n[:, i] = f(v + d) - f(v - d)
    return n / np.maximum(ln(n), 1e-9)[:, None]
