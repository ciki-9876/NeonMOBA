"""Frozen v1 event grader. Coordinates/ids come from trace.gd, never from the AI policy."""
from collections import Counter
from itertools import product
from math import hypot

# Unit columns (position is 0:2). Site = key,x,y,r,path[6],...mode fields.
HP, DEAD, BUSY, SPEED, RANGE, VISIBLE, MODE, GX, GY, BACK, EXIT, DEATHS, PICK, PUT, OPEN, FIRED = range(2, 18)
CHANGES = {"失员", "减敌", "预转", "亮点", "敌独占", "重载", "遇袭", "持电", "截击", "新电",
           "停推", "敌加速", "破防", "破盾", "新兵", "避险", "大预告", "双预告", "落地"}
COMMON = "开节 领先 落后 平分 失员 减敌"
KINDS = {
    "zone": "预转 亮点 敌独占 齐占 独占 空点",
    "charge": "重载 遇袭 临射 持电 截击 争电 新电",
    "rails": "停推 敌加速 双快 推受阻 拦成功 双停",
    "towers": "破防 破盾 兵临敌塔 兵临我塔 双兵 新兵",
    "crates": "避险 大预告 双预告 落地 大争 单小 双落",
}


def dist(a, b):
    return hypot(a[0]-b[0], a[1]-b[1])


class Frame:
    def __init__(self, raw, side):
        self.q, self.t, self.score, sites, self.h, self.intent = raw
        self.s = {x[0]: x for x in sites}
        self.tm = side
        self.own = range(side*3, side*3+3)
        self.enemy = range(3-side*3, 6-side*3)
        self.live = [i for i in self.own if not self.h[i][DEAD]]
        self.seen = [i for i in self.enemy if not self.h[i][DEAD] and self.h[i][VISIBLE]]

    def counts(self, pt):
        return tuple(sum(dist(self.h[i], pt) <= 600 for i in group) for group in (self.live, self.seen))

    def loss(self, prev, team):
        return any(self.h[i][DEATHS] > prev.h[i][DEATHS] for i in team)

    def keys(self, prefix):
        return [s for s in self.s if s.startswith(prefix)]


def events(mode, f, prev):
    # Offer = (kind, alternative tuples of simultaneous jobs).
    # One job is (site key, required hero or None, withdraw).
    def job(key, actor=None, withdraw=False):
        return key, actor, withdraw

    def any_of(keys):
        return [(job(k),) for k in keys]

    def common():
        if f.t == 0:
            yield "开节"
        if prev and f.loss(prev, f.own):
            yield "失员"
        if prev and f.loss(prev, f.enemy):
            yield "减敌"

    def lead():
        if f.t >= 12:
            diff = f.score[a]-f.score[b]
            yield "领先" if diff > 0 else "落后" if diff < 0 else "平分"

    a, b = f.tm, 1-f.tm
    s, old = f.s, prev.s if prev else {}
    if mode == "zone":
        if f.t == 38 and "next" in s:
            yield "预转", any_of(["next"])
        basic = any_of(["z"])
        if f.t == 45 and prev and old["z"][5] != s["z"][5]:
            yield "亮点", basic
        for name in (*common(), *lead()):
            yield name, basic
        if f.t:
            mine, theirs = s["z"][6][a], s["z"][6][b]
            if mine:
                yield "齐占" if theirs else "独占", [(job("z"), job("cover"))]
            else:
                yield "敌独占" if theirs else "空点", basic
    elif mode == "charge":
        carriers = [i for i in f.live if f"load{i}" in s]
        cells = f.keys("cell")
        targets = [f"load{i}" for i in f.seen if f"load{i}" in s]
        fallback = any_of(cells + targets or ["mid"])
        if carriers:
            i = max(carriers, key=lambda n: s[f"load{n}"][5])
            load, base = f"load{i}", f"base{a}"
            escort = f.counts(f.h[i])[1] > 0
            delivery = (job(base, i),)
            if escort:
                delivery += (job(load),)
            fallback = [delivery]
            if s[load][5] >= 2:
                yield "重载", fallback
            if escort:
                yield "遇袭", fallback
            if s[base][5] == 3:
                yield "临射", fallback
            yield "持电", fallback
        if targets:
            yield "截击", any_of(targets + cells)
        for name in common():
            yield name, fallback
        if any(min(f.counts(s[k][1:3])) for k in cells):
            yield "争电", fallback
        if any(k not in old for k in cells):
            yield "新电", fallback
        for name in lead():
            yield name, fallback
    elif mode == "rails":
        push, block = f"cart{a}", f"cart{b}"
        u, v = s[push][5], s[block][5]
        options = any_of([push])
        if len(f.live) == 1:
            options += any_of([block])
        elif v:
            options = [(job(push), job(block))]
        if prev and old[push][5] and not u:
            yield "停推", options
        if prev and old[block][5] != 1 and v == 1:
            yield "敌加速", options
        for name in (*common(), *lead()):
            yield name, options
        if f.t:
            for label, ok in [("双快", u == v == 1), ("推受阻", u == 2), ("拦成功", v == 2), ("双停", u == v == 0)]:
                if ok:
                    yield label, options
    elif mode == "towers":
        def lanes(team, column):
            return [k[5:] for k in f.keys(f"siege{team}") if s[k][column]]

        def defend(names):
            return any_of(["def"+n for n in names])

        danger, opening = lanes(b, 7), lanes(a, 7)
        front, threat = lanes(a, 8), lanes(b, 8)
        waves = f.keys(f"wave{a}")
        options = defend(danger) + any_of(["siege"+n for n in opening])
        if not options:
            options = defend(threat) + any_of(waves)
        if danger:
            yield "破防", options
        if opening:
            yield "破盾", options
        for name in (*common(), *lead()):
            yield name, options
        for label, ok in [("兵临敌塔", front), ("兵临我塔", threat), ("双兵", len(waves) == 2),
                          ("新兵", any(k not in old for k in waves))]:
            if ok:
                yield label, options
    elif mode == "crates":
        boxes = f.keys("box")
        if not boxes:
            return
        safe, risks = [], []
        for k in boxes:
            friends, enemies = f.counts(s[k][1:3])
            if friends >= enemies:
                safe.append(k)
            elif friends:
                risks.append(k)
        # Same risk (nearby visible opponents): take higher reward.
        choices = any_of([k for k in safe if not any(
            f.counts(s[z][1:3])[1] == f.counts(s[k][1:3])[1] and s[z][8+a] > s[k][8+a] for z in safe)])
        for k in risks:
            i = min(f.live, key=lambda j: dist(f.h[j], s[k][1:3]))
            yield "避险", [(job(k, i, True),)] + choices
        new = [k for k in boxes if k not in old and s[k][5] < 480]
        if any(s[k][6] for k in new):
            yield "大预告", choices
        if len(new) == 2:
            yield "双预告", choices
        if any(480 <= s[k][5] < 540 for k in boxes):
            yield "落地", choices
        for name in (*common(), *lead()):
            yield name, choices
        if any(s[k][6] and s[k][7] == 2 for k in boxes):
            yield "大争", choices
        if len(boxes) == 1 and not s[boxes[0]][6]:
            yield "单小", choices
        if sum(s[k][5] >= 480 for k in boxes) >= 2:
            yield "双落", choices
    else:
        raise ValueError(mode)


def assignments(f, choices):
    def eligible(task):
        key, actor, back = task
        for i in f.live:
            u = f.h[i]
            if (actor is not None and i != actor) or u[HP] < 25 or u[BUSY]:
                continue
            if u[EXIT] if back else 0 <= f.s[key][4][i] <= u[SPEED]*5:
                yield (key, i, back)

    for option in choices:
        for combo in product(*(eligible(t) for t in option)):
            if len({x[1] for x in combo}) == len(combo):
                yield combo


def evidence(start, current, task, before=False):
    key, i, withdraw = task
    u, origin = current.h[i], start.h[i]
    initial = start.s[key]
    pt = initial[1:3]
    if withdraw:
        d, d0 = dist(u, pt), dist(origin, pt)
        return (not u[DEAD] and (u[BACK] or (not before and d >= d0+120)),
                not u[DEAD] and (d >= 600 or d >= d0+240))
    # Stat deltas retain a pickup which has already disappeared between samples.
    stat = {"base": PUT, "cell": PICK, "box": OPEN}.get(key.rstrip("0123456789"))
    if not before and stat is not None and u[stat] > origin[stat]:
        return True, True
    if u[DEAD]:
        return False, False
    if key.startswith("load"):
        holder = int(key[4:])
        if holder in start.enemy and holder not in current.seen:
            return False, False
        if holder in start.own and current.h[holder][PUT] > start.h[holder][PUT]:
            key = f"base{start.tm}"
    site = current.s.get(key)
    if site is None or (key.startswith(("def", "siege", "z")) and site[5] != initial[5]):
        return False, False
    r = initial[3]
    arrived = dist(u, site[1:3]) <= r
    ordered = u[MODE] in ("guard", "attack", "amove", "move") and dist(u[GX:GY+1], site[1:3]) <= r+120
    closer = not before and dist(u, pt) <= dist(origin, pt)-120
    return ordered or closer or arrived, arrived


def diagnostic(mode, f, prev):
    if not prev:
        return
    if mode == "zone":
        if f.s["z"][5] != prev.s["z"][5]:
            yield "亮点", [(("z", None, False),)]
        if f.t > 45 and not f.s["z"][6][f.tm] and f.s["z"][6][1-f.tm]:
            yield "换点敌先", [(("z", None, False),)]
    keep = {"zone": "空点 预转", "charge": "新电 争电 持电 截击", "rails": "双停 双快 推受阻 敌加速",
            "towers": "双兵 新兵 兵临敌塔 兵临我塔 破盾 破防", "crates": "双预告 双落 单小 大预告 大争"}[mode]
    offers = dict(events(mode, f, prev))
    for kind in keep.split():
        if kind == "新兵":
            if f.t >= 8 and any(k not in prev.s or prev.s[k][5] != f.s[k][5]
                                for k in f.keys(f"wave{f.tm}")):
                yield kind, next(iter(offers.values()), [( (k, None, False), )
                                                        for k in f.keys(f"wave{f.tm}")])
        elif kind in offers:
            yield kind, offers[kind]


def evaluate(mode, frames, trigger=events):
    counts = Counter()
    results = []
    for j, f in enumerate(frames):
        prev = frames[j-1] if j and frames[j-1].q == f.q else None
        if not prev:
            seen, locked = set(), -1
        for kind, choices in trigger(mode, f, prev):
            if kind in seen:
                continue
            seen.add(kind)
            if f.t < locked:
                counts[kind, "busy"] += 1
                continue
            locked = f.t + 7
            if j+6 >= len(frames) or frames[j+6].q != f.q:
                counts[kind, "cut"] += 1
                continue
            combos = list(assignments(f, choices))
            if not combos:
                counts[kind, "unreachable"] += 1
                continue
            counts[kind, "graded"] += 1
            adjust = kind in CHANGES and prev is not None and not any(
                all(evidence(f, prev, task, True)[0] for task in c) for c in combos)
            choice = reached = both = False
            for combo in combos:
                samples = [[evidence(f, at, task) for task in combo] for at in frames[j+1:j+7]]
                decide = all(any(x[0] for x in col[:2]) for col in zip(*samples))
                arrive = any(all(x[1] for x in row) for row in samples)
                choice |= decide
                reached |= arrive
                both |= decide and arrive
            results.append(dict(q=f.q, t=f.t, event=kind, choice=int(choice), execute=int(reached),
                                adjust=int(both) if adjust else None, options=combos))
    return counts, results


def adaptation(left, probe):
    def contact(frames):
        for j, f in enumerate(frames[:29]):
            u = f.h[1]
            if u[HP] >= 25 and not u[BUSY] and any(dist(u, f.h[k]) <= 800 for k in f.seen):
                valid = []
                for now in frames[j:j+5]:
                    h = now.h[1]
                    if h[DEAD]:
                        continue
                    for k in now.seen:
                        d = dist(h, now.h[k])
                        if (0 if h[RANGE] < 280 else 280) <= d <= h[RANGE]+80:
                            valid.append(round(d, 2))
                return j, u[RANGE], valid
        return None
    pair = [contact(left), contact(probe)]
    if None in pair:
        return None, pair
    short, long = sorted(pair, key=lambda c: c[1])
    if not short[1] < 280 <= long[1]:
        raise ValueError("invalid swap")
    return int(bool(short[2] and long[2] and max(long[2])-min(short[2]) >= 100)), pair


def risks(frames):
    for j, f in enumerate(frames):
        if j < 2 or f.q != frames[j-2].q:
            continue
        early = frames[j-2]
        for i in f.own:
            if f.h[i][DEATHS] <= frames[j-1].h[i][DEATHS]:
                continue
            h = early.h[i]
            friends, foes = early.counts(h)
            if 1 <= h[HP] <= 30 and not h[BUSY] and h[EXIT] and not h[BACK] and foes > friends:
                yield [f.q, f.t, i]
