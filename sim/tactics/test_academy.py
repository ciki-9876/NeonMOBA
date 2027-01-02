"""Isolation, paired analysis, and independent search/exam criteria."""
from collections import Counter
import unittest
from cohorts import DESIGN, MAPS, LEGACY, schedule, pairings
from skills import fixtures, POOLS, paired
from search import PRESETS, assess, TARGET
from uncertain import bands, contrast


class Audit(unittest.TestCase):
    def test_incomplete_pair(self):
        self.assertEqual(contrast(1,None),(-1,1))
        self.assertEqual(contrast(None,2),(-2,0))
        self.assertEqual(contrast(None,None),(-2,2))
        self.assertEqual(contrast(1,2),(-1,-1))
        first = [[1,1,0,2,-1,1],[0,0,1,1,-1,-1]]
        second = [[1,1,1,1,0,0]]
        a,b,all_maps = bands({"m":first,"n":second},draws=200)
        self.assertEqual(all_maps[1],6)
        self.assertEqual(all_maps[2][0],[2,2,2,4,-2,0])
        for x,y,total in zip(a[2],b[2],all_maps[2]):
            self.assertEqual([s+t for s,t in zip(x,y)],total)
            self.assertEqual(total[0]-total[3],total[4])
            self.assertEqual(total[1]-total[2],total[5])

    def test_cohorts(self):
        previous = {p for name in LEGACY for r in schedule(name) for p in pairings(r)}
        previous.update(frozenset((tuple(r["a"]),tuple(r["b"]))) for name in POOLS for r in fixtures(name))
        seeds = {r["seed"] for name in LEGACY for r in schedule(name)}
        groups = set()
        for name,(_,n) in DESIGN.items():
            roster = list(schedule(name))
            self.assertEqual(Counter(r["map"] for r in roster),Counter({k:n for k in MAPS}))
            active = set()
            for r in roster:
                self.assertNotIn(r["seed"],seeds)
                seeds.add(r["seed"])
                pairs = pairings(r)
                self.assertTrue(previous.isdisjoint(pairs))
                previous.update(pairs)
                for p in pairs:
                    self.assertEqual(len(set().union(*p)),6)
                    active.update(p)
            self.assertTrue(groups.isdisjoint(active))
            groups.update(active)
            self.assertEqual(len(set().union(*active)),18)

    def test_experiment(self):
        self.assertEqual(len(PRESETS),9)
        self.assertEqual(PRESETS["coach_00"],{})
        for k in ("advance","escort","health","flex"):
            self.assertEqual(sorted(Counter(w[k] for w in PRESETS.values() if w).values()),[4,4])
        self.assertEqual(list(TARGET.values()),[.92,.85,.8,.8,.55])

    def test_control_lock(self):
        rows = [dict(hero="a",seed=1,value=i,probe="reaction",result=12-i,lock="x") for i in (1,2,3)]
        self.assertEqual(paired(rows,[1,2,3])["delta"],-2)
        with self.assertRaises(ValueError):
            paired(rows+rows,[1,2,3])
        rows[1]["lock"]="y"
        with self.assertRaises(ValueError):
            paired(rows,[1,2,3])

    def test_no_substitution(self):
        def stats():
            return {m:[96,100,.75,.99] for m in (*TARGET,"delta")}
        a = dict(quantity=8,ticks=100)
        book = dict(stats={k:stats() for k in (*MAPS,"all")},totals={k:dict(teams=[a,a]) for k in MAPS})
        self.assertFalse(assess(book,book,book)["miss"])
        book["stats"][MAPS[0]]["execute"][0]=79
        book["stats"][MAPS[2]]["choice"][0]=84
        book["stats"]["all"]["win"][2]=.50
        book["stats"]["all"]["adjust"][0]=79
        miss = assess(book,book,book)["miss"]
        for text in ("zone_yard:execute","twin_rails:choice","winCI","adjust"):
            self.assertIn(text,miss)


if __name__=="__main__":
    unittest.main()
