extends TestCase
## World stream: generator v4's apiary (IslandGen.APIARY, RuinLayout.apiary, RuinKit._skep_bench):
## a beekeeper's hut and two benches of straw skeps in the fields, one skep knocked off. On the
## map with its loot. Version 3 has none. Puts the world back to Ashgrove.


func _apiaries() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "apiary")


func test_version_three_has_none() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	check(_apiaries().is_empty(), "the live island has none")
	WorldGen.reset()


func test_version_four_puts_them_in_the_country() -> void:
	for s in [1126, 7, 99]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		var as_ := _apiaries()
		check(as_.size() >= 1, "seed %d has an apiary (%d)" % [s, as_.size()])
		for a in as_:
			check_eq(int(a.grade), 1, "grade 1")
			check_eq(Ruins.label(a.kind), "Apiary", "it has a name on the map")
			check(WorldGen.road_distance(a.pos.x, a.pos.z) > WorldGen.ROAD_HALF_WIDTH + 2.0, "seed %d: off the road" % s)
	WorldGen.reset()


func test_a_hut_two_benches_and_skeps() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var a: Dictionary = _apiaries()[0]
	var plan := RuinLayout.plan(a)
	var count := {}
	for p in plan.pieces:
		count[p.piece] = count.get(p.piece, 0) + 1
		check((p.pos as Vector2).length() < float(a.radius), "%s stands on the pad" % p.piece)
	check_eq(count, {"hut": 1, "skep_bench": 2}, "its pieces")
	var kinds := {}
	for l in RuinLayout.loot_spots(a):
		kinds[l.kind] = kinds.get(l.kind, 0) + 1
		check(Vector2(l.pos.x - a.pos.x, l.pos.z - a.pos.z).length() < float(a.radius), "%s on the pad" % l.kind)
	check_eq(kinds, {"crate": 1, "body": 1, "sack": 1}, "the stores, the beekeeper, the sack")
	var doors := 0
	for p in RuinKit.parts(a):
		check(p.color.s < 0.45 and p.color.v > 0.12, "the apiary's %s is a muted natural" % p.name)
		if p.name == "skep_door":
			doors += 1
	check(doors >= 5, "a row of standing skeps (%d)" % doors)
	WorldGen.reset()


func test_one_bench_lost_a_skep() -> void:
	for seed in range(10):
		var fallen := 0
		for p in RuinLayout.apiary(seed).pieces:
			if p.piece == "skep_bench" and p.fallen:
				fallen += 1
		check_eq(fallen, 1, "layout %d: one skep knocked off" % seed)


func test_an_apiary_has_fruit_and_cloth() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 79
	var got := {}
	for i in 300:
		for item in Loot.roll(1, "crate", rng, "apiary"):
			got[str(item)] = true
	check(got.has("berries") and got.has("apples") and got.has("cloth"), "berries, apples and cloth (%s)" % str(got.keys()))


func test_same_seed_same_apiary() -> void:
	check_eq(RuinLayout.apiary(42), RuinLayout.apiary(42), "deterministic")
	check(str(RuinLayout.apiary(42)) != str(RuinLayout.apiary(43)), "another seed lays it out differently")
