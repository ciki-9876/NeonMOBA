"""Schedule and output safeguards for the standalone R7 comparison."""
from collections import Counter
from pathlib import Path
import tempfile
import unittest

import seventh_run as run


class SeventhTest(unittest.TestCase):
    def test_matched_schedule(self):
        rows = run.schedule("blind")
        self.assertEqual(Counter(r["map"] for r in rows), {m: 100 for m in run.MAPS})
        self.assertEqual(len({r["seed"] for r in rows}), 500)
        seen = set()
        probes = 0
        for spec in rows:
            matches = run.matches(spec)
            self.assertTrue(seen.isdisjoint(matches))
            seen.update(matches)
            self.assertEqual(spec["swap"] is None, spec["b"][1] == "blade")
            tasks = run.balanced.jobs(spec, "r7_final")
            self.assertEqual([(r["side"], r["probe"]) for r in tasks[:2]],
                             [(0, False), (1, False)])
            self.assertEqual(len(tasks), 2 + bool(spec["swap"]))
            if spec["swap"]:
                self.assertEqual((tasks[2]["side"], tasks[2]["probe"]), (0, True))
                probes += 1
        self.assertEqual(probes, 416)
        self.assertEqual(len(seen), 500 + probes)

    def test_output_lock(self):
        with tempfile.TemporaryDirectory() as tmp:
            dst = Path(tmp)
            extra = dst / "unrelated.txt"
            extra.write_text("retain", encoding="utf8")
            with self.assertRaises(ValueError):
                run.lock(dst, {"mode": "smoke"})
            self.assertEqual(extra.read_text(encoding="utf8"), "retain")
            target = dst / "result"
            target.mkdir()
            run.lock(target, {"mode": "smoke"})
            run.lock(target, {"mode": "smoke"})
            with self.assertRaises(ValueError):
                run.lock(target, {"mode": "full"})


if __name__ == "__main__":
    unittest.main()
