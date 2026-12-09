## 2026-12-09 — the finishing chop

_Owner-requested non-stop run (project thread "Improve combat and zombie gameplay")._

Item: gameplay's follow-up from #404, "a short downward finishing motion for a heavy aimed at a
walker on the ground (client, `AvatarClips`)".

**Fun:** the killing blow on a crawler or a tripped walker now looks like one. The haymaker
used to sail level over its back while the server counted it double; now the arm goes up and
the whole body drops onto it, so what you see matches what the hit did.

What changed (client only, no protocol change, no server change):
- `AvatarClips.swing("finish", ...)`: raise (right arm over the head, chest back) at the end of
  the wind-up, a snap down to the chop (spine folded 0.45 rad, hips `FINISH_DROP` 0.22 m) on the
  blow, then the haymaker's follow-through back to the guard. Same weapon phase lengths, so the
  timing, whoosh and hit-stop are untouched.
- `ZombaiView.grounded_in_swing(from, yaw, weapon, now)`: any walker `grounded()` inside that
  weapon's heavy reach and arc (`Weapons.in_swing`).
- `client.swing_clip(kind, peer, weapon)`: picks "finish" for a heavy when that is true, for
  any swinger (s2c_swing and your own predicted swing both go through `_show_swing`). The
  animator only uses the kind to pick the clip.
- Tests: `test_client_finish_motion.gd` (pose goes up then down and back to the guard; picked
  only for a heavy at the fallen in front; the arc and reach and the trip timing); the clip
  joins the animator's all-poses-finite sweep. Bot: `gameplay_crawler` counts its finishing
  haymakers the client would draw as the chop (`chops_drawn`) and fails if none.
- Screenshot: `/mnt/project-files/combat/finish-motion/finish-chop-sequence.png`.

Didn't work at first: the first shots showed the carved figure during the raise and the
realistic one on the chop. It wasn't the pose: the realistic body is built in the background
after login and wasn't ready yet ("carved until it is built"). Waiting longer before the swing
showed it right.

Notes to next week's self: every weapon uses the one-arm chop. A spear should thrust down and
the maul come down two-handed; `swing_clip` already has the weapon.
