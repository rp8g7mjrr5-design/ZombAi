## 2026-12-09 — sprinter-fall

_Owner-requested non-stop run (project thread "Keep building from the backlog")._

Item: client "A lighter, quicker stagger and fall for the sprinter" (follow-up from #332).

**Fun:** a fragile thing goes down like one; the sprinter's death reads at a glance and the haymaker
that put it down feels decisive.

What changed (client only):
- `SprinterBody.QUICK` 1.6: the sprinter's stagger and fall play at 1.6x the walker's clip pace
  (`ZombaiFigures.clip_pace(kind)`), so it reels for about 0.44 s of the 0.7 s clip shape and goes
  over in about 0.66 s instead of 1.05 s. The thud is timed on the same pace.
- The server's stagger length (Gloam.STAGGER_SECONDS) is unchanged: the clip ends sooner and the
  last part blends back into its stance, which reads as it snapping back.
- Test `test_a_sprinter_reels_and_goes_over_quicker`.

Tried and dropped: a separate lighter stagger pose. The walker's pose played quick already reads
light on the sprinter's thinner, longer rig, and one number is easier to tune after a real night
(client's "watch the sprinter in a real night" item can tune QUICK too).
