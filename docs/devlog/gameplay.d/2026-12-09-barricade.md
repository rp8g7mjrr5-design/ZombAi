# The spiked barricade (2026-12-09)

KINDS[12] "barricade" (appended; no protocol bump, older clients skip it). A free piece on
your own claim like the palisade (`_plan_barricade`: claim, reach, the five-point ground
spread under PALISADE_SPREAD, water, solids, floors, roads, ruins, nodes), 2 m wide and
1.1 m tall, one box. It sits on its lowest ground with legs up to its highest, and `restore`
works the legs out again from the ground (`barricade_top`), since only runs did before.

The point: walkers still bash it like a wall (BASH_DAMAGE 20 against BARRICADE_HP 300, 15
blows), but in `_tick_gloam`'s bash loop each blow that lands (bash_damage > 0, so not while
its owner is offline and not on stone) also takes SPIKE_DAMAGE 5 off the walker
(`BuildPieces.spike`). A 30 hp walker dies on the sixth blow; a brute (110 hp) breaks it in
five. The down is handled like `Gloam.strike`'s (erased, downs+1, a body to trip on) without
calling strike, which would set prey and state as if a player hit it.

Props: a log and three crosses of tilted stakes with pale tips, 13 boxes.

Bot: "/raise barricade" after the gate, out in front of the doorway (-ax1 * 5.4); refused
(rough ground, road) is counted.

Tried first: putting the spike in Gloam.step itself; left it in the server so the combat
thread's Gloam stays untouched.
