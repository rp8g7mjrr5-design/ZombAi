Done: The birches' tries (from ws/builder/forest-flora-calls) (measured on ws/builder/ground-cost, not shipped)
A `surely_dry` skip before the birch's ground read moves no birch but is 4% slower (it proves only one try in seven); see `docs/devlog/world.d/2026-12-20-birch-tries.md`.

Follow-ups:
- [ ] The birches' tries, a ground grid (only if `FloraParts.spots` still leads the first landing): a coarse per-layout "lowest ground in this cell" raster built once, so most inland birch tries are turned down by one lookup, every birch unchanged.
