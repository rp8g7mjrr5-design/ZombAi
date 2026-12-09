"""The bot test's night phase: the clock offset that makes it midnight, and what its server log must say."""
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import run_bot_test as r  # noqa: E402

GOOD = "\n".join([
    "[server] world clock: Day 214, 00:00 (night)",
    "[server] gloam: on: walkers rise near players, 1 each by day, 3 at night, ruins guarded by grade, at most 32",
    "[gloam] night round 3: the dead are rising (5 about each player, 45s)",
    "[gloam] night round 3 is over: a lull (90s)",
    "[gloam] walker 3 grabbed botx_night1 for 15",
    "[gloam] botx_night2 put walker 4 down",
]) + "\n"


def fraction(unix: float, offset: float) -> float:
    return ((unix - r.WORLD_EPOCH_UNIX + offset) / r.DAY_SECONDS + r.START_FRACTION) % 1.0


class NightClock(unittest.TestCase):
    def test_offset_is_within_a_day(self):
        for unix in (r.WORLD_EPOCH_UNIX, r.WORLD_EPOCH_UNIX + 1234.5, 1796000000.0, 1800000123.0):
            off = r.night_clock_offset(unix)
            self.assertGreaterEqual(off, 0.0)
            self.assertLess(off, r.DAY_SECONDS)

    def test_offset_lands_on_the_wave(self):
        for unix in (r.WORLD_EPOCH_UNIX, 1796000000.0, 1800000123.0):
            off = r.night_clock_offset(unix)
            f = fraction(unix, off)
            self.assertAlmostEqual(f, r.NIGHT_AT_FRACTION, places=6)

    def test_the_phase_is_a_wave_then_its_lull_in_the_dark(self):
        # Seconds since nightfall at the phase's start, as Gloam.night_round counts them.
        into_night = ((r.NIGHT_AT_FRACTION - r.NIGHT_START) % 1.0) * r.DAY_SECONDS
        cycle = r.ROUND_WAVE + r.ROUND_LULL
        self.assertEqual(int(into_night // cycle) + 1, r.NIGHT_ROUND)
        wave_left = r.ROUND_WAVE - into_night % cycle
        # Enough wave for the fight (walkers rise, grab, go down; the reconnect falls in it or
        # just after), and the lull comes early enough that the worn bot plays NIGHT_REPAIR_LULL
        # seconds of it even after a slow boot (up to 10 s). The lull itself outlasts the phase,
        # so round 4's wave never starts, and the night (it ends at 0.22 of the day,
        # WorldClock.DAWN_START) outlasts it all.
        self.assertGreaterEqual(wave_left, 0.5 * r.NIGHT_PLAY)
        self.assertLessEqual(wave_left + r.NIGHT_REPAIR_LULL, r.NIGHT_PLAY)
        self.assertGreater(wave_left + r.ROUND_LULL, r.NIGHT_PLAY + 45)
        night_left = ((0.22 - r.NIGHT_AT_FRACTION) % 1.0) * r.DAY_SECONDS
        self.assertGreater(night_left, r.NIGHT_PLAY + 120)

    def test_no_wave_line(self):
        text = "\n".join(l for l in GOOD.splitlines() if "night round" not in l)
        self.assertIn("the night server never said a round's wave started", r.night_log_problems(text))


class NightLog(unittest.TestCase):
    def test_a_good_night(self):
        self.assertEqual(r.night_log_problems(GOOD), [])

    def test_no_lull_line(self):
        text = "\n".join(l for l in GOOD.splitlines() if "is over: a lull" not in l)
        self.assertEqual(r.night_log_problems(text), ["the night never crossed from a wave into a lull"])

    def test_walkers_off(self):
        text = GOOD.replace("gloam: on: walkers rise", "gloam: off (no walkers rise")
        self.assertIn("the night server did not start with walkers rising", r.night_log_problems(text))

    def test_daytime(self):
        text = GOOD.replace("00:00 (night)", "12:00 (day)")
        self.assertIn("the night server's clock is not at night", r.night_log_problems(text))

    def test_no_grab_and_no_down(self):
        text = "\n".join(l for l in GOOD.splitlines() if not l.startswith("[gloam]"))
        p = r.night_log_problems(text)
        self.assertIn("no walker grabbed anyone all night", p)
        self.assertIn("nobody put a walker down all night", p)

    def test_a_sprinter_swipe_or_a_parry_is_a_grab(self):
        # CI 2026-12-06: only sprinters reached the bots, and their grabs log as "swiped".
        rest = "\n".join(l for l in GOOD.splitlines() if " grabbed " not in l)
        self.assertIn("no walker grabbed anyone all night", r.night_log_problems(rest))
        for line in ("[gloam] walker 7 swiped bot_night1 for 9", "[gloam] walker 7's grab on bot_night1 was parried"):
            self.assertNotIn("no walker grabbed anyone all night", r.night_log_problems(rest + "\n" + line))



class ArmedNight(unittest.TestCase):
    """qa "armed nights": the club must be swung and need fewer blows a walker than bare hands."""

    KEYS = ("swings", "blows", "downs")

    def rows(self, club, bare):
        return {"a": {"weapons": {"wooden_club": dict(zip(self.KEYS, club), solo_blows=2, solo_downs=1),
                                  "fists": {"swings": 3, "blows": 0, "downs": 0}}},
                "b": {"weapons": {"fists": dict(zip(self.KEYS, bare), solo_blows=4, solo_downs=1)}}}

    def test_tally_adds_every_bot(self):
        t = r.blows_per_down(self.rows((5, 4, 2), (12, 8, 2)))
        self.assertEqual(t["wooden_club"], {"swings": 5, "blows": 4, "downs": 2, "solo_blows": 2, "solo_downs": 1,
                                            "per_down": 2.0})
        self.assertEqual(t["fists"], {"swings": 15, "blows": 8, "downs": 2, "solo_blows": 4, "solo_downs": 1,
                                      "per_down": 4.0})
        self.assertIsNone(r.blows_per_down({"a": {"weapons": {"fists": {"swings": 1, "blows": 3}}}})["fists"]["per_down"])
        self.assertEqual(r.blows_per_down({"a": {}, "b": {"weapons": None}}), {})

    def test_club_beats_bare_hands(self):
        self.assertEqual(r.armed_night_problems(self.rows((5, 4, 2), (12, 8, 2)), "wooden_club"), [])

    def test_club_no_better_fails(self):
        rows = self.rows((9, 8, 2), (12, 8, 2))
        rows["a"]["weapons"]["wooden_club"]["solo_blows"] = 5  # alone: 5 a down against bare hands' 4
        probs = r.armed_night_problems(rows, "wooden_club")
        self.assertEqual(len(probs), 1)
        self.assertIn("didn't matter", probs[0])

    def test_alone_beats_the_shared_tally(self):
        # CI 2026-12-09: 1.75 = 1.75 over shared downs, but alone the club took 1 a down, fists 2.
        rows = self.rows((7, 7, 4), (7, 7, 4))
        rows["a"]["weapons"]["wooden_club"].update(solo_blows=2, solo_downs=2)
        rows["b"]["weapons"]["fists"].update(solo_blows=2, solo_downs=1)
        self.assertEqual(r.armed_night_problems(rows, "wooden_club"), [])

    def test_a_worn_solo_down_is_reported_not_failed(self):
        # CI 2026-12-09: bare hands 1.00 a solo down (a walker already worn), the club 1.00 or 1.40.
        rows = self.rows((7, 7, 5), (2, 2, 2))
        rows["a"]["weapons"]["wooden_club"].update(solo_blows=7, solo_downs=5)
        rows["b"]["weapons"]["fists"].update(solo_blows=2, solo_downs=2)
        self.assertEqual(r.armed_night_problems(rows, "wooden_club"), [])

    def test_shared_downs_fail_only_when_bare_hands_really_fought(self):
        def shared(club, bare):
            rows = self.rows(club, bare)
            rows["b"]["weapons"]["fists"]["solo_downs"] = 0
            return r.armed_night_problems(rows, "wooden_club")
        self.assertEqual(shared((7, 7, 4), (7, 7, 4)), [])  # 1.75 each: fists only finished walkers off
        self.assertIn("didn't matter", shared((12, 12, 3), (9, 9, 3))[0])  # 4 a down against 3

    def test_no_downs_is_reported_not_failed(self):
        self.assertEqual(r.armed_night_problems(self.rows((5, 3, 0), (12, 8, 2)), "wooden_club"), [])
        self.assertEqual(r.armed_night_problems(self.rows((5, 4, 2), (12, 8, 0)), "wooden_club"), [])

    def test_club_never_swung_fails(self):
        probs = r.armed_night_problems({"a": {"weapons": {"fists": {"swings": 4, "blows": 4, "downs": 1}}}},
                                       "wooden_club")
        self.assertEqual(probs, ["nobody swung the wooden_club the armed bot carried"])



class WornNight(unittest.TestCase):
    def row(self, told=True, broke=1, blows=2, knockdowns=0):
        return {"wear": {"told_cracked": told, "left_at_login": 0.013 if told else 0.5, "broke": broke},
                "weapons": {"wooden_club": {"blows": blows}}, "knockdowns": knockdowns}

    def test_cracked_then_broke_passes(self):
        self.assertEqual(r.worn_night_problems(self.row(), "wooden_club", 2), [])

    def test_too_few_blows_or_a_knockdown_is_reported_not_failed(self):
        self.assertEqual(r.worn_night_problems(self.row(broke=0, blows=1), "wooden_club", 2), [])
        self.assertEqual(r.worn_night_problems(self.row(broke=0, blows=3, knockdowns=1), "wooden_club", 2), [])

    def test_failures(self):
        self.assertIn("never broke", r.worn_night_problems(self.row(broke=0, blows=2), "wooden_club", 2)[0])
        self.assertIn("not cracked", r.worn_night_problems(self.row(told=False), "wooden_club", 2)[0])
        self.assertIn("no wear", r.worn_night_problems({}, "wooden_club", 2)[0])


class RepairNight(unittest.TestCase):
    """Gameplay "repair in the night phase": the worn bot mends its cracked spear in the lull."""

    @staticmethod
    def row(told=True, repaired=True, lost=False, lull=30.0):
        return {"repair": {"told_cracked": told, "left_at_login": 0.133 if told else 1.0,
                           "repaired_at": 52.0 if repaired else -1.0, "left_after": 1.0 if repaired else -1.0,
                           "lost": lost, "lull_secs": lull, "asked": 1 if repaired else 0, "refused": {},
                           "walk_secs": 9.5}}

    def test_repaired_passes(self):
        self.assertEqual(r.repair_night_problems(self.row(), "wooden_spear"), [])

    def test_never_reaching_the_bench_is_reported_not_failed(self):
        row = self.row(repaired=False)
        row["repair"]["walk_secs"] = -1.0
        self.assertEqual(r.repair_night_problems(row, "wooden_spear"), [])

    def test_lost_to_the_sack_or_too_little_lull_is_reported_not_failed(self):
        self.assertEqual(r.repair_night_problems(self.row(repaired=False, lost=True), "wooden_spear"), [])
        self.assertEqual(r.repair_night_problems(self.row(repaired=False, lull=12.0), "wooden_spear"), [])

    def test_failures(self):
        self.assertIn("never repaired", r.repair_night_problems(self.row(repaired=False), "wooden_spear")[0])
        self.assertIn("not cracked", r.repair_night_problems(self.row(told=False), "wooden_spear")[0])
        self.assertIn("no repair", r.repair_night_problems({}, "wooden_spear")[0])


class SackNightTest(unittest.TestCase):
    """Basics 2, the walk back at night: the fallen bot takes its sack back in the lull."""

    @staticmethod
    def row(dropped=1, fetched=1, lull=32.0, gave_up=False):
        return {"sack": {"dropped": dropped, "fetched": fetched, "lull_secs": lull, "gave_up": gave_up,
                         "fell_at": 20.0, "set_off_at": 41.0, "walk_secs": 9.0, "opened": 1, "refused": {}}}

    def test_fetched_passes(self):
        self.assertEqual(r.sack_night_problems(self.row()), [])

    def test_no_fall_or_too_little_lull_is_reported_not_failed(self):
        self.assertEqual(r.sack_night_problems(self.row(dropped=0, fetched=0)), [])
        self.assertEqual(r.sack_night_problems(self.row(fetched=0, lull=10.0)), [])
        self.assertEqual(r.sack_night_problems(self.row(fetched=0, gave_up=True)), [])  # the bot failed it itself

    def test_failures(self):
        self.assertIn("never took its sack back", r.sack_night_problems(self.row(fetched=0))[0])
        self.assertIn("no sack story", r.sack_night_problems({})[0])


class NightDefenceTest(unittest.TestCase):
    """Combat 6: the night bots' block, parry and dodge, added up and checked."""

    @staticmethod
    def row(kind, tries, **outcomes):
        return {"defence": {kind: dict(tries=tries, **outcomes)}}

    def test_tally_adds_every_bot(self):
        rows = {"a": self.row("parry", 2, parried=1, through=1), "b": self.row("parry", 1, blocked=1),
                "c": {"defence": {"dodge": {"tries": 3, "dodged": 2, "elsewhere": 1}}, "vs_sprinter": {"dodged": 1}},
                "d": {}}
        d = r.night_defence(rows)
        self.assertEqual(d["parry"], {"tries": 3, "parried": 1, "blocked": 1, "dodged": 0, "through": 1, "elsewhere": 0})
        self.assertEqual(d["dodge"]["dodged"], 2)
        self.assertEqual(d["vs_sprinter"]["dodged"], 1)
        self.assertEqual(r.night_defence({}), {"vs_sprinter": dict.fromkeys(r.DEFENCE_OUTCOMES, 0)})

    def test_a_guard_that_held_passes(self):
        rows = {"a": self.row("parry", 3, through=3), "b": self.row("block", 2, blocked=1, elsewhere=1)}
        self.assertEqual(r.defence_problems(rows), [])

    def test_no_grab_on_any_guard_fails(self):
        rows = {"a": self.row("parry", 3, through=3), "b": self.row("block", 2, through=1, elsewhere=1)}
        probs = r.defence_problems(rows)
        self.assertEqual(len(probs), 1)
        self.assertIn("none landed on it", probs[0])

    def test_few_tries_and_dodges_are_reported_only(self):
        self.assertEqual(r.defence_problems({"a": self.row("block", 3, elsewhere=3)}), [])
        self.assertEqual(r.defence_problems({"a": self.row("dodge", 9, through=9)}), [])

    def test_grabs_that_went_elsewhere_never_tested_the_guard(self):
        # A local run on 2026-12-06: 9 guards raised, 8 grabs went to a friend or broke off.
        rows = {"a": self.row("block", 4, elsewhere=4), "b": self.row("parry", 5, elsewhere=4)}
        self.assertEqual(r.defence_problems(rows), [])


if __name__ == "__main__":
    unittest.main()
