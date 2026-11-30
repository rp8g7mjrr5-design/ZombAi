**Item:** owner direction (2026-11-30): realistic characters, slimmed to run well.

**Fun:** the people you meet and the dead that come for you now look like people. A walker
reaching for you up close has a face, clouded eyes and a wound, which makes a grab land harder.

**What shipped:**
- `game/procgen/real_sculpt.gd` (`RealSculpt`): signed-distance primitives and ops (smooth
  union, cut, clip, groups) with bounding-box skipping, and a narrow-band surface-nets mesher
  (a coarse 4x grid first, the fine grid only near the surface).
- `game/procgen/real_body.gd` (`RealBody`): the anatomy, clothes, hair, beards, hood and cap
  ported from the Python experiment (`/art-direction/realistic/scripts/` in project files),
  skinned to `AvatarSkeleton`, painted into vertex colours (a multiplier on the look's dyes, AO
  in alpha), one shared shader with the dyes on a material per set of dyes (Compatibility has no instance uniforms). Parts are cached per
  "part|lod" key, figures per shape key, for the session.
- LODs: near (about 17-25k triangles, no shadow), far (about 3.3-5.3k, casts the shadow for
  both), and the carved figure past the second range. `Quality` sets the ranges.
- Built on one low-priority thread of its own (not the WorkerThreadPool: holding one of its few low-priority slots delayed the world map's painter until quit, where it errored) that drains a queue (the player in view first, then the
  four Zombai variants that `ZombaiFigures.setup` asks for). The carved figure shows until the
  body is ready. `RealBody.finish()` joins the thread on the way out. The headless server, bots
  and unit tests never build one (`RealBody.wanted()`).
- Hooked into `client._spawn`, `_restyle`, the pack preview and `ZombaiFigures._make`.

**What didn't work:**
- The experiment's detail (2-6 mm cells) at 1 cm: brows and lip colour disappeared between
  vertices and the eyelid shells (1.2 mm) vanished, so the eyes stared. Fixed by painting
  brows, lips and the lids per pixel in the shader, from the rest position in `CUSTOM0` (so the
  paint and the grain stay put when the body moves).
- A LOD 2 at 5.5x the cell broke thin layers into confetti (260 triangles). The carved figure
  is a better far LOD and already exists.
- A hood shell 18 mm thick at a 25 mm cell came out full of holes; it keeps its own cell and is
  22 mm thick now. The hair under a cap poked through it; it is cut at the brim.
- Building from two threads at once raced on lazy statics (`AvatarSkeleton.index_of` from a
  worker crashed the unit run with a segfault). The noise and the bone indices are built up
  front on the main thread, and only one builder thread runs.

**Known issues / notes to next week's self:**
- The faces are hand-sculpted maths: up close they are a bit mask-like (gaunt cheek creases
  on the Narrow face). Soften `_head`'s jaw and cheek unions before adding more detail.
- About 4-5 s of building per new look on one core (longer on a slow laptop). A disk cache in
  `user://real_body/v1/` would make the second launch instant; not done yet.
- Freeing a skinned figure in the headless dummy renderer logs `Parameter "m" is null`
  (true for the carved figures too); the unit test expects it.
