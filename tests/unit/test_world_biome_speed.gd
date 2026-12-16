extends TestCase
## World stream, fast to load: the terrain colours every triangle by its biome
## (Palette.ground_at -> IslandGen._biome3) and by how far past the sand it is
## (IslandGen.sand_margin), which was most of what building the ground near you cost. _biome3
## now works shape() and _mount() out once (they were asked for twice), reads the uplift and
## the hills inline, and asks marsh_weight only where the fen noise could make a marsh;
## sand_margin skips shape() where the ground is high enough that how far inland can't
## matter. None of that may change one spot's biome or margin on the live island (v3) or the
## next (v4): this holds both to frozen copies of the old code. Puts the world back to Ashgrove.

const SPOTS := 20000


func test_same_biomes_as_before() -> void:
	for w in [[1126, WorldGen.ISLAND_HILLS], [7, WorldGen.ISLAND_HILLS], [5, WorldGen.ISLAND_HILLS], [1126, WorldGen.ISLAND_FINDS], [42, WorldGen.ISLAND_FINDS]]:
		WorldGen.configure(w[0], 3000.0, w[1])
		Terrain.height(0.0, 0.0)
		var L: Dictionary = WorldGen._L
		var differ := 0
		var first := ""
		var seen := {}
		for q in _spots(int(w[0]) + int(w[1])):
			var want := _old_biome3(L, q.x, q.z, q.y)
			var got := IslandGen.biome_for(L, q.x, q.z, q.y)
			if q.y < WorldGen.KINGDOM_WATER - 0.2:
				continue # biome_for says "water" before _biome3 is asked
			seen[got] = true
			if got != want:
				differ += 1
				if first == "":
					first = "(%.2f, %.2f, h %.2f): %s not %s" % [q.x, q.z, q.y, got, want]
		check_eq(differ, 0, "seed %d v%d: every biome is the old one %s" % [w[0], w[1], first])
		for b in ["shore", "farmland", "forest", "moor", "pine_hills", "stone_hills", "marsh"]:
			check(seen.has(b), "seed %d v%d: the spots reach %s, so the check covers it" % [w[0], w[1], b])
	WorldGen.reset()


func test_same_sand_margin_as_before() -> void:
	for w in [[1126, WorldGen.ISLAND_HILLS], [1126, WorldGen.ISLAND_FINDS]]:
		WorldGen.configure(w[0], 3000.0, w[1])
		Terrain.height(0.0, 0.0)
		var L: Dictionary = WorldGen._L
		var differ := 0
		var fringe := 0
		for q in _spots(int(w[1]) * 31):
			var want := _old_sand_margin(L, q.x, q.z, q.y)
			if IslandGen.sand_margin(L, q.x, q.z, q.y) != want:
				differ += 1
			if want > 0.0 and want < 1.0:
				fringe += 1
		check_eq(differ, 0, "seed %d v%d: the sand's fringe is bit for bit the old one" % [w[0], w[1]])
		check(fringe > 20, "seed %d v%d: the spots cross the fringe (%d did)" % [w[0], w[1], fringe])
	WorldGen.reset()


func test_faster_than_before() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	Terrain.height(0.0, 0.0)
	var L: Dictionary = WorldGen._L
	var spots := _spots(17)
	var run_old := func() -> void:
		for q in spots:
			_old_biome3(L, q.x, q.z, q.y)
			_old_sand_margin(L, q.x, q.z, q.y)
	var run_new := func() -> void:
		for q in spots:
			IslandGen._biome3(L, q.x, q.z, q.y)
			IslandGen.sand_margin(L, q.x, q.z, q.y)
	# Best of up to three each (TestCase.check_quicker): one timing a side flaked on a busy CI box.
	check_quicker(time_us(run_new), time_us(run_old), run_new, run_old,
		"the biome and the fringe read quicker than before (%d spots)" % spots.size())
	WorldGen.reset()


## Spots on the real ground (most of them inside the island, where the terrain is built) and
## some at heights around the shore, snow and marsh thresholds, so every branch is crossed.
func _spots(seed_: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99 + seed_
	var out := []
	for k in SPOTS:
		var x := rng.randf_range(-1300.0, 1300.0)
		var z := rng.randf_range(-1300.0, 1300.0)
		var h: float
		if k % 4 == 3:
			h = rng.randf_range(-1.0, 4.0) if k % 8 == 3 else rng.randf_range(4.0, WorldGen.SNOW_LINE + 6.0)
		else:
			h = Terrain.height(x, z)
		out.append(Vector3(x, h, z))
	return out


## _biome3 as it was before the speed-up (frozen copy, do not change).
static func _old_biome3(L: Dictionary, x: float, z: float, h: float) -> String:
	var inl := IslandGen.inland(L, x, z) + (L.wobble as FastNoiseLite).get_noise_2d(x * 1.3, z * 1.3) * 0.06
	if h < WorldGen.KINGDOM_WATER + 1.0 or (h < 2.2 and inl < 0.06):
		if inl > 0.08 and h > WorldGen.KINGDOM_WATER - 0.2:
			var i0 := IslandGen.inland(L, x, z)
			var m0 := IslandGen._mount(L, x, z)
			if IslandGen.marsh_weight(L, x, z, i0, IslandGen.hill_weight(L, x, z, i0, m0), m0) > 0.35:
				return "marsh"
		return "shore"
	var i := IslandGen.inland(L, x, z)
	var mount := IslandGen._mount(L, x, z)
	if h > WorldGen.SNOW_LINE:
		return "snow" if mount > 0.25 else "stone_hills"
	var u := WorldGen._uplift(x, z)
	if (mount > 0.25 and h > WorldGen.SNOW_LINE - 11.0) or (mount > 0.35 and h > 22.0 + 6.0 * u):
		return "stone_hills"
	var hill := IslandGen.hill_weight(L, x, z, i, mount)
	if IslandGen.marsh_weight(L, x, z, i, hill, mount) > 0.35:
		return "marsh"
	if hill > 0.4:
		return "pine_hills"
	var m: float = (L.moist as FastNoiseLite).get_noise_2d(x, z)
	if inl < 0.32:
		return "forest" if m > 0.22 else "farmland"
	if inl < 0.6:
		return "forest" if m > -0.05 else "moor"
	return "moor" if m < 0.05 else "forest"


## sand_margin as it was before the speed-up (frozen copy, do not change).
static func _old_sand_margin(L: Dictionary, x: float, z: float, h: float) -> float:
	var inl := IslandGen.inland(L, x, z) + (L.wobble as FastNoiseLite).get_noise_2d(x * 1.3, z * 1.3) * 0.06
	var low := (h - (WorldGen.KINGDOM_WATER + 1.0)) / 0.8
	var coast := maxf((h - 2.2) / 0.8, (inl - 0.06) / 0.014)
	return clampf(minf(low, coast), 0.0, 1.0)
