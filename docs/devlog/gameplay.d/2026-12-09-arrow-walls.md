## 2026-12-09 — arrows stop at walls

_Owner-requested non-stop run (project thread "Improve combat and zombie gameplay")._

Item: backlog, "Arrows stop at walls and built pieces (MoveSolids)", follow-up from #421.

- New shared `ArrowPath`: a slab test of the flight (a flat ray from the archer's feet along the
  heading) against every MoveSolids box, keeping the first one whose height span holds the
  arrow there (`CHEST` 1.35 m above the feet, falling `DROP` 0.3 m over the full flight,
  the same numbers ArrowFlight draws; a unit test keeps them equal). A workbench top (0.92 m)
  is under it, so you shoot over a bench; walls, doors and chests stop it. A foundation or floor
  under the archer is under it too.
- Server `_land_swing`: for a bow, the targets are cut to those no further than the stop before
  `Weapons.targets_hit`; `arrow_rest` lays a stopped miss 0.3 m short of the wall, our side.
- Client `_loose`: the drawn arrow flies only as far as the stop.
- gameplay_bow bot: every hit on our walker must be within the stop from where we stand (plus
  1.5 m for the walker moving between the wire and the blow); counts `walled_shots`.

I left MoveSolids untouched (the base-building thread's file) and only read `MoveSolids.all()`.
- The land stops arrows too, but only a crest: the terrain must rise past the bow's chest
  height plus `AIM_RISE` (0.15) per metre out, as an archer would aim over a gentle slope. A
  first try that used the arrow's falling flight line stopped full-range shots on ordinary
  Ashgrove slopes (the bow tests' 32 m shots ended at 22 m), so I loosened it to that.
