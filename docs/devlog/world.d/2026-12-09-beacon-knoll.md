### Beacon on a knoll (2026-12-09)
- v4 only. `BEACON.band` moved from 0.86-0.95 to 0.93-0.975, so the tower is 60 to 75 m from the sea rather than 120 to 185 m.
- The pad is raised `BEACON_LIFT` (7 m) and its blend is up to `BEACON_BLEND` (26 m), held short of rivers and lakes by `_water_gap`, the same rule other pads follow. `_knoll_ok` asks that the knoll's whole foot is on land (land ≥ 0.8 at r+blend+4 all round) and that the sea is within `BEACON_SEA` (70 m) of the foot, seaward.
- Measured on seeds 1126, 7, 99, 4242 and 31337: the tower stands 9.1 to 9.6 m, 7.5 m over the land 20 m out and about 2 m at 40 m. v3 coasts are only about 1.5 to 3 m high, so before this the tower sat on flat ground.
- Tried first: loosening the evenness check alone. I didn't ship it, because the coast has no drop to stand over, so the tower would still read as flat.
- Shots: `/mnt/project-files/world/beacon-knoll/` (from the beach, and over the tower to the sea).
- Next: a path up the knoll if players find the seaward face steep (about 22° at its steepest).
- `test_world_dunes` now leaves a beacon's knoll out of its "no dune taller than 2.6 m" check, because the knoll's blend reaches the dune band (+2.95 m on seed 1126). A knoll is a hill, not a dune; the waterline check is unchanged and still passes.
