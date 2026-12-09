# The Zombai's gear swings (owner polish list: "The Zombai's polish pass", the rest)

- New `ZombaiGear` (game/client/zombai_gear.gd): one per walker figure, the traveller's dangler
  springs (`AvatarAnimator.DANGLES`, same stiffness, limits and thigh knock) driven from the
  drawn position and facing, the pose's root bob and thighs. A new flinch (`since_flinch` under
  0.2 s and smaller than last frame) kicks the gear back (`KICK` 6 rad/s). A jump over 3 m in
  one frame resets the springs. A body that is down gets no swing.
- `ZombaiFigures` writes the swing into a copy of the pose it applies, so the blend never sees
  the gear (it would drag the springs toward zero).
- Kept apart from `zombai_figures.gd` (one call and `_with_gear`) because the brute PR (#395)
  was changing that file at the same time.
- The sprinter's rig has the same bone names, so it swings too.

Next self: if the walkers' gear looks too lively on the slow shamble, give `ZombaiGear` its own
softer `lean` rather than changing `DANGLES` (the traveller's feel is tuned).
