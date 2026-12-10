### An open mouth when winded (2026-12-10)

- `AvatarAnimator.pant()`: `smoothstep(PANT_FROM, 1, winded)`, so the mouth opens once a traveller is more than a little blown and closes as the breath comes back.
- `RealBody.set_pant(sk, amount)` in `PANT_STEPS` (3) levels, on the near body only, like the wince. `state_material` takes a sixth level (`pa`) in its key. The shader's lip block drops the lower lip 3.5 mm and paints the dark of the mouth between the lips, wider in the middle (a 4th-power falloff across). There's no jaw bone and no sculpt change, so it costs nothing at the far LODs.
- `client.gd` sets it beside the wince every frame for every traveller.
- Next: a soft panting sound for your own traveller (sound stream), and a wince and gasp together reads as a grimace, which seems right.
