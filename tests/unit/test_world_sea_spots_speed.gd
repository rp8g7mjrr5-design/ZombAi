extends TestCase
## World stream, basics 3 (fast to load): generator v4's places by the sea (fishing villages,
## wrecks, salt pans, smugglers' caches) draw their spots from the whole island and spent most
## of their time turning away spots far inland. IslandGen._surely_off_sea turns those away
## first, from a ceiling on the outline shape over the spot's whole reach. It may never turn
## away a spot the old checks kept, so every place and road must come out bit for bit as they
## did (IslandGen.SEA_SKIP off is the old way), and every spot it skips must really be out of
## reach of the wet sand. Puts the world back to Ashgrove.


func test_every_place_is_where_it_was() -> void:
	for cfg in [[1126, 3000.0], [7, 1500.0]]:
		var what := "seed %d, %d m" % [cfg[0], cfg[1]]
		var old := _roll(int(cfg[0]), float(cfg[1]), false)
		var now := _roll(int(cfg[0]), float(cfg[1]), true)
		var by_sea := 0
		for s in now[0]:
			if str(s.kind) in ["fishing_village", "shipwreck", "salt_pans", "smugglers_cache"]:
				by_sea += 1
		check(by_sea >= 4, "%s: the places by the sea are placed (%d)" % [what, by_sea])
		check(now[0] == old[0], "%s: the same places, bit for bit" % what)
		check(now[1] == old[1], "%s: the same roads" % what)
		check_eq(now[2], old[2], "%s: the same spawn" % what)
	_done()


func test_a_skipped_spot_is_never_in_reach_of_the_wet_sand() -> void:
	_roll(1126, 3000.0, true)
	var L: Dictionary = WorldGen._L
	var coast := IslandGen._coast_floor(L)
	var rng := RandomNumberGenerator.new()
	rng.seed = 73
	var half: float = L.half
	var skipped := 0
	var wrong := 0
	var first := ""
	for i in 6000:
		var p := Vector2(rng.randf_range(-half, half), rng.randf_range(-half, half))
		var reach := rng.randf_range(20.0, 90.0)
		if not IslandGen._surely_off_sea(L, coast, p, reach):
			continue
		skipped += 1
		if skipped > 800:
			continue # enough to read closely
		# The whole disc, closely: rings every 4 m, a point every 4 m round each.
		var bad := IslandGen._wet_sand_gap(L, p, reach) < reach
		var d := reach
		while d > 0.0 and not bad:
			var n := maxi(8, int(TAU * d / 4.0))
			for k in n:
				var q := p + Vector2.from_angle(TAU * k / n) * d
				if IslandGen.shape(L, q.x, q.y) >= IslandGen.WET_SHAPE:
					bad = true
					break
			d -= 4.0
		if bad:
			wrong += 1
			if first == "":
				first = " (first at %s, reach %.0f)" % [str(p), reach]
	check(skipped > 1000, "most of the island is skipped (%d of 6000)" % skipped)
	check_eq(wrong, 0, "no skipped spot has the wet sand in reach%s" % first)
	_done()


func test_it_turns_away_most_of_the_spots_far_inland() -> void:
	_roll(1126, 3000.0, true)
	var L: Dictionary = WorldGen._L
	var coast := IslandGen._coast_floor(L)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var in_band := 0
	var skipped := 0
	var by_sea := 0
	for i in 3000:
		var p: Vector2 = (L.center as Vector2) + Vector2.from_angle(rng.randf() * TAU) * float(L.radius) * sqrt(rng.randf())
		if IslandGen.inland(L, p.x, p.y) > 0.4:
			continue # outside the places' band, turned away before the shore checks anyway
		in_band += 1
		if IslandGen._surely_off_sea(L, coast, p, 76.0):
			skipped += 1
		elif IslandGen._wet_sand_gap(L, p, 76.0) < 76.0:
			by_sea += 1
	check(skipped * 2 > in_band, "over half the spots a wreck looks at are skipped (%d of %d)" % [skipped, in_band])
	check(by_sea > 0, "and the ones by the sea are still looked at (%d)" % by_sea)
	_done()


func test_the_noise_slopes_are_ceilings() -> void:
	_roll(1126, 3000.0, true)
	var L: Dictionary = WorldGen._L
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for key in ["coast_n", "bays"]:
		var n: FastNoiseLite = L[key]
		var top := IslandGen.noise_slope(n)
		var span := 4.0 / n.frequency
		var e := 1e-3 / n.frequency
		var steepest := 0.0
		for i in 20000:
			var x := rng.randf_range(-span, span)
			var z := rng.randf_range(-span, span)
			var v := n.get_noise_2d(x, z)
			var g := Vector2(n.get_noise_2d(x + e, z) - v, n.get_noise_2d(x, z + e) - v).length() / e
			steepest = maxf(steepest, g)
		check(steepest < top, "%s: steepest %.5f under the ceiling %.5f" % [key, steepest, top])
		check(steepest > top * 0.4, "%s: and the ceiling isn't far off (%.5f of %.5f)" % [key, steepest, top])
	_done()


func test_the_live_island_rolls_as_it_did() -> void:
	# v3 places nothing by these rules; the skip never runs there.
	IslandGen.SEA_SKIP = true
	WorldKeep.clear()
	WorldGen.configure(1126, 1500.0, WorldGen.ISLAND_HILLS)
	WorldGen._ensure()
	var now := WorldGen.ruin_sites().duplicate(true)
	IslandGen.SEA_SKIP = false
	WorldKeep.clear()
	WorldGen.configure(1126, 1500.0, WorldGen.ISLAND_HILLS)
	WorldGen._ensure()
	check(WorldGen.ruin_sites() == now, "v3: the same places")
	_done()


func _roll(seed: int, size: float, skip: bool) -> Array:
	IslandGen.SEA_SKIP = skip
	WorldKeep.clear()
	WorldGen.configure(seed, size, WorldGen.ISLAND_FINDS)
	WorldGen._ensure()
	return [WorldGen.ruin_sites().duplicate(true), WorldGen.roads().duplicate(true), WorldGen.spawn_point()]


func _done() -> void:
	IslandGen.SEA_SKIP = true
	WorldKeep.clear()
	WorldGen.reset()
