### Camera solids for placed workbenches

- `WorldSolids.near` now also returns `bench_solids()`: one solid for each bench in `Benches.placed` (the client's last s2c_benches). It is built by `solid_of` from the same `Workbench.parts` that `PlacedBenches` draws. Each solid is cached by `bench_key` (id, position, yaw) and dropped when that bench goes, so a moved bench's solid moves with it. Only the benches are looped each query, and there are at most one per player.
- They are not in the grid or `all()`, because benches come and go while `all()` is built once per world.
- Tests: `test_world_bench_solids.gd` checks every vertex is inside, that the solids follow a moved or removed bench, and 128 camera looks around a bench.
- Left over: `CoastDress.parts()` (driftwood, dune fences) still has no solids. Add them only if the camera is seen inside one.
