extends TestCase
## World stream: generator v4's burning ground (IslandGen.BURNING, RuinLayout.burning_ground,
## RuinKit's pyre and lime pit): where the dead were burned in the first days of the Dimming,
## on the map, with its loot. Version 3 has none. Puts the world back to Ashgrove.


func _grounds() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "burning_ground")


func test_version_three_has_none() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	check(_grounds().is_empty(), "the live island has none")
	WorldGen.reset()


func test_version_four_has_one_away_from_the_landing() -> void:
	for s in [1126, 7, 99]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		var gs := _grounds()
		check_eq(gs.size(), 1, "seed %d has a burning ground" % s)
		for g in gs:
			check_eq(int(g.grade), 2, "grade 2")
			check(not Ruins.is_find(g.kind), "it is on the map")
			check_eq(Ruins.label(g.kind), "Burning Ground", "it has a name on the map")
			var sp := WorldGen.spawn_point()
			check(Vector2(g.pos.x - sp.x, g.pos.z - sp.z).length() >= 220.0, "seed %d: away from the landing" % s)
	WorldGen.reset()


func test_a_pyre_a_pit_a_cart_and_tents_with_loot() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var g: Dictionary = _grounds()[0]
	var plan := RuinLayout.plan(g)
	var count := {}
	for p in plan.pieces:
		count[p.piece] = count.get(p.piece, 0) + 1
		check((p.pos as Vector2).length() < RuinLayout.BURNING_YARD, "%s inside the yard" % p.piece)
	for k in ["pyre", "lime_pit", "cart", "spade"]:
		check_eq(int(count.get(k, 0)), 1, "one %s" % k)
	check_eq(int(count.get("tent", 0)), 2, "two tents")
	var kinds := {}
	for l in RuinLayout.loot_spots(g):
		kinds[l.kind] = kinds.get(l.kind, 0) + 1
	check_eq(kinds, {"body": 2, "chest": 1, "crate": 1, "sack": 1}, "its loot")
	var names := {}
	for p in RuinKit.parts(g):
		names[p.name] = true
		check(p.color.s < 0.45 and p.color.v > 0.12, "the burning ground's %s is a muted natural" % p.name)
	for n in ["pyre_log", "ash_ring", "pit_dark", "pit_lime", "pit_spoil"]:
		check(names.has(n), "it has its %s" % n)
	WorldGen.reset()


func test_same_seed_same_ground() -> void:
	check_eq(RuinLayout.burning_ground(42), RuinLayout.burning_ground(42), "deterministic")
	check(str(RuinLayout.burning_ground(42)) != str(RuinLayout.burning_ground(43)), "another seed lays it out differently")
