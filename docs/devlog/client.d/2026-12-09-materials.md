### The owner's polish list, 1: materials and a night rim (2026-12-09)

All in the RealBody shader (`game/procgen/real_body.gd`), so travellers, the sprinter and the Zombai get it at once. No new meshes or draw calls.

- Leather (kind 4): a clearcoat of 0.18 to 0.40 with roughness 0.55 to 0.35 in hand-sized blotches (`vn(lp * 11)`), so a waxed hide is glossier where hands and straps rub it.
- Iron (kind 5): roughness 0.30 to 0.58 in 2.5 cm patches instead of a flat 0.38, worn bright in places and dull in others.
- Wool and linen (kinds 2, 3, 7): Godot's `RIM` 0.08 with `RIM_TINT` 0.9 on top of the existing grazing-angle roughness. **Tried first: RIM 0.35, tint 0.6.** In the noon smoke shot it frosted the tunic and turned the trousers pale beige, which is the cheesy look the art bible warns about, so it came down to a hint.
- Night rim: `EMISSION = NIGHT_RIM * (1 - N.V)^3 * ember_night`, where `NIGHT_RIM` is `Palette.MOONLIGHT * 0.2`. It reads the existing `ember_night` global (`Emberlight.ensure_globals()` now runs before the shader compiles). The eyes are excluded. **Tried first: 0.1**, which was invisible in the night smoke shot. At 0.2 the boots, trousers and sleeves get a faint blue edge against the grass.
- Shots (noon and midnight from the spawn camera; left is main, right is this change): `/mnt/project-files/client/materials/before-after.png`. These are software-GL shots at 1280x720. A real GPU at 1080p Medium should check the night rim on the Zombai at 10 to 20 m (the item below).
- Test: `test_materials_catch_light_their_own_way` checks the shader text and that the rim stays faint and blue.
