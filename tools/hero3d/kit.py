"""From shapes to a rigged, painted hero. A hero file fills a Hero: parts (shape, bones, colour id) and paint(); see aegis.py.
Runs with Blender as a module:  python tools/hero3d/build.py aegis blade"""
import bpy, math, os, sys
import numpy as np
import cv2
from mathutils import Vector, Matrix, Euler
import sdf

HERE = os.path.dirname(os.path.abspath(__file__))
KK = os.environ.get("KAYKIT", "/home/claude/ext/kk/addons/kaykit_character_pack_adventures/Characters/gltf/Knight.glb")

def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

class Hero:
    def __init__(self, name, tex=1024):
        self.name, self.tex = name, tex
        self.parts = []          # dicts: name, v, t, n, w {bone: weights}, uvk
        self.bones = []          # extra bones: (name, head, tail, parent)
        self.eyes = None

    def add(self, name, f, lo, hi, bone, step=0.012, tris=1200, mirror=False, uvk=1.0):
        """bone: a bone name, or a function points -> {bone: weight}. mirror: also build the other side (x -> -x, .l -> .r)"""
        v, t = sdf.mesh(f, lo, hi, step)
        v, t = reduce(v, t, tris)
        n = sdf.normals(f, v)
        for m in ([False, True] if mirror else [False]):
            vv, nn, tt = v.copy(), n.copy(), t.copy()
            if m:
                vv[:, 0] *= -1; nn[:, 0] *= -1; tt = tt[:, ::-1]
            w = bone(v) if callable(bone) else {bone: np.ones(len(v))}
            if m:
                w = {swap(k): x for k, x in w.items()}
            self.parts.append({"name": name, "v": vv, "t": tt, "n": nn, "w": w, "uvk": uvk, "m": m, "f": f})

def swap(b):
    return b[:-2] + ".r" if b.endswith(".l") else (b[:-2] + ".l" if b.endswith(".r") else b)

def reduce(v, t, tris):
    if len(t) <= tris: return v, t
    me = bpy.data.meshes.new("x"); me.from_pydata(v.tolist(), [], t.tolist())
    ob = bpy.data.objects.new("x", me); bpy.context.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    m = ob.modifiers.new("d", "DECIMATE"); m.ratio = tris / len(t); m.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier="d")
    me = ob.data
    vv = np.zeros(len(me.vertices) * 3); me.vertices.foreach_get("co", vv)
    tt = np.zeros(len(me.polygons) * 3, int); me.polygons.foreach_get("vertices", tt)
    bpy.data.objects.remove(ob); bpy.data.meshes.remove(me)
    return vv.reshape(-1, 3), tt.reshape(-1, 3)

def cull(H):
    """drops the triangles nobody can ever see: deep inside another part (only parts that move with the same bone)"""
    before = after = 0
    box = [(q["v"].min(0), q["v"].max(0)) for q in H.parts]
    main = [max(q["w"], key=lambda b: q["w"][b].sum()) for q in H.parts]
    for i, q in enumerate(H.parts):
        c = q["v"]; ins = np.zeros(len(c), bool); lo, hi = box[i]
        for j, o in enumerate(H.parts):
            if i == j or main[i] != main[j] or (box[j][0] > hi).any() or (box[j][1] < lo).any(): continue
            k = ~ins & (c > box[j][0]).all(1) & (c < box[j][1]).all(1)
            if not k.any(): continue
            p = c[k] * (np.array([-1, 1, 1]) if o["m"] else 1)
            ins[np.nonzero(k)[0][o["f"](p) < -0.012]] = True
        keep = ~ins[q["t"]].all(1)
        before += len(keep); after += keep.sum()
        t = q["t"][keep]; use = np.unique(t); mp = np.full(len(q["v"]), -1); mp[use] = np.arange(len(use))
        q["t"] = mp[t]; q["v"], q["n"] = q["v"][use], q["n"][use]; q["w"] = {b: w[use] for b, w in q["w"].items()}
    H.parts = [q for q in H.parts if len(q["t"])]
    print("  hidden triangles dropped:", before, "->", after)

# ---------------------------------------------------------------- the KayKit skeleton with its 76 animations (CC0)
def rig(extra):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=KK)
    arm = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
    for o in list(bpy.data.objects):
        if o != arm: bpy.data.objects.remove(o)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm.data.edit_bones
    for n, h, t, p in extra:
        b = eb.new(n); b.head = h; b.tail = t; b.parent = eb[p]
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm

def build_object(H, arm):
    vs, ts, ns, part, base = [], [], [], [], 0
    for i, p in enumerate(H.parts):
        vs.append(p["v"]); ns.append(p["n"]); ts.append(p["t"] + base); part.append(np.full(len(p["t"]), i)); base += len(p["v"])
    v, t, n, part = np.concatenate(vs), np.concatenate(ts), np.concatenate(ns), np.concatenate(part)
    me = bpy.data.meshes.new(H.name); me.from_pydata(v.tolist(), [], t.tolist())
    ob = bpy.data.objects.new(H.name, me); bpy.context.collection.objects.link(ob)
    me.polygons.foreach_set("use_smooth", np.ones(len(t), bool))
    me.normals_split_custom_set_from_vertices(n.tolist())
    base = 0
    for p in H.parts:
        for b, w in p["w"].items():
            g = ob.vertex_groups.get(b) or ob.vertex_groups.new(name=b)
            for k in range(0, 21):               # weights in steps of 1/20: one call per step
                ix = np.nonzero(np.round(np.clip(w, 0, 1) * 20) == k)[0]
                if k and len(ix): g.add((ix + base).tolist(), k / 20.0, "REPLACE")
        base += len(p["v"])
    # uv: every part laid out on its own, scaled by uvk, packed together
    bpy.ops.object.select_all(action="DESELECT"); ob.select_set(True); bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(76), island_margin=0.0, area_weight=0.6, correct_aspect=True, scale_to_bounds=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    uv = np.zeros(len(me.loops) * 2); me.uv_layers[0].data.foreach_get("uv", uv); uv = uv.reshape(-1, 3, 2)
    for i, p in enumerate(H.parts):
        uv[part == i] *= p["uvk"]
    me.uv_layers[0].data.foreach_set("uv", uv.reshape(-1))
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(margin=0.004, rotate=True, margin_method="FRACTION")
    bpy.ops.object.mode_set(mode="OBJECT")
    if arm is None: return ob, part
    mod = ob.modifiers.new("Armature", "ARMATURE"); mod.object = arm; ob.parent = arm
    return ob, part

def raster(ob, part, size):
    """per texel: position, normal, part index (-1 = empty)"""
    me = ob.data
    uv = np.zeros(len(me.loops) * 2); me.uv_layers[0].data.foreach_get("uv", uv); uv = uv.reshape(-1, 3, 2)
    lv = np.zeros(len(me.loops), int); me.loops.foreach_get("vertex_index", lv); lv = lv.reshape(-1, 3)
    co = np.zeros(len(me.vertices) * 3); me.vertices.foreach_get("co", co); co = co.reshape(-1, 3)
    nm = np.zeros(len(me.loops) * 3); me.corner_normals.foreach_get("vector", nm); nm = nm.reshape(-1, 3, 3)
    P = np.zeros((size, size, 3)); N = np.zeros((size, size, 3)); M = np.full((size, size), -1)
    px = uv * size - 0.5
    lo = np.floor(px.min(1)).astype(int) - 1; hi = np.ceil(px.max(1)).astype(int) + 1
    for i in range(len(px)):
        a, b, c = px[i]
        x0, y0 = np.maximum(lo[i], 0); x1, y1 = np.minimum(hi[i], size - 1)
        if x1 < x0 or y1 < y0: continue
        X, Y = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
        det = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        if abs(det) < 1e-9: continue
        w1 = ((X - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (Y - a[1])) / det
        w2 = ((b[0] - a[0]) * (Y - a[1]) - (X - a[0]) * (b[1] - a[1])) / det
        w0 = 1 - w1 - w2
        e = -0.6 / max(1.0, math.sqrt(abs(det)))
        k = (w0 >= e) & (w1 >= e) & (w2 >= e)
        if not k.any(): continue
        W = np.stack([w0[k], w1[k], w2[k]], -1)
        P[Y[k], X[k]] = W @ co[lv[i]]; N[Y[k], X[k]] = W @ nm[i]; M[Y[k], X[k]] = part[i]
    N /= np.maximum(sdf.ln(N), 1e-9)[..., None]
    return P, N, M

def bake_ao(ob, size, dist, samples=24):
    sc = bpy.context.scene; sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = samples
    img = bpy.data.images.new("ao", size, size, float_buffer=True)
    m = bpy.data.materials.new("ao"); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear()
    ao = nt.nodes.new("ShaderNodeAmbientOcclusion"); ao.inputs["Distance"].default_value = dist; ao.samples = 8
    em = nt.nodes.new("ShaderNodeEmission"); out = nt.nodes.new("ShaderNodeOutputMaterial"); ti = nt.nodes.new("ShaderNodeTexImage"); ti.image = img
    nt.links.new(ao.outputs["AO"], em.inputs["Color"]); nt.links.new(em.outputs[0], out.inputs[0]); nt.nodes.active = ti
    ob.data.materials.clear(); ob.data.materials.append(m)
    bpy.ops.object.select_all(action="DESELECT"); ob.select_set(True); bpy.context.view_layer.objects.active = ob
    bpy.ops.object.bake(type="EMIT", margin=6)
    a = np.zeros(size * size * 4, np.float32); img.pixels.foreach_get(a)
    return a.reshape(size, size, 4)[..., 0]

def noise3(p, f, seed=0):
    """smooth value noise 0..1"""
    q = p * f + seed * 17.31; i = np.floor(q).astype(int); u = q - i; u = u * u * (3 - 2 * u)
    def h(a, b, c): x = np.sin(a * 127.1 + b * 311.7 + c * 74.7 + seed) * 43758.5453; return x - np.floor(x)
    r = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (u[..., 0] if dx else 1 - u[..., 0]) * (u[..., 1] if dy else 1 - u[..., 1]) * (u[..., 2] if dz else 1 - u[..., 2])
                r = r + w * h(i[..., 0] + dx, i[..., 1] + dy, i[..., 2] + dz)
    return r

def hexc(s): return np.array([int(s[i:i + 2], 16) / 255.0 for i in (0, 2, 4)])

def finish(col, mask, M, name, out):
    """fills the gaps between the islands, writes the colour picture and the mask (r gloss, g glow, b metal)"""
    hole = (M < 0).astype(np.uint8)
    def pad(im):
        im = im.astype(np.float32); have = (1 - hole).astype(np.float32)
        for _ in range(10):
            b = cv2.blur(im * have[..., None], (3, 3)); w = cv2.blur(have, (3, 3))
            new = (have < 0.5) & (w > 0); im[new] = b[new] / w[new][:, None]; have[new] = 1
        return im
    os.makedirs(out, exist_ok=True)
    for im, suf in ((col, "col"), (mask, "mask")):
        im = pad(np.clip(im, 0, 1))
        cv2.imwrite(f"{out}/{name}_{suf}.png", (im[::-1, :, ::-1] * 255 + 0.5).astype(np.uint8))
