extends TestCase
## World stream, basics 3 (fast to load): the forest and the wildflowers skip reading the ground
## where the island's own noises already say they can't grow. On a version 3+ island the hills
## weight and the moisture bands decide whether a spot is a wood or a field, and every rule that
## reads the height only ends in water, shore, marsh, snow or stone hills
## (IslandGen.wood_or_field). So a forest try kept only in a wood (its keep roll at or over
## ForestScatter.KINGDOM_OPEN_KEEP) skips a "field" spot, and a flower patch skips a "wood" spot,
## before the height and biome are read. Only tries the old order turned away may skip, so nothing
## moves: this holds wood_or_field to the real biome, and the forest and the flora to frozen
## copies of the old rolls, spot for spot. Puts the world back to Ashgrove.

const WOOD := ["forest", "pine_hills"]
const FIELD := ["farmland", "moor"]


func test_wood_or_field_never_breaks_its_promise() -> void:
	for cfg in [[1126, 3000.0, WorldGen.ISLAND_HILLS], [1126, 3000.0, WorldGen.ISLAND_FINDS], [42, 2000.0, WorldGen.ISLAND_FINDS]]:
		WorldGen.configure(cfg[0], cfg[1], cfg[2])
		var label := "v%d seed %d" % [cfg[2], cfg[0]]
		var rng := RandomNumberGenerator.new()
		rng.seed = 31
		var h := WorldGen.half_size()
		var land := 0
		var woods := 0
		var fields := 0
		var wrong := 0
		for i in 12000:
			var x := rng.randf_range(-h, h)
			var z := rng.randf_range(-h, h)
			if WorldGen.open_sea(x, z):
				continue
			land += 1
			var said := WorldGen.wood_or_field(x, z)
			var b := WorldGen.biome_for(x, z, WorldGen.height(x, z))
			if said == "wood":
				woods += 1
				if b in FIELD:
					wrong += 1
			elif said == "field":
				fields += 1
				if b in WOOD:
					wrong += 1
			else:
				wrong += 1 # a v3+ island always answers
		check_eq(wrong, 0, "%s: a wood is never farmland or moor, a field never forest or pine hills" % label)
		check(woods > land / 5 and fields > land / 5, "%s: both answers are common (%d woods, %d fields of %d)" % [label, woods, fields, land])
		# At every height, not only the island's own: only the height rules may change the answer.
		var bad := 0
		for i in 3000:
			var x := rng.randf_range(-h, h)
			var z := rng.randf_range(-h, h)
			var said := WorldGen.wood_or_field(x, z)
			for y in [-1.0, 0.5, 1.5, 3.0, 8.0, 20.0, 30.0, 45.0, 60.0]:
				var b := WorldGen.biome_for(x, z, y)
				if (said == "wood" and b in FIELD) or (said == "field" and b in WOOD):
					bad += 1
		check_eq(bad, 0, "%s: the promise holds at any ground height" % label)
	WorldGen.reset()


func test_wood_or_field_promises_nothing_on_other_worlds() -> void:
	for cfg in [[5, 1500.0, WorldGen.ISLAND], [77, 800.0, WorldGen.KINGDOM], []]:
		if cfg.is_empty():
			WorldGen.reset()
		else:
			WorldGen.configure(cfg[0], cfg[1], cfg[2])
		check_eq(WorldGen.wood_or_field(10.0, 20.0), "", "no promise on %s" % ("Ashgrove" if cfg.is_empty() else "v%d" % cfg[2]))
	WorldGen.reset()


func test_the_open_keep_is_the_most_any_open_biome_keeps() -> void:
	var most := 0.0
	for b in ForestScatter.KINGDOM_KEEP:
		if not b in WOOD:
			most = maxf(most, float(ForestScatter.KINGDOM_KEEP[b]))
	check_eq(ForestScatter.KINGDOM_OPEN_KEEP, most, "KINGDOM_OPEN_KEEP matches KINGDOM_KEEP")
	for b in WOOD:
		check(float(ForestScatter.KINGDOM_KEEP[b]) > ForestScatter.KINGDOM_OPEN_KEEP, "%s keeps more than any open biome" % b)


func test_forest_where_it_was_on_the_live_island() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	_check_forest("v3 seed 1126")
	WorldGen.reset()


func test_forest_where_it_was_on_a_version_four_island() -> void:
	WorldGen.configure(7, 1500.0, WorldGen.ISLAND_FINDS)
	_check_forest("v4 seed 7")
	WorldGen.reset()


func test_flora_where_it_was_on_the_live_island() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	_check_flora("v3 seed 1126")
	WorldGen.reset()


func test_flora_where_it_was_on_a_version_four_island() -> void:
	WorldGen.configure(7, 1500.0, WorldGen.ISLAND_FINDS)
	_check_flora("v4 seed 7")
	WorldGen.reset()


func test_the_skips_are_really_taken() -> void:
	# The forest's tries on the live island: a good share of the land is skipped unread.
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(WorldGen.config().seed) + 7
	var h := WorldGen.half_size() - 4.0
	var land := 0
	var skipped := 0
	for i in 10000:
		var x := rng.randf_range(-h, h)
		var z := rng.randf_range(-h, h)
		var keep := rng.randf()
		if WorldGen.open_sea(x, z):
			continue
		land += 1
		if keep >= ForestScatter.KINGDOM_OPEN_KEEP and WorldGen.wood_or_field(x, z) == "field":
			skipped += 1
	check(skipped * 4 > land, "over a quarter of the forest's land tries skip the ground (%d of %d)" % [skipped, land])
	WorldGen.reset()


func _check_forest(label: String) -> void:
	ForestScatter._cache_key = []
	var now := ForestScatter.scatter()
	var old := _old_scatter_kingdom(1800)
	check(now.size() > 1000, "%s: a real forest (%d)" % [label, now.size()])
	check_eq(now.size(), old.size(), "%s: as many trees and rocks as the old roll" % label)
	var moved := 0
	for i in mini(now.size(), old.size()):
		if var_to_str(now[i]) != var_to_str(old[i]):
			moved += 1
	check_eq(moved, 0, "%s: every tree and rock where the old roll put it" % label)


func _check_flora(label: String) -> void:
	var now := FloraSpots.generate()
	var old := _old_flora()
	var flowers := now.filter(func(s): return s.kind == "flowers").size()
	check(flowers > 200, "%s: real meadows (%d patches)" % [label, flowers])
	check_eq(now.size(), old.size(), "%s: as many flora spots as the old roll" % label)
	var moved := 0
	for i in mini(now.size(), old.size()):
		if var_to_str(now[i]) != var_to_str(old[i]):
			moved += 1
	check_eq(moved, 0, "%s: every flora spot where the old roll put it" % label)


# ---------------------------------------------------------------------------------------
# Frozen copies of the rolls before the wood-or-field skips (2026-12-15).

static func _old_scatter_kingdom(count: int) -> Array:
	var target := ForestScatter.count_for_world(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(WorldGen.config().seed) + 7
	var out: Array = []
	var h := WorldGen.half_size() - 4.0
	var sp := WorldGen.spawn_point()
	var pads := ForestScatter.ruin_pads(WorldGen.clear_sites())
	var tries := 0
	while out.size() < target and tries < target * 10:
		tries += 1
		var x := rng.randf_range(-h, h)
		var z := rng.randf_range(-h, h)
		var keep := rng.randf()
		var r := rng.randf()
		var sc := rng.randf_range(0.7, 1.4)
		var rot := rng.randf() * TAU
		if Vector2(x - sp.x, z - sp.z).length() < ForestScatter.KINGDOM_SPAWN_CLEAR:
			continue
		if WorldGen.open_sea(x, z):
			continue
		var y := Terrain.height(x, z)
		var biome := WorldGen.biome_for(x, z, y)
		if keep >= float(ForestScatter.KINGDOM_KEEP.get(biome, 0.0)):
			continue
		if WorldGen.road_distance(x, z) < WorldGen.ROAD_HALF_WIDTH + ForestScatter.KINGDOM_ROAD_CLEAR:
			continue
		if ForestScatter.on_pad(x, z, pads):
			continue
		var hx := Terrain.height(x + 1.0, z)
		var hz := Terrain.height(x, z + 1.0)
		if WorldGen.near_sand_at(x, z, y, hx, hz):
			continue
		var slope := absf(hx - y) + absf(hz - y)
		var kind := "rock"
		if slope < (1.4 if biome == "pine_hills" else 0.8):
			match biome:
				"forest":
					kind = ("pine" if r < 0.8 else "ash") if y > 16.0 else ("ash" if r < 0.6 else ("pine" if r < 0.9 else "rock"))
				"stone_hills":
					kind = "pine" if r < 0.45 else "rock"
				"moor":
					kind = "rock" if r < 0.55 else "pine"
				"pine_hills":
					kind = "pine" if r < 0.88 else "rock"
				"marsh":
					kind = "snag" if r < 0.55 else "ash"
				_:
					kind = "ash" if r < 0.75 else "rock"
		if not ResourceNodes.near(Vector3(x, 0.0, z), ForestScatter.NODE_CLEARANCE).is_empty():
			continue
		out.append({"pos": Vector3(x, y - 0.1, z), "scale": sc, "kind": kind, "rot": rot})
	return out


## FloraSpots.generate() as it was: the meadow mask asked after the ground was read, and no
## wood-or-field look. Its birch, boulder, palm and marsh passes are today's (unchanged here).
static func _old_flora() -> Array:
	var blockers := FloraSpots._Grid.new(FloraSpots.TREE_CLEARANCE)
	for it in ForestScatter.scatter():
		blockers.add(it.pos)
	var out: Array = []
	var k := WorldGen.is_kingdom()
	var n := FloraSpots.scale_for_world()
	FloraSpots._scatter(out, "birch", int(FloraSpots.BIRCHES * sqrt(n)), FloraSpots.SEED_OFFSET, blockers, FloraSpots._shore_band, FloraSpots._is_shore)
	if k:
		FloraSpots._scatter(out, "boulder", int(FloraSpots.BOULDERS * n), FloraSpots.SEED_OFFSET + 1, blockers, FloraSpots._is_kingdom_forest_ground, FloraSpots._gentle(1.4))
	else:
		FloraSpots._scatter(out, "boulder", int(FloraSpots.BOULDERS * n), FloraSpots.SEED_OFFSET + 1, blockers, FloraSpots._forest_band, FloraSpots._is_forest_floor)
	var mask := FastNoiseLite.new()
	mask.seed = int(WorldGen.config().seed) + FloraSpots.SEED_OFFSET + 3
	mask.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	mask.frequency = 0.018
	var meadow := func(x: float, z: float, y: float) -> bool:
		if mask.get_noise_2d(x, z) <= 0.15:
			return false
		return FloraSpots._is_kingdom_field(x, z, y) if k else FloraSpots._grass_band(x, z, y)
	FloraSpots._scatter(out, "flowers", int(FloraSpots.FLOWER_PATCHES * n), FloraSpots.SEED_OFFSET + 2, blockers, meadow,
		FloraSpots._gentle(0.5) if k else FloraSpots._is_grassland)
	if WorldGen.is_island():
		FloraSpots._place_palms(out, blockers)
	if WorldGen.gen_version() >= WorldGen.ISLAND_HILLS:
		FloraSpots._place_marsh(out, blockers)
	return out
