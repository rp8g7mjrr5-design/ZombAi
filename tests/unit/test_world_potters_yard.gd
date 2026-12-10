extends TestCase
## World stream: generator v4's potter's yard (IslandGen.POTTERY, RuinLayout.potters_yard,
## RuinKit._clay_pit, _pottery_kiln, _ware_board, _potters_wheel and _waster_heap): a clay pit
## toward the river, a squat kiln, pots drying on a board, a kick wheel and a heap of broken
## wasters. On the map with its loot. Version 3 has none. Puts the world back to Ashgrove.


func _yards() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "potters_yard")


func test_version_three_has_none() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	check(_yards().is_empty(), "the live island has none")
	WorldGen.reset()


func test_version_four_digs_by_the_river() -> void:
	var total := 0
	for s in [1126, 7, 99]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		Terrain.height(0.0, 0.0)
		var ys := _yards()
		check(ys.size() >= 1, "seed %d has a potter's yard (%d)" % [s, ys.size()])
		var L: Dictionary = WorldGen._L
		for y in ys:
			total += 1
			check_eq(int(y.grade), 1, "grade 1")
			check_eq(Ruins.label(y.kind), "Potter's yard", "it has a name on the map")
			var river := WorldGen._sample(L.river_d, y.pos.x, y.pos.z)
			check(river < float(y.radius) + 46.0, "by a river (%.0f m)" % river)
			# The clay pit faces the water: walking from the centre toward +z nears the river.
			var ahead := RuinLayout.to_world(y, Vector2(0.0, 10.0))
			check(WorldGen._sample(L.river_d, ahead.x, ahead.z) < river, "the clay pit is on the river side")
	check(total >= 3, "yards on every seed (%d)" % total)
	WorldGen.reset()


func test_a_yard_kiln_pots_and_wasters() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var y: Dictionary = _yards()[0]
	var plan := RuinLayout.plan(y)
	var count := {}
	for q in plan.pieces:
		count[q.piece] = count.get(q.piece, 0) + 1
		check((q.pos as Vector2).length() + 2.5 < float(y.radius), "%s stands on the pad" % q.piece)
	check_eq(count, {"clay_pit": 1, "spade": 1, "pottery_kiln": 1, "ware_board": 1, "potters_wheel": 1, "waster_heap": 1}, "its pieces")
	var kinds := {}
	for l in RuinLayout.loot_spots(y):
		kinds[l.kind] = kinds.get(l.kind, 0) + 1
		check(Vector2(l.pos.x - y.pos.x, l.pos.z - y.pos.z).length() < float(y.radius), "%s on the pad" % l.kind)
	check_eq(kinds, {"body": 1, "sack": 1, "crate": 1}, "the potter, a sack, a crate")
	var names := {}
	for part in RuinKit.parts(y):
		check(part.color.s < 0.45 and part.color.v > 0.12, "the yard's %s is a muted natural" % part.name)
		names[part.name] = names.get(part.name, 0) + 1
	check(int(names.get("pot_kiln", 0)) >= 4, "the kiln's dome draws in course by course")
	check_eq(int(names.get("pot_kiln_mouth", 0)), 1, "one firing mouth")
	check(int(names.get("ware_pot", 0)) >= 5, "pots on the board")
	check(int(names.get("waster_shard", 0)) >= 12, "a heap of sherds")
	check(RuinKit.FLAT_PARTS.has("clay_floor"), "the pit floor is no camera solid")
	for q in plan.pieces:
		if q.piece == "clay_pit" or q.piece == "waster_heap":
			var w := RuinLayout.to_world(y, q.pos)
			check(RuinLayout.is_bare(w.x, w.z), "no grass on the %s" % q.piece)
	WorldGen.reset()


func test_a_yard_keeps_water() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 131
	var got := {}
	for i in 300:
		for item in Loot.roll(1, "crate", rng, "potters_yard"):
			got[str(item)] = true
	check(got.has("waterskin") and got.has("cloth"), "a waterskin and cloth (%s)" % str(got.keys()))


func test_same_seed_same_yard() -> void:
	check_eq(RuinLayout.potters_yard(42), RuinLayout.potters_yard(42), "deterministic")
	check(str(RuinLayout.potters_yard(42)) != str(RuinLayout.potters_yard(43)), "another seed lays it out differently")
