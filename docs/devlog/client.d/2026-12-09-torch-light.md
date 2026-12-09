# The held torch lights the ground

- A held torch had a glowing flame and nothing else: at night it lit nothing. Now your own
  torch carries an unshadowed OmniLight3D at its flame (`HeldItems.light_torch`, called from
  `_update_hand` every frame with `id == my_id`), `Lamps.FLAME` coloured, range 8.5 m,
  `TORCH_DAY` 0.25 to `TORCH_NIGHT` 1.9 by `Lamps.night_glow`, flickering on `Lamps.flicker`
  at 2.2x a lantern's depth.
- Only yours (art bible section 7: few lights, all but the sun unshadowed, at most 8 near the
  player); everyone else's torch glows by its flame. That also keeps a crowd of torch-bearers
  from costing a light each.
- The light lives under the held mesh, so `attach` swapping the item frees it with the mesh;
  `light_torch` also frees it when you stop being the one holding it.
- Not done: the flame mesh itself doesn't flicker (it is merged into the held mesh's glow
  surface); a vertex wobble on a torch-only glow material would do it.
