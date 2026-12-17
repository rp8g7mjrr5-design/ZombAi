Done: Basics 3, `install`'s biggest step (follow-up from #702) (ws/builder/install-steps)
Measured first: `NodeProps.set_world_plan` was 0.5 ms, not 19; the biggest step was `WorldSolids.set_packed` (about 30 ms), now about 6 ms; the scatter's count 7 ms to 3 ms.

Follow-ups:
- [ ] Basics 3, `install`'s next steps (measured 2026-12-17, seed 1126 v4, first call): `NodeLayoutPack.packed_ok` plus `set_world_layout` about 6 ms, `Flora.set_world_plan` about 4 ms, `MoveSolids` and `RuinKit` about 3 ms each. Measure each check's loop before cutting, the way `WorldSolids._fits` was (typed locals, sorted copies for index ranges). *Fun: you're swinging an axe the moment you land.*
