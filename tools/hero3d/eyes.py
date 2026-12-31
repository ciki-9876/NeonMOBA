"""Eye pictures: 4 x 2 cells of 256 px: open, half, closed, angry / happy, hurt, wide, dizzy. Drawn for the hero's left eye (outer
corner on the right); the other eye is the mirror picture.   python3 tools/hero3d/eyes.py"""
import os, math
import cairocffi as cairo
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../art/hero3d")
S = 256
def rgb(h): return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))

def cells(fn, name):
    su = cairo.ImageSurface(cairo.FORMAT_ARGB32, S * 4, S * 2)
    for i, k in enumerate(["open", "half", "closed", "angry", "happy", "hurt", "wide", "dizzy"]):
        c = cairo.Context(su); c.translate((i % 4) * S, (i // 4) * S); c.rectangle(0, 0, S, S); c.clip(); c.scale(S / 2.0, S / 2.0); c.translate(1, 1)
        fn(c, k)
    su.write_to_png(f"{OUT}/{name}_eyes.png")

def stroke(c, w, col): c.set_line_cap(cairo.LINE_CAP_ROUND); c.set_line_join(cairo.LINE_JOIN_ROUND); c.set_line_width(w); c.set_source_rgb(*col); c.stroke()

def visor(col, core):
    def f(c, k):
        def body():
            if k in ("open", "wide", "half", "angry"):
                h = {"open": 0.62, "wide": 0.78, "half": 0.30, "angry": 0.60}[k]
                c.save(); c.scale(0.40 if k != "wide" else 0.46, h); c.arc(0, 0, 1, 0, 2 * math.pi); c.restore()
                return True
            if k == "closed": c.move_to(-0.42, 0.05); c.line_to(0.42, 0.05)
            elif k == "happy": c.move_to(-0.46, 0.24); c.curve_to(-0.26, -0.42, 0.26, -0.42, 0.46, 0.24)
            elif k == "hurt": c.move_to(0.40, -0.42); c.line_to(-0.30, 0.0); c.line_to(0.40, 0.42)
            elif k == "dizzy":
                for i in range(60):
                    a = i / 59 * 4.4 * math.pi; r = 0.06 + 0.50 * i / 59
                    (c.move_to if i == 0 else c.line_to)(r * math.cos(a), r * math.sin(a))
            return False
        if k == "angry":
            c.move_to(-1, 0.02); c.line_to(1, -0.62); c.line_to(1, 1); c.line_to(-1, 1); c.close_path(); c.clip()
        if body():
            c.set_source_rgb(*col); c.fill_preserve(); stroke(c, 0.10, col)
            c.save(); c.scale(0.55, 0.60); body(); c.restore(); c.set_source_rgb(*core); c.fill()
        else:
            stroke(c, 0.24, col); body(); stroke(c, 0.09, core)
    return f

def anime(iris, iris2, lash, white="fbf7ff", old=False, sad=False):
    # sad: people of the story get a downcast look in the cell of the dizzy spiral
    """big stylised eye: thick upper lash with a flick, two-tone iris, two lights"""
    I1, I2, L, W = rgb(iris), rgb(iris2), rgb(lash), rgb(white)
    def f(c, k):
        if k == "dizzy" and sad: k = "sad"
        if k in ("closed", "happy", "hurt", "dizzy"):
            if k == "closed": c.move_to(-0.62, 0.20); c.curve_to(-0.30, 0.46, 0.34, 0.46, 0.72, 0.12)
            if k == "happy": c.move_to(-0.62, 0.34); c.curve_to(-0.34, -0.36, 0.34, -0.40, 0.68, 0.30)
            if k == "hurt": c.move_to(0.62, -0.40); c.line_to(-0.44, 0.06); c.line_to(0.62, 0.50)
            if k == "dizzy":
                for i in range(60):
                    a = i / 59 * 4.4 * math.pi; r = 0.05 + 0.58 * i / 59
                    (c.move_to if i == 0 else c.line_to)(r * math.cos(a), r * math.sin(a))
            stroke(c, 0.17, L); return
        top = {"open": -0.66, "half": -0.10, "angry": -0.52, "wide": -0.82, "sad": -0.44}[k] * (0.74 if old else 1.0)
        inner = {"angry": 0.34, "sad": -0.12}.get(k, 0.0); low = 0.40 if k == "sad" else 0.0; dy = 0.14 if k == "sad" else 0.0      # low: the outer corner hangs
        def shape():
            c.move_to(-0.60, 0.10 + inner * 0.2)
            c.curve_to(-0.52, top + inner * 1.5, 0.28, top - 0.12 + low * 0.5, 0.68, top * 0.32 - 0.04 + low)
            c.curve_to(0.70, 0.40 + low * 0.4, 0.36, 0.76, 0.02, 0.76); c.curve_to(-0.34, 0.76, -0.60, 0.50, -0.60, 0.10 + inner * 0.2); c.close_path()
        c.save(); shape(); c.clip(); c.set_source_rgb(*W); c.paint()
        g = cairo.LinearGradient(0, -0.7, 0, 0.0); g.add_color_stop_rgba(0, 0.42, 0.30, 0.55, 0.75); g.add_color_stop_rgba(1, 0.42, 0.30, 0.55, 0.0); c.set_source(g); c.paint()
        c.save(); c.translate(0.03, 0.08 + dy); c.scale(0.40, 0.60); c.arc(0, 0, 1, 0, 2 * math.pi); c.restore()
        g = cairo.LinearGradient(0, -0.5, 0, 0.68); g.add_color_stop_rgb(0, *[x * 0.45 for x in I1]); g.add_color_stop_rgb(0.45, *I1); g.add_color_stop_rgb(1, *I2); c.set_source(g); c.fill_preserve(); stroke(c, 0.07, [x * 0.30 for x in I1])
        c.save(); c.translate(0.03, 0.06 + dy); c.scale(0.16, 0.28); c.arc(0, 0, 1, 0, 2 * math.pi); c.restore(); c.set_source_rgb(*[x * 0.22 for x in I1]); c.fill()
        c.save(); c.translate(-0.14, -0.20 + dy * 2.2); c.scale(0.15, 0.20); c.arc(0, 0, 1, 0, 2 * math.pi); c.restore(); c.set_source_rgb(1, 1, 1); c.fill()
        c.save(); c.translate(0.20, 0.42); c.scale(0.08, 0.10); c.arc(0, 0, 1, 0, 2 * math.pi); c.restore(); c.set_source_rgba(1, 1, 1, 0.85); c.fill()
        c.restore()
        if old:                                                      # an old man: a plain lid, crow's feet
            c.move_to(-0.62, 0.12 + inner * 0.2); c.curve_to(-0.52, top + inner * 1.5, 0.28, top - 0.12, 0.72, top * 0.32 + 0.02); stroke(c, 0.13, L)
            for a_, b_ in ((-0.10, -0.22), (0.10, 0.10), (0.28, 0.40)): c.move_to(0.80, a_); c.line_to(0.97, b_); stroke(c, 0.045, (0.66, 0.38, 0.30))
            c.move_to(-0.30, 0.86); c.curve_to(-0.10, 0.95, 0.24, 0.94, 0.42, 0.82); stroke(c, 0.045, (0.66, 0.38, 0.30))
            return
        # upper lash: thick in the middle, a flick at the outer corner
        c.move_to(-0.68, 0.16 + inner * 0.2); c.curve_to(-0.56, top - 0.10 + inner * 1.5, 0.28, top - 0.26 + low * 0.5, 0.92, top * 0.32 - 0.24 + low * 1.25)
        c.curve_to(0.84, top * 0.32 + 0.02 + low * 1.1, 0.74, top * 0.32 + 0.06 + low, 0.66, top * 0.32 + 0.04 + low); c.curve_to(0.28, top + 0.06 + low * 0.5, -0.44, top + 0.12 + inner * 1.5, -0.56, 0.16 + inner * 0.2); c.close_path()
        c.set_source_rgb(*L); c.fill_preserve(); stroke(c, 0.05, L)
        c.move_to(0.30, 0.70); c.curve_to(0.10, 0.80, -0.14, 0.80, -0.30, 0.70); stroke(c, 0.05, [min(1, x + 0.25) for x in L])
    return f

if __name__ == "__main__":
    cells(visor(rgb("6fe6ff"), rgb("f2feff")), "aegis")
    cells(visor(rgb("9ff0ff"), rgb("ffffff")), "frost")
    cells(anime("e0541c", "ffc64a", "4a1a14"), "ember")
    cells(anime("1386b8", "7ff0e4", "123a5c"), "tide")
    cells(visor(rgb("ffd76a"), rgb("fffbe0")), "anchor")
    cells(anime("c27a14", "ffe07a", "38210f"), "falcon")
    cells(anime("b02bd0", "ff9df0", "2c1258"), "echo")
    cells(visor(rgb("6fe2ff"), rgb("f2fdff")), "rail")
    cells(visor(rgb("4df2ff"), rgb("f0ffff")), "drift")
    cells(anime("7a48e0", "ffd98a", "241260"), "seer")
    cells(anime("2270c8", "8fe4ff", "14284e", old=True), "breakwater")
    cells(anime("c8501c", "ffc65a", "3a1410"), "cinderline")
    cells(anime("1a9a72", "b4ffc4", "0c3c3a"), "harborlight")
    cells(visor(rgb("ffb02e"), rgb("fff6cc")), "bedrock")
    cells(anime("1f7ae8", "8ff0ff", "18255e"), "downpour")
    cells(anime("b8246a", "ffa0b8", "33183e"), "banner")
    cells(anime("e0213f", "ff8a5c", "1d1430"), "blade")
    cells(anime("e08a1e", "ffd869", "5a3320"), "lumen")
    import sys
    from unittest import mock
    for m_ in ("bpy", "bmesh", "mathutils"):                              # only the tables are needed here, not Blender
        try: __import__(m_)
        except ImportError: sys.modules[m_] = mock.MagicMock()
    import players
    for k, q in players.SPEC.items(): cells(anime(*q["eyes"]), "p_" + k)
    import folk
    for k, q in folk.SPEC.items():
        if not os.path.exists(f"{OUT}/{k}_eyes.png"): cells(anime(*q["eyes"], old=q.get("old", False), sad=k in ("p_chen", "p_guwb", "p_prince", "p_tang", "p_me0", "p_bear0", "p_fish0")), k)
