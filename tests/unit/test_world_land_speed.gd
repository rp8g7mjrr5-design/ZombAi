extends TestCase
## World stream, fast to load: IslandGen._land3 reads the angle from the centre once for the
## coast and the cliffs, and the lakes' wobble only when a lake is in reach. None of that may
## move the ground by one bit on the live island: this holds it to a frozen copy of the old
## _land3 at 40 000 spots on three version 3 islands. Puts the world back to Ashgrove.


func test_same_land_as_before_on_version_three() -> void:
	for s in [1126, 7, 5]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_HILLS)
		Terrain.height(0.0, 0.0)
		var L: Dictionary = WorldGen._L
		var rng := RandomNumberGenerator.new()
		rng.seed = 99 + s
		var differ := 0
		var first := ""
		for i in 40000:
			var x := rng.randf_range(-1500.0, 1500.0)
			var z := rng.randf_range(-1500.0, 1500.0)
			var want := _old_land3(L, x, z)
			var got := IslandGen.land(L, x, z)
			if got != want:
				differ += 1
				if first == "":
					first = "(%.2f, %.2f): %f not %f" % [x, z, got, want]
		check_eq(differ, 0, "seed %d: the land is bit-for-bit the old land %s" % [s, first])
	WorldGen.reset()


func test_lakes_still_reach_their_shores() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	Terrain.height(0.0, 0.0)
	var L: Dictionary = WorldGen._L
	check(L.lakes.size() > 0, "the island has lakes")
	for l in L.lakes:
		var c: Vector2 = l.center
		check(IslandGen.land(L, c.x, c.y) < WorldGen.KINGDOM_WATER, "a lake's middle is under the water")
	WorldGen.reset()


func test_faster_than_before() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	Terrain.height(0.0, 0.0)
	var L: Dictionary = WorldGen._L
	var n := 20000
	var t0 := Time.get_ticks_usec()
	for i in n:
		_old_land3(L, float(i % 200) * 13.0 - 1300.0, float(i / 200) * 17.0 - 850.0)
	var old_us := Time.get_ticks_usec() - t0
	t0 = Time.get_ticks_usec()
	for i in n:
		IslandGen.land(L, float(i % 200) * 13.0 - 1300.0, float(i / 200) * 17.0 - 850.0)
	var new_us := Time.get_ticks_usec() - t0
	check(new_us < old_us * 1.2, "the land reads no slower than before, with room for a busy machine (%.2f us, was %.2f us)" % [float(new_us) / n, float(old_us) / n])
	WorldGen.reset()


## _land3 as it was before the speed-up (frozen copy, do not change).
static func _old_land3(L: Dictionary, x: float, z: float) -> float:
	var s := IslandGen.shape(L, x, z)
	var inl := clampf(1.0 - s, 0.0, 1.0)
	var u := WorldGen._uplift(x, z)
	var road_k := 1.0 - smoothstep(WorldGen.ROAD_HALF_WIDTH, WorldGen.ROAD_SOFT, WorldGen._sample(L.road_d, x, z))
	var soft := 1.0 - 0.85 * road_k # only the small bumps go: the roads climb the hills, never cut trenches
	var detail: float = (L.detail as FastNoiseLite).get_noise_2d(x, z) * (1.0 + 3.0 * u * inl)
	var swell: float = (L.swell as FastNoiseLite).get_noise_2d(x, z) * lerpf(IslandGen.V3_SWELL.x, IslandGen.V3_SWELL.y, smoothstep(0.05, 0.6, inl))
	var mount := IslandGen._mount(L, x, z)
	var rr := 1.0 - absf((L.ridge as FastNoiseLite).get_noise_2d(x, z))
	var crags := mount * (IslandGen.V3_MOUNT.x + IslandGen.V3_MOUNT.y * rr * rr * rr * (0.5 + 0.7 * u))
	var hill := IslandGen.hill_weight(L, x, z, inl, mount)
	var hills := 0.0
	if hill > 0.0:
		var b := 1.0 - absf((L.knolls as FastNoiseLite).get_noise_2d(x, z)) # rounded crests
		hills = hill * (IslandGen.V3_HILL_FLOOR + IslandGen.V3_HILL_PEAK * b * b)
	var h := 2.0 + IslandGen.V3_BASE_RISE * inl + swell + hills + crags + detail * soft
	var wet := IslandGen.marsh_weight(L, x, z, inl, hill, mount)
	if wet > 0.0:
		var pool: float = (L.pool as FastNoiseLite).get_noise_2d(x, z)
		h = lerpf(h, IslandGen.V3_MARSH_H + pool * IslandGen.V3_POOL, smoothstep(0.0, 0.7, wet))
	# The coast, the lakes and the rivers, as version 2.
	var c := IslandGen.cliff(L, x, z)
	var beach := smoothstep(0.93, 0.99, s) * (1.0 - c)
	h = lerpf(h, IslandGen.BEACH_H, beach)
	if L.has("dunes"):
		var ridge := 1.0 - absf(s - IslandGen.V4_DUNE_AT) / IslandGen.V4_DUNE_HALF
		if ridge > 0.0:
			var tall := clampf((L.dunes as FastNoiseLite).get_noise_2d(x, z) * 1.6 + 0.55, 0.0, 1.0)
			h += IslandGen.V4_DUNE_H * smoothstep(0.0, 1.0, ridge) * tall * (1.0 - c) * soft
	var sea := smoothstep(0.995, 1.08 - 0.05 * c, s)
	h = lerpf(h, IslandGen.SEA_DEPTH, sea)
	for l in L.lakes:
		var d: float = Vector2(x, z).distance_to(l.center)
		var lr: float = l.radius * (1.0 + (L.wobble as FastNoiseLite).get_noise_2d(x * 2.0, z * 2.0) * 0.15)
		var k := 1.0 - smoothstep(lr * 0.55, lr * 1.15 + 6.0, d)
		if k > 0.0:
			h = lerpf(h, WorldGen.LAKE_BED, k)
	var rd := WorldGen._sample(L.river_d, x, z)
	if rd < WorldGen.RIVER_CAP:
		var bank := clampf(10.0 + 0.5 * maxf(h - WorldGen.KINGDOM_WATER, 0.0), 10.0, 40.0)
		var k := 1.0 - smoothstep(WorldGen.RIVER_HALF_WIDTH, WorldGen.RIVER_HALF_WIDTH + bank, rd)
		h = lerpf(h, minf(h, WorldGen.RIVER_BED), k)
	return h
