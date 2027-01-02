"""Bounded, deterministic offline search. One global preset; no map/hero lookup."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import time

from cohorts import DESIGN, MAPS
from report import write_csv
from run import HERE,ROOT

TARGET = dict(choice=.92,execute=.85,adapt=.80,adjust=.80,win=.55)
MAP_MIN = dict(choice=.85,execute=.8)
PRESETS = json.loads((HERE/"weights.json").read_text())


def rates(stats):
    return {k:stats[k][0]/stats[k][1] if stats[k][1] else 0 for k in TARGET}


def objective(summary):
    a,b = summary["teams"]
    own = a["quantity"]/a["ticks"]
    enemy = b["quantity"]/b["ticks"]
    return own/(own+enemy) if (own+enemy)>0 else .5


def assess(data, ref, old):
    v = rates(data["stats"]["all"])
    base = rates(ref["stats"]["all"])
    # Give each global shortfall equal weight. Use real wins, per-map floors
    # and objective shares as safeguards against optimizing proxies alone.
    deficit = sum(max(t-v[m],0) for m,t in TARGET.items())
    map_gap = net = 0
    dangers = []
    passed = []
    for m,t in TARGET.items():
        if v[m]<t:
            passed.append(m)
        if v[m]+.03<base[m]:
            dangers.append("aggregate:"+m)
    for mid in MAPS:
        row = data["stats"][mid]
        this = rates(row)
        for k,limit in MAP_MIN.items():
            map_gap += max(0,limit-this[k])/len(MAPS)
            if this[k]<limit:
                passed.append(mid+":"+k)
        gain = this["win"]-rates(old["stats"][mid])["win"]
        if this["win"]<.45 or gain<-.05-1e-12 or row["win"][3]<.50 or row["delta"][3]<0:
            passed.append(mid+":win")
        if row["win"][0]<ref["stats"][mid]["win"][0]-3:
            dangers.append("wins:"+mid)
        net += (objective(data["totals"][mid])-objective(ref["totals"][mid]))/len(MAPS)
    if data["stats"]["all"]["win"][2]<=.50:
        passed.append("winCI")
    if net<-.03:
        dangers.append("objective")
    score = .7*v["win"]+.3*net-deficit-map_gap
    return dict(**v,objective_delta=net,score=score,screen=" ".join(dangers),miss=" ".join(passed))


def call(args, name, params, log):
    with log.open("ab") as out:
        code = subprocess.run([sys.executable,"-B",str(HERE/name),*map(str,params)],cwd=ROOT,
                              env=dict(os.environ,PYTHONUTF8="1"),stdout=out,stderr=subprocess.STDOUT)
        if code.returncode:
            raise RuntimeError("failed "+str(log))


def measure(args,pool,tag):
    base = args.out/pool
    raw = base/tag
    out = base/("report-"+tag)
    marker = base/(tag+".done")
    log = base/(tag+".log")
    if not marker.exists():
        start = time.time()
        call(args,"run.py",[tag,pool,"--out",raw,"--jobs",args.jobs],log)
        extra = [] if tag=="old" else ["--old",base/"old"]
        call(args,"report.py",[raw,out,*extra],log)
        marker.write_text(json.dumps(dict(start=start,seconds=time.time()-start)))
    summary = json.loads((out/"summary.json").read_text())
    if summary["stats"]["all"]["win"][1]!=DESIGN[pool][1]*10:
        raise ValueError("incomplete batch")
    return summary


def stage(args,pool,tags):
    d = args.out/pool
    d.mkdir(exist_ok=True,parents=True)
    records = []
    old = measure(args,pool,"old")
    ref = measure(args,pool,"follow")
    for tag in ["old","follow",*tags]:
        data = old if tag=="old" else ref if tag=="follow" else measure(args,pool,tag)
        row = dict(pool=pool,policy=tag,**assess(data,ref,old))
        records.append(row)
        write_csv(d/"leaderboard.csv",records)
        print(pool,tag,*(round(row[m]*100,2) for m in TARGET),"risk",row["screen"] or "-",flush=True)
    return sorted(records[2:],key=lambda r:(bool(r["screen"]),-r["score"],r["policy"]))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("out",type=Path)
    ap.add_argument("--jobs",type=int,default=8)
    ap.add_argument("--stage",choices=("search","exam"),default="search")
    args = ap.parse_args()
    args.out = args.out.resolve()
    args.out.mkdir(parents=True,exist_ok=True)
    source = ["search.py","cohorts.py","reserve.py","skills.py","draw.py","run.py","grade.py","report.py",
              "series.gd","meter.gd","trace.gd","experiment.gd","academy.gd","response.gd","weights.json"]
    lock = {n:hashlib.sha256((HERE/n).read_bytes().replace(b"\r\n",b"\n")).hexdigest() for n in source}
    meta = args.out/"search-lock.json"
    if meta.exists() and json.loads(meta.read_text())!=lock:
        raise ValueError("different rules or cohort")
    if not meta.exists():
        meta.write_text(json.dumps(lock,indent=1))
    pick = args.out/"selection.json"
    if args.stage=="search":
        train = stage(args,"train",list(PRESETS))
        top = [r["policy"] for r in train if r["policy"]!="coach_00"][:2]
        shortlist = stage(args,"select",["coach_00",*top])
        best = shortlist[0]
        tag = best["policy"]
        selection = dict(policy=tag,weights=PRESETS[tag],screen=best["screen"],validation=best,finalists=top)
        if pick.exists() and json.loads(pick.read_text())!=selection:
            raise ValueError("frozen selection differs")
        pick.write_text(json.dumps(selection,indent=1))
        (args.out/"chosen.json").write_text(json.dumps(PRESETS[tag],indent=1))
        print("locked challenger",tag,flush=True)
    else:
        if not pick.exists():
            ap.error("freeze selection first")
        chosen = json.loads(pick.read_text())
        if PRESETS[chosen["policy"]]!=chosen["weights"]:
            raise ValueError("selected configuration drift")
        stage(args,"exam",[chosen["policy"]])
        for key in ("old","follow"):
            d = args.out/"exam"
            call(args,"paired.py",[d/("report-"+key),d/("report-"+chosen["policy"]),
                 d/("vs-"+key+".csv"),"--pool","exam"],d/("vs-"+key+".md"))


if __name__=="__main__":
    main()
