#!/usr/bin/env python3
"""Hero matchup (counter) test, D36. A 2x2 design separates a counter from raw hero strength:

    effect(X counters Z) = [W(X vs Z) - W(X0 vs Z)] - [W(X vs Z0) - W(X0 vs Z0)]

W = team A's round win rate (rounds give ~6x the samples of maps); the neutral-vs-neutral cell is a mirror and is
taken as exactly 50%; the confidence interval clusters rounds by map. X0 / Z0 are neutral heroes of the same role as
X / Z; every other slot is a fixed filler, the same on both sides. Positive = X really does better against Z.
Each cell is cached in tools/.counter_cache/ (key = lineups + games + seed + extra args), so pairs that share a
cell reuse it and a rerun after a code change needs --fresh.

  python3 tools/counter_test.py [-n 200] [--fresh] [--only P1,P3] [--extra "--attr_a 11"]
"""
import argparse, hashlib, json, math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import simpar

FILL = {"tank": "aegis", "carry": "downpour", "support": "harborlight"}
ROLE = {"aegis": "tank", "anchor": "tank", "frost": "tank", "rail": "tank", "breakwater": "tank", "bedrock": "tank",
        "drift": "carry", "blade": "carry", "ember": "carry", "falcon": "carry", "cinderline": "carry", "downpour": "carry",
        "lumen": "support", "seer": "support", "tide": "support", "echo": "support", "harborlight": "support", "banner": "support"}
ORDER = ["tank", "carry", "support"]

# id: (X, X0, Z, Z0, mechanism)
PAIRS = {
    "P1": ("echo", "harborlight", "falcon", "downpour", "回响沉默打断鹰隼蓄力"),
    "P2": ("anchor", "aegis", "falcon", "downpour", "重锚钩子抓蓄力中的鹰隼"),
    "P3": ("frost", "aegis", "blade", "downpour", "霜铠定身减速风筝绯刃"),
    "P4": ("seer", "harborlight", "falcon", "downpour", "星语屏障吃鹰隼爆发"),
    "P5": ("echo", "harborlight", "rail", "aegis", "回响沉默打断磁轨冲锋"),
    "P6": ("blade", "downpour", "falcon", "downpour", "绯刃突进鹰隼"),
    "P7": ("falcon", "downpour", "frost", "aegis", "鹰隼远程风筝霜铠"),
    "P8": ("ember", "downpour", "frost", "aegis", "烬星范围爆破霜铠"),
    "P9": ("falcon", "downpour", "rail", "aegis", "鹰隼点射蓄力冲锋的磁轨"),
}
CACHE = os.path.join(os.path.dirname(os.path.abspath(__file__)), ".counter_cache")


def lineup(hero):
    t = dict(FILL)
    t[ROLE[hero]] = hero
    return ",".join(t[r] for r in ORDER)


def cell(a_hero, b_hero, n, seed, extra, fresh):
    a, b = lineup(a_hero), lineup(b_hero)
    args = ["--a", a, "--b", b] + extra
    key = hashlib.md5(json.dumps([args, n, seed]).encode()).hexdigest()[:16]
    os.makedirs(CACHE, exist_ok=True)
    path = os.path.join(CACHE, key + ".json")
    if os.path.exists(path) and not fresh:
        return json.load(open(path))
    rows = simpar.run(args, n, seed=seed)
    rounds = [rd for r in rows for rd in r.get("rounds", [])]
    rw = sum(1 for rd in rounds if rd.get("winner") == 0)
    mw = sum(1 for r in rows if r["winner"] == 0)
    per = [[sum(1 for rd in r.get("rounds", []) if rd.get("winner") == 0), len(r.get("rounds", []))] for r in rows]
    res = {"a": a, "b": b, "rounds": len(rounds), "rw": rw, "maps": len(rows), "mw": mw, "per": per}
    json.dump(res, open(path, "w"))
    return res


def rate(c):
    if c["a"] == c["b"]:
        return 0.5   # mirror lineups with alternating sides: 50% by symmetry, the sample is only noise
    return c["rw"] / max(c["rounds"], 1)


def var(c):
    """variance of the round win rate, clustered by map (rounds of one map are correlated)"""
    if c["a"] == c["b"]:
        return 0.0
    p, N = rate(c), max(c["rounds"], 1)
    return sum((w - p * k) ** 2 for w, k in c["per"]) / (N * N)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("-n", type=int, default=200)
    ap.add_argument("--seed", type=int, default=5000)
    ap.add_argument("--fresh", action="store_true")
    ap.add_argument("--only", default="")
    ap.add_argument("--extra", default="")
    o = ap.parse_args()
    extra = o.extra.split() if o.extra else []
    ids = o.only.split(",") if o.only else list(PAIRS)
    for pid in ids:
        X, X0, Z, Z0, what = PAIRS[pid]
        c = {k: cell(a, b, o.n, o.seed, extra, o.fresh) for k, (a, b) in
             {"xz": (X, Z), "x0z": (X0, Z), "xz0": (X, Z0), "x0z0": (X0, Z0)}.items()}
        e = (rate(c["xz"]) - rate(c["x0z"])) - (rate(c["xz0"]) - rate(c["x0z0"]))
        se = math.sqrt(sum(var(v) for v in c.values()))
        print("%s %-22s 对位效果 %+5.1f 个百分点 [%+.1f, %+.1f]  | 回合胜率 X对Z %.1f  X0对Z %.1f  X对Z0 %.1f  X0对Z0 %.1f" % (
            pid, what, 100 * e, 100 * (e - 1.96 * se), 100 * (e + 1.96 * se),
            100 * rate(c["xz"]), 100 * rate(c["x0z"]), 100 * rate(c["xz0"]), 100 * rate(c["x0z0"])), flush=True)


if __name__ == "__main__":
    main()
