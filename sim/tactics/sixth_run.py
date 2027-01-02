"""R6 matched comparison. Score only after all jobs have been validated."""
from concurrent.futures import ThreadPoolExecutor, as_completed
from pathlib import Path
import argparse
import json
import random
import subprocess

import balanced
import fourth_run
import fifth_run
from fourth_run import matches, verify
from draw import TANK, CARRY, SUPPORT, MAPS
from run import ROOT
from snapshot_guard import lock, sources, digest

ARMS = ("r4","r5","r6")
BASE = 68600000


# Select only from R5. Do not filter on success, winner or the new policy.
BRANCHES = {
    "zone":dict(trigger="first loss with survivors and six seconds in this quarter",
                policies=["r5","adaptive","edge","rally","withdraw"]),
    "charge":dict(trigger="first eligible escort reassignment, any outcome",
                  policies=["r5","adaptive","screen"]),
    "diagnostic":"first graded zone loss requiring a new assignment, any outcome",
    "window":6,
}


def draw():
    seen = fourth_run.excluded()
    seen.update(p for row in fourth_run.draw() for p in matches(row))
    seen.update(p for row in fifth_run.draw() for p in matches(row))
    rng = random.Random(BASE)
    result = []
    for m,mid in enumerate(MAPS):
        # 16 complete rotations plus four positions. Rotate the extra slots
        # between maps. For the blade probe use the ranged carry otherwise
        # omitted because the opposition already fields blade.
        for block in range(17):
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
                    row = dict(map=mid,seed=BASE+1000*m+6*block+ix,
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
    verify(result)
    return result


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
                  endpoints={"charge":["win","delivered_per_min","midfield","convoy"],
                             "zone":["win","loss","followup","control"],"all":["loss","adjust","win"]},
                  comparisons=["r6 - r5","r6 - r4"],
                  branches=BRANCHES,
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
