### Reeds sway (follow-up from #316)

- The blocker was that Emberlight's foliage sway is in mesh units. A reed blade is a unit spike scaled to about 9 cm × 2 m per instance, so the sideways sway was scaled down to almost nothing.
- Emberlight's FOLIAGE block now has `sway_world`. When it's above 0, the sway is in world metres: the bend share is t² up the mesh from `sway_foot` to `sway_tip`, or a fixed `sway_fixed` share for the whole mesh. It uses a slow gust, and the world offset goes through `inverse(mat3(MODEL_MATRIX))` back into mesh units before it is added. `MODEL_MATRIX` includes the MultiMesh instance transform, so the phase varies per clump. The old mesh-unit path is unchanged for everything else.
- `Flora.reed_material` uses named foliage materials "reeds" (tip 0.14 m, t²) and "reed_heads" (`sway_fixed` 0.72², which is the blade's share where the head sits), so heads never come off their blades.
- Checked on Forward+ (lavapipe) and Compatibility: both compile. Two frames 45 apart show the tips moved and the feet fixed (`/mnt/project-files/world/reeds-sway/`).
- `test_world_ember_veins` capped node and flora layers at 8 materials. It's now 9 with the reeds' two, still well inside the art bible's 24.
- The same `sway_world` path can now give the birch crowns a sway (the follow-up noted in `Flora.layer_material`). Not done here.
