Owner, 2026-12-18 (project thread): "our characters still look like shit kind of the fingers
and all. Why cant i get a beautiful looking fully polished model". Not a backlog item; a fix.

**Why the fingers were broken.** `RealBody` meshes every part from a signed distance field
with surface nets. The hands sample at 0.0095 x FINE_SCALE 1.25, about 1.2 cm, and a finger's
radius is about 0.9 cm, so a finger is 1.5 cells across. Below about 2 cells the grid can't
hold a round tube: fingers came out as broken stubs and thin spikes, and the 1 mm gaps between
them filled in as webbing. Close-up renders before and after: project files
`art-direction/whole-fingers/`.

**What shipped**
- `RealSculpt.tube(pts, rad, up, flat, around, sub, buried)`: a Catmull-Rom tube through
  joints, elliptical rings carried down the path without twisting, a rounded cap, open at the
  start, triangles wound like `mesh()`, and a per-vertex `nail` weight (back of the last
  segment's tip). `RealSculpt.merge` joins two meshes (keeps `nail`).
- `RealBody._digits(x, fist)` is now the single source of the finger and thumb joints, used by
  the distance field (`_digit_ops`: the far body, the fist and every vertex's AO probes) and
  by the near tubes (`_digit_tubes`). The thumb's first bone stays in the field as the ball of
  the thumb (`_thumb_root`); as a tube it read as a sausage off the wrist.
- The `hands` part has a `palm` field (no digits); at LOD 0 `part_arrays` meshes the palm at
  `PALM_SCALE` 1.2 times coarser and merges the tubes. Nails: paler and pinker multiplier,
  a Zombai's yellowed (`Palette.REAL_NAIL_*`).
- Thumb radii now taper 12.2 to 9.2 mm (were 11.5/10.5 per segment); relaxed finger curl
  0.28/0.5/0.5 (was 0.25/0.4/0.45) so they don't read as straight sticks.

**Cost.** Open hand pair 2,152 to 2,776 triangles (10 around, 2 rings a segment, one ring
for the buried segment). Default look 24,176 to 24,800 near; the busiest looks stay under
`MAX_TRIS` 30,000 (they were 30,128 and 30,276 before the palm went coarser and the buried
segment lost its middle ring).

**What didn't work**
- Tubes for the fist too: at curls of 1.5 rad a joint the rings fold through each other and
  showed as torn shards. The fist keeps its field fingers and its painted creases.

**Notes to self**
- Next for "fully polished": the face (lumpy cheeks, mouth) has the same grid limit at 8.5 mm;
  the same trick (explicit lids, lips, nose wings as their own meshes) would help most.
- The nail is a vertex tint (10 vertices round a finger), so it reads as a soft pale patch,
  not a crisp plate; a crisp one would need the shader to know which digit a pixel is on.
