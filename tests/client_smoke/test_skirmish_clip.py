"""tools/skirmish_clip.py's pure parts: reading the client's moments, the frame list that plays
the frames back at their real pace, and the highlights reel's windows."""
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools"))
import skirmish_clip as sc  # noqa: E402


class SkirmishClipTest(unittest.TestCase):
    def test_moments_reads_only_the_clips_lines(self):
        text = ("[skirmish] t=0.00 logged in\nnoise\n[server] x\n"
                "[skirmish] t=12.50 guard took a grab: PARRY (15.0 blocked)\n")
        self.assertEqual(sc.moments(text), [(0.0, "logged in"), (12.5, "guard took a grab: PARRY (15.0 blocked)")])

    def test_each_frame_shows_until_the_next(self):
        lst = sc.concat_list(["0000500.jpg", "0000100.jpg", "0000300.jpg"], 1000).splitlines()
        self.assertEqual(lst[0], "file '0000100.jpg'")
        self.assertEqual(lst[1], "duration 0.200")
        self.assertEqual(lst[3], "duration 0.200")
        self.assertEqual(lst[5], "duration 0.500")  # the last frame holds to the end of filming
        self.assertEqual(lst[-1], "file '0000500.jpg'")

    def test_highlights_cut_round_defences_and_merge(self):
        found = [(5.0, "swing heavy fists"), (10.0, "DODGE (0.30 s)"), (11.0, "guard took a grab: PARRY (8.0 blocked)"),
                 (30.0, "guard took a grab: BLOCK (11.2 blocked)"), (79.5, "guard took a grab: CRUSH (5.0 blocked)")]
        wins = sc.highlight_windows(found, 80.0)
        self.assertEqual(len(wins), 3)  # the dodge and the parry a second later are one moment
        self.assertAlmostEqual(wins[0][0], 10.0 - sc.LEAD)
        self.assertAlmostEqual(wins[0][1], 11.0 + sc.TAIL)
        self.assertAlmostEqual(wins[2][1], 80.0)  # never past the end of the clip

    def test_no_defences_no_reel(self):
        self.assertEqual(sc.highlight_windows([(1.0, "swing heavy fists"), (2.0, "guard up")], 60.0), [])


if __name__ == "__main__":
    unittest.main()
