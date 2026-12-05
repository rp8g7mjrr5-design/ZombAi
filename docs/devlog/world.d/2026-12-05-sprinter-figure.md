# The sprinter's figure (ws/builder/sprinter-figure)

**What:** `game/procgen/sprinter_body.gd` (`SprinterBody`), world's "Basics 2: the sprinter's
figure", for gameplay's Combat 5 and client's "the sprinter on screen". Why it's more fun: you
know it's a sprinter from its shape (taller, thin, long arms, bowed and craned) before it moves.

**How, without touching the owner's #314** (`real_body.gd`, `real_sculpt.gd`, still open):
- Shape: `Carved.style` with `zombai`, Lean build (`BUILDS[0]`), no hat or beard, bald or
  cropped. RealBody shapes by build/face/hair only, so the near and far bodies are Lean Zombai
  shapes it already knows how to build. Budget held by the test: near and far triangles under
  `RealBody.MAX_TRIS`/`MAX_TRIS_FAR`, carved under `Carved.MAX_TRIS`.
- Longer limbs: `stretch(sk)` sets new bone rests (upper arm and forearm x1.12, thigh and shin
  x1.06, the head's offset x1.35 for a craned neck) and raises `Hips` by what the legs gained,
  so the ankles stay at 0.06 m. The skin keeps `AvatarSkeleton.skin()`'s bind poses (the
  traveller's rest), so the meshes follow the bones and stretch over the joints' blend zones;
  `AvatarAnimator.apply_pose` sets each bone's position from its rest, so every clip keeps the
  long limbs. About 6 cm taller at the head.
- Hunch: `stance(t, sd)`, spine and chest bowed 0.62 rad between them (walker 0.32), head up to
  look ahead, knees bent, arms hanging forward; a quick breath and a rare head twitch.

**Tried and dropped:**
- Non-uniform node scale for "thin": it shears when the bones rotate. The Lean build is enough.
- Paler near rags: RealBody's Zombai cloth is the `CLOTH` kind, painted in `_paint_cloth` with
  no dye, so the near body can't be recoloured from a style. I only matched the carved far
  figure (`rag`) to that near wool so nothing changes colour at 32 m; it is paler than a walker's
  far clothes. Follow-up filed for after #314.
- Opengl3 renders for shots: the realistic shader looked wrong there; use lavapipe Vulkan
  (`VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json`, xvfb, Forward+), dressed in about 7 s.
- An in-world 40 m shot of the carved far figure: the meadow's hills hid it from every angle I
  tried; the far figure is covered by the unit test instead.

**Shots:** noon and night turnarounds (front, three-quarter, side, back), walker on the left,
sprinter on the right: project files `zombai/sprinter-figure/`.

**Next:** gameplay's Combat 5 (the server side) can go now; client draws it with its gait.
