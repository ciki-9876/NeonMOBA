"""Independent post-fix pilot. Every hero appears twice per side per map."""
import argparse
from collections import Counter
from concurrent.futures import ThreadPoolExecutor, as_completed
import json
from pathlib import Path
import random
import subprocess
from types import SimpleNamespace

from cohorts import POOLS, schedule
from draw import TANK, CARRY, SUPPORT, MAPS
from reserve import pairings
from run import read, run_jobs, ROOT
from skills import fixtures, POOLS as DRILLS
from snapshot_guard import lock, sources, digest

ARMS = ("old","follow","coach_00")


def draw():
    seen = {p for name in POOLS for row in schedule(name) for p in pairings(row)}
    seen.update(frozenset((tuple(r["a"]),tuple(r["b"]))) for name in DRILLS for r in fixtures(name))
    rng = random.Random(68300000)
    result = []
    blade = CARRY.index("blade")
    for m,mid in enumerate(MAPS):
        # Opposing offsets let blade face two different ranged carries. On the
        # swap, use the other ranged carry so all five get two probes per map.
        for block,offset in enumerate((m%2+1,-(m%2+1))):
            for attempt in range(20000):
                ta,tb,sa,sb = (rng.sample(t,6) for t in (TANK,TANK,SUPPORT,SUPPORT))
                if any(ta[i]==tb[i] or sa[i]==sb[i] for i in range(6)):
                    continue
                batch,local = [],set()
                for i in range(6):
                    j = (i+offset)%6
                    swap = None if j==blade else (CARRY[(i-offset)%6] if i==blade else "blade")
                    row = dict(map=mid,seed=68300000+1000*m+6*block+i,
                               a=[ta[i],CARRY[i],sa[i]],b=[tb[i],CARRY[j],sb[i]],swap=swap)
                    pairs = pairings(row) if swap else {frozenset((tuple(row["a"]),tuple(row["b"])))}
                    if not pairs.isdisjoint(seen|local):
                        break
                    batch.append(row)
                    local.update(pairs)
                if len(batch)==6:
                    result.extend(batch)
                    seen.update(local)
                    break
            else:
                raise RuntimeError("Could not balance "+mid)
    verify(result)
    return result


def verify(rows):
    if len(rows)!=60 or len({r["seed"] for r in rows})!=60:
        raise ValueError("Incorrect sample size or duplicate seeds")
    for mid in MAPS:
        specs = [r for r in rows if r["map"]==mid]
        for side in ("a","b"):
            if Counter(h for r in specs for h in r[side]) != Counter((TANK+CARRY+SUPPORT)*2):
                raise ValueError("Unbalanced heroes")
        ranged = []
        for r in specs:
            if len(set(r["a"]+r["b"]))!=6:
                raise ValueError("Duplicate hero")
            if r["b"][1]=="blade":
                if r["swap"] is not None:
                    raise ValueError("No legal melee swap")
                continue
            if r["swap"] in r["a"]+r["b"] or "blade" not in (r["swap"],r["a"][1]):
                raise ValueError("Bad probe")
            ranged.append(r["swap"] if r["a"][1]=="blade" else r["a"][1])
        if Counter(ranged)!=Counter([h for h in CARRY if h!="blade"]*2):
            raise ValueError("Unbalanced probe")


def jobs(spec,tag):
    tasks = [dict(spec,policy=tag,side=i,probe=False) for i in (0,1)]
    if spec["swap"]:
        tasks.append(dict(spec,policy=tag,side=0,probe=True))
    return tasks


def execute(out,godot,spec,tag):
    args = SimpleNamespace(out=out/tag,godot=godot)
    p = args.out/str(spec["seed"])
    expected = jobs(spec,tag)
    if (p/"engine.log").exists() and "ERROR:" in (p/"engine.log").read_text(encoding="utf8",errors="replace"):
        raise ValueError("Failed evidence retained: "+str(p))
    elapsed = run_jobs(args,spec["seed"],expected)
    data = read(p.with_suffix(".jsonl.gz"))
    wins = sum(int(g["winner"]==i) for i,g in enumerate(data[:2]))
    return dict(tag=tag,seed=spec["seed"],map=spec["map"],wins=wins,seconds=elapsed)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("out",type=Path)
    parser.add_argument("godot",type=Path)
    parser.add_argument("--jobs",type=int,choices=range(1,9),default=4)
    args = parser.parse_args()
    out = args.out.resolve()
    out.mkdir(parents=True,exist_ok=True)
    engine = args.godot.resolve()
    version = subprocess.check_output([engine,"--version"],text=True).strip()
    if version!="4.7.stable.official.5b4e0cb0f":
        raise ValueError(version)
    rows = draw()
    record = dict(engine=version, binaries={p.name:digest(p) for p in engine.parent.glob("*.exe")},
                  sources=sources(ROOT),roster=rows,policies=list(ARMS),pilot=True)
    import msvcrt
    with out.with_suffix(".lck").open("a+b") as guard:
        guard.seek(0)
        msvcrt.locking(guard.fileno(),msvcrt.LK_NBLCK,1)
        lock(out,record)
        for tag in ARMS:
            (out/tag).mkdir(exist_ok=True)
        results = []
        with ThreadPoolExecutor(args.jobs) as pool, (out/"progress.jsonl").open("a",encoding="utf8") as log:
            tasks = [pool.submit(execute,out,engine,row,tag)
                     for row in sorted(rows,key=lambda r:r["seed"]%1000) for tag in ARMS]
            try:
                for job in as_completed(tasks):
                    event = job.result()
                    print(json.dumps(event),file=log,flush=True)
                    results.append(event)
                    if len(results)%10==0:
                        print(len(results),"/",len(tasks),flush=True)
            finally:
                for job in tasks:
                    job.cancel()
        if sources(ROOT)!=record["sources"]:
            raise ValueError("Pilot source drift")
        (out/"results.json").write_text(json.dumps(sorted(results,key=lambda r:(r["seed"],r["tag"])),indent=1))
        print("Complete",len(results),"pairs",flush=True)


if __name__=="__main__":
    main()
