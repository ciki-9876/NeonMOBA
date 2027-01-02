"""Post-hoc scoring of existing frames. Never append diagnostics to the main rates."""
import argparse
from collections import Counter, defaultdict
import json
from pathlib import Path

from grade import Frame, evaluate, events
from report import MODE, write_csv, ratio
from run import games, read, validate
from cohorts import schedule
from snapshot_guard import digest

FOCUS = {"zone": ("亮点","空点"), "charge": ("新电",), "rails": ("双停",),
         "towers": ("双兵","新兵"), "crates": ("双落",)}


def observed(mode, frame, prev):
    # Match v1 ordering, including pre-rotation before the switch. Inspect only
    # a transition within a quarter, never a pre-announced or first point.
    offers = events(mode, frame, prev)
    if mode != "zone":
        yield from offers
        return
    changed = prev is not None and prev.q == frame.q and prev.s["z"][5] != frame.s["z"][5]
    for kind, options in offers:
        if kind == "亮点":
            continue
        if changed and kind != "预转":
            yield "亮点", [(("z",None,False),)]
            changed = False
        yield kind,options
    if changed:
        yield "亮点", [(("z",None,False),)]


def one_kind(wanted):
    # Separate channel per type, one chance per quarter. These overlap in time.
    def emit(mode, frame, prev):
        for kind, options in observed(mode,frame,prev):
            if kind == wanted:
                yield kind, options
    return emit


def accumulate(gameset, groups, channels, details):
    for i,game in enumerate(gameset[:2]):
        mode = game["mode"]
        fs = [Frame(raw,i) for raw in game["frames"]]
        primary = {}
        for title,trigger in (("v1",events),("v2",observed)):
            tallies, rows = evaluate(mode,fs,trigger)
            for key in (mode,"all"):
                for metric in ("choice","execute","adjust"):
                    num,den = ratio(rows,metric)
                    groups[key,title][metric] += num
                    groups[key,title][metric+"N"] += den
            primary[title] = tallies
        for kind in FOCUS[mode]:
            counts, rows = evaluate(mode,fs,one_kind(kind))
            table = channels[mode,kind]
            for label in ("v1","v2"):
                table[label] += primary[label][kind,"graded"]
            for field in ("graded","cut","busy","unreachable"):
                table[field] += counts[kind,field]
            for field in ("choice","execute","adjust"):
                n,d = ratio(rows,field)
                table[field] += n
                table[field+"N"] += d
            for row in rows:
                details.append(dict(seed=game["job"]["seed"],side=i,mode=mode,
                                    **{k:v for k,v in row.items() if k!="options"}))


def regrade(src, out, tag):
    meta = json.loads((src/"manifest.json").read_bytes())
    if meta["policy"] != tag or meta["pool"]!="exam" or meta["roster"]!=list(schedule("exam")):
        raise ValueError("Unexpected cohort")
    if (src/"quarantine.json").exists():
        raise ValueError("Unexpected exclusions")
    out.mkdir(parents=True,exist_ok=True)
    groups, channels = defaultdict(Counter), defaultdict(Counter)
    details, files, missing = [], {}, []
    for entry in meta["roster"]:
        p = src/str(entry["seed"])
        raw = p.with_suffix(".jsonl.gz")
        if not raw.exists():
            missing.append(entry["seed"])
            continue
        expected = games(entry,tag)
        log = (p/"engine.log").read_text(encoding="utf8",errors="replace")
        if "ERROR:" in log or json.loads((p/"jobs.json").read_bytes())!=expected:
            raise ValueError("Unclean input "+str(p))
        data = read(raw)
        validate(data,expected)
        if any(g["mode"]!=MODE[entry["map"]] for g in data):
            raise ValueError("Wrong map")
        files[raw.name] = digest(raw)
        accumulate(data,groups,channels,details)
    if missing != ([68204034] if tag=="old" else []):
        raise ValueError(f"Unexpected missing seeds {missing}")
    # Cross-check all original numerators and denominators before publishing v2.
    if tag=="old":
        ref = json.loads((src.parent/"audit-old"/"partial.json").read_bytes())["observed"]
    else:
        ref = json.loads((src.parent/("report-"+tag)/"summary.json").read_bytes())["stats"]
    for mid, stats in ref.items():
        row = groups[MODE.get(mid,mid),"v1"]
        for key in ("choice","execute","adjust"):
            if [row[key],row[key+"N"]] != stats[key][:2]:
                raise ValueError(f"v1 replay mismatch: {tag} {mid} {key}")
    write_csv(out/"rates.csv",[dict(mode=m,version=v,**r) for (m,v),r in groups.items()])
    write_csv(out/"coverage.csv",[dict(mode=m,event=k,**r) for (m,k),r in channels.items()])
    write_csv(out/"diagnostic.csv",details)
    info = dict(postHoc=True,tag=tag,missing=missing,files=files,
                scoring={f:digest(Path(__file__).with_name(f)) for f in ("score_v2.py","grade.py","report.py")})
    (out/"audit.json").write_text(json.dumps(info,indent=1),encoding="utf8")
    print(tag,len(files),"pairs. v1 reproduced. Diagnostic only.", flush=True)


if __name__=="__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("exam",type=Path)
    parser.add_argument("out",type=Path)
    parser.add_argument("tags",choices=("old","follow","coach_00"),nargs="+")
    args = parser.parse_args()
    for policy in args.tags:
        regrade(args.exam/policy,args.out/policy,policy)
