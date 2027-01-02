"""A fresh development / validation / exam split, independent of v1 and R2."""
from functools import lru_cache
from itertools import product

from draw import TANK,CARRY,SUPPORT,MAPS,key
from reserve import POOLS as LEGACY, pairings, schedule as legacy

DESIGN = {"train":(68100000,8), "select":(68110000,12), "exam":(68200000,100)}
POOLS = LEGACY+tuple(DESIGN)


@lru_cache(maxsize=1)
def _draw():
    from skills import fixtures, POOLS as DRILLS
    seen = {frozenset((tuple(r["a"]),tuple(r["b"]))) for p in DRILLS for r in fixtures(p)}
    for pool in LEGACY:
        for row in legacy(pool):
            seen.update(pairings(row))
    result = {}
    for cohort, (base,n) in DESIGN.items():
        def group(t):
            return (SUPPORT.index(t[2])-TANK.index(t[0]))%len(SUPPORT)
        trios = [t for t in product(TANK,CARRY,SUPPORT)
                 if (group(t)==0 if cohort=="train" else group(t)==1 if cohort=="select" else group(t)>=2)]
        pairs = [(a,b) for a in trios for b in trios if "blade"!=b[1] and set(a).isdisjoint(b)]
        rows = []
        for m,mid in enumerate(MAPS):
            i = 0
            for a,b in sorted(pairs,key=lambda p:key("academy-r1",cohort,mid,p)):
                swap = "blade" if a[1]!="blade" else next(c for c in CARRY if c not in (a[1],b[1]))
                row = dict(map=mid,seed=base+m*1000+i,a=list(a),b=list(b),swap=swap)
                if not seen.isdisjoint(pairings(row)):
                    continue
                rows.append(row)
                seen.update(pairings(row))
                i += 1
                if i==n:
                    break
            if i!=n:
                raise ValueError("schedule exhausted")
        result[cohort] = rows
    return result


def schedule(pool):
    yield from (_draw()[pool] if pool in DESIGN else legacy(pool))
