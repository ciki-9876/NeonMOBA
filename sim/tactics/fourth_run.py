"""R4 matched comparison. Score only after all jobs have been validated."""
from collections import Counter
from concurrent.futures import ThreadPoolExecutor, as_completed
from pathlib import Path
import argparse
import json
import random
import subprocess

import balanced
from cohorts import POOLS, schedule
from draw import TANK, CARRY, SUPPORT, MAPS
from reserve import pairings
from run import ROOT
from skills import fixtures, POOLS as DRILLS
from snapshot_guard import lock, sources, digest

ARMS = ("coach_00","r4")
BASE = 68400000


def matches(row):
    if row["swap"]:
        return pairings(row)
    return {frozenset((tuple(row["a"]),tuple(row["b"])))}


def excluded():
    seen = {p for name in POOLS for row in schedule(name) for p in matches(row)}
    seen.update(frozenset((tuple(r["a"]),tuple(r["b"]))) for name in DRILLS for r in fixtures(name))
    seen.update(p for row in balanced.draw() for p in matches(row))
    return seen


def draw():
    seen = excluded()
    rng = random.Random(BASE)
    result = []
    blade = CARRY.index("blade")
    for m,mid in enumerate(MAPS):
        # 16 complete rotations plus four positions. Rotate the extra slots
        # between maps. For the blade probe use the ranged carry otherwise
        # omitted because the opposition already fields blade.
        for block in range(17):
            offset = (1,-1,2,-2)[(block+m)%4]
            ids = [(i+(m*2 if block==16 else 0))%6 for i in range(4 if block==16 else 6)]
            for attempt in range(20000):
                ta,tb,sa,sb = (rng.sample(t,6) for t in (TANK,TANK,SUPPORT,SUPPORT))
                if any(ta[i]==tb[i] or sa[i]==sb[i] for i in ids):
                    continue
                batch,local = [],set()
                for ix,i in enumerate(ids):
                    j = (i+offset)%6
                    swap = None if j==blade else (CARRY[(i-offset)%6] if i==blade else "blade")
                    row = dict(map=mid,seed=BASE+1000*m+6*block+ix,
                               a=[ta[i],CARRY[i],sa[i]],b=[tb[i],CARRY[j],sb[i]],swap=swap)
                    pairs = matches(row)
                    if not pairs.isdisjoint(seen) or not pairs.isdisjoint(local):
                        break
                    batch.append(row)
                    local.update(pairs)
                if len(batch)==len(ids):
                    result.extend(batch)
                    seen.update(local)
                    break
            else:
                raise RuntimeError("Could not balance "+mid)
    verify(result)
    return result


def verify(rows):
    if len(rows)!=500 or len({r["seed"] for r in rows})!=500:
        raise ValueError("Wrong sample size or duplicate seeds")
    for mid in MAPS:
        specs = [r for r in rows if r["map"]==mid]
        if len(specs)!=100:
            raise ValueError(mid)
        for side in ("a","b"):
            counts = Counter(h for r in specs for h in r[side])
            if any(counts[h] not in (16,17) for h in TANK+CARRY+SUPPORT):
                raise ValueError("Unbalanced heroes")
        ranged = Counter()
        for r in specs:
            if len(set(r["a"]+r["b"]))!=6:
                raise ValueError("Duplicate hero")
            if r["b"][1]=="blade":
                if r["swap"] is not None:
                    raise ValueError("No legal melee swap")
                continue
            if r["swap"] in r["a"]+r["b"] or "blade" not in (r["swap"],r["a"][1]):
                raise ValueError("Bad probe")
            ranged[r["swap"] if r["a"][1]=="blade" else r["a"][1]] += 1
        if any(ranged[h] not in (16,17) for h in CARRY if h!="blade"):
            raise ValueError("Unbalanced probe")


def main():
    import msvcrt
    parser = argparse.ArgumentParser()
    parser.add_argument("out",type=Path)
    parser.add_argument("godot",type=Path)
    parser.add_argument("--jobs",type=int,choices=range(1,15),default=10)
    args = parser.parse_args()
    out = args.out.resolve()
    out.mkdir(parents=True,exist_ok=True)
    engine = args.godot.resolve()
    version = subprocess.check_output([engine,"--version"],text=True).strip()
    if version!="4.7.stable.official.5b4e0cb0f":
        raise ValueError(version)
    rows = draw()
    record = dict(engine=version, binaries={p.name:digest(p) for p in engine.parent.glob("*.exe")},
                  sources=sources(ROOT),roster=rows,policies=list(ARMS),
                  endpoints=[["charge","遇袭","adjust"],["rails","停推","adjust"],["all","失员","adjust"]],
                  scoring="grade.evaluate + score_v2.observed, by map and paired seed")
    with out.with_suffix(".lck").open("a+b") as guard:
        guard.seek(0)
        msvcrt.locking(guard.fileno(),msvcrt.LK_NBLCK,1)
        lock(out,record)
        for tag in ARMS:
            (out/tag).mkdir(exist_ok=True)
        results = []
        with ThreadPoolExecutor(args.jobs) as pool, (out/"progress.jsonl").open("a",encoding="utf8") as log:
            tasks = [pool.submit(balanced.execute,out,engine,row,tag)
                     for row in sorted(rows,key=lambda r:r["seed"]%1000) for tag in ARMS]
            try:
                for job in as_completed(tasks):
                    event = job.result()
                    print(json.dumps(event),file=log,flush=True)
                    results.append(event)
                    if len(results)%20==0:
                        print(len(results),"/",len(tasks),flush=True)
            finally:
                for job in tasks:
                    job.cancel()
        if sources(ROOT)!=record["sources"]:
            raise ValueError("Source drift")
        (out/"results.json").write_text(json.dumps(sorted(results,key=lambda r:(r["seed"],r["tag"])),indent=1))
        print("Complete",len(results),"pairs",flush=True)


if __name__=="__main__":
    main()
