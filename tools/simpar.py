#!/usr/bin/env python3
"""Parallel batch simulator (D37): splits N matches of sim/sim_cli.gd over several godot processes, merges the
results and prints the win rate with a 95% confidence interval (Wilson) plus the per-team metrics.

usage (from the project root):
  python3 tools/simpar.py -n 200 [-j 4] [--seed 1000] [--name label] [--json out.json] -- <sim_cli options>
  e.g. python3 tools/simpar.py -n 200 -- --mirror --attr_a 13 --attr_b 11

As a library: `from simpar import run, summary` (tools/run_curves.py uses it).
Seeds: match i uses seed (seed + i), whatever the split, so a batch gives the same result for any -j.
Chunks have an even size so sim_cli's side alternation (by seed parity) stays balanced.
"""
import argparse, json, math, os, subprocess, sys, tempfile, time
from concurrent.futures import ThreadPoolExecutor

GODOT = os.environ.get("GODOT", "godot")
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def _chunk(args, seed, n, timeout):
    fd, out = tempfile.mkstemp(suffix=".jsonl")
    os.close(fd)
    home = tempfile.mkdtemp(prefix="simpar_")      # own user:// per process
    env = dict(os.environ, XDG_DATA_HOME=home)
    cmd = [GODOT, "--headless", "--script", "res://sim/sim_cli.gd", "--", "--quiet",
           "--games", str(n), "--seed", str(seed), "--out", out] + list(args)
    p = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, timeout=timeout, env=env)
    rows = []
    try:
        with open(out) as f:
            rows = [json.loads(l) for l in f if l.strip()]
    finally:
        os.remove(out)
    if "SCRIPT ERROR" in p.stdout + p.stderr:
        sys.stderr.write("SCRIPT ERROR in chunk seed=%d:\n%s\n" % (seed, (p.stdout + p.stderr)[-2000:]))
    if len(rows) != n:
        raise RuntimeError("chunk seed=%d: expected %d matches, got %d\n%s" % (seed, n, len(rows), p.stderr[-1500:]))
    return rows


def run(args, n=200, jobs=None, seed=1000, chunk=None, timeout=1800):
    """Play n matches with these sim_cli options; returns the list of match dicts (in seed order)."""
    jobs = jobs or min(os.cpu_count() or 2, 8)
    if chunk is None:
        chunk = max(2, math.ceil(n / (jobs * 2)))   # ~2 chunks per worker evens out slow matches
    chunk += chunk % 2
    parts = []
    s = 0
    while s < n:
        k = min(chunk, n - s)
        parts.append((seed + s, k))
        s += k
    with ThreadPoolExecutor(max_workers=jobs) as ex:
        res = list(ex.map(lambda p: _chunk(args, p[0], p[1], timeout), parts))
    return [r for part in res for r in part]


def wilson(w, n, z=1.96):
    if n == 0:
        return (0.0, 0.0, 0.0)
    p = w / n
    d = 1 + z * z / n
    c = (p + z * z / (2 * n)) / d
    h = z * math.sqrt(p * (1 - p) / n + z * z / (4 * n * n)) / d
    return (100 * p, 100 * (c - h), 100 * (c + h))


def team_stats(rows, team):
    agg = {}
    for r in rows:
        for h in r["heroes"]:
            if h["team"] == team:
                for k, v in h["stats"].items():
                    agg[k] = agg.get(k, 0.0) + v
    g = max(len(rows), 1)
    return {
        "shot_acc": 100 * agg.get("shot_hit", 0) / max(agg.get("shot_fired", 0), 1),
        "atk_acc": 100 * agg.get("atk_hit", 0) / max(agg.get("atk_fired", 0), 1),
        "dodge": 100 * agg.get("dodge_try", 0) / max(agg.get("dodge_seen", 0), 1),
        "dmg": agg.get("dmg_hero", 0) / g,
        "taken": agg.get("dmg_taken", 0) / g,
        "core": agg.get("core_time", 0) / g,
        "focus": 100 * agg.get("focus_dmg", 0) / max(agg.get("dmg_hero", 0), 1),
    }


def summary(rows):
    w = sum(1 for r in rows if r["winner"] == 0)
    l = sum(1 for r in rows if r["winner"] == 1)
    rounds = [rd for r in rows for rd in r.get("rounds", [])]
    rw = sum(1 for rd in rounds if rd.get("winner") == 0 and True)
    cap = sum(1 for rd in rounds if "占领" in str(rd.get("reason", "")))
    p, lo, hi = wilson(w, w + l)
    return {"games": len(rows), "wins": w, "losses": l, "win": p, "lo": lo, "hi": hi,
            "round_win": 100.0 * sum(1 for r in rows for rd in r.get("rounds", []) if rd.get("winner") == 0) / max(len(rounds), 1),
            "capture_pct": 100.0 * cap / max(len(rounds), 1),
            "len": sum(r["time"] for r in rows) / max(len(rows), 1),
            "a": team_stats(rows, 0), "b": team_stats(rows, 1)}


def line(name, s):
    a, b = s["a"], s["b"]
    return ("%-26s A %5.1f%% [%4.1f–%4.1f] (%d:%d)  回合 %4.1f%%  占领 %3.0f%% | 命中 %2.0f/%2.0f  躲避 %2.0f/%2.0f  "
            "伤害 %5.0f/%5.0f  集火 %2.0f/%2.0f%%" % (name, s["win"], s["lo"], s["hi"], s["wins"], s["losses"], s["round_win"],
                                               s["capture_pct"], a["atk_acc"], b["atk_acc"], a["dodge"], b["dodge"],
                                               a["dmg"], b["dmg"], a["focus"], b["focus"]))


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("-n", type=int, default=200)
    ap.add_argument("-j", type=int, default=None)
    ap.add_argument("--seed", type=int, default=1000)
    ap.add_argument("--name", default="batch")
    ap.add_argument("--json", default="")
    ap.add_argument("--rows", default="", help="also write every match (one JSON per line) to this file")
    ap.add_argument("rest", nargs=argparse.REMAINDER)
    o = ap.parse_args()
    args = o.rest[1:] if o.rest[:1] == ["--"] else o.rest
    t0 = time.time()
    rows = run(args, o.n, o.j, o.seed)
    s = summary(rows)
    print(line(o.name, s))
    print("  %d 局，%.0f 秒（%d 进程）" % (len(rows), time.time() - t0, o.j or min(os.cpu_count() or 2, 8)))
    if o.rows:
        with open(o.rows, "w") as f:
            for r in rows:
                f.write(json.dumps(r, ensure_ascii=False) + "\n")
    if o.json:
        with open(o.json, "w") as f:
            json.dump({"name": o.name, "args": args, **s}, f, ensure_ascii=False, indent=1)


if __name__ == "__main__":
    main()
