"""The bot test's basics run: one bot's first hour, every step played in order and reported."""
import re
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import fun_report  # noqa: E402
import run_bot_test as r  # noqa: E402

BEHAVIOUR = Path(__file__).resolve().parent / "behaviours" / "qa_basics_run.gd"
NIGHT = Path(__file__).resolve().parent / "behaviours" / "qa_basics_night.gd"


def full_row(**over) -> dict:
    row = {"steps": {"look": 0.4, "ashore": 0.5, "pickaxe": 21.3, "weapon": 25.0, "ruin": 70.2,
                     "fight": 78.9, "loot": 84.1, "camp": 140.6, "eat": 151.2,
                     "bow": 190.4, "hunt": 231.0, "cook": 244.8, "fire": 290.1, "night": 455.0},
           "pending": [], "stopped_at": "", "why": "", "downs": 1, "detours": 3}
    row.update(over)
    return row


class BasicsRun(unittest.TestCase):
    def test_steps_match_the_behaviour(self):
        text = BEHAVIOUR.read_text()
        steps = re.search(r"const STEPS := \[(.*?)\]", text).group(1)
        night = re.search(r"const NIGHT_STEPS := \[(.*?)\]", NIGHT.read_text()).group(1)
        pending = re.search(r"const PENDING := \[(.*?)\]", text).group(1)
        self.assertEqual([s.strip().strip('"') for s in (steps + "," + night).split(",")], fun_report.BASICS_STEPS)
        self.assertEqual([s.strip().strip('"') for s in pending.split(",") if s.strip()], fun_report.BASICS_PENDING)

    def test_a_full_run_passes(self):
        self.assertEqual(r.basics_problems(full_row()), [])

    def test_a_missing_step_fails_and_says_why(self):
        row = full_row(why="no Zombai came to fight")
        del row["steps"]["fight"]
        del row["steps"]["loot"]
        probs = r.basics_problems(row)
        self.assertEqual(len(probs), 1, probs)
        self.assertIn("fight, loot", probs[0])
        self.assertIn("no Zombai came to fight", probs[0])

    def test_steps_out_of_order_fail(self):
        row = full_row()
        row["steps"]["ruin"] = 10.0
        self.assertTrue(any("out of order" in p for p in r.basics_problems(row)))

    def test_a_fight_on_the_way_is_fine_but_not_before_the_club(self):
        row = full_row()
        row["steps"]["fight"] = 40.0  # a walker out in the open, before the ruin
        self.assertEqual(r.basics_problems(row), [])
        row["steps"]["fight"] = 10.0
        self.assertTrue(any("before the club" in p for p in r.basics_problems(row)))

    def test_a_hunt_skipped_for_a_reason_is_reported_not_failed(self):
        row = full_row(skipped={"hunt": "no herd within 700 m", "cook": "no herd within 700 m"})
        del row["steps"]["hunt"]
        del row["steps"]["cook"]
        self.assertEqual(r.basics_problems(row), [])
        rows = {"a": {"first_reward_s": 8.0, "longest_dead_s": 40.0, "longest_wait_s": 0.1,
                      "rewards_per_min": 5.0, "loops_completed": 0}}
        s = fun_report.summarise(rows)
        s["basics"] = fun_report.basics_summary(row)
        text = fun_report.table(rows, s)
        self.assertIn("hunt skipped, cook skipped", text)
        self.assertIn("(skipped: no herd within 700 m)", text)
        del row["steps"]["bow"]
        self.assertTrue(any("never got to bow" in p for p in r.basics_problems(row)))

    def test_no_steps_fails(self):
        self.assertEqual(r.basics_problems({}), ["the basics bot reported no steps"])

    def test_the_run_goes_in_the_fun_report(self):
        b = fun_report.basics_summary(full_row())
        self.assertEqual(b["steps"]["pickaxe"], 21.3)
        rows = {"a": {"first_reward_s": 8.0, "longest_dead_s": 40.0, "longest_wait_s": 0.1,
                      "rewards_per_min": 5.0, "loops_completed": 0}}
        s = fun_report.summarise(rows)
        s["basics"] = b
        self.assertIn("basics run: look 0.4 s, ashore 0.5 s, pickaxe 21.3 s, weapon 25 s, ruin 70.2 s, "
                      "fight 78.9 s, loot 84.1 s, camp 140.6 s, eat 151.2 s, bow 190.4 s, hunt 231 s, cook 244.8 s, "
                      "fire 290.1 s, night 455 s; not played yet: none", fun_report.table(rows, s))
        short = fun_report.basics_summary({"steps": {"look": 0.5}, "stopped_at": "ashore"})
        self.assertIsNone(short["steps"]["loot"])
        self.assertIn("cook never", fun_report.table(rows, dict(s, basics=short)))

    def test_the_clock_is_daylight_for_the_whole_run(self):
        # WorldClock: DAY_START 0.30, DUSK_START 0.70; the run plays BASICS_PLAY seconds of a 40-minute day.
        self.assertGreaterEqual(r.BASICS_AT_FRACTION, 0.30)
        self.assertLess(r.BASICS_AT_FRACTION + (r.BASICS_PLAY + 60) / r.DAY_SECONDS, 0.70)

    def test_a_meal_after_the_loot(self):
        row = full_row()
        row["steps"]["eat"] = 100.0  # before the camp: out of order
        self.assertTrue(any("out of order" in p for p in r.basics_problems(row)))
        row = full_row()
        del row["steps"]["eat"]
        self.assertTrue(any("never got to eat" in p for p in r.basics_problems(row)))

    def test_a_little_hungry_but_never_full_or_low(self):
        # Needs: FULL_AT 95 refuses a meal; LOW_AT 50 would nag the player-facing hunger line.
        self.assertGreaterEqual(r.BASICS_HUNGER, 50)
        self.assertLess(r.BASICS_HUNGER + 10, 95)  # berries give 10

    def test_the_night_leg_comes_just_before_nightfall(self):
        # The night leg's clock: BASICS_DUSK_LEAD seconds of dusk before WorldClock.NIGHT_START,
        # still after DUSK_START (0.70), so the fire is lit in the gloaming, not by day.
        start = r.BASICS_NIGHT_AT_FRACTION
        self.assertGreater(start, 0.70)
        self.assertAlmostEqual((r.NIGHT_START - start) * r.DAY_SECONDS, r.BASICS_DUSK_LEAD, places=3)
        # It plays the dusk, all of round 1's wave and the lull's clear-up (qa_basics_night.LULL_CLEAR).
        lull_clear = float(re.search(r"const LULL_CLEAR := ([\d.]+)", NIGHT.read_text()).group(1))
        self.assertGreater(r.BASICS_NIGHT_PLAY, r.BASICS_DUSK_LEAD + r.ROUND_WAVE + lull_clear)

    def test_the_night_merges_into_the_day(self):
        row = full_row()
        del row["steps"]["fire"]
        del row["steps"]["night"]
        r.merge_night(row, {"steps": {"fire": 40.0, "night": 210.5}, "downs": 4, "came": 4, "at_fire_left": 0})
        self.assertEqual(row["steps"]["fire"], 284.8)  # after the day's last step (the cook)
        self.assertEqual(row["steps"]["night"], 455.3)
        self.assertEqual(row["first_night"]["downs"], 4)
        self.assertEqual(r.basics_problems(row), [])

    def test_a_lost_night_fails_and_says_why(self):
        row = full_row()
        del row["steps"]["fire"]
        del row["steps"]["night"]
        r.merge_night(row, {"steps": {"fire": 40.0}, "why": "knocked down during the night step"})
        probs = r.basics_problems(row)
        self.assertTrue(any("never got to night" in p and "knocked down" in p for p in probs), probs)

    def test_the_night_log(self):
        ok = ("[server] gloam: on: walkers rise\n"
              "[gloam] night round 1: the dead are rising (3 about each player, 150s)\n"
              "[gloam] night round 1 is over: a lull (90s)\n")
        self.assertEqual(r.basics_night_log_problems(ok), [])
        self.assertEqual(len(r.basics_night_log_problems(ok.splitlines()[0] + "\n")), 2)

    def test_the_next_wipes_island(self):
        # Generator v4: a herd near every landing, so the hunt plays from any of them.
        self.assertEqual(r.BASICS_WORLD, "1126:4:3000")


if __name__ == "__main__":
    unittest.main()
