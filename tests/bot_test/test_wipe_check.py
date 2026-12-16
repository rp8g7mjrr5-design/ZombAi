"""The wipe phase's verdicts (wipe_check.py): the server's log, a bot's result, the store after."""
import copy
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import wipe_check as wc  # noqa: E402

LOG = """[server] storage ready: postgres
[server] wipes: monthly, world 1 (seed 1126), next wipe Thursday 7 January, 19:00 UTC
[structures] world 1 (1126:4:1500): 0 workbenches standing
[structures] world 1: 0 built pieces standing
[server] test only: the date is moved so world 1 wipes in 95 s
[server] listening on port 7777 via enet, protocol v28
[server] wipe: world 1 ends, saving and sending everyone off
[structures] world 7 (847668310:4:1500): 0 workbenches standing
[structures] world 7: 0 built pieces standing
[server] wipe: new world 7, kingdom seed 847668310, 1500 m (gen 4), spawn (-529, -172); next wipe Thursday 4 February, 19:00 UTC
"""

SNAP = {
    "current_world": {"id": 7, "seed": 847668310, "gen_version": 4, "size_m": 1500.0, "wipes_at": 1801594800},
    "old": {"id": 1, "spec": "1126:4:1500"},
    "new": {"id": 7, "spec": "847668310:4:1500"},
    "old_rows": ["workbench"],
    "new_rows": [],
    "characters": {
        "b_on": {"world_id": 7, "pack": {}, "archive": [{"world_id": 1, "pack": {"arrow": 10, "short_bow": 1}}]},
        "b_off": {"world_id": 7, "pack": {}, "archive": [{"world_id": 1, "pack": {"arrow": 10, "short_bow": 1}}]},
    },
}
BEFORE = {"b_on": {"arrow": 10, "short_bow": 1}, "b_off": {"arrow": 10, "short_bow": 1}}


class LogLines(unittest.TestCase):
    def test_a_wipe_that_rolled_a_clean_new_island(self):
        self.assertEqual(wc.log_problems(LOG), [])
        self.assertEqual(wc.worlds(LOG), ("1:1126:4:1500", "7:847668310:4:1500"))

    def test_no_wipe_at_all(self):
        log = LOG.split("[server] wipe: world")[0]
        self.assertEqual(wc.log_problems(log), ["the island was never wiped"])
        self.assertEqual(wc.worlds(log), ("1:1126:4:1500", None))

    def test_wipes_never_turned_on(self):
        self.assertEqual(wc.log_problems("[server] wipes: off\n"), ["the wipe server never turned monthly wipes on"])

    def test_the_date_was_never_moved(self):
        log = LOG.replace("[server] test only: the date is moved so world 1 wipes in 95 s\n", "")
        self.assertEqual(wc.log_problems(log), ["the wipe server never moved its date (--wipe-in)"])

    def test_the_new_island_kept_the_old_seed(self):
        log = LOG.replace("kingdom seed 847668310", "kingdom seed 1126")
        self.assertTrue(any("old seed" in p for p in wc.log_problems(log)))

    def test_the_new_island_stood_the_old_ones_bench_up(self):
        log = LOG.replace("[structures] world 7 (847668310:4:1500): 0 workbenches", "[structures] world 7 (847668310:4:1500): 1 workbench")
        self.assertEqual(wc.log_problems(log), ["the new island stood 1 workbench(es) of the old one back up"])
        log = LOG.replace("[structures] world 7: 0 built pieces", "[structures] world 7: 2 built pieces")
        self.assertEqual(wc.log_problems(log), ["the new island stood 2 built piece(s) of the old one back up"])


class Bots(unittest.TestCase):
    def test_both_ways_of_meeting_the_wipe(self):
        on = {"failures": [], "stats": {"logins": 2, "warned_at": 25.0, "wipe_line_at": 85.0}}
        off = {"failures": [], "stats": {"logins": 2, "warned_at": 25.0}}
        self.assertEqual(wc.bot_problems("b_on", on, True), [])
        self.assertEqual(wc.bot_problems("b_off", off, False), [])

    def test_sent_off_without_a_word(self):
        on = {"failures": [], "stats": {"logins": 2, "warned_at": 25.0}}
        self.assertEqual(len(wc.bot_problems("b_on", on, True)), 1)

    def test_never_came_back_and_its_own_failures(self):
        r = {"failures": ["[qa_wipe] never came back"], "stats": {"logins": 1}}
        problems = wc.bot_problems("b_off", r, False)
        self.assertIn("b_off: [qa_wipe] never came back", problems)
        self.assertTrue(any("1 login(s)" in p for p in problems))
        self.assertTrue(any("warning" in p for p in problems))


class Store(unittest.TestCase):
    def test_everything_kept_and_nothing_carried_over(self):
        self.assertEqual(wc.snapshot_problems(SNAP, BEFORE, 1), [])

    def test_a_pack_that_was_not_archived(self):
        snap = copy.deepcopy(SNAP)
        snap["characters"]["b_off"]["archive"] = []
        problems = wc.snapshot_problems(snap, BEFORE, 1)
        self.assertEqual(len(problems), 1)
        self.assertIn("is gone", problems[0])

    def test_an_archive_that_lost_an_item(self):
        snap = copy.deepcopy(SNAP)
        snap["characters"]["b_on"]["archive"][0]["pack"] = {"short_bow": 1}
        self.assertIn("kept", wc.snapshot_problems(snap, BEFORE, 1)[0])

    def test_a_pack_carried_onto_the_new_island_and_an_old_world(self):
        snap = copy.deepcopy(SNAP)
        snap["characters"]["b_on"]["pack"] = {"arrow": 10}
        snap["characters"]["b_on"]["world_id"] = 1
        problems = wc.snapshot_problems(snap, BEFORE, 1)
        self.assertEqual(len(problems), 2)

    def test_the_old_islands_bench_row_deleted(self):
        snap = copy.deepcopy(SNAP)
        snap["old_rows"] = []
        self.assertIn("a wipe deleted them", wc.snapshot_problems(snap, BEFORE, 1)[0])
        self.assertEqual(wc.snapshot_problems(snap, BEFORE, 0), [], "no bench set down, none to keep")

    def test_rows_on_the_new_island_and_the_wrong_current_world(self):
        snap = copy.deepcopy(SNAP)
        snap["new_rows"] = ["workbench"]
        snap["current_world"]["id"] = 1
        self.assertEqual(len(wc.snapshot_problems(snap, BEFORE, 1)), 2)

    def test_a_bot_missing_from_the_store(self):
        snap = copy.deepcopy(SNAP)
        del snap["characters"]["b_off"]
        self.assertEqual(wc.snapshot_problems(snap, BEFORE, 1), ["b_off: not in the store after the wipe"])


if __name__ == "__main__":
    unittest.main()
