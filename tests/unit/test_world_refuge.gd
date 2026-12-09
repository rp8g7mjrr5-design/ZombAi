extends TestCase
## World stream: generator v4's mountain refuge (IslandGen.REFUGE, RuinLayout.refuge): a stone hut
## on the highest good ground of the hills, below the snow, its door down the slope; a cairn, a
## climber, stores. On the map with its loot. Version 3 has none. Puts the world back to Ashgrove.


func _refuges() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "mountain_refuge")


func test_version_three_has_none() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	check(_refuges().is_empty(), "the live island has none")
	WorldGen.reset()


func test_version_four_puts_one_high_in_the_hills() -> void:
	for s in [1126, 7, 99]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		Terrain.height(0.0, 0.0)
		var rs := _refuges()
		check(rs.size() >= 1, "seed %d has a mountain refuge (%d)" % [s, rs.size()])
		var others := Ruins.all().filter(func(r): return r.kind != "mountain_refuge" and not Ruins.is_find(r.kind))
		var mean := 0.0
		for o in others:
			mean += float(o.pos.y)
		mean /= maxf(1.0, float(others.size()))
		for r in rs:
			check_eq(int(r.grade), 1, "grade 1")
			check_eq(Ruins.label(r.kind), "Mountain Refuge", "it has a name on the map")
			check(float(r.pos.y) < WorldGen.SNOW_LINE, "seed %d: below the snow (%.1f m)" % [s, r.pos.y])
			check(float(r.pos.y) > mean + 4.0, "seed %d: well above the island's other places (%.1f m vs %.1f m)" % [s, r.pos.y, mean])
			# The door (+z) faces down the slope.
			var door := Vector2(sin(float(r.rot)), cos(float(r.rot)))
			var p := Vector2(r.pos.x, r.pos.z)
			var L: Dictionary = WorldGen._L
			var ahead := p + door * 20.0
			var behind := p - door * 20.0
			check(IslandGen.land(L, ahead.x, ahead.y) < IslandGen.land(L, behind.x, behind.y), "seed %d: the door faces down the slope" % s)
	WorldGen.reset()


func test_a_hut_a_cairn_and_a_climber() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var r: Dictionary = _refuges()[0]
	var plan := RuinLayout.plan(r)
	var count := {}
	for p in plan.pieces:
		count[p.piece] = count.get(p.piece, 0) + 1
		check((p.pos as Vector2).length() < float(r.radius), "%s on the pad" % p.piece)
	check_eq(count, {"cottage": 1, "cairn": 1, "bench": 1, "rubble": 1}, "its pieces")
	var kinds := {}
	for l in RuinLayout.loot_spots(r):
		kinds[l.kind] = kinds.get(l.kind, 0) + 1
		check(Vector2(l.pos.x - r.pos.x, l.pos.z - r.pos.z).length() < float(r.radius), "%s on the pad" % l.kind)
	check_eq(kinds.get("body", 0), 1, "the climber")
	check_eq(kinds.get("sack", 0), 1, "the pack by the door")
	check_eq(int(kinds.get("chest", 0)) + int(kinds.get("crate", 0)), 1, "the stores")
	for p in RuinKit.parts(r):
		check(p.color.s < 0.45 and p.color.v > 0.12, "the refuge's %s is a muted natural" % p.name)
	WorldGen.reset()


func test_a_refuge_keeps_you_warm_and_lit() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 67
	var got := {}
	for i in 300:
		for item in Loot.roll(1, "chest", rng, "mountain_refuge"):
			got[str(item)] = true
	check(got.has("cloth") and got.has("torch") and got.has("hide"), "cloth, torches and hides (%s)" % str(got.keys()))


func test_same_seed_same_refuge() -> void:
	check_eq(RuinLayout.refuge(42), RuinLayout.refuge(42), "deterministic")
	check(str(RuinLayout.refuge(42)) != str(RuinLayout.refuge(43)), "another seed lays it out differently")
