extends TestCase
## World stream: generator v4's salt pans (IslandGen.SALT_PANS, RuinLayout.salt_pans,
## RuinKit._salt_pan and _salt_heap): clay pans behind a beach facing the sea, a boiling hut, a
## heap of salt. On the map with its loot. Version 3 has none. Puts the world back to Ashgrove.


func _pans() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "salt_pans")


func test_version_three_has_none() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	check(_pans().is_empty(), "the live island has none")
	WorldGen.reset()


func test_version_four_puts_them_by_the_sea_facing_it() -> void:
	for s in [1126, 7, 99]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		Terrain.height(0.0, 0.0)
		var ps := _pans()
		check(ps.size() >= 1, "seed %d has salt pans (%d)" % [s, ps.size()])
		var L: Dictionary = WorldGen._L
		for p in ps:
			check_eq(int(p.grade), 1, "grade 1")
			check_eq(Ruins.label(p.kind), "Salt Pans", "it has a name on the map")
			check(float(p.pos.y) > WorldGen.water_level(), "seed %d: dry ground" % s)
			var c := Vector2(p.pos.x, p.pos.z)
			var gap := IslandGen._wet_sand_gap(L, c, float(p.radius) + 60.0)
			check(gap < float(p.radius) + 60.0, "seed %d: near the sea (%.1f m)" % [s, gap])
			var sea := Vector2(sin(float(p.rot)), cos(float(p.rot)))
			var ahead := c + sea * (gap + 2.0)
			check(IslandGen.shape(L, ahead.x, ahead.y) >= 0.95, "seed %d: the pans face the sea" % s)
	WorldGen.reset()


func test_six_pans_a_hut_and_a_heap() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var p: Dictionary = _pans()[0]
	var plan := RuinLayout.plan(p)
	var count := {}
	for q in plan.pieces:
		count[q.piece] = count.get(q.piece, 0) + 1
		check((q.pos as Vector2).length() < float(p.radius), "%s stands on the pad" % q.piece)
	check_eq(count, {"salt_pan": 6, "hut": 1, "salt_heap": 1}, "its pieces")
	var kinds := {}
	for l in RuinLayout.loot_spots(p):
		kinds[l.kind] = kinds.get(l.kind, 0) + 1
		check(Vector2(l.pos.x - p.pos.x, l.pos.z - p.pos.z).length() < float(p.radius), "%s on the pad" % l.kind)
	check_eq(kinds, {"crate": 1, "body": 1, "sack": 1}, "the stores, the salter, the sack")
	for part in RuinKit.parts(p):
		check(part.color.s < 0.45 and part.color.v > 0.12, "the pans' %s is a muted natural" % part.name)
	for q in plan.pieces:
		if q.piece == "salt_pan":
			var w := RuinLayout.to_world(p, q.pos)
			check(RuinLayout.is_bare(w.x, w.z), "no grass in a pan")
	WorldGen.reset()


func test_some_pans_dry_some_wet() -> void:
	var dry := 0
	var wet := 0
	for seed in range(20):
		for q in RuinLayout.salt_pans(seed).pieces:
			if q.piece == "salt_pan":
				if q.dry:
					dry += 1
				else:
					wet += 1
	check(dry > 10 and wet > 10, "both crust and brine (%d dry, %d wet)" % [dry, wet])


func test_salt_pans_keep_food() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 89
	var got := {}
	for i in 300:
		for item in Loot.roll(1, "crate", rng, "salt_pans"):
			got[str(item)] = true
	check(got.has("cooked_meat") and got.has("waterskin"), "salted meat and water (%s)" % str(got.keys()))


func test_same_seed_same_pans() -> void:
	check_eq(RuinLayout.salt_pans(42), RuinLayout.salt_pans(42), "deterministic")
	check(str(RuinLayout.salt_pans(42)) != str(RuinLayout.salt_pans(43)), "another seed lays it out differently")
