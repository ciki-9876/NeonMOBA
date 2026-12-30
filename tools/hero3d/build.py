"""tools/hero3d: builds rigged heroes and the shared animation library for the game.
   /tmp/bv/bin/python tools/hero3d/build.py aegis blade [--anims]      (python with bpy, scikit-image, scipy, opencv)
Writes art/hero3d/<hero>.glb (mesh, skeleton), <hero>_col.png, <hero>_mask.png, <hero>_eyes.png and anims.glb.
The skeleton and the 76 base animations are KayKit Adventurers by Kay Lousberg (CC0); the rest is ours."""
import sys, os, time, importlib
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np, bpy, math
import kit, sdf
OUT = os.path.join(kit.HERE, "../../art/hero3d")
IK = ("kneeIK", "control-", "heelIK", "IK-", "elbowIK", "handIK")

def drop_ik(arm):
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for b in list(arm.data.edit_bones):
        if b.name.startswith(IK): arm.data.edit_bones.remove(b)
    bpy.ops.object.mode_set(mode="OBJECT")

def eye_patch(mod, arm):
    E = mod.EYES; f = E["f"]; n = 9
    vs, uv, ts = [], [], []
    for s in (1, -1):
        u = np.linspace(-1, 1, n); X, Z = np.meshgrid(u, u)
        x = s * E["x"] + X.ravel() * E["w"]; z = E["z"] + Z.ravel() * E["h"]
        a, b = np.full(n * n, -0.8), np.zeros(n * n)              # find the surface from the front
        for _ in range(26):
            m = (a + b) / 2; d = f(np.stack([x, m, z], -1)); a = np.where(d > 0, m, a); b = np.where(d > 0, b, m)
        y = a - E.get("lift", 0.006)
        base = len(vs) * n * n
        vs.append(np.stack([x, y, z], -1)); uv.append(np.stack([(X.ravel() * s + 1) / 2, (Z.ravel() + 1) / 2], -1))
        for i in range(n - 1):
            for j in range(n - 1):
                q = base + i * n + j
                ts += [(q, q + 1, q + n + 1), (q, q + n + 1, q + n)]
    v, uv = np.concatenate(vs), np.concatenate(uv)
    me = bpy.data.meshes.new("eyes"); me.from_pydata(v.tolist(), [], ts); ob = bpy.data.objects.new("eyes", me); bpy.context.collection.objects.link(ob)
    l = me.uv_layers.new(name="UVMap"); lv = np.zeros(len(me.loops), int); me.loops.foreach_get("vertex_index", lv); l.data.foreach_set("uv", uv[lv].reshape(-1))
    g = ob.vertex_groups.new(name="head"); g.add(list(range(len(v))), 1.0, "REPLACE")
    m = ob.modifiers.new("Armature", "ARMATURE"); m.object = arm; ob.parent = arm
    return ob

def paint_all(H, mod, name, ob, P, N, M):
    S = H.tex * 2
    ao = kit.bake_ao(ob, H.tex, 0.30); ao = kit.cv2.resize(ao, (S, S), interpolation=kit.cv2.INTER_CUBIC)
    fine = kit.bake_ao(ob, H.tex, 0.07, 16); fine = kit.cv2.resize(fine, (S, S), interpolation=kit.cv2.INTER_CUBIC)
    col = np.zeros((S, S, 3)); mask = np.zeros((S, S, 3))
    for i, q in enumerate(H.parts):
        k = M == i
        if not k.any(): continue
        p, n, a, af = P[k], N[k], np.clip(ao[k], 0, 1), np.clip(fine[k], 0, 1)
        so = getattr(mod, "SOFT", {}).get(q["name"])
        if so is not None: so = so(p); a = a + (1 - a) * so; af = af + (1 - af) * so      # what was hidden while it was modelled and comes to light when he moves
        c, gloss, glow = mod.paint(q["name"], p, n, a)
        pp = p * np.array([-1, 1, 1]) if q["m"] else p
        e = 0.009; f = q["f"]; lap = -6 * f(pp)
        for ax in range(3):
            d = np.zeros(3); d[ax] = e; lap = lap + f(pp + d) + f(pp - d)
        cur = lap / e                                                    # > 0 on edges, < 0 in creases
        edge = kit.ss(0.22, 0.75, cur); crease = kit.ss(-0.15, -0.8, cur)
        lit = np.clip(0.36 + 0.72 * a, 0, 1) * np.clip(0.52 + 0.56 * af, 0, 1)
        lit = kit.ss(0.14, 0.86, lit)
        w = np.maximum(gloss, 0.25)
        dark = np.power(np.clip(c, 0, 1), 1.65) * np.array([0.78, 0.68, 0.90])      # shadows keep their colour, only deeper
        c = dark + (c - dark) * lit[:, None]
        c = c * (1 - 0.30 * crease)[:, None]
        c = c + (np.minimum(c * 1.35 + 0.16, 1) - c) * (edge * (0.25 + 0.65 * w))[:, None]
        c = c * (0.90 + 0.16 * kit.ss(-0.8, 0.9, n[:, 2]))[:, None]
        b = kit.noise3(pp, np.array([5.0, 5.0, 3.5]), 3) * 0.6 + kit.noise3(pp, np.array([15., 15., 11.]), 5) * 0.4
        c = c * (1 + (b - 0.5) * 0.13)[:, None]
        if q["name"] in getattr(mod, "LEG", ("boot", "greave", "thigh", "cape", "toecap")):
            c = c * (0.80 + 0.20 * kit.ss(0.0, 0.55, p[:, 2]))[:, None]
        g = glow[:, None]; c = c * (1 - g) + mod.paint(q["name"], p, n, a)[0] * g
        col[k] = c; mask[k] = np.stack([gloss * (0.55 + 0.45 * lit), glow, np.full(len(p), mod.zone(q["name"]) if hasattr(mod, "zone") else 0.0)], -1)
    kit.finish(col, mask, M, name + "_x2", "/tmp/pipe")
    os.makedirs(OUT, exist_ok=True)
    for s in ("col", "mask"):
        im = kit.cv2.imread(f"/tmp/pipe/{name}_x2_{s}.png"); im = kit.cv2.resize(im, (H.tex, H.tex), interpolation=kit.cv2.INTER_AREA); kit.cv2.imwrite(f"{OUT}/{name}_{s}.png", im)

def hero(name):
    t0 = time.time()
    import folk
    if name in folk.SPEC: mod = folk.Folk(name)
    elif name.startswith("p_"):
        import players; mod = players.Player(name)
    else: mod = importlib.import_module(name)
    H = mod.build()
    kit.cull(H)
    arm = kit.rig(H.bones); drop_ik(arm)
    for a in list(bpy.data.actions): bpy.data.actions.remove(a)
    arm.animation_data_clear()
    arm.data.pose_position = "REST"
    ob, part = kit.build_object(H, arm)
    print(name, "tris", len(part), "verts", len(ob.data.vertices), "%.0fs" % (time.time() - t0), flush=True)
    S = H.tex * 2                                                     # painted at twice the size
    P, N, M = kit.raster(ob, part, S)
    paint_all(H, mod, name, ob, P, N, M)
    print("  baked %.0fs" % (time.time() - t0), "used %.0f%%" % ((M >= 0).mean() * 100), flush=True)
    ob.data.materials.clear(); ob.data.materials.append(bpy.data.materials.new("body"))
    eo = eye_patch(mod, arm); eo.data.materials.append(bpy.data.materials.new("eyes"))
    arm.data.pose_position = "POSE"
    for o in bpy.data.objects: o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=f"{OUT}/{name}.glb", export_animations=False, export_yup=True, export_influence_nb=4, export_materials="PLACEHOLDER", export_tangents=False, export_def_bones=False)
    print("  done %.0fs" % (time.time() - t0), flush=True)

def prop(name):
    """a thing without bones, painted the same way"""
    t0 = time.time(); import stage_props as mod, mode_props, fx_things, fx_things2
    if hasattr(mode_props, name) and not hasattr(mod, name): mod = mode_props
    if name.startswith("fx_"): mod = fx_things if hasattr(fx_things, name) else fx_things2
    if name.startswith("cat_"): import cafe_things as mod; mod.NAME[0] = name
    H = getattr(mod, name)(); kit.cull(H)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    ob, part = kit.build_object(H, None)
    P, N, M = kit.raster(ob, part, H.tex * 2)
    paint_all(H, mod, name, ob, P, N, M)
    ob.data.materials.clear(); ob.data.materials.append(bpy.data.materials.new("body"))
    ob.vertex_groups.clear()
    bpy.ops.export_scene.gltf(filepath=f"{OUT}/{name}.glb", export_animations=False, export_yup=True, export_materials="PLACEHOLDER")
    print(name, "tris", len(part), "done %.0fs" % (time.time() - t0), flush=True)

if __name__ == "__main__":
    for n in [a for a in sys.argv[1:] if not a.startswith("-")]: hero(n)
    for a in sys.argv[1:]:
        if a.startswith("--props="):
            for n in a[8:].split(","): prop(n)
    if "--anims" in sys.argv:
        import anims; anims.export(OUT)
