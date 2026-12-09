# Feet on slopes for the Zombai (owner polish list)

- The traveller's foot planting is now a static `AvatarAnimator.ground_feet(p, pos, yaw, ground,
  leg_scale, plant, lift)`; `_plant_feet` calls it with the turning step's lift, unchanged.
- `ZombaiFigures._on_ground` runs it on the drawn pose (a copy, after the gear swing), with the
  figure's own scale as `leg_scale` (a walker's size, the brute's 1.16), and eases `plant` over
  `PLANT_RATE` so going down or tripping lets go of the ground instead of snapping.
- The sprinter plants too: its thigh and shin are both the traveller's times
  `SprinterBody.LEG_STRETCH`, so the leg chain is the same shape scaled and `leg_scale` carries
  it. The root sink is applied unscaled, so on a steep hill its feet can sit about 6% of the
  offset off the turf (under a centimetre); not worth a second IK.
- A slope shot was tried; the hillside's long grass hides the feet at any camera that shows
  the whole body. The unit test checks the uphill knee bends and the hips sink.
