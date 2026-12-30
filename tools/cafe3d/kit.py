"""星火网咖的 3D 场景：建模小工具。每个「块」(Chunk) 是一个网格，按材质分面，颜色写在顶点上，光照另外烘焙。
   坐标：x 向右，y 向里（后墙），z 向上，单位米；导出后在 Godot 里是 (x, z, -y)。"""
import bpy, bmesh, math, os, random
import numpy as np
from mathutils import Matrix, Vector, Euler
HERE = os.path.dirname(os.path.abspath(__file__))
FONT = os.path.join(HERE, "../../art/fonts/RHRounded-Heavy-subset.ttf")
rnd = random.Random(7)

def lin(h):
    c = np.array([int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)])
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
def C(c):                       # "rrggbb" or a linear triple
    return lin(c) if isinstance(c, str) else np.array(c, float)
def mixc(a, b, k): return C(a) * (1 - k) + C(b) * k
def shade(c, k): return np.clip(C(c) * k, 0, 1)
def vary(c, k=0.08): return np.clip(C(c) * (1 + rnd.uniform(-k, k)), 0, 1)

LIT = ("m", "wood", "cloth", "metal", "pic", "leaf")        # everything else shines by itself or lets light through
class Chunk:
    def __init__(self, name): self.name = name; self.p = {}
    def put(self, mat, v, f, col, uv, a, smooth=True):          # v (n,3); f list of index tuples; col (faces,3); uv list per loop
        q = self.p.setdefault(mat, {"v": [], "f": [], "c": [], "uv": [], "a": [], "s": [], "n": 0})
        n = q["n"]; q["v"].append(np.asarray(v, float)); q["n"] += len(v)
        q["f"] += [tuple(i + n for i in t) for t in f]; q["c"] += list(col); q["uv"] += uv; q["a"] += [a] * len(f); q["s"] += [smooth] * len(f)
CH = {}; cur = None
stack = [Matrix.Identity(4)]
def chunk(name):
    global cur
    cur = CH.setdefault(name, Chunk(name)); return cur

class at:                       # with at((x, y, z), turn): everything inside is placed there; turn = degrees round z, or (x, y, z)
    def __init__(self, p=(0, 0, 0), rot=0, s=1.0):
        r = rot if isinstance(rot, (tuple, list)) else (0, 0, rot)
        self.m = Matrix.Translation(p) @ Euler([math.radians(a) for a in r]).to_matrix().to_4x4() @ (Matrix.Diagonal((*s, 1)) if isinstance(s, tuple) else Matrix.Scale(s, 4))
    def __enter__(self): stack.append(stack[-1] @ self.m)
    def __exit__(self, *a): stack.pop()

def _emit(v, f, col, mat, a=0.0, p=(0, 0, 0), rot=(0, 0, 0), edge=None, hi=0.0, uv=None, smooth=True, long=None):
    v = np.asarray(v, float); r = rot if isinstance(rot, (tuple, list)) else (0, 0, rot)
    M = stack[-1] @ Matrix.Translation(p) @ Euler([math.radians(x) for x in r]).to_matrix().to_4x4()
    m = np.array(M); w = v @ m[:3, :3].T + m[:3, 3]
    if np.linalg.det(m[:3, :3]) < 0: f = [tuple(reversed(t)) for t in f]; uv = None if uv is None else [x for x in uv]
    if isinstance(col, list): c = C(col[0]); cols = np.array([C(q) for q in col])
    else: c = C(col); cols = np.tile(c, (len(f), 1))
    if edge is not None and hi > 0: cols[edge] = np.clip(c + (np.minimum(c * 1.6 + 0.05, 1) - c) * hi, 0, 1)
    if uv is None:                                             # box projection in metres, u along the longest side
        ext = v.max(0) - v.min(0); L = int(np.argmax(ext)) if long is None else long; off = (rnd.random() * 7, rnd.random() * 7); uv = []
        for t in f:
            q = v[list(t)]; nn = np.zeros(3)
            for i in range(len(q)): nn += np.cross(q[i] - q[0], q[(i + 1) % len(q)] - q[0])
            ax = int(np.argmax(np.abs(nn))); o = [i for i in range(3) if i != ax]
            if L in o: o = [L] + [i for i in o if i != L]
            uv += [(x[o[0]] + off[0], x[o[1]] + off[1]) for x in q]
    cur.put(mat, w, f, cols, uv, a, smooth)

_bx = {}
def _bevel_box(s, b, seg):
    k = (round(s[0], 4), round(s[1], 4), round(s[2], 4), round(b, 4), seg)
    if k not in _bx:
        bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
        for v in bm.verts: v.co = Vector((v.co.x * s[0], v.co.y * s[1], v.co.z * s[2]))
        big = set()
        if b > 0:
            r = bmesh.ops.bevel(bm, geom=list(bm.edges), offset=min(b, 0.49 * min(s)), segments=seg, profile=0.6, affect="EDGES", clamp_overlap=True); big = set(r["faces"])
        bm.verts.index_update(); bm.faces.index_update(); bm.faces.ensure_lookup_table()
        big = sorted(range(len(bm.faces)), key=lambda i: -bm.faces[i].calc_area())[:6]
        _bx[k] = (np.array([v.co[:] for v in bm.verts]), [tuple(v.index for v in f.verts) for f in bm.faces], np.array([i for i in range(len(bm.faces)) if i not in big], int)); bm.free()
    return _bx[k]
def box(s, p=(0, 0, 0), col="ffffff", mat="m", rot=0, b=0.015, seg=2, hi=0.30, a=0.0, base=False, long=None):
    """a box with soft, slightly lighter edges; base=True: p is the middle of its underside"""
    v, f, e = _bevel_box(s, b, seg)
    if base: p = (p[0], p[1], p[2] + s[2] / 2)
    _emit(v, f, col, mat, a, p, rot, e, hi, long=long)

def lathe(prof, p=(0, 0, 0), col="ffffff", mat="m", seg=16, rot=0, a=0.0, smooth=True, cols=None, a0=0.0, a1=360.0):
    """prof = [(radius, z), ...] from bottom to top on the outside; cols = a colour per ring segment"""
    full = abs(a1 - a0 - 360) < 1e-6; n = seg if full else seg + 1
    ang = np.radians(np.linspace(a0, a1, seg + 1))[:n]; v = [(r * math.cos(t), r * math.sin(t), z) for r, z in prof for t in ang]
    F = []; U = []; K = []                                            # one skin over all rings: the light runs smoothly over them
    for k in range(len(prof) - 1):
        for i in range(seg):
            j = (i + 1) % n; A, B, D, E = k * n + i, k * n + j, (k + 1) * n + j, (k + 1) * n + i
            t = [A, B, D, E]
            if prof[k][0] < 1e-6: t = [A, D, E]
            elif prof[k + 1][0] < 1e-6: t = [A, B, D]
            F.append(tuple(t)); U += [(0.2 * (q % n), prof[q // n][1]) for q in t]; K.append(k)
    _emit(v, F, col if cols is None else [cols[k] for k in K], mat, a, p, rot, uv=U, smooth=smooth)
def cyl(r, h, p=(0, 0, 0), col="ffffff", mat="m", seg=16, rot=0, b=0.012, a=0.0, r2=None):
    r2 = r if r2 is None else r2; b = min(b, r * 0.45, h * 0.45)
    prof = [(0, 0), (r - b, 0), (r - 0.3 * b, 0.3 * b), (r, b), (r2, h - b), (r2 - 0.3 * b, h - 0.3 * b), (r2 - b, h), (0, h)]
    hi = np.clip(C(col) * 1.35 + 0.03, 0, 1); lathe(prof, p, col, mat, seg, rot, a, cols=[col, col, col, col, hi, hi, col])
def ball(r, p=(0, 0, 0), col="ffffff", mat="m", seg=14, rings=9, rot=0, a=0.0):
    r = (r, r, r) if not isinstance(r, (tuple, list)) else r
    v = [(0, 0, -r[2])]; 
    for i in range(1, rings):
        t = math.pi * i / rings
        for j in range(seg): q = 2 * math.pi * j / seg; v.append((r[0] * math.sin(t) * math.cos(q), r[1] * math.sin(t) * math.sin(q), -r[2] * math.cos(t)))
    v.append((0, 0, r[2])); f = []; N = len(v) - 1
    for j in range(seg):
        k = (j + 1) % seg; f.append((0, 1 + k, 1 + j)); f.append((N, 1 + (rings - 2) * seg + j, 1 + (rings - 2) * seg + k))
        for i in range(rings - 2): a_ = 1 + i * seg; f.append((a_ + j, a_ + k, a_ + seg + k, a_ + seg + j))
    _emit(v, f, col, mat, a, p, rot)
def tube(pts, r, col="ffffff", mat="m", seg=8, sub=5, a=0.0, close=False, caps=True):
    P = [Vector(q) for q in pts]; n = len(P); path = []
    R = r if isinstance(r, (list, tuple)) else [r] * n; rad = []
    for i in range(n if close else n - 1):
        g = (lambda j: P[j % n]) if close else (lambda j: P[max(0, min(n - 1, j))])
        for s in range(sub):
            t = s / sub; A, B, D, E = g(i - 1), g(i), g(i + 1), g(i + 2)
            path.append(0.5 * ((2 * B) + (D - A) * t + (2 * A - 5 * B + 4 * D - E) * t * t + (3 * B - A - 3 * D + E) * t ** 3)); rad.append(R[i] + (R[(i + 1) % n] - R[i]) * t)
    if not close: path.append(P[-1]); rad.append(R[-1])
    m = len(path); v = []; up = Vector((0, 0, 1)); nrm = None
    for i, q in enumerate(path):
        d = (path[(i + 1) % m] - path[i - 1]) if (close or 0 < i < m - 1) else (path[1] - path[0] if i == 0 else path[-1] - path[-2])
        d.normalize() if d.length > 0 else None
        if nrm is None: nrm = d.cross(up) if abs(d.dot(up)) < 0.95 else d.cross(Vector((1, 0, 0)))
        nrm = (nrm - d * nrm.dot(d)); nrm.normalize(); bi = d.cross(nrm)
        for j in range(seg): t = 2 * math.pi * j / seg; v.append(q + (nrm * math.cos(t) + bi * math.sin(t)) * rad[i])
    f = [(i * seg + j, i * seg + (j + 1) % seg, ((i + 1) % m) * seg + (j + 1) % seg, ((i + 1) % m) * seg + j) for i in range(m if close else m - 1) for j in range(seg)]
    if caps and not close: f += [tuple(reversed(range(seg))), tuple((m - 1) * seg + j for j in range(seg))]
    _emit([tuple(q) for q in v], f, col, mat, a)
def plate(poly, h, p=(0, 0, 0), col="ffffff", mat="m", rot=0, b=0.008, a=0.0, hi=0.3):
    """a polygon (x, y) pulled up by h"""
    bm = bmesh.new(); vs = [bm.verts.new((x, y, 0)) for x, y in poly]; fc = bm.faces.new(vs); fc.normal_update()
    if fc.normal.z < 0: fc.normal_flip()
    r = bmesh.ops.extrude_face_region(bm, geom=[fc]); top = [g for g in r["geom"] if isinstance(g, bmesh.types.BMVert)]
    bmesh.ops.translate(bm, verts=top, vec=(0, 0, h)); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); edge = []
    if b > 0:
        e = [e for e in bm.edges if all(v in top for v in e.verts)]; fr = bmesh.ops.bevel(bm, geom=e, offset=b, segments=2, profile=0.6, affect="EDGES", clamp_overlap=True); keep = set(fr["faces"])
    bm.faces.index_update(); bm.verts.index_update()
    if b > 0: edge = [q.index for q in bm.faces if q in keep]
    bmesh.ops.triangulate(bm, faces=[q for q in bm.faces if len(q.verts) > 4]); bm.faces.index_update(); bm.verts.index_update()
    ar = [q.index for q in bm.faces if 0.05 < abs(q.normal.z) < 0.95]
    _emit([v.co[:] for v in bm.verts], [tuple(v.index for v in q.verts) for q in bm.faces], col, mat, a, p, rot, np.array(ar, int) if ar else None, hi); bm.free()
def star(n, r1, r2, turn=90): return [((r1 if i % 2 == 0 else r2) * math.cos(math.radians(turn + 180 * i / n)), (r1 if i % 2 == 0 else r2) * math.sin(math.radians(turn + 180 * i / n))) for i in range(2 * n)]
def flat(w, h, p=(0, 0, 0), col="ffffff", mat="m", rot=0, a=0.0, uv=None, nx=1, ny=1, bend=None):
    """a sheet in its own x-z plane that looks towards -y (stand in front of it); uv = (u0, v0, u1, v1) with v down"""
    v, f, q = [], [], []
    for j in range(ny + 1):
        for i in range(nx + 1):
            x, z = (i / nx - 0.5) * w, (j / ny - 0.5) * h; v.append((x, bend(i / nx, j / ny) if bend else 0.0, z))
    U = uv or (0, 0, w, h)
    for j in range(ny):
        for i in range(nx):
            A = j * (nx + 1) + i; t = (A, A + 1, A + nx + 2, A + nx + 1); f.append(t)
            for k in t: ii, jj = k % (nx + 1), k // (nx + 1); q.append((U[0] + (U[2] - U[0]) * ii / nx, U[3] + (U[1] - U[3]) * jj / ny))
    _emit(v, f, col, mat, a, p, rot, uv=q)
def ground(w, d, p=(0, 0, 0), col="ffffff", mat="m", a=0.0, uv=None, rot=0):          # lies on the floor, looks up
    U = uv or (0, 0, w, d); _emit([(-w / 2, -d / 2, 0), (w / 2, -d / 2, 0), (w / 2, d / 2, 0), (-w / 2, d / 2, 0)], [(0, 1, 2, 3)], col, mat, a, p, rot, uv=[(U[0], U[3]), (U[2], U[3]), (U[2], U[1]), (U[0], U[1])])
def cushion(s, p=(0, 0, 0), col="ffffff", mat="cloth", rot=0, puff=0.35, b=None, base=False, a=0.0):
    """a soft box: rounded, its big sides swell"""
    n = 7; b = b or min(s) * 0.45; v, f = [], []
    if base: p = (p[0], p[1], p[2] + s[2] / 2)
    g = [-1 + 2 * i / (n - 1) for i in range(n)]
    for ax in range(3):
        for sg in (-1, 1):
            o = len(v)
            for j in g:
                for i in g:
                    q = [0, 0, 0]; q[ax] = sg; q[(ax + 1) % 3] = i; q[(ax + 2) % 3] = j; q = np.array(q, float) * np.array(s) / 2
                    c = np.clip(q, -np.array(s) / 2 + b, np.array(s) / 2 - b); d = q - c; l = np.linalg.norm(d); w = c + d / l * b if l > 1e-9 else q
                    k = (1 - i * i) * (1 - j * j); w[ax] += sg * puff * k * min(s) * 0.35; v.append(w)
            for j in range(n - 1):
                for i in range(n - 1): A = o + j * n + i; t = (A, A + 1, A + n + 1, A + n); f.append(t if sg > 0 else tuple(reversed(t)))
    v = np.array(v); key = {}; m = []
    for q in v:
        k = tuple(np.round(q, 5)); m.append(key.setdefault(k, len(key)))
    f = [t for t in (tuple(dict.fromkeys(m[i] for i in q)) for q in f) if len(t) > 2]
    _emit(np.array(list(key.keys())), f, col, mat, a, p, rot)
_tx = {}
def words(t, size, p=(0, 0, 0), col="ffffff", mat="m", depth=0.02, rot=(90, 0, 0), a=0.0, align="CENTER", font=None):
    k = (t, size, depth, align, font)
    if k not in _tx:
        cu = bpy.data.curves.new("t", "FONT"); cu.body = t; cu.font = bpy.data.fonts.load(font or FONT, check_existing=True); cu.size = size; cu.extrude = depth / 2; cu.bevel_depth = min(0.004, depth * 0.2); cu.bevel_resolution = 1; cu.align_x = align; cu.align_y = "CENTER"; cu.resolution_u = 4
        ob = bpy.data.objects.new("t", cu); bpy.context.collection.objects.link(ob); bpy.context.view_layer.update()
        me = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); _tx[k] = ([v.co[:] for v in me.vertices], [tuple(q.vertices) for q in me.polygons]); bpy.data.objects.remove(ob)
    v, f = _tx[k]; _emit(v, f, col, mat, a, p, rot)

# ============================================================ from chunks to objects
def build(ch, mats):
    """-> [lit object, shining object] (either may be None)"""
    out = []
    for kind in (0, 1):
        use = [m for m in ch.p if (m in LIT) == (kind == 0)]
        if not use: out.append(None); continue
        V, F, col, uv, al, mi, sm = [], [], [], [], [], [], []; n = 0
        for k, m in enumerate(use):
            q = ch.p[m]; v = np.concatenate(q["v"]); V.append(v); F += [tuple(i + n for i in t) for t in q["f"]]; n += len(v)
            for c, a, t in zip(q["c"], q["a"], q["f"]): col += [(*np.sqrt(np.clip(c, 0, 1)), a)] * len(t)
            uv += q["uv"]; mi += [k] * len(q["f"]); sm += q["s"]
        me = bpy.data.meshes.new(ch.name + ("" if kind == 0 else "_fx")); me.from_pydata(np.concatenate(V).tolist(), [], F)
        ob = bpy.data.objects.new(me.name, me); bpy.context.collection.objects.link(ob)
        for m in use: me.materials.append(mats[m])
        me.polygons.foreach_set("material_index", mi); me.polygons.foreach_set("use_smooth", sm)
        l = me.uv_layers.new(name="tex"); l.data.foreach_set("uv", np.array(uv, np.float32).reshape(-1))
        c = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER"); c.data.foreach_set("color", np.array(col, np.float32).reshape(-1)); me.color_attributes.active_color = c
        me.validate(); me.update(); me.set_sharp_from_angle(angle=math.radians(48))
        w = ob.modifiers.new("wn", "WEIGHTED_NORMAL"); w.keep_sharp = True; w.weight = 90
        out.append(ob)
    return out
def unwrap(ob, size):
    me = ob.data; l = me.uv_layers.new(name="lm"); me.uv_layers.active = l
    for o in bpy.context.selected_objects: o.select_set(False)
    ob.select_set(True); bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), margin_method="FRACTION", island_margin=1.6 / size, area_weight=0.0, correct_aspect=False, scale_to_bounds=False)
    bpy.ops.object.mode_set(mode="OBJECT")
