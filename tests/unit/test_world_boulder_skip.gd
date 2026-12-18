extends TestCase
## World stream, basics 3 (fast to load): the boulders and the forest's open-ground trees skip
## reading the ground on fields that can never hold them. On a version 3+ island a spot
## `IslandGen.surely_field` says yes to is wood_or_field's "field" (never forest or pine hills),
## away from the heart (so only ground over the snow line could make stone hills there), under a
## ceiling over `_land3` that stays below the snow line. Its biome is then farmland, moor, marsh,
## shore or water at whatever height the ground has: no boulder grows there, and no tree whose
## keep roll is at or over ForestScatter.KINGDOM_FIELD_KEEP. This holds the promise against the
## real ground; the forest and the flora stay where they were (test_world_forest_rolls and
## test_world_flora_speed hold them to frozen copies of the old rolls, spot for spot). Puts the
## world back to Ashgrove.

const NEVER := ["forest", "pine_hills", "stone_hills", "snow"]


func test_surely_field_never_breaks_its_promise() -> void:
	for cfg in [[1126, 3000.0, WorldGen.ISLAND_HILLS], [1126, 3000.0, WorldGen.ISLAND_FINDS], [7, 1500.0, WorldGen.ISLAND_FINDS], [42, 4000.0, WorldGen.ISLAND_FINDS]]:
		WorldGen.configure(cfg[0], cfg[1], cfg[2])
		var label := "v%d seed %d" % [cfg[2], cfg[0]]
		var rng := RandomNumberGenerator.new()
		rng.seed = 53
		var h := WorldGen.half_size()
		var land := 0
		var said := 0
		var wrong := 0
		var top := -INF
		for i in 12000:
			var x := rng.randf_range(-h, h)
			var z := rng.randf_range(-h, h)
			if WorldGen.open_sea(x, z):
				continue
			land += 1
			if not WorldGen.surely_field(x, z):
				continue
			said += 1
			var y := WorldGen.height(x, z)
			top = maxf(top, y)
			if WorldGen.biome_for(x, z, y) in NEVER or FloraSpots._is_kingdom_forest_ground(x, z, y):
				wrong += 1
		check_eq(wrong, 0, "%s: a sure field is never a wood, the stony hills or snow" % label)
		check(top < WorldGen.SNOW_LINE, "%s: and its ground is under the snow line (%.1f m at most)" % [label, top])
		check(said * 5 > land * 2, "%s: about half the land is a sure field (%d of %d)" % [label, said, land])
	WorldGen.reset()


func test_surely_field_holds_round_the_pads_and_the_heart() -> void:
	# The places' pads and the bridges lift the ground the sum doesn't see, and the heart's
	# crags are the tallest land: look hard around each pad and up the heart's slopes.
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	WorldGen.open_sea(0.0, 0.0)
	var L: Dictionary = WorldGen._L
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var wrong := 0
	var looked := 0
	var centres: Array = []
	for pad in L.pads:
		centres.append([pad.c, float(pad.r) + float(pad.blend) + 10.0])
	centres.append([L.heart, float(L.radius) * IslandGen.HEART_REACH])
	for c in centres:
		for i in 60:
			var p: Vector2 = c[0] + Vector2.from_angle(rng.randf() * TAU) * rng.randf() * float(c[1])
			if not WorldGen.surely_field(p.x, p.y):
				continue
			looked += 1
			if WorldGen.biome_for(p.x, p.y, WorldGen.height(p.x, p.y)) in NEVER:
				wrong += 1
	check_eq(wrong, 0, "no sure field by a pad or on the heart's slopes is wooded or stony")
	check(looked > 1000, "and plenty were looked at (%d)" % looked)
	WorldGen.reset()


func test_surely_field_promises_nothing_on_other_worlds() -> void:
	for cfg in [[5, 1500.0, WorldGen.ISLAND], [77, 800.0, WorldGen.KINGDOM], []]:
		if cfg.is_empty():
			WorldGen.reset()
		else:
			WorldGen.configure(cfg[0], cfg[1], cfg[2])
		var any := false
		for i in 50:
			any = any or WorldGen.surely_field(-300.0 + 12.0 * i, 40.0 - 7.0 * i)
		check(not any, "no promise on %s" % ("Ashgrove" if cfg.is_empty() else "v%d" % cfg[2]))
	WorldGen.reset()


func test_the_field_keep_is_the_most_a_sure_field_keeps() -> void:
	var most := 0.0
	for b in ForestScatter.KINGDOM_KEEP:
		if not b in NEVER:
			most = maxf(most, float(ForestScatter.KINGDOM_KEEP[b]))
	check_eq(ForestScatter.KINGDOM_FIELD_KEEP, most, "KINGDOM_FIELD_KEEP matches KINGDOM_KEEP")
	check(ForestScatter.KINGDOM_FIELD_KEEP < ForestScatter.KINGDOM_OPEN_KEEP, "and is under the open keep")


func test_the_same_boulders_with_and_without_the_skip() -> void:
	for cfg in [[1126, 3000.0, WorldGen.ISLAND_HILLS], [7, 1500.0, WorldGen.ISLAND_FINDS]]:
		WorldGen.configure(cfg[0], cfg[1], cfg[2])
		var n := int(FloraSpots.BOULDERS * FloraSpots.scale_for_world())
		var runs: Array = []
		for skip in [false, true]:
			var blockers := FloraSpots._Grid.new(FloraSpots.TREE_CLEARANCE)
			for it in ForestScatter.scatter():
				blockers.add(it.pos)
			var out: Array = []
			FloraSpots._scatter(out, "boulder", n, FloraSpots.SEED_OFFSET + 1, blockers, FloraSpots._is_kingdom_forest_ground,
				FloraSpots._gentle(1.4), FloraSpots._not_surely_field if skip else Callable())
			runs.append(out)
		check(runs[0].size() > 100, "v%d: real boulders (%d)" % [cfg[2], runs[0].size()])
		check(runs[0] == runs[1], "v%d: boulder for boulder the same" % cfg[2])
	WorldGen.reset()


func test_the_skips_are_really_taken() -> void:
	# The boulders' own tries on the live island: over a third of their land tries skip the ground.
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	var rng := RandomNumberGenerator.new()
	rng.seed = FloraSpots._world_seed() + FloraSpots.SEED_OFFSET + 1
	var h := WorldGen.half_size() - 4.0
	var land := 0
	var skipped := 0
	for i in 6000:
		var x := rng.randf_range(-h, h)
		var z := rng.randf_range(-h, h)
		if WorldGen.open_sea(x, z):
			continue
		land += 1
		if not FloraSpots._not_surely_field(x, z):
			skipped += 1
	check(skipped * 3 > land, "over a third of the boulders' land tries skip the ground (%d of %d)" % [skipped, land])
	WorldGen.reset()
