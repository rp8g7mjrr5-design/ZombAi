extends TestCase
## World stream: generator v4's bell pits (IslandGen.BELL_PITS, RuinLayout.bell_pits,
## RuinKit._bell_pit): a scatter of shallow shafts in spoil rings on the moor, the newest with
## its windlass. On the map with its loot. Version 3 has none. Puts the world back to Ashgrove.


func _sites() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "bell_pits")


func test_version_three_has_none() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	check(_sites().is_empty(), "the live island has none")
	WorldGen.reset()


func test_version_four_sinks_shafts_in_the_moor() -> void:
	var moor := 0
	var total := 0
	for s in [1126, 7, 99]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		Terrain.height(0.0, 0.0)
		var bs := _sites()
		check(bs.size() >= 1, "seed %d has bell pits (%d)" % [s, bs.size()])
		var L: Dictionary = WorldGen._L
		for b in bs:
			total += 1
			check_eq(int(b.grade), 1, "grade 1")
			check_eq(Ruins.label(b.kind), "Bell pits", "it has a name on the map")
			if ["moor", "stone_hills", "pine_hills"].has(IslandGen.biome_for(L, b.pos.x, b.pos.z, IslandGen.land(L, b.pos.x, b.pos.z))):
				moor += 1
	check(moor * 2 >= total, "most are on the moor or the hills (%d of %d)" % [moor, total])
	WorldGen.reset()


func test_pits_apart_one_windlass_loot_between() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var b: Dictionary = _sites()[0]
	var plan := RuinLayout.plan(b)
	var pits: Array = []
	var windlasses := 0
	for q in plan.pieces:
		check_eq(q.piece, "bell_pit", "only pits")
		check((q.pos as Vector2).length() + RuinLayout.BELL_PIT < float(b.radius), "a pit on the pad")
		pits.append(q.pos)
		if q.windlass:
			windlasses += 1
	check(pits.size() >= 3, "a scatter of pits (%d)" % pits.size())
	check_eq(windlasses, 1, "one still has its windlass")
	for i in pits.size():
		for j in range(i + 1, pits.size()):
			check((pits[i] as Vector2).distance_to(pits[j]) > RuinLayout.BELL_PIT * 2.0, "pits don't overlap")
	var kinds := {}
	for l in RuinLayout.loot_spots(b):
		kinds[l.kind] = kinds.get(l.kind, 0) + 1
		check(Vector2(l.pos.x - b.pos.x, l.pos.z - b.pos.z).length() < float(b.radius), "%s on the pad" % l.kind)
		for p in pits:
			var w := RuinLayout.to_world(b, p)
			check(Vector2(l.pos.x - w.x, l.pos.z - w.z).length() > RuinLayout.BELL_PIT * 0.6, "the %s is not down a shaft" % l.kind)
	check_eq(kinds, {"body": 1, "sack": 1, "crate": 1}, "the miner, a sack, a crate")
	var names := {}
	for part in RuinKit.parts(b):
		check(part.color.s < 0.45 and part.color.v > 0.12, "the pits' %s is a muted natural" % part.name)
		names[part.name] = names.get(part.name, 0) + 1
	check_eq(int(names.get("shaft_dark", 0)), pits.size(), "a shaft in every ring")
	check_eq(int(names.get("windlass_roller", 0)), 1, "one roller")
	check(RuinKit.FLAT_PARTS.has("shaft_dark"), "the shafts are no camera solid")
	var c := RuinLayout.to_world(b, pits[0])
	check(RuinLayout.is_bare(c.x, c.z), "no grass in the shaft")
	WorldGen.reset()


func test_bell_pits_keep_picks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 247
	var got := {}
	for i in 300:
		for item in Loot.roll(1, "crate", rng, "bell_pits"):
			got[str(item)] = true
	check(got.has("stone_pickaxe") and got.has("torch"), "a pick and torches (%s)" % str(got.keys()))


func test_same_seed_same_pits() -> void:
	check_eq(RuinLayout.bell_pits(42), RuinLayout.bell_pits(42), "deterministic")
	check(str(RuinLayout.bell_pits(42)) != str(RuinLayout.bell_pits(43)), "another seed lays it out differently")
