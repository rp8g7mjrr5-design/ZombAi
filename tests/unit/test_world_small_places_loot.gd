extends TestCase
## World stream: the small places' loot (Loot.PLACES): a roadside shrine's alms and pilgrims'
## things, a wrecked cart's load, an old meadow's berries, a lone grave's shroud, a cairn's
## hidden cache. Every ruin kind with a set piece now adds something of its own.


func test_every_set_piece_kind_has_loot_of_its_own() -> void:
	for kind in RuinLayout.KINDS:
		if kind == "stone_circle":
			continue # its own PR (#467) adds it
		check(Loot.PLACES.has(kind), "%s adds loot of its own" % kind)


func test_the_small_places_fit_their_story() -> void:
	var names := func(place: String) -> Array:
		return (Loot.PLACES.get(place, []) as Array).map(func(e): return str(e[0]))
	check("plant_fibre" in names.call("wrecked_cart"), "a cart's load of fibre")
	check("berries" in names.call("old_meadow"), "the meadow's berries")
	check("cloth" in names.call("lone_grave"), "a grave's shroud")
	check("torch" in names.call("cairn_cache") and "waterskin" in names.call("cairn_cache"), "a cache's torch and water")
	check("bandage" in names.call("roadside_shrine"), "the shrine's alms")


func test_a_cairns_crate_turns_up_its_cache() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var got := {}
	for i in 300:
		for item in Loot.roll(1, "crate", rng, "cairn_cache"):
			got[str(item)] = true
	check(got.has("torch") and got.has("waterskin"), "the cache gives a torch and water (%s)" % str(got.keys()))
