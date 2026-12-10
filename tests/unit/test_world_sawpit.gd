extends TestCase
## World stream: generator v4's sawpit (IslandGen.SAWPIT, RuinLayout.sawpit, RuinKit._saw_pit
## and _plank_stack): a plank-lined pit with a log over it in a woodland clearing, boards and
## logs stacked, stumps round about. On the map with its loot. Version 3 has none. Puts the world
## back to Ashgrove.


func _pits() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "sawpit")


func test_version_three_has_none() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	check(_pits().is_empty(), "the live island has none")
	WorldGen.reset()


func test_version_four_saws_in_the_woods() -> void:
	var woods := 0
	var total := 0
	for s in [1126, 7, 99]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		Terrain.height(0.0, 0.0)
		var ps := _pits()
		check(ps.size() >= 1, "seed %d has a sawpit (%d)" % [s, ps.size()])
		var L: Dictionary = WorldGen._L
		for p in ps:
			total += 1
			check_eq(int(p.grade), 1, "grade 1")
			check_eq(Ruins.label(p.kind), "Sawpit", "it has a name on the map")
			if ["forest", "pine_hills"].has(IslandGen.biome_for(L, p.pos.x, p.pos.z, IslandGen.land(L, p.pos.x, p.pos.z))):
				woods += 1
	check(woods * 2 >= total, "most are in the woods (%d of %d)" % [woods, total])
	WorldGen.reset()


func test_a_pit_boards_logs_and_stumps() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var p: Dictionary = _pits()[0]
	var plan := RuinLayout.plan(p)
	var count := {}
	for q in plan.pieces:
		count[q.piece] = count.get(q.piece, 0) + 1
		check((q.pos as Vector2).length() < float(p.radius), "%s stands on the pad" % q.piece)
		if q.piece == "stumps":
			check(q.stumps.size() >= 3, "stumps round the clearing (%d)" % q.stumps.size())
			for s in q.stumps:
				check((s.pos as Vector2).length() < float(p.radius), "a stump on the pad")
	check_eq(count, {"saw_pit": 1, "plank_stack": 1, "logpile": 1, "stumps": 1}, "its pieces")
	var kinds := {}
	for l in RuinLayout.loot_spots(p):
		kinds[l.kind] = kinds.get(l.kind, 0) + 1
		check(Vector2(l.pos.x - p.pos.x, l.pos.z - p.pos.z).length() < float(p.radius), "%s on the pad" % l.kind)
	check_eq(kinds, {"body": 1, "sack": 1, "crate": 1}, "the sawyer, a sack, a crate")
	var saw := 0
	for part in RuinKit.parts(p):
		check(part.color.s < 0.45 and part.color.v > 0.12, "the sawpit's %s is a muted natural" % part.name)
		if part.name == "pit_saw":
			saw += 1
	check_eq(saw, 1, "the saw stands in the cut")
	check(RuinKit.FLAT_PARTS.has("sawpit_floor"), "the pit floor is no camera solid")
	var c := RuinLayout.to_world(p, Vector2.ZERO)
	check(RuinLayout.is_bare(c.x, c.z), "no grass in the pit")
	WorldGen.reset()


func test_a_sawpit_keeps_tools() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 101
	var got := {}
	for i in 300:
		for item in Loot.roll(1, "crate", rng, "sawpit"):
			got[str(item)] = true
	check(got.has("stone_axe") and got.has("plant_fibre"), "an axe and fibre (%s)" % str(got.keys()))


func test_same_seed_same_sawpit() -> void:
	check_eq(RuinLayout.sawpit(42), RuinLayout.sawpit(42), "deterministic")
	check(str(RuinLayout.sawpit(42)) != str(RuinLayout.sawpit(43)), "another seed lays it out differently")
