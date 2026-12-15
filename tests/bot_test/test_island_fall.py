"""The bot test's island fall: a bot knocked down at a ruin on the island walks back for its sack."""
import re
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import run_bot_test as r  # noqa: E402

BEHAVIOUR = Path(__file__).resolve().parent / "behaviours" / "gameplay_island_sack.gd"


def story(**over) -> dict:
    sk = {"fell": 1, "fell_at": 92.8, "came_to_m": 60, "walk_secs": 9.8, "fetched": 1, "opened": 1,
          "waited_secs": 7.4, "lured_m": 29.9, "ruin": "Burned Farmstead (Quiet), 247 m off",
          "met": "walker 0, 7 m from the ruin", "step": "done"}
    sk.update(over)
    return {"sack": sk, "detours": 0}


class IslandFall(unittest.TestCase):
    def test_a_fall_and_a_fetch_passes(self):
        self.assertEqual(r.island_fall_problems(story()), [])

    def test_no_story_fails(self):
        self.assertEqual(r.island_fall_problems({}), ["the island fall bot reported no sack story"])

    def test_never_knocked_down_fails(self):
        p = r.island_fall_problems(story(fell=0, fetched=0, step="out", met=""))
        self.assertEqual(len(p), 1)
        self.assertIn("never knocked down", p[0])
        self.assertIn("Burned Farmstead", p[0])

    def test_a_sack_never_fetched_fails(self):
        p = r.island_fall_problems(story(fetched=0, step="back", walk_secs=-1.0, waited_secs=80.0))
        self.assertEqual(len(p), 1)
        self.assertIn("never took its sack back", p[0])
        self.assertIn("waited 80.0 s", p[0])

    def test_it_plays_the_basics_island_bare_handed_with_things_to_drop(self):
        self.assertEqual(r.ISLAND_FALL_CARRY, r.NIGHT_FALL_CARRY)
        self.assertTrue(r.ISLAND_FALL_PLAY >= 300)
        text = BEHAVIOUR.read_text()
        self.assertIn('bot.args.has("island-fall")', text)
        # The phase's flag and the behaviour's flag are the same word.
        self.assertTrue(re.search(r'"--island-fall"', Path(r.__file__).read_text()))


if __name__ == "__main__":
    unittest.main()
