extends TestCase
## World stream, basics 3 (fast to load): on an island the forest's and the flora's tries read
## the layout straight through IslandGen, sample the road raster inline, take the beach ring's
## quick outs inline and ask ResourceNodes.any_near (`ForestScatter._island_try`,
## `FloraSpots._island_try`, the marsh walk), because every GDScript call costs about twice as
## much on the worker threads. None of that may move one tree, boulder, birch, flower patch, reed
## or lily: this test holds each island try to the general one, try for try, on v4, v3 and v2
## islands, `any_near` to `near`, and the marsh walk to a frozen copy of the old one.

const CASES := [[1126, 3000.0, WorldGen.ISLAND_FINDS], [7, 1500.0, WorldGen.ISLAND_FINDS],
	[5, 1500.0, WorldGen.ISLAND_HILLS], [1126, 1500.0, WorldGen.ISLAND]]
const TRIES := 3000


func test_the_forest_tries_answer_as_before() -> void:
	for c in CASES:
		WorldGen.configure(c[0], c[1], c[2])
		TryRuns.warm()
		var rolls := _rolls(c[0], ForestScatter.ROLLS)
		var sp := WorldGen.spawn_point()
		var pads := ForestScatter.ruin_pads(WorldGen.clear_sites())
		var bad := 0
		var kept := 0
		for i in TRIES:
			var old: Variant = ForestScatter._kingdom_try(i, rolls, sp, pads)
			var now: Variant = ForestScatter._island_try(i, rolls, sp, pads)
			if var_to_bytes(old) != var_to_bytes(now):
				bad += 1
			if old != null:
				kept += 1
		check_eq(bad, 0, "%s: every forest try grows the same tree or none" % str(c))
		check(kept > 200, "%s: the tries keep trees to compare (%d)" % [str(c), kept])
	WorldGen.reset()


func test_the_flora_tries_answer_as_before() -> void:
	for c in CASES:
		WorldGen.configure(c[0], c[1], c[2])
		TryRuns.warm()
		var rolls := _rolls(c[0] + 1, FloraSpots.ROLLS)
		var sp := WorldGen.spawn_point()
		var pads := ForestScatter.ruin_pads(WorldGen.clear_sites())
		var mask := FastNoiseLite.new() # as FloraSpots.generate makes it
		mask.seed = int(c[0]) + FloraSpots.SEED_OFFSET + 3
		mask.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		mask.frequency = 0.018
		var meadow_spot := func(x: float, z: float) -> bool:
			return mask.get_noise_2d(x, z) > 0.15 and WorldGen.wood_or_field(x, z) != "wood"
		var looks := [
			[FloraSpots.ISLAND_BIRCH, FloraSpots._shore_band, FloraSpots._is_shore, Callable()],
			[FloraSpots.ISLAND_BOULDER, FloraSpots._is_kingdom_forest_ground, FloraSpots._gentle(1.4), FloraSpots._not_surely_field],
			[FloraSpots.ISLAND_FLOWERS, FloraSpots._is_kingdom_field, FloraSpots._gentle(0.5), meadow_spot],
		]
		for look in looks:
			var bad := 0
			var kept := 0
			# Birches are rare (a shore band with water in reach): try them on more spots.
			var n: int = TRIES * 3 if look[0] == FloraSpots.ISLAND_BIRCH else TRIES
			if look[0] == FloraSpots.ISLAND_BIRCH:
				rolls = _rolls(c[0] + 2, FloraSpots.ROLLS, n)
			for i in n:
				var old: Variant = FloraSpots._try(i, rolls, sp, true, pads, look[1], look[2], look[3])
				var now: Variant = FloraSpots._island_try(i, rolls, sp, pads, look[0], mask)
				if var_to_bytes(old) != var_to_bytes(now):
					bad += 1
				if old != null:
					kept += 1
			check_eq(bad, 0, "%s look %d: every flora try grows in the same spot or not at all" % [str(c), look[0]])
			check(kept > 5, "%s look %d: the tries keep spots to compare (%d)" % [str(c), look[0], kept])
	WorldGen.reset()


func test_any_near_answers_like_near() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var nodes := ResourceNodes.all()
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var h := WorldGen.half_size()
	var bad := 0
	var yes := 0
	for i in 20000:
		var p: Vector3
		if i % 2 == 0:
			p = Vector3(rng.randf_range(-h, h), 0.0, rng.randf_range(-h, h))
		else: # close by a node, where the answer turns
			var n: Dictionary = nodes[rng.randi_range(0, nodes.size() - 1)]
			p = n.pos + Vector3(rng.randf_range(-4.0, 4.0), 0.0, rng.randf_range(-4.0, 4.0))
		var r := rng.randf_range(0.5, 40.0) if i % 5 == 0 else 3.0
		var want := not ResourceNodes.near(p, r).is_empty()
		if want:
			yes += 1
		if ResourceNodes.any_near(p, r) != want:
			bad += 1
	check_eq(bad, 0, "any_near says what near says")
	check(yes > 2000, "both answers get asked (%d near a node)" % yes)
	WorldGen.reset()


func test_the_marsh_grows_as_before() -> void:
	for c in [[1126, 3000.0, WorldGen.ISLAND_FINDS], [5, 1500.0, WorldGen.ISLAND_HILLS]]:
		WorldGen.configure(c[0], c[1], c[2])
		TryRuns.warm()
		var a: Array = []
		var b: Array = []
		var ga := FloraSpots._Grid.new(FloraSpots.TREE_CLEARANCE)
		var gb := FloraSpots._Grid.new(FloraSpots.TREE_CLEARANCE)
		FloraSpots._place_marsh(a, ga)
		_old_place_marsh(b, gb)
		check(b.size() > 50, "%s: the old walk grows a marsh to compare (%d)" % [str(c), b.size()])
		check(var_to_bytes(a) == var_to_bytes(b), "%s: the same reeds and lilies, spot for spot (%d vs %d)" % [str(c), a.size(), b.size()])
	WorldGen.reset()


func _rolls(seed: int, per: int, n: int = TRIES) -> PackedFloat64Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 31 + 7
	var h := WorldGen.half_size() - 4.0
	var out := PackedFloat64Array()
	out.resize(n * per)
	for i in n:
		out[i * per] = rng.randf_range(-h, h)
		out[i * per + 1] = rng.randf_range(-h, h)
		for j in range(2, per):
			out[i * per + j] = rng.randf()
	return out


## FloraSpots._place_marsh before its looks read the layout straight (frozen 2026-12-20).
static func _old_place_marsh(out: Array, blockers: FloraSpots._Grid) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(WorldGen.config().seed) + FloraSpots.SEED_OFFSET + 7
	var wl := Terrain.water_level()
	var h := WorldGen.half_size() - 4.0
	var n := int(2.0 * h / FloraSpots.MARSH_CELL)
	var sp := WorldGen.spawn_point()
	var pads := ForestScatter.ruin_pads(WorldGen.clear_sites())
	for gx in n:
		for gz in n:
			var x0 := -h + gx * FloraSpots.MARSH_CELL
			var z0 := -h + gz * FloraSpots.MARSH_CELL
			if WorldGen.marsh_at(x0 + FloraSpots.MARSH_CELL * 0.5, z0 + FloraSpots.MARSH_CELL * 0.5) < FloraSpots.MARSH_CELL_MIN:
				continue
			for t in FloraSpots.MARSH_TRIES:
				var x := x0 + rng.randf() * FloraSpots.MARSH_CELL
				var z := z0 + rng.randf() * FloraSpots.MARSH_CELL
				var rot := rng.randf() * TAU
				var s := rng.randf_range(0.8, 1.25)
				var tone := rng.randf()
				if WorldGen.marsh_at(x, z) < FloraSpots.MARSH_MIN:
					continue
				var y := Terrain.height(x, z)
				var kind := ""
				if y >= wl + FloraSpots.REED_GROUND.x and y <= wl + FloraSpots.REED_GROUND.y:
					kind = "reeds"
				elif y <= wl - FloraSpots.LILY_DEPTH.x and y >= wl - FloraSpots.LILY_DEPTH.y:
					kind = "lilies"
				else:
					continue
				if Vector2(x - sp.x, z - sp.z).length() < FloraSpots.SPAWN_CLEAR:
					continue
				if WorldGen.road_distance(x, z) < WorldGen.ROAD_HALF_WIDTH + 1.0 or ForestScatter.on_pad(x, z, pads):
					continue
				if kind == "reeds":
					var slope := absf(Terrain.height(x + 1.0, z) - y) + absf(Terrain.height(x, z + 1.0) - y)
					if slope > FloraSpots.REED_SLOPE:
						continue
				var p := Vector3(x, y if kind == "reeds" else wl, z)
				if not ResourceNodes.near(p, FloraSpots.NODE_CLEARANCE).is_empty() or blockers.hit(p):
					continue
				blockers.add(p)
				out.append({"kind": kind, "pos": p, "rot": rot, "scale": s, "tone": tone, "bloom": 0})
