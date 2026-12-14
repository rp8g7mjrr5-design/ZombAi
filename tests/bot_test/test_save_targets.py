"""The persistence check's targets: the server's own save line, not a bot's last snapshot."""
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import run_bot_test as r  # noqa: E402

LOG = """[server] bot1_7 logged in as peer 11 (new) at (0, 0.5, 0)
[server] bot1_7 (peer 11) left, saved at (1.5, 0.5, -2.25)
[server] bot1_7 logged in as peer 19 (returning) at (1.5, 0.5, -2.25)
[server] bot1_7 (peer 19) left, saved at (-14.94753, 0.5, 8.723301)
[server] bot1_3 logged in as peer 12 (new) at (0, 0.5, 0)
[server] bot1_3 (peer 12) left, saved at (4, 0.5, 4)
[server] bot1_3 logged in as peer 20 (returning) at (4, 0.5, 4)
"""


class SaveTargets(unittest.TestCase):
    def test_the_last_save_after_the_last_login(self):
        saves = r.server_saves(LOG)
        self.assertEqual(saves["bot1_7"], [-14.94753, 0.5, 8.723301])
        # Still in when the server stopped (saved without a line): the first session's save
        # must not stand in for the last one.
        self.assertNotIn("bot1_3", saves)

    def test_a_small_push_after_the_last_snapshot_is_a_note(self):
        # CI 2026-12-14 (main red): the bot last saw itself 0.18 m from where the server saved it.
        expected = {"bot1_7": {"pos": [-14.82179, 0.5, 8.851694], "pack": {"ash": 2}}}
        out, problems, notes = r.save_targets(expected, r.server_saves(LOG))
        self.assertEqual(problems, [])
        self.assertEqual(len(notes), 1)
        self.assertEqual(out["bot1_7"]["pos"], [-14.94753, 0.5, 8.723301])
        self.assertEqual(out["bot1_7"]["pack"], {"ash": 2})

    def test_a_big_gap_is_a_desync(self):
        expected = {"bot1_7": {"pos": [-10.0, 0.5, 8.7]}}
        _, problems, _ = r.save_targets(expected, r.server_saves(LOG))
        self.assertEqual(len(problems), 1)
        self.assertIn("apart", problems[0])

    def test_no_save_line_keeps_the_bots_view(self):
        expected = {"bot1_3": {"pos": [4.0, 0.5, 4.0]}}
        out, problems, notes = r.save_targets(expected, r.server_saves(LOG))
        self.assertEqual((out, problems, notes), (expected, [], []))


if __name__ == "__main__":
    unittest.main()
