#!/usr/bin/env python3
"""英雄和打法的强弱：把一批随机阵容的地图拟合成「每个（英雄，打法）值多少胜率」，比直接数胜率准（扣掉了队友和对手的影响）。

  python3 tools/balance_fit.py r1.jsonl [r2.jsonl ...]        数据来自 sim_cli.gd --out（随机阵容）

岭回归的 logistic 模型：A 队三人的效果之和 − B 队三人的效果之和 → 胜负。印出的百分数 = 把一个平均英雄换成他，胜率变多少。
± 是一个标准误。
"""
import json, os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from balance_report import plan_names


def fit(rows, lam_h=1.0, lam_p=3.0):
    ids = sorted({h["id"] for r in rows for h in r["heroes"]})
    ix = {h: i for i, h in enumerate(ids)}
    n = len(ids)
    X = np.zeros((len(rows), 2 * n))
    y = np.zeros(len(rows))
    for k, r in enumerate(rows):
        for h in r["heroes"]:
            s = 1 if h["team"] == 0 else -1
            X[k, ix[h["id"]]] += s
            X[k, n + ix[h["id"]]] += s * (0.5 if h.get("plan", 0) == 0 else -0.5)
        y[k] = 1.0 if r["winner"] == 0 else 0.0
    L = np.diag([lam_h] * n + [lam_p] * n)
    w = np.zeros(2 * n)
    for _ in range(40):
        p = 1 / (1 + np.exp(-X @ w))
        g = X.T @ (y - p) - L @ w
        H = (X * (p * (1 - p))[:, None]).T @ X + L
        d = np.linalg.solve(H, g)
        w += d
        if abs(d).max() < 1e-6:
            break
    se = np.sqrt(np.diag(np.linalg.inv(H)))
    m = w[:n].mean()
    return ids, w[:n] - m, w[n:], se[:n], se[n:]


def main(paths):
    rows = [json.loads(l) for p in paths for l in open(p) if l.strip()]
    rows = [r for r in rows if r["winner"] in (0, 1)]
    ids, h, p, sh, sp = fit(rows)
    names = plan_names()
    print("%d maps" % len(rows))
    for i in np.argsort(-h):
        nm = names.get(ids[i], {})
        print("%-12s %+5.1f%% ±%3.1f    %s %+5.1f%% | %s %+5.1f%%  (±%.1f)" % (
            ids[i], h[i] * 25, sh[i] * 25, nm.get(0, "0"), (h[i] + p[i] / 2) * 25, nm.get(1, "1"), (h[i] - p[i] / 2) * 25, sp[i] * 25))
    print("spread (sd) heroes %.1f%%" % (h.std() * 25))


if __name__ == "__main__":
    main(sys.argv[1:])
