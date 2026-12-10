extends TestCase
## World stream: generator v4's hay meadow (IslandGen.HAY_MEADOW, RuinLayout.hay_meadow,
## RuinKit._haystack, _stook_row, _hay_load and _scythe): a field left at haymaking, haystacks
## along the back, stooks in rows, the wain half loaded and a dropped scythe. On the map with its
## loot. Version 3 has none. Puts the world back to Ashgrove.


func _meadows() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "hay_meadow")


func test_version_three_has_none() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	check(_meadows().is_empty(), "the live island has none")
	WorldGen.reset()


func test_version_four_makes_hay_in_the_fields() -> void:
	var fields := 0
	var total := 0
	for s in [1126, 7, 99]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		Terrain.height(0.0, 0.0)
		var ms := _meadows()
		check(ms.size() >= 1, "seed %d has a hay meadow (%d)" % [s, ms.size()])
		var L: Dictionary = WorldGen._L
		for m in ms:
			total += 1
			check_eq(int(m.grade), 1, "grade 1")
			check_eq(Ruins.label(m.kind), "Hay meadow", "it has a name on the map")
			if IslandGen.biome_for(L, m.pos.x, m.pos.z, IslandGen.land(L, m.pos.x, m.pos.z)) == "farmland":
				fields += 1
	check(fields * 2 >= total, "most are in the farmland (%d of %d)" % [fields, total])
	WorldGen.reset()


func test_a_meadow_stacks_stooks_and_a_wain() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var m: Dictionary = _meadows()[0]
	var plan := RuinLayout.plan(m)
	var count := {}
	for q in plan.pieces:
		count[q.piece] = count.get(q.piece, 0) + 1
		check((q.pos as Vector2).length() + 1.3 < float(m.radius), "%s stands on the pad" % q.piece)
	check(int(count.get("haystack", 0)) >= 3, "a row of haystacks")
	check_eq(int(count.get("stook_row", 0)), 2, "two rows of stooks")
	check_eq(int(count.get("cart", 0)), 1, "the wain")
	check_eq(int(count.get("hay_load", 0)), 1, "its load")
	check_eq(int(count.get("scythe", 0)), 1, "a scythe")
	var kinds := {}
	for l in RuinLayout.loot_spots(m):
		kinds[l.kind] = kinds.get(l.kind, 0) + 1
		check(Vector2(l.pos.x - m.pos.x, l.pos.z - m.pos.z).length() < float(m.radius), "%s on the pad" % l.kind)
	check_eq(kinds, {"body": 1, "sack": 1, "crate": 1}, "the mower, a sack, a crate")
	var sheaves := 0
	var tallest := 0.0
	for part in RuinKit.parts(m):
		check(part.color.s < 0.45 and part.color.v > 0.12, "the meadow's %s is a muted natural" % part.name)
		if part.name == "sheaf":
			sheaves += 1
		elif part.name == "haystack":
			var o: Vector3 = (part.xform as Transform3D).origin
			tallest = maxf(tallest, o.y - Terrain.height(o.x, o.z))
	check(sheaves >= 12, "stooks of sheaves (%d)" % sheaves)
	check(tallest > 1.8, "the stacks stand tall (%.1f m)" % tallest)
	WorldGen.reset()


func test_a_meadow_keeps_apples() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 197
	var got := {}
	for i in 300:
		for item in Loot.roll(1, "crate", rng, "hay_meadow"):
			got[str(item)] = true
	check(got.has("apples") and got.has("plant_fibre"), "apples and fibre (%s)" % str(got.keys()))


func test_same_seed_same_meadow() -> void:
	check_eq(RuinLayout.hay_meadow(42), RuinLayout.hay_meadow(42), "deterministic")
	check(str(RuinLayout.hay_meadow(42)) != str(RuinLayout.hay_meadow(43)), "another seed lays it out differently")
