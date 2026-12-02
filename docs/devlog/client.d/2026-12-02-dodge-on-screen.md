# The dodge on screen (ws/builder/dodge-on-screen)

Picked "Basics 2: the dodge on screen" (top of client, first in the 2026-12-02 digest's
"next for the builder"). Space already sent c2s_dodge, but nothing moved until the server's
snapshots came back and the body slid upright. Fun: Space answers the instant you press it, and
you see a friend dive clear.

- `Prediction` predicts the dash: `start_dash(yaw)` on the press (refused before the first
  snapshot or while `Dodge.is_busy`, as the server). `advance` runs it with `Dodge.advance`
  on its own clock (`clock`, seconds of advance), replacing the walk as the server's `_tick`
  does, and walks during the dash are not kept for replay. `confirm_dash` on s2c_dodge,
  `cancel_dash` on a refusal or after `DASH_ANSWER_SECONDS` (1 s) with no answer.
- Tried first: only adding the unseen share of the dash to the replay (`dash_unseen`, the
  server's progress estimated from when s2c_dodge arrived). It agreed on average, but frame
  and tick quantization pulled you back up to 0.3 m mid-dash at 20 ms latency (the new unit
  test caught it). Now `reconcile` also holds corrections while `dash_held()` (from the press
  until the server's whole dash plus two ticks has shown) and settles the rest after; both
  dashes are the same length, so what's left is tiny. `dash_unseen` stays so the error and
  the snap check stay meaningful during the hold. Tested at 20/80/150 ms and 30/60/144 fps.
- Not tied to an input seq after all (the item suggested it): c2s_dodge is a separate RPC
  with no seq, and timing from s2c_dodge was enough. If a protocol bump ever happens, putting
  the server's dash start tick in s2c_dodge would let `dash_unseen` be exact.
- `client._dodge`: predicts only when `dodge_predictable` (bars known, hp > 0, stamina > 0,
  not winded: `_winded_until` is set when the stamina bar hits 0, plus Vitals.WINDED_SECONDS),
  so a sure refusal never shows a dash that then slides back. Always asks the server, except
  while locally busy (mashing). A refusal cancels the prediction; winded or tired flashes the
  stamina bar with the nope, like a refused swing. No words (owner direction 10).
- `AvatarClips.dodge(t, rel)` (DODGE = dash + recovery, 0.5 s): load, a low skim with the lead
  foot reaching along the line, a wide catch, stand. Going back the chest braces forward instead
  of tipping back; to a side the spine tilts over the leading leg and the legs part across the
  line. `AvatarAnimator.dodge(rel)`: a new "dodge" body state (4 cm cross-fade in), cuts swing
  and gather, suppressed while down or getting up. Played for you on the press and for everyone
  else from s2c_dodge (`_show_dodge`).
- `anim_strips.gd` has `dodge_back` and `dodge_side` clips. Strips (side and from behind):
  `/mnt/project-files/animation/dodge/`.
- Bot check `client_dodge.gd`: predicts every c2s_dodge this bot sends (gameplay_gloam's dodge on
  bot _3 in long runs), fails if the press frame doesn't move it, if no answer comes, if it
  snaps mid-dash, or if 0.8 s after the answer it is more than 0.6 m off the server. Run
  locally with only gameplay_gloam and client_dodge for 130 s: one dash, settled error 0.

Next: "the fight answers at once" (predict your own swing) can reuse the same pattern: start
on the press, confirm from the server event, hold corrections while it plays.
