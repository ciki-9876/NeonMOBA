"""Synthetic boundary tests for the scorer. These are never counted as match data."""
import unittest
from draw import MAPS, TANK, CARRY, SUPPORT, schedule
from grade import Frame, evaluate, diagnostic, risks, adaptation, GX, MODE, BACK, HP, DEATHS, EXIT, RANGE
from report import bootstrap, METRICS
from paired import paired, RATES
from reserve import schedule as reserved, pairings


def frame(t, x=500, q=1):
    units = [[x, 0, 100, False, False, 220, 470, True, "idle", 0, 0, False, True, 0, 0, 0, 0, 0]
             for _ in range(6)]
    sites = [["z", 0, 0, 100, [400]*6, "mid", [0,0]], ["cover", 0, 0, 600, [0]*6]]
    return Frame([q, t, [0,0], sites, units, ["group","group"]], 0)


class Checks(unittest.TestCase):
    def test_reserve(self):
        used, seeds, dev = set(),set(),set()
        for pool in ("dev","test","confirm"):
            current = list(reserved(pool))
            self.assertEqual(current,list(reserved(pool)))
            for mid in MAPS:
                self.assertEqual(sum(r["map"]==mid for r in current),12 if pool=="dev" else 100)
            for r in current:
                self.assertNotIn(r["seed"],seeds)
                seeds.add(r["seed"])
                pairs = pairings(r)
                if pool=="dev":
                    dev.update(t for pair in pairs for t in pair)
                if pool=="confirm":
                    self.assertEqual(len(pairs),2)
                    self.assertTrue(used.isdisjoint(pairs))
                    self.assertIn("blade",(r["a"][1],r["swap"]))
                    for pair in pairs:
                        self.assertTrue(dev.isdisjoint(pair))
                        self.assertEqual(len(set().union(*pair)),6)
                used.update(pairs)

    def test_matched_seeds(self):
        def row(n,d):
            return {m:(n,d) for m in RATES}
        a = {"m":{1:row(0,1),2:row(2,2)}}
        b = {"m":{2:row(2,3),1:row(1,1)}}
        same = paired(a,a,100)[0]
        self.assertEqual((same["low"],same["high"]),(0,0))
        delta = paired(a,b,100)[0]
        self.assertAlmostEqual(delta["change"],3/4-2/3)
        self.assertAlmostEqual(delta["low"],2/3-1)
        self.assertEqual(delta["high"],1)
        del b["m"][2]
        with self.assertRaises(ValueError):
            paired(a,b,100)

    def test_draw(self):
        groups = {}
        for pool, n in [("dev",12), ("test",100)]:
            draw = list(schedule(pool))
            self.assertEqual(len(set(x["seed"] for x in draw)), 5*n)
            groups[pool] = set()
            for mid in MAPS:
                self.assertEqual(sum(x["map"] == mid for x in draw), n)
            for x in draw:
                self.assertEqual(len(set(x["a"]+x["b"])), 6)
                self.assertNotIn(x["swap"], x["b"]+x["a"])
                self.assertIn("blade", (x["a"][1], x["swap"]))
                for team in (x["a"], x["b"], [x["a"][0],x["swap"],x["a"][2]]):
                    self.assertTrue(team[0] in TANK and team[1] in CARRY and team[2] in SUPPORT)
                    groups[pool].add(tuple(team))
        self.assertFalse(groups["dev"] & groups["test"])

    def test_order_is_not_arrival(self):
        fs = [frame(i) for i in range(7)]
        fs[1].h[0][MODE] = "guard"
        a = evaluate("zone", fs)[1]
        self.assertEqual([(v["choice"],v["execute"]) for v in a], [(1,0)])
        fs[-1].h[0][0] = 100
        self.assertEqual(evaluate("zone", fs)[1][0]["execute"], 1)
        self.assertEqual(evaluate("zone", fs[:6])[0]["开节","cut"], 1)
        fs[-1].q = 2
        self.assertEqual(evaluate("zone", fs)[1], [])

    def test_exclusive(self):
        fs = [frame(t) for t in range(1,8)]
        for f in fs:
            f.s["z"][6] = [1,1]
            f.h[0][0] = 50
            f.h[1][HP] = f.h[2][HP] = 24
        self.assertEqual(evaluate("zone", fs)[0]["齐占","unreachable"], 1)
        for f in fs:
            f.h[2][HP] = 25
        self.assertEqual(evaluate("zone", fs)[1][0]["execute"], 1)

    def test_switch(self):
        fs = [frame(t, 0) for t in range(45,53)]
        for f in fs[1:]:
            f.s["z"][5] = "top"
        self.assertEqual(evaluate("zone", fs, diagnostic)[0]["亮点","graded"], 1)

    def test_visibility_and_health(self):
        fs = [frame(i) for i in range(3)]
        fs[0].h[0][HP] = 15
        fs[0].h[1][0] = 1500
        fs[2].h[0][DEATHS] = 1
        self.assertEqual(list(risks(fs)), [[1,2,0]])
        fs[0].h[0][EXIT] = False
        self.assertFalse(list(risks(fs)))
        fs[0].h[0][EXIT] = True
        fs[0].h[0][BACK] = True
        self.assertFalse(list(risks(fs)))

    def test_swap(self):
        a,b = [frame(t) for t in range(33)], [frame(t) for t in range(33)]
        for f in a:
            f.h[1][RANGE] = 150
        for f in b:
            f.h[1][0] += 450
        self.assertEqual(adaptation(a,b)[0], 1)
        for f in b:
            f.h[1][0] += 1000
        self.assertIsNone(adaptation(a,b)[0])

    def test_seed_cluster(self):
        sample = [{m:[1,2] for m in METRICS} for i in range(3)]
        self.assertEqual(bootstrap({"x":sample})["all"]["win"], [3,6,.5,.5])


if __name__ == "__main__":
    unittest.main()
