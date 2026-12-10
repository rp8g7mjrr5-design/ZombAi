extends TestCase
## World stream: generator v4's smugglers' cache (IslandGen.SMUGGLERS, RuinLayout.smugglers_cache,
## RuinKit._contraband and _lantern_post): a hidden landing at the back of a sea beach, away from
## the roads, with kegs under a weighted tarp, a boat drawn up and a signal post facing the sea.
## On the map with its loot. Version 3 has none. Puts the world back to Ashgrove.


func _caches() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "smugglers_cache")


func test_version_three_has_none() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	check(_caches().is_empty(), "the live island has none")
	WorldGen.reset()


func test_version_four_hides_by_the_sea() -> void:
	for s in [1126, 7, 99]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		Terrain.height(0.0, 0.0)
		var cs := _caches()
		check(cs.size() >= 1, "seed %d has a smugglers' cache (%d)" % [s, cs.size()])
		var L: Dictionary = WorldGen._L
		for c in cs:
			check_eq(int(c.grade), 2, "grade 2")
			check_eq(Ruins.label(c.kind), "Smugglers' cache", "it has a name on the map")
			check(WorldGen._sample(L.road_d, c.pos.x, c.pos.z) > float(c.radius) + 20.0, "off the roads")
			# The sea lies ahead (+z): the land's shape climbs toward open water that way.
			var ahead := RuinLayout.to_world(c, Vector2(0.0, 40.0))
			var behind := RuinLayout.to_world(c, Vector2(0.0, -40.0))
			check(IslandGen.shape(L, ahead.x, ahead.z) > IslandGen.shape(L, behind.x, behind.z), "the landing faces the sea")
	WorldGen.reset()


func test_a_cache_kegs_boat_and_post() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var c: Dictionary = _caches()[0]
	var plan := RuinLayout.plan(c)
	var count := {}
	for q in plan.pieces:
		count[q.piece] = count.get(q.piece, 0) + 1
		check((q.pos as Vector2).length() + 1.5 < float(c.radius), "%s stands on the pad" % q.piece)
	check_eq(count, {"boat": 1, "contraband": 1, "firering": 1, "lantern_post": 1}, "its pieces")
	var kinds := {}
	for l in RuinLayout.loot_spots(c):
		kinds[l.kind] = kinds.get(l.kind, 0) + 1
		check(Vector2(l.pos.x - c.pos.x, l.pos.z - c.pos.z).length() < float(c.radius), "%s on the pad" % l.kind)
	check_eq(kinds, {"body": 1, "sack": 1, "chest": 1}, "the lookout, a sack, the chest")
	var names := {}
	for part in RuinKit.parts(c):
		check(part.color.s < 0.45 and part.color.v > 0.12, "the cache's %s is a muted natural" % part.name)
		names[part.name] = names.get(part.name, 0) + 1
	check(int(names.get("keg", 0)) >= 5, "kegs under the tarp")
	check_eq(int(names.get("tarp", 0)), 3, "a tarp over them, both sides pulled down")
	check(int(names.get("tarp_stone", 0)) >= 4, "stones weighting the tarp")
	check_eq(int(names.get("signal_lantern", 0)), 1, "the signal lantern")
	WorldGen.reset()


func test_a_cache_holds_cloth() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 151
	var got := {}
	for i in 300:
		for item in Loot.roll(2, "chest", rng, "smugglers_cache"):
			got[str(item)] = true
	check(got.has("cloth") and got.has("torch"), "cloth and torches (%s)" % str(got.keys()))


func test_same_seed_same_cache() -> void:
	check_eq(RuinLayout.smugglers_cache(42), RuinLayout.smugglers_cache(42), "deterministic")
	check(str(RuinLayout.smugglers_cache(42)) != str(RuinLayout.smugglers_cache(43)), "another seed lays it out differently")
