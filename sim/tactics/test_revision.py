import unittest
from pathlib import Path
from tempfile import TemporaryDirectory

from balanced import draw, verify, jobs
from grade import evaluate
from score_v2 import observed, one_kind
from test_grade import frame
from snapshot_guard import sources, lock


class Tests(unittest.TestCase):
    def test_trigger(self):
        for t in (45,46,49):
            fs = [frame(i,0) for i in range(t-1,t+7)]
            for f in fs[1:]:
                f.s["z"][5]="top"
            self.assertEqual([k for k,_ in observed("zone",fs[1],fs[0])].count("亮点"),1)
            self.assertFalse(any(k=="亮点" for k,_ in observed("zone",fs[2],fs[1])))
            c,r = evaluate("zone",fs,one_kind("亮点"))
            self.assertEqual((c["亮点","graded"],r[0]["t"]),(1,t))
            fs[0].q = 0
            self.assertFalse(any(k=="亮点" for k,_ in observed("zone",fs[1],fs[0])))

    def test_separate_lock(self):
        fs = [frame(t,0) for t in range(10)]
        self.assertEqual(evaluate("zone",fs,observed)[0]["空点","busy"],1)
        self.assertEqual(evaluate("zone",fs,one_kind("空点"))[0]["空点","graded"],1)

    def test_balance(self):
        rows = draw()
        self.assertEqual(rows,draw())
        self.assertEqual(sum(len(jobs(r,"old")) for r in rows),170)
        rows[0]["a"][1] = rows[1]["a"][1]
        with self.assertRaises(ValueError):
            verify(rows)

    def test_lock(self):
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            src,out = root/"project",root/"test"
            src.mkdir()
            out.mkdir()
            p = src/"hero.gd"
            p.write_bytes(b"first")
            lock(out,sources(src))
            p.write_bytes(b"changed")
            with self.assertRaises(ValueError):
                lock(out,sources(src))


if __name__=="__main__":
    unittest.main()
