#!/usr/bin/env python3
"""乱战数据汇总：python3 tools/pv_brawl_an.py a.jsonl [b.jsonl ...]   目标见 docs/design/新地图机制_推车与乱战.md 第六节"""
import json, sys, math, statistics as st
from collections import defaultdict
R = [json.loads(l) for f in sys.argv[1:] for l in open(f) if l.strip()]
n = len(R)
def ci(k, n):
    if not n: return "-"
    p = k / n; z = 1.96; d = 1 + z*z/n; c = p + z*z/2/n; h = z*math.sqrt(p*(1-p)/n + z*z/4/n/n)
    return "%.1f%% [%.0f, %.0f]" % (100*p, 100*(c-h)/d, 100*(c+h)/d)
med = lambda xs: st.median(list(xs))
print("张数", n)
print("时长中位数 %.0f 秒（含购买） · 交战占开战时间 %.0f%%" % (med(r["time"] for r in R), 100*sum(r["fight"] for r in R)/sum(r["live"] for r in R)))
L = sum(r["live"] for r in R)
print("王座：无人 %.0f%% · 一方 %.0f%% · 双方 %.0f%%" % tuple(100*sum(r["thr"][i] for r in R)/L for i in range(3)))
W = [max(r["score"]) for r in R]; D = [abs(r["score"][0]-r["score"][1]) for r in R]
print("胜方得分中位数 %.0f · 分差中位数 %.0f · 分差>=8 %s" % (med(W), med(D), ci(sum(d >= 8 for d in D), n)))
print("加时 %s · 提前到 30 分 %s" % (ci(sum(r["ot"] for r in R), n), ci(sum(max(r["score"]) >= 30 for r in R), n)))
q1 = [r for r in R if r["quarters"][0]["points"][0] != r["quarters"][0]["points"][1]]
rev = sum((0 if r["quarters"][0]["points"][0] > r["quarters"][0]["points"][1] else 1) != r["winner"] for r in q1)
print("第一节落后最后赢 %s · 领先易手 %.1f 次" % (ci(rev, len(q1)), st.mean(r["turns"] for r in R)))
print("左边赢 %s" % ci(sum(r["winner"] == 0 for r in R), n))
print("每张图击倒 %.1f · 空投打开 %.1f · 王座收入每人 %.0f · 回家治疗时间 %.0f%% · 等队友 %.0f%%" % (
    st.mean(sum(h["k"] for h in r["heroes"]) for r in R), st.mean(sum(h["drops"] for h in r["heroes"]) for r in R),
    st.mean(h["throne"] for r in R for h in r["heroes"]), 100*sum(r["home"] for r in R)/L, 100*sum(r["regroup"] for r in R)/L))
if n >= 60:
    w = defaultdict(lambda: [0, 0])
    for r in R:
        for h in r["heroes"]:
            w[h["id"]][0] += h["team"] == r["winner"]; w[h["id"]][1] += 1
    print("英雄：" + " · ".join("%s %.0f%%(%d)" % (k, 100*a/b, b) for k, (a, b) in sorted(w.items(), key=lambda x: -x[1][0]/x[1][1])))
