#!/usr/bin/env python3
"""D7: hero and item balance from sim_cli --out batches (one JSON object per map).

  python3 tools/balance_report.py r1.jsonl [r2.jsonl ...]

Hero win rate counts each appearance; a hero on both sides of the same map (mirror) is left out of its own rate.
Prints the 95% interval (Wilson), damage / taken / heal per map, skill casts per map, and per item: how many heroes
finished with it and their win rate. Also the round endings.
"""
import json, math, sys, collections


def wilson(w, n, z=1.96):
    if n == 0:
        return (0.0, 0.0)
    p = w / n
    d = 1 + z * z / n
    c = (p + z * z / (2 * n)) / d
    h = z * math.sqrt(p * (1 - p) / n + z * z / (4 * n * n)) / d
    return (c - h, c + h)


def main(paths):
    rows = []
    for p in paths:
        rows += [json.loads(l) for l in open(p) if l.strip()]
    H = collections.defaultdict(collections.Counter)
    I = collections.defaultdict(collections.Counter)
    ends = collections.Counter()
    for r in rows:
        ids = [[h["id"] for h in r["heroes"] if h["team"] == t] for t in (0, 1)]
        for rd in r.get("rounds", []):
            ends[rd.get("reason", "?")] += 1
        for h in r["heroes"]:
            won = h["team"] == r["winner"]
            for it in set(h.get("items", [])):
                I[it]["n"] += 1
                I[it]["w"] += won
            if h["id"] in ids[1 - h["team"]]:
                continue
            a = H[h["id"]]
            a["n"] += 1
            a["w"] += won
            a["k"] += h["k"]; a["d"] += h["d"]; a["a"] += h["a"]; a["heal"] += h["heal"]
            st = h["stats"]
            a["dmg"] += st.get("dmg_hero", 0); a["taken"] += st.get("dmg_taken", 0)
            for s in "wqer":
                a["c" + s] += st.get("cast_" + s, 0)
    print("maps %d" % len(rows))
    print("%-12s %4s %5s %13s %5s %5s %5s %6s %6s %5s  casts w/q/r" % ("hero", "n", "win", "95%", "k", "d", "a", "dmg", "taken", "heal"))
    for hid, a in sorted(H.items(), key=lambda x: -x[1]["w"] / max(1, x[1]["n"])):
        n = a["n"]
        lo, hi = wilson(a["w"], n)
        print("%-12s %4d %4.0f%% %5.0f%%–%3.0f%% %5.1f %5.1f %5.1f %6.0f %6.0f %5.0f  %.1f/%.1f/%.1f" % (
            hid, n, 100 * a["w"] / n, 100 * lo, 100 * hi, a["k"] / n, a["d"] / n, a["a"] / n, a["dmg"] / n, a["taken"] / n,
            a["heal"] / n, a["cw"] / n, a["cq"] / n, a["cr"] / n))
    heroes = sum(len(r["heroes"]) for r in rows)
    print("\nitems (share of heroes ending with it, their win rate)")
    for it, a in sorted(I.items(), key=lambda x: -x[1]["n"]):
        print("  %-10s %4.0f%%  win %3.0f%%" % (it, 100 * a["n"] / heroes, 100 * a["w"] / a["n"]))
    tot = sum(ends.values())
    print("\nround endings: " + ", ".join("%s %d%%" % (k, round(100 * v / tot)) for k, v in ends.most_common()))
    print("rounds/map %.1f, kills/round %.2f" % (tot / len(rows), sum(sum(r["kills"]) for r in rows) / tot))


if __name__ == "__main__":
    main(sys.argv[1:])
