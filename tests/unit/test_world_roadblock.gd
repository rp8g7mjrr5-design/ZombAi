extends TestCase
## World stream: generator v4's roadblock (IslandGen.ROADBLOCK, RuinLayout.roadblock): a
## barricade thrown across a straight stretch of road, carts dragged over, the guards' camp on
## the verge, on the map with its loot. Version 3 has none. Puts the world back to Ashgrove.


func _blocks() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "roadblock")


func test_version_three_has_none() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	check(_blocks().is_empty(), "the live island has none")
	WorldGen.reset()


func test_version_four_blocks_a_road() -> void:
	for s in [1126, 7, 99]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		var bs := _blocks()
		check(bs.size() >= 1, "seed %d has a roadblock (%d)" % [s, bs.size()])
		for b in bs:
			check_eq(int(b.grade), 2, "grade 2")
			check(not Ruins.is_find(b.kind), "it is on the map")
			check_eq(Ruins.label(b.kind), "Roadblock", "it has a name on the map")
			check(WorldGen.road_distance(b.pos.x, b.pos.z) < WorldGen.ROAD_HALF_WIDTH, "seed %d: it stands on the road (%.1f m)" % [s, WorldGen.road_distance(b.pos.x, b.pos.z)])
			# The road runs along its local x: 6 m either way along it is still road.
			for sx in [-6.0, 6.0]:
				var q := RuinLayout.to_world(b, Vector2(sx, 0.0))
				check(WorldGen.road_distance(q.x, q.z) < WorldGen.ROAD_HALF_WIDTH, "seed %d: the road runs through along x (%.1f m)" % [s, WorldGen.road_distance(q.x, q.z)])
	WorldGen.reset()


func test_a_barricade_carts_and_a_camp_off_the_road() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var b: Dictionary = _blocks()[0]
	var plan := RuinLayout.plan(b)
	var count := {}
	for p in plan.pieces:
		count[p.piece] = count.get(p.piece, 0) + 1
		check((p.pos as Vector2).length() < float(b.radius), "%s on the pad" % p.piece)
		if p.piece in ["tent", "firering", "spear_rack"]:
			check((p.pos as Vector2).y < -RuinLayout.ROADBLOCK_ROAD, "the %s keeps off the road" % p.piece)
	check_eq(count, {"barricade": 1, "cart": 2, "tent": 1, "firering": 1, "spear_rack": 1}, "its pieces")
	var kinds := {}
	for l in RuinLayout.loot_spots(b):
		kinds[l.kind] = kinds.get(l.kind, 0) + 1
		check(Vector2(l.pos.x - b.pos.x, l.pos.z - b.pos.z).length() < float(b.radius), "%s on the pad" % l.kind)
	check_eq(kinds.get("body", 0), 2, "one who held the line and one who didn't")
	check_eq(int(kinds.get("chest", 0)) + int(kinds.get("crate", 0)), 1, "the guards' box")
	check_eq(kinds.get("sack", 0), 1, "the food sack")
	for p in RuinKit.parts(b):
		check(p.color.s < 0.45 and p.color.v > 0.12, "the roadblock's %s is a muted natural" % p.name)
	WorldGen.reset()


func test_a_roadblocks_loot_arms_you() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 61
	var got := {}
	for i in 300:
		for item in Loot.roll(2, "chest", rng, "roadblock"):
			got[str(item)] = true
	check(got.has("wooden_spear") and got.has("arrow"), "spears and arrows from the guards (%s)" % str(got.keys()))


func test_same_seed_same_roadblock() -> void:
	check_eq(RuinLayout.roadblock(42), RuinLayout.roadblock(42), "deterministic")
	check(str(RuinLayout.roadblock(42)) != str(RuinLayout.roadblock(43)), "another seed lays it out differently")
