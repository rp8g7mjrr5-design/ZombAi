"""The restart check's verdicts (restart_check.py): the log, the two snapshots, a bot's result."""
import copy
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import restart_check as rc  # noqa: E402

BEFORE = {
    "world": "1121:0:256",
    "bench_kind": "workbench",
    "structures": [
        {"id": 3, "owner": "bot1_6", "kind": "workbench", "tier": 0, "pos": [4.0, 1.2, -3.0], "turn": 0.5, "hp": 0, "contents": ""},
        {"id": 4, "owner": "bot1_6", "kind": "foundation", "tier": 1, "pos": [6.0, 1.3, -3.0], "turn": 0.5, "hp": 300, "contents": ""},
        {"id": 9, "owner": "bot1_6", "kind": "chest", "tier": 0, "pos": [7.0, 1.3, -2.0], "turn": 0.5, "hp": 0,
         "contents": "{\"ash_wood\":2}"},
    ],
    "characters": {
        "bot1_6": {"pos": [5.0, 1.25, -1.0], "pack": {"stone": 3, "ash_wood": 1}},
        "bot1_2": {"pos": [-2.0, 0.9, 8.0], "pack": {}},
    },
}

LOG = """[server] storage ready: postgres
[structures] world 0 (1121:0:256): 1 workbench standing
[structures] world 0: 2 built pieces standing
[server] listening on 7777
"""


class LogLines(unittest.TestCase):
    def test_every_saved_structure_stood_back_up(self):
        self.assertEqual(rc.counts(BEFORE), (1, 2))
        self.assertEqual(rc.log_problems(LOG, BEFORE), [])

    def test_a_piece_that_did_not_come_back(self):
        log = LOG.replace("2 built pieces", "1 built piece")
        problems = rc.log_problems(log, BEFORE)
        self.assertEqual(len(problems), 1)
        self.assertIn("1 built piece(s) back up, the store holds 2", problems[0])

    def test_a_bench_that_did_not_come_back(self):
        log = LOG.replace("1 workbench standing", "0 workbenches standing")
        self.assertIn("0 workbench(es)", rc.log_problems(log, BEFORE)[0])

    def test_another_world_is_a_problem(self):
        log = LOG.replace("(1121:0:256)", "(1126:4:3000)")
        self.assertIn("loaded world 1126:4:3000", rc.log_problems(log, BEFORE)[0])

    def test_no_lines_at_all(self):
        self.assertEqual(len(rc.log_problems("[server] listening\n", BEFORE)), 2)


class Snapshots(unittest.TestCase):
    def test_unchanged_passes(self):
        self.assertEqual(rc.snapshot_problems(BEFORE, copy.deepcopy(BEFORE)), [])

    def test_a_tiny_settle_passes(self):
        after = copy.deepcopy(BEFORE)
        after["characters"]["bot1_2"]["pos"] = [-2.0, 0.91, 8.0]
        after["structures"][0]["pos"] = [4.00001, 1.2, -3.0]
        self.assertEqual(rc.snapshot_problems(BEFORE, after), [])

    def test_lost_chest_contents(self):
        after = copy.deepcopy(BEFORE)
        after["structures"][2]["contents"] = ""
        problems = rc.snapshot_problems(BEFORE, after)
        self.assertEqual(len(problems), 1)
        self.assertIn("chest (row 9): contents", problems[0])

    def test_a_gone_row_and_a_stone_wall_back_to_wood(self):
        after = copy.deepcopy(BEFORE)
        del after["structures"][0]
        after["structures"][0]["tier"] = 0
        problems = rc.snapshot_problems(BEFORE, after)
        self.assertEqual(len(problems), 2)
        self.assertIn("workbench (row 3) is gone", problems[0])
        self.assertIn("tier was 1", problems[1])

    def test_moved_character_and_changed_pack(self):
        after = copy.deepcopy(BEFORE)
        after["characters"]["bot1_6"] = {"pos": [9.0, 1.25, -1.0], "pack": {"stone": 3}}
        problems = rc.snapshot_problems(BEFORE, after)
        self.assertEqual(len(problems), 2)
        self.assertIn("saved at", problems[0])
        self.assertIn("pack", problems[1])

    def test_pack_counts_read_as_floats_still_match(self):
        after = copy.deepcopy(BEFORE)
        after["characters"]["bot1_6"]["pack"] = {"stone": 3.0, "ash_wood": 1.0}
        self.assertEqual(rc.snapshot_problems(BEFORE, after), [])

    def test_a_bot_that_walked_is_judged_by_where_it_last_saw_itself(self):
        after = copy.deepcopy(BEFORE)
        after["characters"]["bot1_6"]["pos"] = [12.0, 1.4, 3.0]
        self.assertEqual(rc.snapshot_problems(BEFORE, after, {"bot1_6": [12.2, 1.4, 3.0]}), [])
        problems = rc.snapshot_problems(BEFORE, after, {"bot1_6": [5.0, 1.25, -1.0]})
        self.assertEqual(len(problems), 1)
        self.assertIn("last saw itself", problems[0])

    def test_a_lost_character(self):
        after = copy.deepcopy(BEFORE)
        del after["characters"]["bot1_2"]
        self.assertIn("bot1_2's character is gone", rc.snapshot_problems(BEFORE, after)[0])


class BotResult(unittest.TestCase):
    def test_a_bot_that_came_back(self):
        r = {"failures": [], "stats": {"behaviours": {"qa_restart": {"pos_ok": True, "pack_ok": True}}}}
        self.assertEqual(rc.bot_problems("bot1_2", r), [])

    def test_a_bot_that_never_checked(self):
        r = {"failures": ["[qa_restart] never logged in to the restarted server"], "stats": {"behaviours": {}}}
        self.assertEqual(len(rc.bot_problems("bot1_2", r)), 3)


if __name__ == "__main__":
    unittest.main()
