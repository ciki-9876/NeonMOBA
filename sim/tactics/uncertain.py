"""Post-hoc sensitivity only. Never complete, impute or replace a failed match."""
import argparse
import hashlib
import json
from pathlib import Path
import random

from cohorts import MAPS, schedule
from grade import Frame, adaptation, evaluate, risks
from report import BOOT, MODE, bootstrap, ratio, write_csv
from run import HERE, games, read, validate


def load(path):
    return json.loads(path.read_text(encoding="utf8"))


def arm(src, tag):
    roster = list(schedule("exam"))
    meta = load(src/"manifest.json")
    if (meta["policy"] != tag or meta["pool"] != "exam" or meta["roster"] != roster
            or (src/"quarantine.json").exists()):
        raise ValueError("wrong exam cohort")
    for name, sha in meta["hashes"].items():
        if hashlib.sha256((HERE/name).read_bytes().replace(b"\r\n",b"\n")).hexdigest() != sha:
            raise ValueError("instrumentation drift: "+name)
    for spec in roster:
        seed = spec["seed"]
        p = src/str(seed)
        jobs = games(spec,tag)
        if load(p/"jobs.json") != jobs:
            raise ValueError("unexpected job: "+str(seed))
        log = (p/"engine.log").read_text(encoding="utf8",errors="replace")
        path = p.with_suffix(".jsonl.gz")
        if "ERROR:" in log or "SCRIPT ERROR" in log:
            if path.exists() or not (p/"results.part").is_file():
                raise ValueError("inconsistent error evidence: "+str(seed))
            yield spec,None
            continue
        data = read(path)  # An unstarted or truncated batch is never 'censored'.
        validate(data,jobs)
        if any(g["mode"]!=MODE[spec["map"]] for g in data):
            raise ValueError("wrong map mode")
        yield spec,data


def describe(folder,tag):
    """Diagnostics on clean clusters only. No summary.json or completion marker."""
    target = folder/("audit-"+tag)
    groups = {m:[] for m in MAPS}
    unknown, candidates = [], []
    for spec,data in arm(folder/tag,tag):
        if data is None:
            unknown.append(spec["seed"])
            continue
        events = []
        frames = [Frame(f,0) for f in data[0]["frames"]]
        for side,g in enumerate(data[:2]):
            fs = [Frame(f,1) for f in g["frames"]] if side else frames
            events.extend(evaluate(g["mode"],fs)[1])
            candidates.extend(dict(seed=spec["seed"],side=side,quarter=q,second=t,hero=h)
                              for q,t,h in risks(fs))
        swap,_ = adaptation(frames,[Frame(f,0) for f in data[2]["frames"]])
        row = {k:ratio(events,k) for k in ("choice","execute","adjust")}
        row.update(adapt=[swap or 0,int(swap is not None)],
                   win=[sum(g["winner"]==i for i,g in enumerate(data[:2])),2],
                   left=[sum(g["winner"]==0 for g in data[:2]),2],delta=[0,0])
        groups[spec["map"]].append(row)
    if not unknown or not all(groups.values()):
        raise ValueError("expected partial observations")
    stats = bootstrap(groups)
    for row in stats.values():
        del row["delta"]
    target.mkdir(exist_ok=True)
    info = dict(diagnosticOnly=True,unknown=unknown,observed=stats)
    (target/"partial.json").write_text(json.dumps(info,indent=1))
    (target/"candidates.json").write_text(json.dumps(candidates,indent=1))
    print(tag,"descriptive only",unknown,stats["all"],"retreat probes",len(candidates))


def endpoints(a):
    # Unknown exchange pair can contribute 0..2 wins. A and B keep both sides.
    lo,hi = (0,2) if a is None else (a,a)
    return lo,hi


def contrast(a,b):
    lo,hi = endpoints(a)
    x,y = endpoints(b)
    return lo-y,hi-x


def bands(groups,draws=BOOT):
    """Same stratified cluster weights on all arms and both extremes."""
    rng = random.Random(41231)
    width = len(next(iter(groups.values()))[0])
    overall = [[0]*width for _ in range(draws+1)]
    total = 0
    for mid,rows in groups.items():
        table = [list(map(sum,zip(*rows)))]
        for _ in range(draws):
            table.append(list(map(sum,zip(*rng.choices(rows,k=len(rows))))))
        for dst,src in zip(overall,table):
            for i,x in enumerate(src):
                dst[i] += x
        yield mid,2*len(rows),table
        total += len(rows)
    yield "all",2*total,overall


def bounds(folder,selected):
    tags = ["old","follow",selected]
    if len(set(tags))!=3:
        raise ValueError("expected three distinct arms")
    engines = {load(folder/t/"manifest.json")["engine"] for t in tags}
    if len(engines)!=1:
        raise ValueError("engine drift")
    missing = {t:[] for t in tags}
    groups = {m:[] for m in MAPS}
    keys = [*tags,*("left_"+t for t in tags),"follow-old",selected+"-old",selected+"-follow"]
    for cluster in zip(*(arm(folder/t,t) for t in tags),strict=True):
        spec = cluster[0][0]
        w,left = [],[]
        for tag,(row,gameset) in zip(tags,cluster):
            if row!=spec:
                raise ValueError("unmatched cluster")
            if gameset is None:
                missing[tag].append(spec["seed"])
            w.append(None if not gameset else sum(g["winner"]==i for i,g in enumerate(gameset[:2])))
            left.append(None if not gameset else sum(g["winner"]==0 for g in gameset[:2]))
        values = [endpoints(x) for x in w+left]
        values.extend(contrast(w[i],w[j]) for i,j in [(1,0),(2,0),(2,1)])
        groups[spec["map"]].append([x for pair in values for x in pair])
    results = []
    for mid,n,table in bands(groups):
        cut = int(.025*BOOT)
        for i,k in enumerate(keys):
            low,high = [sorted(r[2*i+j]/n for r in table[1:]) for j in (0,1)]
            results.append(dict(map=mid,measure=k,minCount=table[0][2*i],maxCount=table[0][2*i+1],
                                n=n,minLow=low[cut],minHigh=low[-1-cut],
                                maxLow=high[cut],maxHigh=high[-1-cut]))
    write_csv(folder/"sensitivity.csv",results)
    (folder/"uncertain.json").write_text(json.dumps(missing,indent=1))
    print("invalid seeds, not substituted",missing)


if __name__=="__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("exam",type=Path)
    parser.add_argument("--describe",help="only describe validated clusters in one incomplete arm")
    args = parser.parse_args()
    if args.describe:
        describe(args.exam,args.describe)
    else:
        bounds(args.exam,load(args.exam.parent/"selection.json")["policy"])
