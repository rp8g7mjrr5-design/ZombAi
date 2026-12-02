Picked "Basics 2: the fight answers at once" (top of client, first in the 2026-12-02 digest's
"next for the builder" after the chapel). Split it: this run predicts your own swing; the
hit-stop, camera kick and grab jolt are a follow-up (part 2). The dodge key it mentions
already landed in #291. Fun: a click winds the swing up the same frame, weapon in hand, and
the whoosh comes with the blow, not a round trip later.

- `SwingPrediction` (`game/client/swing_prediction.gd`), the dodge's pattern: `start` on the
  press, `on_swing` confirms ("confirm": nothing plays twice) or says "show" (not predicted,
  or the server swung another weapon or kind: play the server's), `on_refused` takes it back.
  Unanswered predictions are forgotten after 2 s (both answers are reliable, so only a dropped
  session hits that).
- `predictable`: bars known, hp > 0, not winded (`_winded_until`, as the dodge), and stamina at
  least `ceil(cost) + 1`. The bar shows `roundi(stamina)` (`Vitals.shown`), so the extra point
  covers the rounding; a unit test walks every weapon, attack and shown value and checks
  `Vitals.spend_cost` agrees with the exact lowest stamina that rounds to it.
- `weapon_for(pack)` mirrors `Server.weapon_of` (best of `Weapons.ORDER`, else fists). Kept
  separate from `PackPreview.held_for`, which falls back to tools.
- `client.gd`: `_on_swing_begun` body moved to `_show_swing`; `_predict_swing(kind)` runs right
  after c2s_attack goes out. `_swing_until` for a predicted swing is the local end plus
  `SERVER_LAG_GUARD` (50 ms), so a click right at the end isn't sent early and answered "busy"
  (the server's swing started half a round trip after yours). A refusal bumps the swing token
  (no whoosh), `AvatarAnimator.cancel_swing()` (arms ease out, as a dodge cut does) and
  `hand_kit.swing_cut`. "busy" or "gathering" refusals stay silent; winded/tired still flash
  the stamina bar with the nope.
- Bot check `client_swing.gd`: predicts every c2s_attack the bot sends (skipping presses a
  real client never sends: mid-swing, or mid-gather without the cancel), fails on no answer,
  a wrong weapon, or more than a quarter of shown swings refused for stamina. 45 s websocket
  run, 8 bots: 2 predicted, 2 confirmed, 0 taken back per bot.

Decisions: the stamina bar isn't spent locally yet (it drops when s2c_vitals comes back); it
is a follow-up, kept out so this PR stays one change.

Checks: unit tests 1211 green; 45 s websocket bot test with 8 bots passed. No on-screen look
changes (the same swing clip plays, only earlier), so no shots.

Next: part 2, the hit-stop and camera kick on a landed blow; `_on_swing_landed` and
`_on_zombai_struck` are where they hook in, and `ActionCamera` has no kick yet.
