"""Offline recomputation. No results from an incomplete schedule are accepted."""
import argparse
import csv
import gzip
import json
import random
from collections import Counter
from pathlib import Path

from draw import MAPS
from cohorts import DESIGN, schedule
from grade import (BACK, COMMON, KINDS, Frame, adaptation, diagnostic, evaluate, risks)
from run import games, read, validate

LABEL = dict(zip(MAPS, ["据点", "充能", "推车", "推塔", "空投"]))
METRICS = ["choice", "execute", "adapt", "adjust", "win", "left", "delta"]
MODE = dict(zip(MAPS, ["zone", "charge", "rails", "towers", "crates"]))
BOOT = 5000


def write_csv(path, rows):
    with path.open("w", encoding="utf-8-sig", newline="") as out:
        w = csv.DictWriter(out, fieldnames=list(rows[0]))
        w.writeheader()
        w.writerows(rows)


def interval(n, d, series):
    items = sorted(x/y for x, y in series if y)
    if not items:
        return [n, d, None, None]
    a = int(len(items)*.025)
    return [n, d, items[a], items[-a-1]]


def bootstrap(groups):
    """Rows = one cluster per seed. Both games and their events travel together."""
    rng = random.Random(41231)
    result = {}
    flat = [0]*(2*len(METRICS))
    overall = [flat.copy() for _ in range(BOOT)]
    for name, group in groups.items():
        rows = [[val for k in METRICS for val in row[k]] for row in group]
        samples = []
        for i in range(BOOT):
            draw = rng.choices(rows, k=len(rows))
            sample = list(map(sum, zip(*draw)))
            samples.append(sample)
            overall[i] = [x+y for x, y in zip(overall[i], sample)]
        totals = list(map(sum, zip(*rows)))
        flat = [x+y for x, y in zip(flat, totals)]
        result[name] = {m: interval(totals[j*2], totals[j*2+1],
                                    ((x[j*2], x[j*2+1]) for x in samples))
                        for j, m in enumerate(METRICS)}
    result["all"] = {m: interval(flat[j*2], flat[j*2+1], ((x[j*2], x[j*2+1]) for x in overall))
                     for j, m in enumerate(METRICS)}
    return result


def percent(x):
    return "—" if x is None else f"{x*100:.1f}"


def fmt(stat):
    n, d, lo, hi = stat
    return f"{n}/{d} · {percent(n/d)} [{percent(lo)}, {percent(hi)}]" if d else "未测 0/0"


def ratio(rows, key):
    src = [e[key] for e in rows if e[key] is not None]
    return [sum(src), len(src)]


def analyze(src, out, old=None):
    manifest = json.loads((src/"manifest.json").read_text())
    pool, policy = manifest["pool"], manifest["policy"]
    omit = json.loads((src/"quarantine.json").read_text()) if (src/"quarantine.json").exists() else []
    if omit and pool != "dev":
        raise ValueError("no exclusions allowed in test")
    if manifest["roster"] != list(schedule(pool)) or policy == "audit":
        raise ValueError("unexpected schedule")
    if old:
        prior_omit = json.loads((old/"quarantine.json").read_text()) if (old/"quarantine.json").exists() else []
        if prior_omit != omit:
            raise ValueError("unmatched quarantine")
        prior = json.loads((old/"manifest.json").read_text())
        if prior["pool"] != pool or prior["policy"] != "old" or prior["engine"] != manifest["engine"]:
            raise ValueError("incompatible baseline")
        if any(prior["hashes"][k] != x for k, x in manifest["hashes"].items() if k in prior["hashes"]):
            raise ValueError("recorder changed")
    out.mkdir(exist_ok=True, parents=True)
    groups = {mid: [] for mid in MAPS}
    by_kind, rows, details, misses, summaries, errors = [], [], [], [], {}, []
    with gzip.open(out/"events.jsonl.gz", "wt", encoding="utf8") as log:
        for mid, group in groups.items():
            counters, extra, per_kind = Counter(), Counter(), Counter()
            totals = [Counter(), Counter()]
            for spec in schedule(pool):
                if spec["map"] != mid or spec["seed"] in omit:
                    continue
                seed = spec["seed"]
                path = str(seed)+".jsonl.gz"
                data = read(src/path)
                validate(data, games(spec, policy))
                base = data
                if old:
                    base = read(old/path)
                    validate(base, games(spec, "old"))
                items, wins, first, delta, contact = [], 0, 0, 0, []
                for i, g in enumerate(data[:2]):
                    if g["mode"] != MODE[mid] or g["engine"] != data[0]["engine"]:
                        raise ValueError("mode or engine mismatch")
                    frames = [Frame(f, i) for f in g["frames"]]
                    count, events = evaluate(g["mode"], frames)
                    counters.update(count)
                    if pool == "dev":
                        bonus, examples = evaluate(g["mode"], frames, diagnostic)
                        extra.update(bonus)
                        for ex in examples:
                            print(json.dumps(dict(seed=seed, side=i, diagnostic=True, **ex), ensure_ascii=False), file=log)
                    if not i:
                        contact = frames
                    items.extend(events)
                    for x in events:
                        for m in ("choice", "execute", "adjust"):
                            if x[m] is not None:
                                per_kind[x["event"], m] += x[m]
                                per_kind[x["event"], m+"N"] += 1
                        print(json.dumps(dict(seed=seed, side=i, **x), ensure_ascii=False), file=log)
                    for m in ("choice", "execute", "adjust"):
                        failed = next((e for e in events if e[m] == 0), None)
                        if failed and not any(r[0:2] == (mid, m) for r in errors):
                            errors.append((mid, m, f"{seed} {'左右'[i]} 第{failed['q']}节 {failed['t']}秒 {failed['event']} "
                                           + " / ".join("+".join(f"{k}→槽{n%3+1}" for k, n, _ in option)
                                                        for option in failed["options"])))
                    wins += g["winner"] == i
                    first += g["winner"] == 0
                    delta += int(g["winner"] == i) - int(base[i]["winner"] == i)
                    rec = dict(map=mid, seed=seed, side=i, A=" ".join(spec["a"]), B=" ".join(spec["b"]),
                               won=int(g["winner"] == i), leftWon=int(g["winner"] == 0),
                               liveTicks=g["live"], steps=g["steps"], wallUs=g["time_us"])
                    for side, team in enumerate([i, 1-i]):
                        fs = frames if not side else [Frame(f, team) for f in g["frames"]]
                        danger = list(risks(fs))
                        if not side:
                            misses.extend(dict(seed=seed, side=i, quarter=q, second=t, hero=h)
                                          for q, t, h in danger)
                        qty, dead, near = g["total"][team]
                        hc, hu, tc, tu = g["cost"][team]
                        vals = dict(score=g["score"][team], kills=g["kills"][team], quantity=qty,
                                    deaths=dead, screened=len(danger), coreSeconds=near, ticks=g["live"],
                                    retreat=sum(f.h[j][BACK] for f in fs for j in f.live),
                                    alive=sum(len(f.live) for f in fs), hc=hc, hu=hu, tc=tc, tu=tu)
                        totals[side].update(vals)
                        rec.update({"AB"[side]+k: v for k, v in vals.items()})
                    for m in ("choice", "execute", "adjust"):
                        rec[m], rec[m+"N"] = ratio(events, m)
                    rows.append(rec)
                swap, probe = adaptation(contact, [Frame(f, 0) for f in data[-1]["frames"]])
                if swap == 0 and not any(r[:2] == (mid, "adapt") for r in errors):
                    errors.append((mid, "adapt", f"{seed} 左 {spec['a'][1]} → {spec['swap']} 接敌 {probe}"))
                details.append(dict(map=mid, seed=seed, swap=spec["swap"], valid=int(swap is not None),
                                    adapt=swap, evidence=json.dumps(probe)))
                group.append(dict(choice=ratio(items, "choice"), execute=ratio(items, "execute"),
                                  adjust=ratio(items, "adjust"), adapt=[swap or 0, int(swap is not None)],
                                  win=[wins, 2], left=[first, 2], delta=[delta, 2]))
            for label in (COMMON+" "+KINDS[MODE[mid]]+" 换点敌先").split():
                if label == "换点敌先" and MODE[mid] != "zone":
                    continue
                by_kind.append(dict(map=mid, kind=label, **{x:counters[label,x] for x in
                                    ["graded", "busy", "cut", "unreachable"]},
                                    extra=extra[label,"graded"], **{m:per_kind[label,m] for m in
                                    ["choice", "execute", "adjust", "adjustN"]}))
            summaries[mid] = dict(teams=totals, split=[sum(x["win"][0] == w for x in group) for w in range(3)])
    write_csv(out/"games.csv", rows)
    write_csv(out/"coverage.csv", by_kind)
    write_csv(out/"swaps.csv", details)
    (out/"candidates.json").write_text(json.dumps(misses, indent=1))
    stats = bootstrap(groups)
    elapsed = [json.loads(line) for line in (src/"progress.jsonl").read_text().splitlines()]
    time_by_run = {}
    for event in elapsed:
        time_by_run[event["started"]] = event["wall"]
    wall = sum(time_by_run.values())
    games_time = sum(r["wallUs"] for r in rows) / 1e6
    (out/"summary.json").write_text(json.dumps(dict(stats=stats, totals=summaries), indent=1))
    with (out/"report.md").open("w", encoding="utf8") as f:
        def line(msg=""):
            print(msg, file=f)

        line(f"# 五图实测 · {policy} · {pool}")
        line()
        line(f"引擎 {manifest['engine']}。{len(rows)} 场完赛，另有 {len(details)} 个独立换人短测。"
             "各格为分子/分母、百分比和按种子聚类的 95% 区间。合计按机会汇总。")
        line(f"该目录批次累计墙钟 {wall:.1f} 秒，含短测与调度。完赛进程模拟用时和 {games_time:.1f} 秒，含采样。")
        if omit:
            line(f"开发组双方隔离引擎错误种子 {omit}，未补抽。")
        line()
        if pool in DESIGN:
            line("|图|选择 92 / 单图 85|执行 85 / 单图 80|换输出 ≥80|应变 ≥80|")
        else:
            line("|图|选择 ≥85|执行 ≥80|换输出 ≥80|应变 ≥80|")
        line("|---|---|---|---|---|")
        for mid, result in stats.items():
            line("|"+LABEL.get(mid, "合计")+"|"+"|".join(fmt(result[m]) for m in METRICS[:4])+"|")
        line()
        line("|图|A 胜|左胜|A 两负/各胜/两胜的种子数|同种子相对旧旧差 pp|")
        line("|---|---|---|---|---|")
        for mid, result in stats.items():
            n,d,l,h = result["delta"]
            delta = f"{percent(n/d)} [{percent(l)}, {percent(h)}]" if old else "基准"
            split = "/".join(map(str, summaries[mid]["split"])) if mid in summaries else "—"
            line(f"|{LABEL.get(mid,'合计')}|{fmt(result['win'])}|{fmt(result['left'])}|{split}|{delta}|")
        line()
        line("按 A / B 列示。目标每分钟依次为点、电池、车程、建筑损血百分点、箱。"
             "撤退占比按存活英雄秒采样。死亡后括号为疑似可撤数。耗时为并发下每次思考调用平均微秒。")
        line()
        line("|图|目标/分|死亡（疑似）|撤退 %|英雄 μs|队脑 μs|")
        line("|---|---|---|---|---|---|")
        for mid, summary in summaries.items():
            cells = [[f"{t['quantity']*3600/t['ticks']:.2f}", f"{t['deaths']}（{t['screened']}）",
                      percent(t["retreat"]/t["alive"]), f"{t['hu']/t['hc']:.1f}", f"{t['tu']/t['tc']:.1f}"]
                     for t in summary["teams"]]
            line("|"+LABEL[mid]+"|"+"|".join(" / ".join(s) for s in zip(*cells))+"|")
        line()
        line("## 事件覆盖与排除")
        line()
        line("每类每节仅取首次，未出现量按总节数减其余四列。补测另列，不叠加。")
        line()
        line("|图|有效类别数|判分|同秒或锁内|不可达或无组合|截尾|")
        line("|---|---|---|---|---|---|")
        for mid in groups:
            kinds = [k for k in by_kind if k["map"] == mid]
            line("|"+LABEL[mid]+"|"+str(sum(k["graded"] > 0 for k in kinds))+"|"+
                 "|".join(str(sum(k[v] for k in kinds)) for v in ["graded","busy","unreachable","cut"])+"|")
        line()
        line("|图|状态|选择|执行|应变|额外诊断分母|")
        line("|---|---|---|---|---|---|")
        for e in by_kind:
            line(f"|{LABEL[e['map']]}|{e['kind']}|{e['choice']}/{e['graded']}|{e['execute']}/{e['graded']}|"
                 f"{e['adjust']}/{e['adjustN']}|{e['extra']}|")
        line()
        line("## 首个失败定位")
        line()
        line("按地图、种子、左右、节内秒定位原始 JSONL。槽 1/2/3 为坦克、输出、辅助。换人列表为接敌秒、射程、符合范围的距离列表。")
        line()
        for mid, m, text in errors:
            line(f"- {LABEL[mid]} {m}　{text}")
        line()
        line("原始局与诊断见 games.csv、swaps.csv、coverage.csv、events.jsonl.gz、candidates.json 和 summary.json。"
             "诊断 extra 不进入主表。疑似可撤仍需逐局反事实复核。")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("src", type=Path)
    parser.add_argument("out", type=Path)
    parser.add_argument("--old", type=Path)
    args = parser.parse_args()
    analyze(args.src, args.out, args.old)
