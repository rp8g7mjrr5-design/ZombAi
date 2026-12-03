# Character detail and arms off the belt (claude/project-thread-mo4mub, 2026-12-03)

Owner request in the project thread, with a screenshot of their hooded traveller: "our
character needs more detail. everything looks to smooth and our arms look connected weird
to our belt." Fun: your own figure is what you look at most; layers you can read and wear
you can see make the traveller feel like someone who lives out here.

What was wrong (found by rendering the owner's look and probing the SDFs):
- **Arms webbed to the body.** The shirt was one SDF with the arms smooth-unioned in. At a
  3.7 cm cell the 1.7 to 2.5 cm gaps between upper arm and chest, and forearm and belt,
  closed up. Worse, `_limb_of` let shirt, jerkin **and belt** vertices pick the nearest arm
  bone, so the belt's and the skirt's sides swung out with the arms. That is the "arms
  connected to the belt".
- **The skirt hid the belt.** It was a round cone 17 cm in radius, so front and back it stood
  proud of the belt (torso + 3.3 cm) and over the jerkin's hem, which read as a ragged edge.
- **Open surfaces.** `RealSculpt.mesh` never meshes the outermost cells, and several parts'
  boxes ended right at a hem, a cuff or a sole (the shirt's flare also dropped its hem out of
  the box). The dark notches and holes were the inside showing.
- **Pits on the hood** were its thin shell (2.4 cm at a 1.5 to 2 cm cell) and, after the first
  fix, the front hollow breaking through over the brow.

What changed (all in `real_body.gd`, one line in `real_sculpt.gd`):
- `sleeves` is its own part (cut off inside the shoulder, a turned cuff), and only shirt and
  jerkin vertices above 1.28 m may ride an arm. New test checks nothing below the chest in
  belt, shirt, jerkin and trousers has an arm bone.
- Shirt skirt is an ellipsoid that follows the hips, flares below the jerkin's hem and is
  re-clipped after the flare; under the jerkin the living shirt keeps only what shows.
  Trousers stop at 0.9 m and draw in 3 cm under the skirt so a hip never shows through.
- Part arrays can carry `occ` (the layers over them) for the vertex AO probes: shirt under
  jerkin, belt and sleeves; sleeves under the shirt; trousers under the skirt and boots;
  jerkin under the belt and sleeves.
- `UV.y` is now the garment region (`R_*`; the eyes still use it for "dead"). The shader's
  `marks()` draws seams, stitch rows, panels, patches, laces, eyelets and the pack's straps
  per pixel from the rest position, as colour and as relief in the normal, faded out from 5
  to 11 m. Zombai shirts get `R_ZSHIRT` (no laces or straps).
- Hood: the cowl is a short cape (the torso grown 4.2 cm, hem at 1.34 m, folds only outward
  so the jerkin never shows through), the hood is solid behind the face and hollow only in
  front and below the brow, and hair under a hood is clipped below the crown.
- `RealSculpt.mesh` pads the box by one cell, so no part is ever left open (new test).
- LOD 1 is meshed 6 mm inside (`FAR_INSET`), since it casts the near body's shadow.
- Pack front straps are painted (the 1.6 cm cords broke into floating sticks).

Budget: the hooded look was already 28.1k near before this (over `MAX_TRIS` 26k; the test
only checked a bare-headed look). Now every look is under 26k near: a broad build under a hood with a full beard, and broad with long hair
and a full beard, are the busiest (both checked by a new test); Zombai 19.7k to 23.7k; far about 4.2k. `CLOTHES_SCALE` 1.7 to 1.8 and
`LOD_SCALE` far 2.1 to 2.2, but the shirt, sleeves, jerkin and trousers have finer cells of
their own. New test checks the two busiest looks. Build time went from about 5.5 to 6 s to
about 7 to 8 s per look in GDScript (the `occ` probes and the closed caps), still on the
builder thread with the carved figure standing in.

Tried and dropped: a coarser hood (2 cm cell) to save triangles opened holes in the shell;
widening the mesher's coarse band did nothing (the holes were the box edge); crown folds on
the hood used `atan2` round the vertical axis and pinched into pits at the top.

Notes to next self:
- Each garment's seams are written against rest-pose coordinates in `marks()`; if a garment's
  shape moves, move its lines too.
- The shader now evaluates `marks()` four times per pixel for the relief (finite
  differences). Only near pixels pay it (`near > 0`), but if the near body shows up in a GPU
  profile, drop the relief and keep the colour.

## Second pass (same day): "it still needs more"
The first pass was mostly fine detail (1 mm stitching), which reads up close but not from the
shoulder camera. Second pass is about shapes and tone you see at 3 m:
- `bracers` (leather, laced up the inside, stitched edges) and `wraps` (linen strips round the
  shins, the turns drawn by the shader, a cord tied at the top, mud toward the boot), living
  only. The living's trousers now stop at 0.36 m inside the wraps.
- Belt: the knife moved from the back to the left hip, with a cord-bound grip and an iron
  pommel and guard; a second pouch at the back right. The belt is solid now: as a 1 cm ring it
  vanished at the far cell once its box moved.
- Shader: uneven dye in hand-sized blotches (±14%), grime toward hems, cuffs, the collar and
  the boots, knees rubbed pale, a stronger weave on cloth.
- Budget: `MAX_TRIS` 26k to 30k (the busiest look, broad with long hair and a full beard, is
  29.4k; a hooded average build about 26k; Zombai unchanged at 20 to 24k). Far stays under 5k.
- Tried: a sawtooth shingle on the wraps in the SDF. At a 2.3 cm cell it broke into a ragged
  edge, so the turns are drawn by the shader only.
