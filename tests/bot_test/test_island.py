"""The bot test's island phase: what an island server's log and each island bot must show."""
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import run_bot_test as r  # noqa: E402


def verdict(failures=(), waits=(0.3, 0.1)) -> dict:
    return {"failures": list(failures), "stats": {"login_waits": list(waits)}}


class IslandLog(unittest.TestCase):
    def test_the_island_asked_for(self):
        text = "[server] listening\n[server] world: kingdom seed 1126, 3000 m (gen 3), spawn (-260, 1061), 32 ruins\n"
        self.assertEqual(r.island_log_problems(text, "1126:3:3000"), [])

    def test_another_world_fails(self):
        self.assertTrue(r.island_log_problems("[server] world: Ashgrove (gen 0, 512 m)\n", "1126:2:3000"))
        text = "[server] world: kingdom seed 1126, 3000 m (gen 3), spawn (0, 0)\n"
        self.assertTrue(r.island_log_problems(text, "1126:2:3000"))

    def test_islands_are_the_live_one_and_v3(self):
        gens = sorted(int(spec.split(":")[1]) for spec, _ in r.ISLANDS)
        self.assertEqual(gens, [2, 3])
        for spec, count in r.ISLANDS:
            self.assertEqual(spec.split(":")[2], "3000")
            self.assertGreater(count, 0)
        # The bigger crowd goes on the newest island, the one players join from the 3 December wipe.
        self.assertEqual(max(r.ISLANDS, key=lambda s: s[1])[0].split(":")[1], "3")


class IslandBot(unittest.TestCase):
    def test_a_good_bot(self):
        self.assertEqual(r.island_bot_problems("b", verdict()), [])

    def test_its_own_failures_count(self):
        self.assertEqual(r.island_bot_problems("b", verdict(["never made a wooden_axe"])), ["b: never made a wooden_axe"])

    def test_a_slow_login_fails(self):
        out = r.island_bot_problems("b", verdict(waits=(0.2, r.ISLAND_LOGIN_MAX + 0.5)))
        self.assertEqual(len(out), 1)
        self.assertIn("a login took", out[0])

    def test_no_timed_login_fails(self):
        self.assertEqual(r.island_bot_problems("b", verdict(waits=())), ["b: no login was timed"])


if __name__ == "__main__":
    unittest.main()
