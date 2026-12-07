## 2026-12-07: Weight-based dodging and the close call (owner request, project thread)

The owner asked to polish the dodge, base it on weight the way some action games do, and make
combat more fun. Zombie stumbling was split into its own thread, so `gloam.gd` and the Zombai
view are untouched here.

What shipped:
- `game/shared/burden.gd` (`Burden`): kilograms per item (`KG`, unknown 0.5 kg), the pack's total
  and its class: light up to 20 kg, medium up to 45 kg, heavy above. Raw materials are light one
  by one (log 0.6, stone 0.8) so a starter kit rolls and a big haul hops. Every `Inventory.ITEMS`
  id must have a weight (unit test).
- `Dodge.KINDS`: light 4.2 m in 0.30 s, 0.18 s recovery, 0.8x cost; medium unchanged (3.2 m, 0.25 s,
  0.25 s, 1.0x); heavy 2.3 m in 0.34 s, 0.42 s recovery, 1.3x cost. A dodge dict now carries kind,
  distance, dash and recover; an old dict without them is medium.
- No protocol bump. Each kind's dash lasts a different number of seconds, and s2c_dodge already
  carried `seconds`, so watchers read the kind with `Dodge.kind_of_seconds`. An older client
  still works: it plays the medium body and predicts the medium distance, and reconciliation eases
  the difference. The dodger predicts its own kind from its pack (s2c_inventory).
- The close call: `Server._close_call_walkers` notes walkers whose grab on you closes within
  `Dodge.CLOSE_CALL` (0.35 s) of the press; when `_tick_gloam`'s `missed` names one, the dodger
  gets `CLOSE_CALL_REFUND` (60%) of that dodge's cost back. The client works out the same moment
  from the Zombai view (`Client.close_call_left`) and plays `Sfx.close_call` (two dull claps of
  hands on air) plus `HitFeel.close_call` (the camera eases back a hair). No words on screen.
- Animation (`AvatarClips.dodge(t, rel, kind)`): light is a real tuck roll, one full turn of the
  hips about the axis across the line of travel (a forward roll, a back roll, a shoulder roll to a
  side). The turn is computed, not key-blended, so it never unwinds, and a whole turn is reported
  as zero at the end. The medium dash is lower and leans harder. Heavy is a braced hop with a deep
  landing and arms thrown out.
- The pack window's header shows "Light load · 12 kg, you roll".

What didn't work first:
- Turning the hips about the hip joint floated the ball at three quarters of a turn and put the
  head through the turf at half a turn, because the curled body's middle sits ahead of and above
  the hips. The fix turns about `ROLL_MIDDLE`, and then `AvatarClips.lowest_point` (forward
  kinematics over `AvatarSkeleton.BONES` with a rough hull) sets the lowest part of the ball on
  the turf every frame. A unit test keeps it within 4 cm.
- The first hop looked like the dash. Bracing the forearms in during the hop and throwing them
  out on the landing makes the two easy to tell apart.

Known gaps and notes to next time:
- The client's close-call cue is worked out from the Zombai view, not told by the server, so on
  a laggy link it can rarely disagree with the refund. A server flag would need a protocol bump.
- The local bot test's perf check can't measure bandwidth without `ss`. That is the environment;
  gameplay checks passed.
- Ideas: footstep weight by load, slower sprint when heavy, and the hop and roll in the
  third-person animation strips (`anim_strips.gd` now has roll_* and hop_* clips).
