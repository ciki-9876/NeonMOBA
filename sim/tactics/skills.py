"""Paired action probes on controlled, visible live situations. Not a match sampler."""
import argparse
import concurrent.futures
from collections import defaultdict
import csv
import gzip
import hashlib
import json
import os
from pathlib import Path
import random
import statistics
import subprocess
import time
from draw import MAPS,TANK,CARRY,SUPPORT
from run import HERE,ROOT,read
from report import write_csv

ATTR = "reaction mechanics awareness decision teamwork composure calm order".split()
TECH = "mastery band ult escape combo ceiling".split()
LEVELS = {**{k:[2,11,19] for k in ATTR}, **{k:[0,50,100] for k in TECH},
          "style":[-1,0,1],"advice":[0,1]}
LEVELS["ceiling"] = [0,20,50,80,100]
LOWER = set("reaction mechanics composure order mastery ult escape ceiling style".split())
GROUPS = (TANK,CARRY,SUPPORT)
POOLS = dict(dry=(70200000,2),study=(70300000,20),verify=(70400000,20))


def fixtures(pool):
    base,n = POOLS[pool]
    for slot,group in enumerate(GROUPS):
        for k,hid in enumerate(group):
            for i in range(n):
                seed = base+slot*100000+k*1000+i
                a = [lst[(k+(i+1)*(s-slot))%6] for s,lst in enumerate(GROUPS)]
                b = [lst[(lst.index(a[s])+1+i%5)%6] for s,lst in enumerate(GROUPS)]
                assert a[slot]==hid and len(set(a+b))==6
                yield dict(a=a,b=b,slot=slot,seed=seed,map=MAPS[(k+i+slot)%5],repeat=i)


def collect(args, spec, slot):
    tmp = args.out/str(slot)
    tmp.mkdir(exist_ok=True)
    inp,dst,log = tmp/"job.json",tmp/"raw.part",tmp/"engine.log"
    path = args.out/f"{slot}.jsonl.gz"
    if not path.exists():
        inp.write_text(json.dumps(spec))
        env = dict(os.environ,APPDATA=str(tmp),LOCALAPPDATA=str(tmp),XDG_DATA_HOME=str(tmp))
        flags = subprocess.CREATE_NO_WINDOW | subprocess.BELOW_NORMAL_PRIORITY_CLASS if os.name=="nt" else 0
        cmd = [args.godot,"--headless","--path",str(ROOT),"--fixed-fps","60","--script",
               "res://sim/tactics/lessons.gd","--",str(inp),str(dst)]
        with log.open("wb") as sink:
            rc = subprocess.run(cmd,env=env,stdout=sink,stderr=subprocess.STDOUT,timeout=1800,creationflags=flags)
        output = log.read_text(encoding="utf8",errors="replace")
        if rc.returncode or "RESULT OK" not in output or "ERROR:" in output:
            raise RuntimeError(str(log)+"\n"+output[:700])
        temp = tmp/"partial.gz"
        temp.write_bytes(gzip.compress(dst.read_bytes(),mtime=0))
        temp.replace(path)
        dst.unlink()
    rows = read(path)
    if [(r["seed"],r["probe"],r["value"]) for r in rows] != [
            (s["seed"],key,v) for s in spec["rows"] for key,vals in spec["levels"].items() for v in vals]:
        raise ValueError("incomplete action set")
    return rows


def paired(rows,levels,seed=6701,draws=2000):
    # Re-sample a matched low/mid/high tuple, within hero, not 3 unrelated runs.
    keyed = defaultdict(dict)
    for r in rows:
        key = (r["hero"],r["seed"])
        if r["value"] in keyed[key]:
            raise ValueError("duplicate level")
        keyed[key][r["value"]] = r
    values,groups = [],defaultdict(list)
    for (hero,_),data in keyed.items():
        items = [data[v] for v in levels]
        if len({i["lock"] for i in items})!=1:
            raise ValueError("combat state drift")
        vals = [i["result"] for i in items]
        if None in vals:
            if any(x is not None for x in vals):
                raise ValueError("eligibility changed within pair")
            continue
        values.append(vals)
        groups[hero].append(vals[-1]-vals[0])
    if not values:
        return None
    means = [statistics.mean(col) for col in zip(*values)]
    rng = random.Random(seed)
    diffs = sorted(sum(sum(rng.choices(g,k=len(g))) for g in groups.values())/len(values)
                   for _ in range(draws))
    return dict(n=len(values),heroes=len(groups),low=means[0],mid=means[len(means)//2] if len(levels)>2 else "",
                high=means[-1],delta=means[-1]-means[0],lo=diffs[int(draws*.025)],hi=diffs[-1-int(draws*.025)],
                ordered=int(all(a>=b for a,b in zip(means,means[1:])) if rows[0]["probe"] in LOWER else
                            all(a<=b for a,b in zip(means,means[1:]))),series=json.dumps(means))


def summarize(out,rows):
    if not all(r["info"]["pressure"]==(r["probe"]=="composure") for r in rows if r["probe"] in ("calm","composure")):
        raise ValueError("uncontrolled pressure")
    by_key = defaultdict(list)
    for r in rows:
        for group in ("all",r["role"],r["hero"]):
            by_key[r["probe"],group].append(r)
            if r["probe"]=="combo":
                by_key["tags",group].append(dict(r,result=int(r["info"]["read"]) if "read" in r["info"] else None))
            if r["probe"]=="decision":
                by_key["hurt" if r["info"]["hurt"] else "healthy",group].append(r)
            if r["probe"]=="order":
                by_key["timeout",group].append(dict(r,result=int(r["result"]==181)))
    result = []
    for (key,group),items in by_key.items():
        base = dict(tags="combo",hurt="decision",healthy="decision",timeout="order").get(key,key)
        stat = paired(items,LEVELS[base],draws=2000 if group=="all" else 1000)
        if stat:
            result.append(dict(metric=key,group=group,**stat))
    write_csv(out/"effects.csv",result)
    for r in result:
        if r["group"]=="all":
            print(r["metric"],r["n"],*(round(r[k],3) if r[k]!="" else "-" for k in ("low","mid","high","lo","hi")),r["ordered"])


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("policy")
    ap.add_argument("pool",choices=POOLS)
    ap.add_argument("out",type=Path)
    ap.add_argument("--weights",type=Path)
    ap.add_argument("--jobs",type=int,default=5)
    ap.add_argument("--godot",default=os.environ.get("GODOT","godot"))
    args = ap.parse_args()
    args.out = args.out.resolve()
    args.out.mkdir(exist_ok=True,parents=True)
    weights = json.loads(args.weights.read_text()) if args.weights else {}
    rows = list(fixtures(args.pool))
    engine = subprocess.check_output([args.godot,"--version"],text=True).strip()
    names = ["lessons.gd","experiment.gd","response.gd","skills.py"]
    if args.policy!="follow":
        names.append("academy.gd")
    meta = dict(rows=rows,weights=weights,policy=args.policy,levels=LEVELS,engine=engine,pool=args.pool,
                hashes={n:hashlib.sha256((HERE/n).read_bytes().replace(b"\r\n",b"\n")).hexdigest() for n in names})
    manifest = args.out/"manifest.json"
    if manifest.exists() and json.loads(manifest.read_text())!=meta:
        raise ValueError("changed fixture or adapter")
    manifest.write_text(json.dumps(meta,indent=1))
    t = time.perf_counter()
    with concurrent.futures.ThreadPoolExecutor(args.jobs) as ex:
        jobs = [ex.submit(collect,args,dict(meta,rows=rows[i:i+10]),i) for i in range(0,len(rows),10)]
        raw = [r for job in jobs for r in job.result()]
    summarize(args.out,raw)
    print("completed",len(rows),len(raw),round(time.perf_counter()-t,2))


if __name__=="__main__":
    main()
