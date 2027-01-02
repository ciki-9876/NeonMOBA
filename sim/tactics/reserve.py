"""Independent confirmation. The v1 draw and scored definitions remain untouched."""
from functools import lru_cache
from itertools import product

import draw

POOLS = ("dev", "test", "confirm")


def pairings(row):
    a, b = tuple(row["a"]), tuple(row["b"])
    alt = a[0], row["swap"], a[2]
    return {frozenset((team, b)) for team in (a, alt)}


@lru_cache(maxsize=1)
def _confirm():
    seen = set()
    for pool in ("dev", "test"):
        for row in draw.schedule(pool):
            seen.update(pairings(row))
    teams = [t for t in product(draw.TANK, draw.CARRY, draw.SUPPORT)
             if draw.TANK.index(t[0]) != draw.SUPPORT.index(t[2])]
    legal = [(a, b) for a in teams for b in teams if not set(a).intersection(b) and b[1] != "blade"]
    out = []
    for m, mid in enumerate(draw.MAPS):
        n = 0
        for a, b in sorted(legal, key=lambda p: draw.key("recheck-v1", mid, p)):
            swap = "blade" if a[1] != "blade" else next(x for x in draw.CARRY if x not in (a[1], b[1]))
            r = dict(map=mid, seed=57100000 + m*1000 + n, a=list(a), b=list(b), swap=swap)
            if not seen.isdisjoint(pairings(r)):
                continue
            seen.update(pairings(r))
            out.append(r)
            n += 1
            if n == 100:
                break
        if n != 100:
            raise ValueError(mid)
    return out


def schedule(pool):
    if pool not in POOLS:
        raise ValueError(pool)
    yield from (_confirm() if pool == "confirm" else draw.schedule(pool))
