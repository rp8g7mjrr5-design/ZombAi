## 2026-12-08 — small landmarks (owner thread, follow-up to #343: "keep going")

**What:** set pieces and loot for five location kinds that were bare pads on the live island:
`wrecked_cart` (grade 1; sack, body, crate), `watchtower` (chest inside, the watchman, a crate
by the woodpile), `shepherds_fold` (crate in the bothy, shepherd by the gate, sack in the pen),
`barber_surgeon` (chest, crate by his trestle, body at the door, sack off the cart) and
`watermill` (crate inside, two sacks, the miller). On seed 1126 v3 bare sites go 21 → 8 (after
#343's town) and loot spots 97 → 128.

**How:** `RuinLayout.wrecked_cart/watchtower/fold/surgeon/watermill`, reusing the cart, cottage,
townhouse, logpile and rubble pieces. New `RuinKit` pieces: `watchtower` (10-12 m stone shaft in
courses, door, slits, charred parapet stubs, one face broken; walls drawn far), `fold` (dry-stone
ring with a gate gap and a tumbled stretch), `wheel` (undershot mill wheel), `millstones`,
`trestle`. The mill reads the river distance field round its site (`_river_side`) so the wheel
stands at the water end.

**Live island:** additive only; these kinds had no loot spots, so no existing key moves (test).

**Still bare:** fisher's hut (island sites, not the beach shacks), old meadow, toll bridge, old
mine, walled abbey, garrison fort, fallen castle.
