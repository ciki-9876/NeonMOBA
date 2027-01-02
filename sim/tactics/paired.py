"""Cluster-paired rate differences. Arm-specific opportunity counts are preserved."""
from pathlib import Path
import csv
import json
import random
import argparse
from report import BOOT, LABEL, MAPS, percent, write_csv
from cohorts import schedule, DESIGN

RATES = ("choice","execute","adapt","adjust","win")


def index(path, keys):
    with path.open(encoding="utf-8-sig",newline="") as f:
        rows = list(csv.DictReader(f))
    keyed = {tuple(int(r[k]) for k in keys):r for r in rows}
    if len(keyed)!=len(rows):
        raise ValueError("duplicate case in "+str(path))
    return keyed


def clusters(src,pool="confirm"):
    raw = index(src/"games.csv",["seed","side"])
    short = index(src/"swaps.csv",["seed"])
    groups = {m:{} for m in MAPS}
    for spec in schedule(pool):
        seed,mid = spec["seed"],spec["map"]
        games = [raw.pop((seed,side)) for side in (0,1)]
        swap = short.pop((seed,))
        for g in games:
            if (g["map"],g["A"].split(),g["B"].split())!=(mid,spec["a"],spec["b"]):
                raise ValueError("roster or map differs")
        if (swap["map"],swap["swap"])!=(mid,spec["swap"]):
            raise ValueError("swap differs")
        row = {m:tuple(sum(int(g[k]) for g in games) for k in (m,m+"N"))
               for m in ("choice","execute","adjust")}
        row.update(adapt=(int(swap["adapt"] or 0),int(swap["valid"])),
                   win=(sum(int(g["won"]) for g in games),2))
        groups[mid][seed] = row
    if raw or short:
        raise ValueError("extra cases")
    return groups


def paired(ref, new, draws=BOOT):
    """With each bootstrap draw, use identical seed weights in both arms."""
    if ref.keys()!=new.keys():
        raise ValueError("map mismatch")
    rng = random.Random(41231)
    overall = [[0]*(4*len(RATES)) for _ in range(draws+1)]
    output = []

    def emit(mid, totals):
        for i,m in enumerate(RATES):
            def delta(r):
                a,b,c,d = r[4*i:4*i+4]
                return c/d-a/b if b and d else None
            values = sorted(x for r in totals[1:] if (x:=delta(r)) is not None)
            j = int(len(values)*.025)
            a,b,c,d = totals[0][4*i:4*i+4]
            output.append(dict(map=mid,rate=m,before=a,beforeN=b,after=c,afterN=d,
                               change=delta(totals[0]),low=values[j] if values else None,
                               high=values[-1-j] if values else None,validDraws=len(values)))
    for mid, table in ref.items():
        if table.keys()!=new[mid].keys():
            raise ValueError("unmatched seeds")
        rows = [[x for m in RATES for t in (table,new[mid]) for x in t[k][m]] for k in sorted(table)]
        totals = [list(map(sum,zip(*rows)))]
        for _ in range(draws):
            totals.append(list(map(sum,zip(*rng.choices(rows,k=len(rows))))))
        emit(mid,totals)
        for total, row in zip(overall,totals):
            for i,x in enumerate(row):
                total[i] += x
    emit("all",overall)
    return output


def compare(base, new, out,pool="confirm"):
    rows = paired(clusters(base,pool),clusters(new,pool))
    for src,tag in ((base,"before"),(new,"after")):
        prior = json.loads((src/"summary.json").read_text())["stats"]
        for r in rows:
            if [r[tag],r[tag+"N"]] != prior[r["map"]][r["rate"]][:2]:
                raise ValueError("inconsistent report")
    write_csv(out,rows)
    print("|图|选择|执行|换输出|应变|胜率|")
    print("|---|---|---|---|---|---|")
    for mid in (*MAPS,"all"):
        cells = [f'{percent(r["change"])} [{percent(r["low"])}, {percent(r["high"])}]'
                 for r in rows if r["map"]==mid]
        print("|"+LABEL.get(mid,"合计")+"|"+"|".join(cells)+"|")


if __name__=="__main__":
    ap = argparse.ArgumentParser()
    for name in ("base","new","out"):
        ap.add_argument(name,type=Path)
    ap.add_argument("--pool",choices=["confirm",*DESIGN],default="confirm")
    args = ap.parse_args()
    compare(args.base,args.new,args.out,args.pool)
