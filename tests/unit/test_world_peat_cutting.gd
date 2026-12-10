extends TestCase
## World stream: generator v4's peat cutting (IslandGen.PEAT_CUT, RuinLayout.peat_cutting,
## RuinKit._peat_bank and _turf_stack): a cut bank in the moor, turves stacked to dry, a spade,
## a cutter's tent. On the map with its loot. Version 3 has none. Puts the world back to Ashgrove.


func _cuttings() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "peat_cutting")


func test_version_three_has_none() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	check(_cuttings().is_empty(), "the live island has none")
	WorldGen.reset()


func test_version_four_cuts_the_moor() -> void:
	var on_moor := 0
	var total := 0
	for s in [1126, 7, 99]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		Terrain.height(0.0, 0.0)
		var cs := _cuttings()
		check(cs.size() >= 1, "seed %d has a peat cutting (%d)" % [s, cs.size()])
		var L: Dictionary = WorldGen._L
		for c in cs:
			total += 1
			check_eq(int(c.grade), 1, "grade 1")
			check_eq(Ruins.label(c.kind), "Peat Cutting", "it has a name on the map")
			if IslandGen.biome_for(L, c.pos.x, c.pos.z, IslandGen.land(L, c.pos.x, c.pos.z)) == "moor":
				on_moor += 1
	check(on_moor * 2 >= total, "most are on the moor (%d of %d)" % [on_moor, total])
	WorldGen.reset()


func test_a_bank_ricks_a_spade_and_a_tent() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var c: Dictionary = _cuttings()[0]
	var plan := RuinLayout.plan(c)
	var count := {}
	for p in plan.pieces:
		count[p.piece] = count.get(p.piece, 0) + 1
		check((p.pos as Vector2).length() < float(c.radius), "%s stands on the pad" % p.piece)
	check_eq(int(count.get("peat_bank", 0)), 1, "one cut bank")
	check(int(count.get("turf_stack", 0)) >= 3, "a row of ricks")
	check_eq(int(count.get("spade", 0)), 1, "a spade")
	check_eq(int(count.get("tent", 0)), 1, "the cutter's tent")
	var kinds := {}
	for l in RuinLayout.loot_spots(c):
		kinds[l.kind] = kinds.get(l.kind, 0) + 1
		check(Vector2(l.pos.x - c.pos.x, l.pos.z - c.pos.z).length() < float(c.radius), "%s on the pad" % l.kind)
	check_eq(kinds, {"body": 1, "sack": 1, "crate": 1}, "the cutter, a sack, a crate")
	for p in RuinKit.parts(c):
		check(p.color.s < 0.45 and p.color.v > 0.12, "the cutting's %s is a muted natural" % p.name)
	# Every part of the bank stays on the pad.
	for p in RuinKit.parts(c):
		if (p.name as String).begins_with("bank_"):
			var o: Vector3 = (p.xform as Transform3D).origin
			check(Vector2(o.x - c.pos.x, o.z - c.pos.z).length() < float(c.radius), "%s on the pad" % p.name)
	# The bank's back slopes down to the moor: one tilted slab per spit, rising toward the face.
	var backs := 0
	var tops := 0
	for p in RuinKit.parts(c):
		if p.name == "bank_back":
			backs += 1
			var b: Basis = (p.xform as Transform3D).basis
			check(absf(b.z.normalized().y) > 0.2, "the back is a slope, not flat")
		elif p.name == "bank_turf":
			tops += 1
	check(backs > 0 and backs == tops, "every spit of the bank has a sloped back (%d of %d)" % [backs, tops])
	# No grass on the cut floor.
	for p in plan.pieces:
		if p.piece == "peat_bank":
			var w := RuinLayout.to_world(c, (p.pos as Vector2) + Vector2(0.0, RuinLayout.PEAT_FLOOR * 0.5).rotated(-float(p.rot)))
			check(RuinLayout.is_bare(w.x, w.z), "the cut floor is bare")
	WorldGen.reset()


func test_a_cutting_keeps_you_lit() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 83
	var got := {}
	for i in 300:
		for item in Loot.roll(1, "crate", rng, "peat_cutting"):
			got[str(item)] = true
	check(got.has("torch") and got.has("plant_fibre"), "torches and fibre (%s)" % str(got.keys()))


func test_same_seed_same_cutting() -> void:
	check_eq(RuinLayout.peat_cutting(42), RuinLayout.peat_cutting(42), "deterministic")
	check(str(RuinLayout.peat_cutting(42)) != str(RuinLayout.peat_cutting(43)), "another seed lays it out differently")
