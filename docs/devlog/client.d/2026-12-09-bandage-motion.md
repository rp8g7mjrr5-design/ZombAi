## 2026-12-09 — bandage-motion

_Owner-requested non-stop run (project thread "Keep building from the backlog")._

Item: client "Basics 2: a short bandaging motion on H" (follow-up from #282). Your own only for
now: the server tells nobody else when a bandage goes on (follow-up below).

**Fun:** patching up between waves reads at a glance; the heal is something your traveller does,
not a number going up.

What changed (client only):
- `AvatarClips.bandage(t)`, `BANDAGE` 1.2 s: the left forearm comes up in front of the chest
  (hand about 0.37 m forward at 1.18 m), the head drops to it, the right hand winds round it twice
  (`BANDAGE_WINDS`), a short tug to pull it tight, arms back down. Upper body only (the animator's
  usual UPPER mask), so you can bind a cut while walking off.
- `AvatarAnimator.bandage()`: like `draw`, only over an idle upper body or a draw, never over a
  swing, gather, block or the bench, nor lying, sitting or mid-dodge.
- `client._on_place_result`: a bandage that went on plays it (with the existing craft sound).
- Test `test_bandage_winds_round_the_forearm_then_ends` (hand positions from the real skeleton).

How I found the arm angles: a throwaway headless script swept the arm spec and printed hand
positions (note: `get_bone_global_pose` on a reused skeleton returns stale results; build a fresh
skeleton per pose like the test's `_at`). Left `{x -0.6, y -0.6, elbow -1.3}`, its mirror for the
right puts the hands about 8 cm apart.
