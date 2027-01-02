"""Run the GM long match simulation in isolated processes. Resume by seed."""
import argparse
import concurrent.futures
import gzip
import hashlib
import json
import os
from pathlib import Path
import subprocess
import time
from cohorts import POOLS, DESIGN, schedule

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]


def read(path):
    with gzip.open(path, "rt", encoding="utf8") as src:
        return [json.loads(line) for line in src]


def games(row, policy):
    if policy == "audit":
        return [dict(row, side=0, probe=False, policy=p) for p in ("plain", "old")]
    return [dict(row, side=i, probe=probe, policy=policy)
            for i, probe in [(0, False), (1, False), (0, True)]]


def validate(data, jobs):
    if [game["job"] for game in data] != jobs:
        raise ValueError("job identity or pair incomplete")
    for g in data:
        if g["job"]["probe"]:
            if len(g["frames"]) != 33 or g["winner"] != -1:
                raise ValueError("swap window truncated")
        elif g["winner"] not in (0, 1) or g["steps"] >= 60000:
            raise ValueError("incomplete game")
        if not g["frames"] or any(len(f[4]) != 6 for f in g["frames"]):
            raise ValueError("observation failure")
        if g["frames"][0][:2] != [1, 0]:
            raise ValueError("missing start")
        for f, nxt in zip(g["frames"], g["frames"][1:]):
            if nxt[:2] not in ([f[0], f[1]+1], [f[0]+1, 0]):
                raise ValueError("gap in live observations")
        if g["job"]["policy"] != "plain" and not all(c[0] > 0 and c[2] > 0 for c in g["cost"]):
            raise ValueError("missing timing")
    if jobs[0]["policy"] == "plain":
        for field in ("winner", "score", "kills", "live", "steps", "rng", "frames", "total"):
            if data[0][field] != data[1][field]:
                raise ValueError("instrumentation diverged: " + field)


def batch(args, row):
    return run_jobs(args, row["seed"], games(row, args.policy))


def run_jobs(args, seed, jobs):
    p = args.out / str(seed)
    dst = p.with_suffix(".jsonl.gz")
    if dst.exists():
        validate(read(dst), jobs)
        return "cached"
    p.mkdir(exist_ok=True)
    req, result = p / "jobs.json", p / "results.part"
    req.write_text(json.dumps(jobs), encoding="utf8")
    cmd = [args.godot, "--headless", "--fixed-fps", "60", "--path", str(ROOT),
           "--script", "res://sim/tactics/series.gd", "--", str(req), str(result)]
    env = dict(os.environ, APPDATA=str(p), LOCALAPPDATA=str(p), XDG_DATA_HOME=str(p))
    flags = (subprocess.CREATE_NO_WINDOW | subprocess.BELOW_NORMAL_PRIORITY_CLASS) if os.name == "nt" else 0
    log = p / "engine.log"
    with log.open("wb") as f:
        proc = subprocess.run(cmd, stdout=f, stderr=f, env=env, creationflags=flags, timeout=900)
    output = log.read_text(encoding="utf8", errors="replace")
    if proc.returncode or "SCRIPT ERROR" in output or "ERROR:" in output:
        raise RuntimeError(f"{log} exit={proc.returncode}\n{output[:1200]}")
    raw = result.read_bytes()
    data = [json.loads(entry) for entry in raw.splitlines()]
    validate(data, jobs)
    tmp = p / "validated.gz"
    tmp.write_bytes(gzip.compress(raw, compresslevel=3, mtime=0))
    tmp.replace(dst)
    result.unlink()
    return sum(g["time_us"] for g in data) / 1e6


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("policy", help="audit / old / experimental version")
    ap.add_argument("pool", choices=POOLS)
    ap.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    ap.add_argument("--jobs", type=int, default=4)
    ap.add_argument("--out", type=Path, required=True)
    ap.add_argument("--limit", type=int, help="first N per map, for diagnostics only")
    ap.add_argument("--quarantine", type=int, nargs="+", default=[],
                    help="dev only: exclude pairs with reproducible engine errors from both arms")
    args = ap.parse_args()
    args.out = args.out.resolve()
    args.out.mkdir(exist_ok=True, parents=True)
    roster = list(schedule(args.pool))
    if args.quarantine and (args.pool != "dev" or not set(args.quarantine) <= {r["seed"] for r in roster}):
        ap.error("only known development seeds can be quarantined")
    rows = [r for i, r in enumerate(roster) if i % (len(roster)//5) < (args.limit or 100)]
    rows.sort(key=lambda r: r["seed"] % 1000)
    files = ["meter.gd", "trace.gd", "series.gd", "draw.py"]
    if args.pool in DESIGN:
        files += ["cohorts.py","skills.py"]
    if args.pool == "confirm" or args.pool in DESIGN:
        files += ["reserve.py", "grade.py"]
    if args.policy not in ("audit", "old"):
        files += ["experiment.gd"]
    if args.policy.startswith("coach_"):
        files += ["academy.gd","response.gd","weights.json"]
    elif args.policy in ("handoff","spacing","joint","cover","relay","guard","follow"):
        files += ["response.gd"]
    version = subprocess.check_output([args.godot, "--version"], text=True).strip()
    lock = dict(pool=args.pool, policy=args.policy, engine=version, roster=roster,
                hashes={f: hashlib.sha256((HERE / f).read_bytes().replace(b"\r\n",b"\n")).hexdigest()
                        for f in files})
    meta = args.out / "manifest.json"
    if meta.exists() and json.loads(meta.read_text()) != lock:
        raise RuntimeError("manifest mismatch: use another directory")
    meta.write_text(json.dumps(lock, indent=1))
    excluded = args.out / "quarantine.json"
    if excluded.exists() and json.loads(excluded.read_text()) != args.quarantine:
        raise RuntimeError("quarantine differs between attempts")
    if args.quarantine:
        excluded.write_text(json.dumps(args.quarantine))
        rows = [r for r in rows if r["seed"] not in args.quarantine]
    start = time.time()
    with concurrent.futures.ThreadPoolExecutor(args.jobs) as ex, (args.out / "progress.jsonl").open("a") as events:
        todo = {ex.submit(batch, args, row): row for row in rows}
        failed = []
        try:
            for i, task in enumerate(concurrent.futures.as_completed(todo), 1):
                if task.exception():
                    failed.append(todo[task]["seed"])
                    print(task.exception(), flush=True)
                    if len(failed) >= 3:
                        break
                    continue
                event = dict(seed=todo[task]["seed"], seconds=task.result(),
                             done=i-len(failed), n=len(rows), started=start, wall=time.time()-start)
                print(json.dumps(event), file=events, flush=True)
                if i % 10 == 0 or i == len(rows) or i == 1:
                    print(event, flush=True)
        finally:
            for task in todo:
                task.cancel()
        if failed:
            raise RuntimeError(f"incomplete batch, inspect engine logs at {failed}")


if __name__ == "__main__":
    main()
