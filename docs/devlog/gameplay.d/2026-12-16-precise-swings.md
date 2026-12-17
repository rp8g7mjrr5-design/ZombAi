# Precise swings and fists on the guard (owner thread, 2026-12-16 Chicago)

The owner: "The combat still feels really janky. I would like it more precise" and "when we
block our hands should be in a fist".

**What a player feels:** the blow goes to what is under the reticle, a walker you are looking at
takes it square, your body doesn't twist off the blow mid-swing, and the guard and a punch are
closed fists.

**What was wrong (found by reading, not guessed):**
- `client.gd` sent `c2s_attack` with the camera's flat heading, from your feet. The camera sits
  `ActionCamera.SHOULDER` (0.6 m) out over the shoulder, so the blow ran parallel to the reticle
  ray 0.6 m beside it. Close in that is 15 to 30 degrees: a walker 1 m ahead under the reticle
  is outside a spear's 30 degree arc (test_client_swing_aim's first test proves it), while a
  walker in the empty air beside the reticle got hit.
- While moving, `c2s_input` kept sending the camera yaw during a swing, so the body turned to
  the new heading in the windup while the server checked the blow on the press yaw.

**What changed:**
- `SwingAim` (client, pure): the swing yaw points from your feet to the reticle ray's point
  `aim_range` out (3 m, or the reach if longer; a bow 14 m). 3 m and not the reach because a
  jab's 1.4 m twisted the body ~25 degrees toward the shoulder line on every swing at the air.
  A walker or grazer within reach + 0.5 m whose body is within 9 degrees of the reticle ray
  (2 degrees for a bow) takes the blow square on its middle; the nearest to the reticle wins.
  No protocol change: the yaw was always the client's; the server still checks every blow.
- The body commits: the client sends the swing yaw on `c2s_input` until windup + active is over
  (`_facing_swing`), turns into it at 32/s instead of 14/s, and caps the move by that facing.
  `Server._on_input` holds `s.yaw` on `swing.yaw` until the blow lands, so others see the same.
  A dodge or a refusal frees the facing at once.
- Fists: `RealBody` carries a `fists:<build>` part on a living traveller's near body only, region
  `R_FIST`, next to the open hands (now region `R_HAND`). The shader folds whichever pair is not
  shown to a point (`fist` uniform, a state-material copy like the wince), so it costs a material
  swap when it changes, never a rebuild. `AvatarAnimator.fists(holding)`: guard up, or a swing
  with nothing in hand. Creases between the rolled fingers are painted per pixel in the shader;
  at the hands' 1.2 cm cell the gaps can't be sculpted.
- `MAX_TRIS` now counts what is drawn (`RealBody.shown_tris`): the fist pair (~1.8k to 1.9k
  triangles, always fewer than the open hands) is carried but folded away when the hands are
  open. The busiest look carried 30,948 with both; it draws at most 29,7xx.

**Tried and dropped:** sampling the fists coarser (1.55x the hand's cell) to fit the old count:
the fingers melted into a stump. Kept them at the hands' cell and counted what is drawn instead.

**For next time:**
- A weapon in hand still hangs in the open hand's fingers; the same `R_FIST` swap would make a
  grip (`fists()` could return true while holding anything). Left out to keep this PR to the ask.
- If the lock reads as sticky in play, `SwingAim.LOCK_CONE` is the one number to turn down.
