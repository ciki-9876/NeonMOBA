"""烘焙：每一块只存「照到它的光」（不含自己的颜色），昼夜各一张。亮度 0–4 开方后存成 8 位。"""
import bpy, numpy as np, os, time, json, math
import build as B, kit
from kit import *
from kit import chunk, ground
RANGE = 4.0; SIZE = {"room": 2048, "street": 1024, "around": 512, "probe": 128}
def dilate(a, m, n=6):
    a = a.copy(); m = m.copy()
    for _ in range(n):
        s = np.zeros_like(a); c = np.zeros(m.shape, np.float32)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, 1), (1, -1), (-1, -1)): q = np.roll(m, (dy, dx), (0, 1)); s += np.roll(a, (dy, dx), (0, 1)) * q[..., None]; c += q
        k = (~m) & (c > 0); a[k] = s[k] / c[k][:, None]; m |= k
    return a
def cover(ob, n, only=None):                                           # which texels belong to a face
    import cv2; me = ob.data; me.calc_loop_triangles(); uv = np.zeros(len(me.loops) * 2, np.float32); me.uv_layers["lm"].data.foreach_get("uv", uv); uv = uv.reshape(-1, 2); t = np.zeros(len(me.loop_triangles) * 3, np.int32); me.loop_triangles.foreach_get("loops", t); im = np.zeros((n, n), np.uint8)
    cv2.fillPoly  # noqa
    if only:
        mi = np.zeros(len(me.loop_triangles), np.int32); me.loop_triangles.foreach_get("material_index", mi); t = t.reshape(-1, 3)[[ob.material_slots[i].material.name.split(".")[0] == only for i in mi]].reshape(-1)
    for tri in (uv[t].reshape(-1, 3, 2) * n * 16 - 8).astype(np.int32): cv2.fillConvexPoly(im, tri, 1, shift=4)
    return im > 0
def run(names, KV):
    s = int(KV.get("s", 48)); modes = KV.get("modes", "night,day").split(","); t0 = time.time(); R, Z, S = B.R, B.Z, B.S
    for z in Z.ORDER:
        for lv in range(4): Z.make(z, lv)
    R.room(); chunk("probe"); ground(16, 12, (0, -1, 0.72), "ffffff", "m", uv=(0, 0, 1, 1)); M = B.materials("night"); obs = {n: build(ch, M) for n, ch in kit.CH.items()}; todo = names or list(obs)
    for n in todo:
        if n == "probe": l = obs[n][0].data.uv_layers.new(name="lm"); q = np.zeros(8, np.float32); obs[n][0].data.uv_layers["tex"].data.foreach_get("uv", q); q[1::2] = 1 - q[1::2]; l.data.foreach_set("uv", q)
        elif obs[n][0]: unwrap(obs[n][0], SIZE.get(n, 1024))
    for ob in bpy.data.objects:
        if "_fx" in ob.name: ob.visible_shadow = False
    print("built %.0fs" % (time.time() - t0), flush=True)
    zl = {}
    for mode in modes:
        for l in [o for o in bpy.data.objects if o.type == "LIGHT"]: bpy.data.objects.remove(l)
        B.MODE[0] = mode; B.lights(mode); base = set(o.name for o in bpy.data.objects); zl = {}
        for key in Z.LAMPS: a = set(bpy.data.objects); B.zone_lights([key]); zl[key] = [o for o in bpy.data.objects if o not in a]
        E = B.materials(mode)                              # the lamps of this hour
        for pair in obs.values():
            for ob in pair:
                if ob:
                    for sl in ob.material_slots: sl.material = E[sl.material.name.split(".")[0]]
        B.cycles(s); S.render.bake.use_selected_to_active = False; S.render.bake.margin = 0; S.render.bake.use_clear = True; S.render.bake.use_pass_direct = S.render.bake.use_pass_indirect = True; S.render.bake.use_pass_color = False
        for n in todo:
            ob = obs[n][0]
            if not ob: continue
            t = time.time(); q = SIZE.get(n, 1024); on = {z: 1 for z in Z.ORDER}
            for z in Z.ORDER:
                if n.startswith(z): on[z] = int(n[-1])
            if n == "room": on["studio"] = on["data"] = -1         # what leans on these walls changes with the level: no shadow of it may stay behind
            for m, pair in obs.items():
                show = m != "probe" and not any(m == f"{z}{lv}" and on[z] != lv for z in Z.ORDER for lv in range(4))
                for o in pair:
                    if o: o.hide_render = not (show or m == n); o.hide_set(False)
            for (z, lv), ls in zl.items():
                for l in ls: l.hide_render = on[z] != lv
            im = bpy.data.images.new("lm", q, q, float_buffer=True, alpha=False)
            for m in E.values():
                nd = m.node_tree.nodes.get("BAKE") or m.node_tree.nodes.new("ShaderNodeTexImage"); nd.name = "BAKE"; nd.image = im; m.node_tree.nodes.active = nd; nd.select = True
            for o in bpy.context.selected_objects: o.select_set(False)
            ob.select_set(True); bpy.context.view_layer.objects.active = ob; ob.data.uv_layers.active = ob.data.uv_layers["lm"]; ob.data.uv_layers["lm"].active_render = True
            bpy.ops.object.bake(type="DIFFUSE")
            a = np.array(im.pixels[:], np.float32).reshape(q, q, -1)[::-1, :, :3].copy(); bpy.data.images.remove(im); m_ = cover(ob, q)[::-1]
            m_ = m_ & (a.sum(-1) >= 0); a = dilate(a, m_, 4); a = B.denoise(np.ascontiguousarray(a), "RTLightmap"); a = dilate(a, m_, 8)
            if "leaf" in [sl.material.name.split(".")[0] for sl in ob.material_slots]:        # leaves that cross each other: no black cracks, no black tips
                import cv2; lf = cover(ob, q, "leaf")[::-1]; w_ = cv2.GaussianBlur(lf.astype(np.float32), (0, 0), 7); b_ = cv2.GaussianBlur(a * lf[..., None], (0, 0), 7) / np.maximum(w_, 1e-4)[..., None]; near = w_ > 0.02; near &= ~m_ | lf; a[near] = np.maximum(a[near], b_[near] * 0.88)
            v = np.sqrt(np.clip(a / RANGE, 0, 1)) * 255 + (np.random.default_rng(1).random(a.shape) - 0.5) * 0.9; import imageio.v3 as iio; iio.imwrite(f"{B.OUT}/{n}_{mode[0]}.png", np.clip(v + 0.5, 0, 255).astype(np.uint8), compress_level=9)
            print(n, mode, q, "%.0fs  mean %.2f  max %.2f" % (time.time() - t, a[m_].mean(), a[m_].max()), flush=True)
    if KV.get("glb", "1") == "1": export(obs, todo)
def export(obs, todo):
    P_ = {}
    for n in todo:
        for ob in obs[n]:
            if not ob: continue
            for sl in ob.material_slots:
                k = sl.material.name.split(".")[0]
                if k not in P_: P_[k] = bpy.data.materials.new("x_" + k); P_[k].use_nodes = True
                sl.material = P_[k]
    for n in todo:
        if n == "probe": continue
        for o in bpy.context.selected_objects: o.select_set(False)
        for ob in obs[n]:
            if ob: ob.hide_set(False); ob.select_set(True); bpy.context.view_layer.objects.active = ob
        if obs[n][0]: obs[n][0].data.uv_layers["tex"].active_render = True
        bpy.ops.export_scene.gltf(filepath=f"{B.OUT}/{n}.glb", use_selection=True, export_apply=True, export_yup=True, export_animations=False, export_vertex_color="ACTIVE", export_materials="EXPORT", export_image_format="NONE", export_cameras=False, export_lights=False, export_tangents=False)
        print(n, "%.1f MB" % (os.path.getsize(f"{B.OUT}/{n}.glb") / 1e6), flush=True)
