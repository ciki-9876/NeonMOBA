"""Open the isolated GM spectator, optionally verify launch/restart through the actual controls."""
import argparse
import json
import os
from pathlib import Path
import secrets
import subprocess
import tempfile
from draw import MAPS
from cohorts import POOLS, schedule
from run import ROOT, read


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    versions = ("old","trial1","trial2","trial3","trial4","candidate","handoff","spacing","joint","cover","relay","guard","follow")
    config_path = Path(__file__).with_name("weights.json")
    if config_path.exists():
        versions += tuple(json.loads(config_path.read_text()))
    versions += ("r4","r5","r6","r7_final")
    ap.add_argument("--policy", choices=versions, default="old")
    ap.add_argument("--against", choices=versions, default="old")
    ap.add_argument("--swap", action="store_true", help="replace A carry in both clips")
    ap.add_argument("--right", action="store_true", help="start with A on the right")
    ap.add_argument("--fork-at", type=int, help="switch from candidate after this live second")
    ap.add_argument("--quarter", type=int, default=1)
    ap.add_argument("--pool", choices=(*POOLS,"r4","r5","r6","r7"), default="dev")
    ap.add_argument("--roster", type=Path, help="R7 trial inputs.json or its 500-pair roster")
    ap.add_argument("--seed", type=int, help="start with one exact schedule seed")
    ap.add_argument("--smoke", action="store_true", help="press controls headlessly and quit")
    ap.add_argument("--reference", type=Path, help="opponent version's batch directory")
    ap.add_argument("--verify-policy", type=Path, help="experimental version's batch directory")
    ap.add_argument("--verify-fork", type=Path, help="verify this exact branch pair in the GM scene")
    ap.add_argument("--bench", type=int, help="measure rendered frames for N seconds per clip")
    ap.add_argument("--capture", action="store_true", help="save a GM viewport after each timed clip")
    args = ap.parse_args()
    if args.pool=="r7":
        if not args.roster:
            ap.error("R7 requires --roster")
        from fourth_run import verify
        raw=json.loads(args.roster.read_bytes())
        jobs=raw["roster"] if isinstance(raw,dict) else raw
        verify(jobs)
        if args.swap:
            ap.error("This pool includes blade opponents without a legal melee swap")
    elif args.pool in ("r4","r5","r6"):
        if args.pool=="r6":
            from sixth_run import draw
        elif args.pool=="r5":
            from fifth_run import draw
        else:
            from fourth_run import draw
        jobs = draw()
        if args.swap:
            ap.error("This pool includes blade opponents without a legal melee swap")
    else:
        jobs = list(schedule(args.pool))
    if args.seed is not None and args.seed not in {r["seed"] for r in jobs}:
        ap.error("seed is not in selected pool")
    fork = args.fork_at is not None
    if fork and (args.against!="candidate" or args.policy not in versions[6:13] or
                 args.fork_at<0 or args.quarter<1 or args.bench or args.reference or args.verify_policy):
        ap.error("fork requires a response policy against candidate, no full-match comparison")
    if args.verify_fork and not (args.smoke and fork and args.seed):
        ap.error("--verify-fork requires --smoke, --fork-at, and --seed")
    if args.bench and (args.smoke or args.seed or args.bench < 1):
        ap.error("--bench runs the first pair of every map in a rendered window")
    if args.capture and not args.bench:
        ap.error("--capture requires --bench")
    if (args.reference or args.verify_policy) and args.right and args.swap:
        ap.error("no right-side swap reference")
    if args.swap:
        jobs = [dict(r, a=[r["a"][0],r["swap"],r["a"][2]]) for r in jobs]
    parent = ROOT/".godot"
    parent.mkdir(exist_ok=True)
    folder = Path(tempfile.mkdtemp(prefix="gm-watch-", dir=parent))
    config = folder/"watch.json"
    expected = {}
    for tag, source in ((args.against,args.reference),(args.policy,args.verify_policy)):
        if not source:
            continue
        expected[tag] = {}
        for m in MAPS:
            seed = next(x["seed"] for x in jobs if x["map"] == m)
            entry = read(source/f"{seed}.jsonl.gz")[2 if args.swap else int(args.right)]
            if entry["job"]["policy"] != tag:
                ap.error("reference policy mismatch")
            expected[tag][m] = entry["frames"][:7]
    if args.verify_fork:
        mid = next(x["map"] for x in jobs if x["seed"]==args.seed)
        for tag, branch in zip((args.against,args.policy), read(args.verify_fork), strict=True):
            expected[tag] = {mid:branch["frames"]}
    config.write_text(json.dumps(dict(jobs=jobs, maps=MAPS, policy=args.policy, against=args.against,
                                      seed=args.seed or jobs[0]["seed"],right=args.right,swap=args.swap,
                                      fork=args.fork_at if fork else -1,quarter=args.quarter,
                                      verify_fork=bool(args.verify_fork), capture=args.capture,
                                      masks=[secrets.randbelow(2) for _ in jobs], smoke=args.smoke,
                                      expected=expected, bench=args.bench or 0)), encoding="utf8")
    env = dict(os.environ, APPDATA=str(folder), LOCALAPPDATA=str(folder), XDG_DATA_HOME=str(folder))
    cmd = [args.godot, "--path", str(ROOT)]
    if args.smoke:
        cmd.extend(["--headless", "--fixed-fps", "60", "--verbose"])
    if args.bench:
        cmd.extend(["--resolution", "1280x720", "--disable-vsync"])
    cmd.extend(["--script", "res://sim/tactics/watch.gd", "--", "--gm", str(config)])
    print("GM log", folder, flush=True)
    if args.smoke:
        result = subprocess.run(cmd, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=300)
        (folder/"engine.log").write_bytes(result.stdout)
        text = result.stdout.decode("utf8", errors="replace")
        print("\n".join(x for x in text.splitlines() if x.startswith(
            ("GM ", "RESULT ", "FAIL ", "WARNING:", "ERROR:", "SCRIPT ERROR", "Leaked instance", "Resource still")))[-1600:])
        if result.returncode or "SCRIPT ERROR" in text or "RESULT OK" not in text or "ERROR:" in text:
            raise SystemExit(1)
    else:
        raise SystemExit(subprocess.call(cmd, env=env))


if __name__ == "__main__":
    main()
