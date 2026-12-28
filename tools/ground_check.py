"""How far is every hero from the ground in colour?  python3 tools/ground_check.py <dir of sim/ground_check.gd> [more dirs]
For each hero: the pixels that are his (picture with him minus picture without him), the share of them that differs from the ground by
less than 18 in CIE Lab ("sinks in"), and the difference in lightness of the middle pixel."""
import sys, cv2, numpy as np
lab = lambda p: cv2.cvtColor(cv2.imread(p).astype(np.float32) / 255, cv2.COLOR_BGR2LAB)
res = {}
for d in sys.argv[1:]:
    pic = {}
    for ln in open(d + "/where.txt"):
        g, hid, ax, ay, bx, by = ln.split(); ax, ay, bx, by = map(int, (ax, ay, bx, by))
        if g not in pic: pic[g] = (lab(f"{d}/{g}_0.png"), lab(f"{d}/{g}_1.png"))
        a, b = pic[g]; h = ay - by; sl = np.s_[max(0, by - h // 4):ay + h // 5, max(0, ax - h * 3 // 4):ax + h * 3 // 4]
        A, G = a[sl], b[sl]; de = np.linalg.norm(A - G, axis=2); ground = np.median(G.reshape(-1, 3), 0); m = de > 2.0
        px = A[m]; dist = np.linalg.norm(px - ground, axis=1)
        res.setdefault(hid, []).append((100 * (dist < 18).mean(), np.median(px[:, 0]) - ground[0], ground[0]))
print("hero".ljust(13) + "  ".join(f"{d.split('/')[-1]:>24}" for d in sys.argv[1:])); print(" " * 13 + "  ".join(f"{'sinks in':>12}{'dL':>12}" for _ in sys.argv[1:]))
for k, v in res.items(): print(k.ljust(13) + "  ".join(f"{x[0]:11.0f}%{x[1]:12.0f}" for x in v))
print("mean".ljust(13) + "  ".join(f"{np.mean([v[i][0] for v in res.values()]):11.1f}%   ground L {np.mean([v[i][2] for v in res.values()]):.0f}" for i in range(len(sys.argv) - 1)))
