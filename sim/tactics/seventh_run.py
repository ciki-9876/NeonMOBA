"""Reproduce the paired R7 simulation using only this checkout and a Godot executable."""
import argparse
from concurrent.futures import ThreadPoolExecutor, as_completed
import hashlib
import json
from pathlib import Path
import random
import shutil
import subprocess

import balanced
import fourth_run
import fifth_run
import sixth_run
from draw import TANK, CARRY, SUPPORT, MAPS
from fourth_run import matches, verify
from grade import Frame, evaluate, adaptation
from paired import paired
from report import MODE, bootstrap, ratio, write_csv
from run import ROOT, read, validate
from score_v2 import observed
from search import assess
from snapshot_guard import lock, sources, digest

BASE = 68700000
ARMS = ("old", "r6", "r7_final")
PINS = {
    "blind": "0ff2d6110c2858265451366316ccd38fe9b9144d5d2a47e4f6b24492f12bacad",
    "reserve": "01c33491b0e0e942088f8d22e8adc4ad0891dda3726db8d50a0791db0f741f47",
}


def draw(base=BASE,skip=(),blocks=17):
    seen = fourth_run.excluded()
    seen.update(p for row in fourth_run.draw() for p in matches(row))
    seen.update(p for row in fifth_run.draw() for p in matches(row))
    seen.update(p for row in sixth_run.draw() for p in matches(row))
    seen.update(p for row in skip for p in matches(row))
    rng = random.Random(base)
    result = []
    for m,mid in enumerate(MAPS):
        # 16 complete rotations plus four positions. Rotate the extra slots
        # between maps. For the blade probe use the ranged carry otherwise
        # omitted because the opposition already fields blade.
        for block in range(blocks):
            offset = (1,-1,2,-2)[(block+m)%4]
            carries = rng.sample(CARRY,6) if block<16 else CARRY
            blade = carries.index('blade')
            ids = [(i+(m*2 if block==16 else 0))%6 for i in range(4 if block==16 else 6)]
            # The remaining blade pairings are sparse. Search the legal
            # rows directly, backtracking on the hero quotas within a block.
            from itertools import product
            pools = []
            for ix,i in enumerate(ids):
                j = (i+offset)%6
                swap = None if j==blade else (carries[(i-offset)%6] if i==blade else "blade")
                candidates = []
                for ta,tb,sa,sb in product(TANK,TANK,SUPPORT,SUPPORT):
                    if ta==tb or sa==sb:
                        continue
                    row = dict(map=mid,seed=base+1000*m+6*block+ix,
                               a=[ta,carries[i],sa],b=[tb,carries[j],sb],swap=swap)
                    pairs = matches(row)
                    if pairs.isdisjoint(seen):
                        candidates.append((row,pairs))
                rng.shuffle(candidates)
                pools.append(candidates)
            batch = [None]*len(ids)
            order = sorted(range(len(pools)),key=lambda ix:len(pools[ix]))
            def fill(n,used_a,used_b,local):
                if n==len(order):
                    seen.update(local)
                    return True
                ix=order[n]
                for row,pairs in pools[ix]:
                    if not used_a.isdisjoint(row["a"]) or not used_b.isdisjoint(row["b"]) or not local.isdisjoint(pairs):
                        continue
                    batch[ix]=row
                    if fill(n+1,used_a.union(row["a"]),used_b.union(row["b"]),local|pairs):
                        return True
                return False
            if not fill(0,set(),set(),set()):
                raise RuntimeError("Could not balance "+mid)
            result.extend(batch)
    if blocks==17: verify(result)
    return result


def schedule(pool):
    rows = draw()
    if pool == "reserve":
        confirm = draw(BASE + 100000, rows, 5)
        rows = draw(BASE + 200000, rows + confirm)
    encoded = json.dumps(rows, sort_keys=True, separators=(",", ":")).encode()
    if hashlib.sha256(encoded).hexdigest() != PINS[pool]:
        raise ValueError("The roster differs from the frozen schedule. Check Python and input versions.")
    return rows


def measure(folder, spec, tag):
    """Return one cluster. Never count the legal carry probe as a third win."""
    path = folder/tag/str(spec["seed"])
    batch = read(path.with_suffix(".jsonl.gz"))
    jobs = balanced.jobs(spec, tag)
    validate(batch, jobs)
    mode = MODE[spec["map"]]
    if any(game["mode"] != mode for game in batch):
        raise ValueError("Unexpected game mode")
    if json.loads((path/"jobs.json").read_bytes()) != jobs or b"ERROR:" in (path/"engine.log").read_bytes():
        raise ValueError("Invalid engine record: " + str(path))
    views = [[Frame(x, j["side"]) for x in g["frames"]] for g, j in zip(batch, jobs, strict=True)]
    adapt = adaptation(views[0], views[2])[0] if spec["swap"] else None
    results = batch[:2]
    row = dict(win=[sum(g["winner"] == side for side, g in enumerate(results)), 2],
               left=[sum(g["winner"] == 0 for g in results), 2],
               adapt=[int(adapt or 0), int(adapt is not None)])
    for prefix in ("", "v1_"):
        graded = []
        for fs in views[:2]:
            graded.extend(evaluate(mode, fs)[1] if prefix else evaluate(mode, fs, observed)[1])
        for metric in ("choice", "execute", "adjust"):
            row[prefix + metric] = ratio(graded, metric)
    teams = [dict(quantity=0, ticks=0), dict(quantity=0, ticks=0)]
    for i, game in enumerate(results):
        for k in (0, 1):
            teams[k]["quantity"] += game["total"][i ^ k][0]
            teams[k]["ticks"] += game["live"]
    return row, teams


def report(folder, roster, *, inputs=None):
    """Compute both event clocks. External audits may store the arms separately."""
    roots = inputs if inputs is not None else {tag: folder for tag in ARMS}
    groups = {t: {m: {} for m in MAPS} for t in ARMS}
    totals = {t: {} for t in ARMS}
    for spec in roster:
        mid, seed = spec["map"], spec["seed"]
        for t in ARMS:
            if seed in groups[t][mid]:
                raise ValueError("Duplicate roster entry")
            row, value = measure(roots[t], spec, t)
            groups[t][mid][seed] = row
            row["delta"] = [row["win"][0] - groups["old"][mid][seed]["win"][0], 2]
            current = totals[t].setdefault(mid, {"teams": [dict(quantity=0, ticks=0) for _ in range(2)]})
            for dst, src in zip(current["teams"], value, strict=True):
                for k in src:
                    dst[k] += src[k]
    output = {}
    for clock in ("observed", "v1"):
        books = {}
        for t in ARMS:
            table = {m: [] for m in MAPS}
            for m in MAPS:
                for data in groups[t][m].values():
                    row = data.copy()
                    if clock == "v1":
                        for metric in ("choice", "execute", "adjust"):
                            row[metric] = row["v1_" + metric]
                    table[m].append(row)
            books[t] = dict(stats=bootstrap(table), totals=totals[t])
        test = assess(books["r7_final"], books["r6"], books["old"])
        output[clock] = dict(books=books, assessment=test)
        print(clock, "automatic checks:", test["miss"] or "passed")
    for ref in ("old", "r6"):
        write_csv(folder/("paired-" + ref + ".csv"), list(paired(groups[ref], groups["r7_final"])))
    (folder/"summary.json").write_text(json.dumps(output, indent=1), encoding="utf8")
    return all(not result["assessment"]["miss"] for result in output.values())


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--godot", default="godot")
    ap.add_argument("--pool", choices=tuple(PINS), default="blind")
    ap.add_argument("--out", type=Path, help="Use an empty directory outside the project or under .godot")
    ap.add_argument("--jobs", type=int, default=2, choices=range(1, 17))
    group = ap.add_mutually_exclusive_group()
    group.add_argument("--full", action="store_true", help="Run three arms on each of the 500 paired seeds")
    group.add_argument("--roster-only", action="store_true", help="Write the full roster for watch.py")
    args = ap.parse_args()
    mode = "roster" if args.roster_only else "full" if args.full else "smoke"
    dst = (args.out or ROOT/".godot"/("r7-" + args.pool + "-" + mode)).resolve()
    if dst.is_relative_to(ROOT) and not dst.is_relative_to(ROOT/".godot"):
        ap.error("Place output outside this checkout or under its .godot directory")
    rows = balanced.draw() if mode == "smoke" else schedule(args.pool)
    dst.mkdir(parents=True, exist_ok=True)
    if args.roster_only:
        path = dst/"roster.json"
        if path.exists() and json.loads(path.read_bytes()) != rows:
            raise ValueError("Refusing to replace another roster")
        path.write_text(json.dumps(rows, indent=1), encoding="utf8")
        print(path)
        return
    binary = shutil.which(args.godot)
    if not binary:
        ap.error("Pass a Godot executable with --godot")
    engine = Path(binary).resolve()
    version = subprocess.check_output([engine, "--version"], text=True).strip()
    if not version.startswith("4.7."):
        ap.error("Expected Godot 4.7.x, got " + version)
    if not args.full:
        rows = [next(r for r in rows if r["map"] == m and r["swap"]) for m in MAPS]
    state = sources(ROOT)
    lock(dst, dict(version=version, binary=digest(engine), sources=state,
                   roster=rows, policies=list(ARMS), mode=mode, pool=args.pool))
    for arm in ARMS:
        (dst/arm).mkdir(exist_ok=True)
    with ThreadPoolExecutor(args.jobs) as pool:
        tasks = [pool.submit(balanced.execute, dst, engine, spec, arm) for spec in rows for arm in ARMS]
        for i, task in enumerate(as_completed(tasks), 1):
            task.result()
            if i % 25 == 0 or i == len(tasks):
                print(i, "/", len(tasks), "pairs", flush=True)
    if sources(ROOT) != state or digest(engine) != json.loads((dst/"inputs.json").read_bytes())["binary"]:
        raise ValueError("Changed project or engine")
    if args.full:
        if not report(dst, rows):
            raise SystemExit(1)
    else:
        for spec in rows:
            for arm in ARMS:
                measure(dst, spec, arm)
        print("Five-map smoke passed. No acceptance claim.")
    print(dst)


if __name__ == "__main__":
    main()
