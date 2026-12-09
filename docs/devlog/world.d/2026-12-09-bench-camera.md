## 2026-12-09 — bench-camera

_Owner-requested extra run past the week's builder budget (project thread "Keep building from the
backlog")._

Item: world "Camera solids for placed workbenches" (follow-ups from #267 and #259). Kept clear of
the world thread's open PR #351 (it touches `ruin_kit.gd`, `ruin_layout.gd`, `island_gen.gd`,
`worldgen.gd`; this one only `world_solids.gd` and one line in `action_camera.gd`).

**Fun:** your own camp never puts the camera inside the furniture.

What changed:
- `WorldSolids.placed_bench_solids()`: one solid per bench in `Benches.placed` (the client keeps it
  from `s2c_benches` in `PlacedBenches.sync`), built by `solid_of` from the very `Workbench.parts`
  that draw it, rebuilt only when the list's text changes. `near_placed(pos, radius)` reads them.
  They're kept out of `near()`/`all()` on purpose: those are the fixed world, cached per world
  config, and unit tests brute-force them.
- `ActionCamera.camera_solids` adds `near_placed`.
- Test: `test_placed_workbenches_keep_the_camera_out` (every vertex inside, found from its spot,
  gone when the bench is, and in `camera_solids`).

Not done: `CoastDress.parts()` solids (driftwood, dune fences): the item says only if the camera is
seen inside one; nobody has reported it.
