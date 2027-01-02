"""Frozen schedule v1. The hash sort avoids depending on a Python RNG release."""
import hashlib
import itertools
import json

MAPS = ("zone_yard", "charge_works", "twin_rails", "twin_towers", "crate_docks")
TANK = "aegis anchor frost rail breakwater bedrock".split()
CARRY = "drift blade ember falcon cinderline downpour".split()
SUPPORT = "lumen seer tide echo harborlight banner".split()


def key(*parts):
    return hashlib.sha256(json.dumps(parts).encode()).hexdigest()


def schedule(pool):
    # Reserve diagonal tank/support combinations for development, including swaps.
    teams = [p for p in itertools.product(TANK, CARRY, SUPPORT)
             if (TANK.index(p[0]) == SUPPORT.index(p[2])) == (pool == "dev")]
    pairs = [(a, b) for a in teams for b in teams
             if not set(a).intersection(b) and b[1] != "blade"]
    for m, mid in enumerate(MAPS):
        rows = sorted(pairs, key=lambda p: key("tactics1", mid, p))
        for i, (a, b) in enumerate(rows[:12 if pool == "dev" else 100]):
            swap = "blade" if a[1] != "blade" else next(c for c in CARRY if c not in (a[1], b[1]))
            yield dict(map=mid, seed=41231000 + m * 1000 + (500 if pool == "dev" else 0) + i,
                       a=list(a), b=list(b), swap=swap)


if __name__ == "__main__":
    for group in ("dev", "test"):
        for row in schedule(group):
            print(json.dumps(dict(pool=group, **row)))
