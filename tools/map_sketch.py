"""Draws a map as game/maps.gd has it, from above: for looking at a drawing before the game runs it, and for the design document.
    python3 tools/map_sketch.py charge_works              -> /tmp/map_charge_works.png
    python3 tools/map_sketch.py charge_works twin_rails   -> also one sheet, /tmp/maps.png
Needs matplotlib. Grid = 250 units before the 1.2 of game/tuning.gd; the numbers on it are the ones to write into maps.gd."""
import os, re, sys
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib import font_manager as fm
from matplotlib.patches import Circle, Rectangle
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SRC = open(os.path.join(ROOT, "game/maps.gd"), encoding="utf-8").read()
N = r"(-?[\d.]+)"
CJK = [p for p in fm.findSystemFonts() if re.search(r"NotoSansCJK|SourceHanSans|PingFang|Hiragino|STHeiti|msyh", p)]
FONT = fm.FontProperties(fname=CJK[0]) if CJK else fm.FontProperties()
BLUE, RED, GOLD = "#4fc3ff", "#ff5d73", "#ffd23c"

def read(mid):
    if f'"{mid}": {{' not in SRC: sys.exit(f"game/maps.gd 里没有 {mid}")
    s = SRC[SRC.index(f'"{mid}": {{'):]; s = s[:s.index("\n\t},")]
    def body(k):
        if f'"{k}": ' not in s: return ""
        i = s.index(f'"{k}": ') + len(k) + 4; o = s[i]; c = {"[": "]", "{": "}"}[o]; d = 0
        for j in range(i, len(s)):
            d += (s[j] == o) - (s[j] == c)
            if d == 0: return s[i:j]
    f = lambda pat, k: [tuple(map(float, x)) for x in re.findall(pat, body(k))]
    m = {k: f(rf"Rect2\({N}, {N}, {N}, {N}\)", k) for k in ("walls", "breaks", "water")}
    m.update({k: f(rf"Vector2\({N}, {N}\), {N}", k) for k in ("pillars", "brush", "zones", "cannon")})
    m.update({k: f(rf"Vector2\({N}, {N}\)", k) for k in ("track", "lane", "tower", "base", "packs", "drops")})
    m["name"] = re.search(r'"name": "([^"]+)"', s).group(1)
    q = re.search(rf'"field": Vector2\({N}, {N}\)', s); m["field"] = tuple(map(float, q.groups())) if q else None
    q = re.search(rf'"home": {N}', s); m["home"] = float(q.group(1)) if q else 1000.0
    return m

def draw(ax, m):
    W, H = m["field"] or (1250, 1250)
    ax.set_facecolor("#17181d"); ax.set_xlim(-W - 60, W + 60); ax.set_ylim(H + 60, -H - 60); ax.set_aspect("equal")
    ax.add_patch(Rectangle((-W, -H), 2 * W, 2 * H, fc="#3a3b42", ec="#8d8f98", lw=2) if m["field"] else Circle((0, 0), W, fc="#3a3b42", ec="#8d8f98", lw=2))
    ax.set_xticks(range(-1500, 1501, 250)); ax.set_yticks(range(-1000, 1001, 250)); ax.grid(color="white", alpha=.07); ax.tick_params(colors="#8d8f98", labelsize=7)
    for x, y, r in m["brush"]: ax.add_patch(Circle((x, y), r, fc="#3f8a5f", alpha=.85))
    for x, y, w, h in m["water"]: ax.add_patch(Rectangle((x, y), w, h, fc="#2f7fa3", ec="#8fd0e6"))
    for x, y, w, h in m["walls"]: ax.add_patch(Rectangle((x, y), w, h, fc="#b7b8bf", ec="#24252a"))
    for x, y, w, h in m["breaks"]: ax.add_patch(Rectangle((x, y), w, h, fc="#d98a4a", ec="#24252a", hatch="xx"))
    for x, y, r in m["pillars"]: ax.add_patch(Circle((x, y), r, fc="#b7b8bf", ec="#24252a"))
    for x, y, r in m["zones"]: ax.add_patch(Circle((x, y), r, fc="none", ec=GOLD, lw=2, ls="--"))
    for x, y in m["packs"]: ax.plot(x, y, "P", color="white", ms=7)
    for x, y in m["drops"]:
        for s in (1, -1): ax.plot(s * x, s * y, "s", color=GOLD, ms=10)
    for s, c in ((1, BLUE), (-1, RED)):
        ax.add_patch(Circle((-s * m["home"], 0), 110, fc=c, alpha=.35, ec=c))
        for x, y, r in m["cannon"]: ax.add_patch(Circle((s * x, s * y), r, fc=c, alpha=.25, ec=c, ls="--"))
        if m["track"]: ax.plot([s * x for x, _ in m["track"]], [s * y for _, y in m["track"]], color=c, lw=4, alpha=.8)
        for x, y in m["tower"]:
            for k in (1, -1): ax.add_patch(Circle((s * x, k * y), 48, fc=c, ec="black"))
        for x, y in m["base"]: ax.add_patch(Rectangle((s * x - 65, s * y - 65), 130, 130, fc=c, ec="black"))
    for k in (1, -1): ax.plot([x for x, _ in m["lane"]], [k * y for _, y in m["lane"]], color=GOLD, lw=2, ls=":")
    ax.set_title(m["name"], fontproperties=FONT, color=GOLD, fontsize=14)

def sheet(ids, out):
    n = len(ids); cols = 1 if n == 1 else 2; rows = -(-n // cols)
    fig, axs = plt.subplots(rows, cols, figsize=(10 * cols, 6.8 * rows), facecolor="#17181d", squeeze=False)
    for ax in axs.flat[n:]: ax.axis("off")
    for ax, i in zip(axs.flat, ids): draw(ax, read(i))
    plt.tight_layout(); plt.savefig(out, dpi=90, facecolor="#17181d"); plt.close(fig); print(out)

if __name__ == "__main__":
    ids = sys.argv[1:] or sys.exit(__doc__)
    for i in ids: sheet([i], f"/tmp/map_{i}.png")
    if len(ids) > 1: sheet(ids, "/tmp/maps.png")
