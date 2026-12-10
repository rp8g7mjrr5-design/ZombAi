extends TestCase
## World stream: generator v4's lake landing (IslandGen.LANDING, RuinLayout.lake_landing): a
## fisher's boathouse on a lake shore, its jetty running out over the water, a boat on trestles
## and a net rack. On the map with its loot. Version 3 has none. Puts the world back to Ashgrove.


func _landings() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "lake_landing")


func _jetty(r: Dictionary) -> Dictionary:
	for p in RuinLayout.plan(r).pieces:
		if p.piece == "jetty":
			return p
	return {}


func test_version_three_has_none() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	check(_landings().is_empty(), "the live island has none")
	WorldGen.reset()


func test_version_four_puts_one_by_a_lake_its_jetty_over_the_water() -> void:
	for s in [1126, 7, 99]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		Terrain.height(0.0, 0.0)
		var rs := _landings()
		check(rs.size() >= 1, "seed %d has a lake landing (%d)" % [s, rs.size()])
		for r in rs:
			check_eq(int(r.grade), 1, "grade 1")
			check_eq(Ruins.label(r.kind), "Lake Landing", "it has a name on the map")
			check(float(r.pos.y) > WorldGen.water_level(), "seed %d: the boathouse stands dry" % s)
			var j := _jetty(r)
			check(not j.is_empty(), "it has a jetty")
			var tip := RuinLayout.to_world(r, (j.pos as Vector2) + Vector2(0.0, float(j.length) - 1.0).rotated(-float(j.rot)))
			check(Terrain.height(tip.x, tip.z) < WorldGen.water_level(), "seed %d: the jetty's end stands in the lake (%.1f m)" % [s, Terrain.height(tip.x, tip.z)])
			# Its deck never dips into the water.
			for part in RuinKit.parts(r):
				if part.name == "jetty_plank":
					var top: float = (part.xform as Transform3D).origin.y
					check(top > WorldGen.water_level() + 0.2, "seed %d: a plank over the water (%.2f m)" % [s, top])
	WorldGen.reset()


func test_a_boathouse_a_boat_and_a_fisher() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var r: Dictionary = _landings()[0]
	var plan := RuinLayout.plan(r)
	var count := {}
	for p in plan.pieces:
		count[p.piece] = count.get(p.piece, 0) + 1
		check((p.pos as Vector2).length() < float(r.radius), "%s stands on the pad" % p.piece)
	check_eq(count, {"hut": 1, "jetty": 1, "boat": 1, "rack": 1}, "its pieces")
	var kinds := {}
	for l in RuinLayout.loot_spots(r):
		kinds[l.kind] = kinds.get(l.kind, 0) + 1
		check(Vector2(l.pos.x - r.pos.x, l.pos.z - r.pos.z).length() < float(r.radius), "%s on the pad" % l.kind)
	check_eq(kinds, {"crate": 1, "body": 1, "sack": 1}, "the stores, the fisher, the salt fish")
	for p in RuinKit.parts(r):
		check(p.color.s < 0.45 and p.color.v > 0.12, "the landing's %s is a muted natural" % p.name)
	WorldGen.reset()


func test_a_landing_feeds_you() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 71
	var got := {}
	for i in 300:
		for item in Loot.roll(1, "crate", rng, "lake_landing"):
			got[str(item)] = true
	check(got.has("cooked_meat") and got.has("plant_fibre"), "food and fibre (%s)" % str(got.keys()))


func test_same_seed_same_landing() -> void:
	check_eq(RuinLayout.lake_landing(42), RuinLayout.lake_landing(42), "deterministic")
	check(str(RuinLayout.lake_landing(42)) != str(RuinLayout.lake_landing(43)), "another seed lays it out differently")
