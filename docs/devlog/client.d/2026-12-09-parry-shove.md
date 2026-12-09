# The parry's shove (gameplay's request from #303)

- `AvatarClips.block(jolt, shove)`: at `shove` 1 the elbows open about 0.9 rad, the arms reach
  forward, the chest drives in and the head tucks.
- `AvatarAnimator.parry()` starts it (only with the guard raised); `shove()` is 0..1 over
  `SHOVE_SECONDS` (0.32 s), out in the first quarter, back on a smoothstep.
- `client._on_block` calls it for any peer on reason "parry", so friends' parries show.
- Shots: `/mnt/project-files/animation/parry-shove/` (the guard and the shove at its peak).
