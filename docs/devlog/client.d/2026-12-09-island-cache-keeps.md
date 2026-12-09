## The island cache survives drawing changes (2026-12-09)

- `WorldCache.sources()` hashed 20 scripts. Flora's file held both its roll and its `build()`, and `build()` names `Chunks` and `Emberlight`; through them the hash also took in `FieldWalls`, `RuinKit`, `MillSails`, `Sfx` and `SurfaceTex`. `RuinKit` changes in nearly every world PR and `Emberlight` in most art ones, so nearly every update rolled every island fresh (6 s instead of about 1 s on a 3 km island).
- Flora's roll moved to `FloraParts` (spots, generate, parts, layout, rank, ranked layout and its world cache, count, `_Grid`), as NodeParts was split from NodeProps. `Flora` keeps the drawing (`build`, `_meshes`, materials, density). Callers that wanted the roll now name `FloraParts` directly; no aliases were left behind, so nothing reaches the roll through `Flora` by accident.
- `WorldCache.ROOTS` names `FloraParts`. The closure is now 13 scripts: the shared generator, `Props`, `CoastDress`, `NodeParts`, `FloraParts` and `Palette`.
- `Palette` stays in on purpose: the cached flora ranked layout and node layout carry their colours, so a colour change must roll again. Taking colours out of the cached data (draw-time tint) is the next step if Palette churn turns out to matter.
- `test_every_script_the_rolls_reach_is_hashed` now also checks Flora, Chunks, Emberlight, SurfaceTex, RuinKit, FieldWalls, MillSails, Sfx and NodeProps are not hashed.
- The art lint's colour allowance moved with the literals: flora.gd 11 became flora_parts.gd 11 (flora.gd has none now).
- `shared/wade.gd` used `Flora.spots()`; it now names `FloraParts`, so shared (server) code no longer reaches Flora's drawing either.
