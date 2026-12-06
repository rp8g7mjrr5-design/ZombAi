# The sprinter on screen (ws/builder/sprinter-on-screen, 2026-12-06)

**What:** gameplay's sprinter (Combat 5, protocol v21) was on the wire but drawn as a walker:
same body, same shamble at 5 m/s (skating feet), and the walker's two-armed grab squeezed into
its 0.45 s windup. Now `ZombaiFigures` reads `ZombaiView.kind(id)` when a figure is made:

- **Body:** `SprinterBody.rig(variant_of(id))` (world's stretched, dressed skeleton), scaled
  evenly by `ZombaiBody.size_of` like a walker. `setup()` calls `SprinterBody.prepare()` so the
  realistic bodies build in the background before the first one appears.
- **Lope** (`SprinterBody.lope`): the traveller's own `AvatarClips.gait` in the legs (so feet
  plant), with the hunch on top (spine+chest = `HUNCH`), head up, long arms swinging low and
  loose (elbows -0.45 to -0.65, never the run's -1.45 pumping fists). Below 1.2 m/s it blends
  into world's `stance`. `SprinterBody.strides_per_metre` is the traveller's cadence over speed,
  divided by `LEG_STRETCH` for the longer legs.
- **Swipe** (`SprinterBody.swipe(k, sd)`): first 60% of the windup the reaching arm (the walker's
  `lean_side`) cocks high (upper arm x -2.3, out 0.55) while it coils and sinks; the last 40% it
  rakes forward, across and low, and lunges 0.3 m. "recover" holds the follow-through. Timed by
  `ZombaiView.windup()`, which already uses `Gloam.windup_seconds(kind)`.
- **Sound:** `Sfx.keen(variant)` (2 variants, 1 s): three ragged breaths then a thin 190-260 Hz
  cry that cracks back down. Voice `max_distance` 70 m (walker 45), `unit_size` 7, first cry
  0.3-0.8 s after it comes into view, then every 2-3.5 s while hunting. Its windup plays the rasp
  at pitch 1.35 (0.33 s, over before the swipe lands).

**Calls I made:**
- *Poses live in `SprinterBody`, next to world's `stance`*, the way `ZombaiBody` holds the
  walker's motion; the owner's #314 touches `real_body.gd`/`real_sculpt.gd` only, so no overlap.
- *One arm, not two:* the walker's grab is two arms out; a one-armed cock-and-rake reads as a
  different, quicker threat from the front at a glance (front shots), and the server's swipe is a
  blow, not a hold.
- *Stagger and fall reuse the walker's clips* on the longer rig: they look right in shots, and
  the sprinter dies in one or two blows, so its fall is seen often but briefly. Follow-up filed.
- *Hear range 70 m:* the server sends walkers within 120 m, nights cut sight well under 70 m, so
  the keen lands before the shape does, which is the backlog item's "heard before it is seen".

**Tried and dropped:** the first swipe pose kept the walker's hips (0.18) and turned the
shoulders 0.45 rad; from the side the cocked body read as leaning back. More hips (0.28) and spine
bow during the cock, and less coil (0.3), fixed it.

**Tests:** `test_client_zombai.gd` (6 new: kind and short windup timing, lope shape, feet hold
the ground, the swipe tell, the sprinter's rig and voice range, the keen). Bot behaviour
`client_zombai` now checks every sprinter on the wire is one the client knows as a sprinter (so
its existing windup check times the arm to the sprinter's own 0.45 s), stats `sprinters_seen`
and `sprinter_swipe_updates`; `gameplay_sprinter` raises one on long runs. I first had the bot
also build the swipe pose, but qa's art lint keeps bot behaviours free of procgen classes, so the
pose checks stay in the unit tests.

**Shots:** `/mnt/project-files/zombai/sprinter-on-screen/` (noon and night, side and front: a walker,
then the sprinter standing, loping twice, swipe cocked, swipe landed) and the script that made
them (`sprinter_motion_shots.gd`, lavapipe Forward+).

**Next:** the follow-ups in the backlog note (its own fall; tune the cry in a real island night).
