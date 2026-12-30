"""做出整个网吧：建模 → 展光照图 → 烘焙昼夜两套光 → 降噪 → 导出 art/cafe/*.glb、*_n.png、*_d.png、layout.json
   /tmp/bv/bin/python tools/cafe3d/build.py look [cam] [night|day] [gym=1 ...] [w=960] [s=16]     快速看效果（直接渲染）
   /tmp/bv/bin/python tools/cafe3d/build.py bake [块名 ...] [s=64]                                  正式烘焙并导出"""
import sys, os, math, time, json, subprocess
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, numpy as np
import kit
from kit import *
OUT = os.path.join(kit.HERE, "../../art/cafe"); TMP = "/tmp/cafe"; os.makedirs(TMP, exist_ok=True)
A = [a for a in sys.argv[1:]]; KV = dict(a.split("=") for a in A if "=" in a); W_ = [a for a in A if "=" not in a]
bpy.ops.wm.read_factory_settings(use_empty=True); S = bpy.context.scene
import room as R, zones as Z

GLOW = {"night": 9.0, "day": 3.2}; SCR = {"night": 3.0, "day": 1.2}
def nodes(name):
    m = bpy.data.materials.new(name); m.use_nodes = True; t = m.node_tree; t.nodes.clear(); o = t.nodes.new("ShaderNodeOutputMaterial"); return m, t, o
def materials(mode):
    img = bpy.data.images.load(os.path.join(OUT, "pics.png"), check_existing=True); M = {}
    def col(t):
        a = t.nodes.new("ShaderNodeVertexColor"); a.layer_name = "Col"; g = t.nodes.new("ShaderNodeGamma"); g.inputs[1].default_value = 2.0; t.links.new(a.outputs[0], g.inputs[0]); return a, g
    def tex(t, i=img): u = t.nodes.new("ShaderNodeUVMap"); u.uv_map = "tex"; f = t.nodes.new("ShaderNodeVectorMath"); f.operation = "MULTIPLY_ADD"; f.inputs[1].default_value = (1, -1, 1); f.inputs[2].default_value = (0, 1, 0); x = t.nodes.new("ShaderNodeTexImage"); x.image = i; t.links.new(u.outputs[0], f.inputs[0]); t.links.new(f.outputs[0], x.inputs[0]); return x
    for k in ("m", "wood", "cloth", "metal", "leaf", "pic", "glow", "blink", "shade", "water", "screen", "shine", "win", "glass"):
        m, t, o = nodes(k); M[k] = m; a, g = col(t)
        if k in ("m", "wood", "cloth", "metal", "leaf"): d = t.nodes.new("ShaderNodeBsdfDiffuse"); t.links.new(g.outputs[0], d.inputs[0])
        elif k == "pic": d = t.nodes.new("ShaderNodeBsdfDiffuse"); t.links.new(tex(t).outputs[0], d.inputs[0])
        elif k == "glass":
            d = t.nodes.new("ShaderNodeMixShader"); d.inputs[0].default_value = 0.10; x = t.nodes.new("ShaderNodeBsdfTransparent"); y = t.nodes.new("ShaderNodeBsdfDiffuse"); t.links.new(g.outputs[0], y.inputs[0]); t.links.new(x.outputs[0], d.inputs[1]); t.links.new(y.outputs[0], d.inputs[2])
        else:
            d = t.nodes.new("ShaderNodeEmission"); q = t.nodes.new("ShaderNodeMath"); q.operation = "MULTIPLY"; t.links.new(a.outputs[1], q.inputs[0]); q.inputs[1].default_value = GLOW[mode] * (0.25 if k == "shade" else 1) if k in ("glow", "shine", "blink", "shade", "water") else SCR[mode] / 0.30 * 1.0
            if k in ("glow", "blink", "shade", "water"): t.links.new(g.outputs[0], d.inputs[0])
            else: t.links.new(tex(t).outputs[0], d.inputs[0])
            if k == "win": q.inputs[1].default_value = 0; q.operation = "ADD"; q.inputs[1].default_value = 0.35 if mode == "night" else 1.6; 
            t.links.new(q.outputs[0], d.inputs[1])
            if k == "win": t.links.remove(d.inputs[1].links[0]); d.inputs[1].default_value = 0.5 if mode == "night" else 1.8
        t.links.new(d.outputs[0], o.inputs[0])
    return M
def light(kind, p, rot, e, c, **k):
    l = bpy.data.lights.new("l", kind); l.energy = e; l.color = tuple(lin(c)); o = bpy.data.objects.new("l", l); o.location = p; o.rotation_euler = [math.radians(a) for a in rot]; bpy.context.collection.objects.link(o)
    for q, v in k.items(): setattr(l, q, v)
    return o
def lights(mode):
    w = bpy.data.worlds.new("w"); S.world = w; w.use_nodes = True; bg = w.node_tree.nodes["Background"]
    sconces(9.0 if mode == "night" else 2.5)
    if mode == "night":
        bg.inputs[0].default_value = (*lin("6a72c8"), 1); bg.inputs[1].default_value = 0.34
        light("AREA", (0, -0.4, 4.6), (0, 0, 0), 170, "ffdcb0", shape="RECTANGLE", size=11.0, size_y=6.0)                         # the ceiling light of the hall, warm
        light("AREA", (-0.9, 1.9, 3.4), (-52, 0, 0), 60, "ffd27a", shape="RECTANGLE", size=4.0, size_y=0.5)                          # what the sign throws on wall and desks
        light("AREA", (-0.9, 4.05, 1.95), (75, 0, 0), 34, "ffcf52", shape="RECTANGLE", size=3.2, size_y=0.5)
        light("POINT", (4.55, 2.15, 1.66), (0, 0, 0), 96, "ffb860", shadow_soft_size=0.10); light("POINT", (6.10, 2.15, 1.66), (0, 0, 0), 96, "ffb860", shadow_soft_size=0.10)
        light("AREA", (6.90, -2.05, 1.70), (0, 78, 0), 34, "8fa4ff", shape="RECTANGLE", size=1.2, size_y=3.6)                           # the city through the windows
        light("AREA", (0, -6.6, 4.2), (20, 0, 0), 84, "8f8cff", shape="RECTANGLE", size=14, size_y=2.0)                              # street
        for x, y, z in ((-8.9, -1.6, 2.75), (8.95, -1.5, 2.55), (5.4, 6.2, 2.9), (-9.0, 7.2, 3.05), (12.3, 1.6, 2.8)): light("POINT", (x, y, z), (0, 0, 0), 11, "ffc480", shadow_soft_size=0.3)       # what comes out of the roof windows
        light("POINT", (-2.3, -5.6, 0.7), (0, 0, 0), 14, "ffd868", shadow_soft_size=0.3); light("POINT", (3.72, 3.6, 1.2), (0, 0, 0), 9, "dff0ff", shadow_soft_size=0.3)
    else:
        bg.inputs[0].default_value = (*lin("bcd8ff"), 1); bg.inputs[1].default_value = 0.75
        light("SUN", (12, -6, 9), (0, 43, 30), 6.4, "ffe2b0", angle=math.radians(3.0))
        light("AREA", (0, 0, 5.0), (0, 0, 0), 240, "fff4e6", shape="RECTANGLE", size=14.0, size_y=9.0)
        light("POINT", (4.55, 2.15, 1.66), (0, 0, 0), 18, "ffc888", shadow_soft_size=0.12); light("POINT", (6.10, 2.15, 1.66), (0, 0, 0), 18, "ffc888", shadow_soft_size=0.12)
        light("AREA", (0, -7.0, 5.0), (15, 0, 0), 120, "dfeaff", shape="RECTANGLE", size=16, size_y=3.0)
def sconces(e):
    for p in ((-6.78, -3.55, 1.92), (-6.78, 2.45, 1.92), (6.78, 0.35, 2.0)): light("POINT", p, (0, 0, 0), e, "ffc878", shadow_soft_size=0.06)
def zone_lights(on):
    for key in on:
        for kind, p, rot, e, c, k in Z.LAMPS.get(key, []): light(kind, p, rot, e * (1.0 if "night" in MODE else 0.55), c, **k)
MODE = ["night"]
def cycles(s):
    S.render.engine = "CYCLES"; c = S.cycles; c.device = "CPU"; c.samples = s; c.use_adaptive_sampling = False; c.max_bounces = 5; c.diffuse_bounces = 4; c.glossy_bounces = 1; c.transparent_max_bounces = 6; c.sample_clamp_indirect = 4.0; c.sample_clamp_direct = 0.0; c.caustics_reflective = c.caustics_refractive = False; S.render.threads_mode = "AUTO"
    S.view_settings.view_transform = "Standard"
CAM = {"closed": ((2.95, -2.35, 2.0), (-0.95, 3.0, 0.92), 42), "over": ((0, -17.6, 19.6), (0, -0.55, 0.0), 23.5), "seat": ((-0.85, -2.25, 1.55), (-0.75, 2.0, 1.12), 58), "counter": ((3.0, -2.8, 4.2), (5.2, 2.8, 0.7), 40), "row": ((-0.9, -1.6, 3.6), (-0.9, 3.9, 0.9), 44), "lounge": ((3.0, -8.0, 4.8), (5.3, -2.0, 0.4), 38), "data": ((-3.2, -8.2, 4.8), (-5.4, -2.1, 0.5), 38), "studio": ((-3.4, -2.6, 4.2), (-5.4, 2.9, 0.7), 38), "gym": ((0, -7.8, 6.0), (0, -0.4, 0.4), 36), "street": ((0.2, -11.0, 5.0), (0.2, -4.7, 0.2), 40)}
def camera(k, w):
    p, t, fov = CAM[k]; c = bpy.data.cameras.new("c"); o = bpy.data.objects.new("c", c); bpy.context.collection.objects.link(o); o.location = p; o.rotation_euler = (Vector(t) - Vector(p)).to_track_quat("-Z", "Y").to_euler(); c.sensor_fit = "VERTICAL"; c.angle = math.radians(fov); S.camera = o; S.render.resolution_x = w; S.render.resolution_y = w * 9 // 16
def closed():
    """星火关门那天（剧情背景 cg_empty_cafe）：灯都灭了，纸箱和停业通知"""
    kit.chunk("room")
    for x, y, z0, a, sx, sz in ((1.55, 0.55, 0.0, 12, 0.62, 0.44), (2.25, 0.95, 0.0, -18, 0.70, 0.50), (1.68, 0.52, 0.44, 30, 0.46, 0.34)):
        box((sx, sx * 0.8, sz), (x, y, z0 + sz / 2), "b08a5c", rot=(0, 0, a)); box((0.07, sx * 0.81, sz + 0.006), (x, y, z0 + sz / 2), "d8c49a", rot=(0, 0, a), b=0.002)
    with at((-0.28, 3.98, 1.84), (0, 4, 0)):
        box((1.30, 0.012, 0.84), (0, 0, 0), "f4f0e4", b=0.003); words("停业通知", 0.24, (0, -0.012, 0.17), "b8322c", depth=0.006)
        for i in range(3): box((0.92 - i * 0.16, 0.006, 0.034), (-i * 0.08, -0.010, -0.06 - i * 0.11), "8d8798", b=0.002)
    ground(14, 9, (0, 0, 2.70), "3a3450", "m")
def look():
    k = next((a for a in W_[1:] if a in CAM), "over"); mode = "day" if "day" in W_ else "night"; w = int(KV.get("w", 960)); dead = W_[0] == "empty"
    if dead: GLOW["night"] = 0.35; SCR["night"] = 0.0; k = "closed"
    M = materials(mode)
    for z in Z.ORDER: Z.make(z, int(KV.get(z, 0 if dead else 1)))
    R.room(); n = 0
    if dead: closed()
    for ch in kit.CH.values():
        for ob in build(ch, M):
            if ob: n += sum(len(p.vertices) - 2 for p in ob.data.polygons)
    MODE[0] = mode
    if dead:
        lw = bpy.data.worlds.new("w"); S.world = lw; lw.use_nodes = True; g = lw.node_tree.nodes["Background"]; g.inputs[0].default_value = (*lin("5a66c8"), 1); g.inputs[1].default_value = 0.34
        light("AREA", (6.6, -2.05, 2.45), (0, 62, 0), 260, "9fb2ff", shape="RECTANGLE", size=1.6, size_y=3.6, spread=math.radians(50)); light("AREA", (0, -5.0, 2.45), (62, 0, 0), 190, "8f9cff", shape="RECTANGLE", size=5, size_y=1.0, spread=math.radians(60))
    else: lights(mode); zone_lights([(z, int(KV.get(z, 1))) for z in Z.ORDER])
    cycles(int(KV.get("s", 16))); camera(k, w); S.cycles.use_denoising = False
    for ob in bpy.data.objects:
        if "_fx" in ob.name: ob.visible_shadow = False
    S.render.image_settings.file_format = "PNG"; f = f"{TMP}/look_{KV.get('o', k)}_{mode}.png"; S.render.filepath = f; t = time.time(); print("tris", n)
    S.render.image_settings.file_format = "OPEN_EXR"; S.render.image_settings.color_depth = "32"; S.render.filepath = f[:-4] + ".exr"; bpy.ops.render.render(write_still=True)
    im = bpy.data.images.load(f[:-4] + ".exr"); a = np.array(im.pixels[:], np.float32).reshape(im.size[1], im.size[0], -1)[::-1, :, :3]; a = denoise(a, "RT"); a = np.clip(a, 0, None)
    save(np.where(a <= 0.0031308, a * 12.92, 1.055 * np.power(np.maximum(a, 1e-6), 1 / 2.4) - 0.055), f); print("look", f, "%.0fs" % (time.time() - t))
def save(a, f): import imageio.v3 as iio; iio.imwrite(f, (np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8))
def pfm(a, f):
    with open(f, "wb") as h: h.write(b"PF\n%d %d\n-1.0\n" % (a.shape[1], a.shape[0])); h.write(a[::-1].astype("<f4").tobytes())
def denoise(a, filt):
    import pyoidn; b = os.path.join(os.path.dirname(pyoidn.__file__), "oidn"); pfm(a, TMP + "/in.pfm"); e = dict(os.environ, LD_LIBRARY_PATH=b + "/lib"); os.chmod(b + "/bin/oidnDenoise", 0o755)
    r = subprocess.run([b + "/bin/oidnDenoise", "-d", "cpu", "-f", filt, "--hdr", TMP + "/in.pfm", "-o", TMP + "/out.pfm"], env=e, capture_output=True, text=True)
    if r.returncode: print(r.stdout[-400:], r.stderr[-400:]); return a
    with open(TMP + "/out.pfm", "rb") as h: h.readline(); w, q = map(int, h.readline().split()); h.readline(); return np.frombuffer(h.read(), "<f4").reshape(q, w, 3)[::-1].copy()
if __name__ == "__main__":
    if W_ and W_[0] in ("look", "empty"): look()
    elif W_ and W_[0] == "bake": sys.modules["build"] = sys.modules["__main__"]; import bake; bake.run(W_[1:], KV)
