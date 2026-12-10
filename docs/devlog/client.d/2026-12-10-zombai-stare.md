### The Zombai's stare (2026-12-10)

- `ZombaiFigures.stare_at(pos, yaw, targets)`: the nearest traveller within `STARE_RANGE` (14 m) whose bearing is within `STARE_MAX` (1.15 rad) of the walker's facing, as {yaw, pitch}; past that it lets go rather than turn its head round like an owl.
- `_stare` eases towards it at `STARE_RATE` (3.5/s: it finds you a beat late, then holds) and lays it on the drawn pose (after `_with_gear`, which duplicates, so `f.pose` never accumulates): neck 0.4, head 0.45, chest 0.15 of the yaw.
- Only in `STARE_STATES` (hunt, drawn, grab, recover, wary). Walkers, sprinters and brutes; hounds have their own head and aren't changed.
- The client fills `eyes` with every avatar's position each frame before `sync`. The server doesn't send who a walker is after, so it stares at whoever's nearest; with two players that's usually right.
- Offline render note: `zz_*` render scripts that make `ZombaiFigures` and dress a traveller print SCRIPT ERRORs from the dressing threads on main too (checked); they don't come from this change and don't show in the bot test.
