extends TestCase
## World stream, basics 3 (fast to load): every GDScript call costs about twice as much on the
## worker threads as on one (devlog world, 2026-12-18), so an island's height is now one call
## (IslandGen.ground: the land, the coast's and cliffs' noise, the road and river rasters, the
## bridges and the flat pads all inline in `_land3`), WorldGen.coast_at walks the coast without
## a call a step, and CoastDress reads heights and biomes straight from the layout. None of that
## may move the ground by one bit: this holds Terrain.height and coast_at to frozen copies of
## the old chain on a version 2, 3 and 4 island, at random spots and on and round every pad and
## bridge, and asks the height to be quicker (test_world_biome_speed holds the biomes). Puts the
## world back to Ashgrove.


func test_same_ground_on_every_island_version() -> void:
	for cfg in [[1126, 3000.0, WorldGen.ISLAND_FINDS], [7, 1500.0, WorldGen.ISLAND_FINDS],
			[1126, 3000.0, WorldGen.ISLAND_HILLS], [5, 2000.0, WorldGen.ISLAND]]:
		WorldGen.configure(cfg[0], cfg[1], cfg[2])
		WorldGen._ensure()
		var L: Dictionary = WorldGen._L
		var label := "seed %d v%d" % [cfg[0], cfg[2]]
		var spots: Array = []
		var rng := RandomNumberGenerator.new()
		rng.seed = 41 + int(cfg[0])
		var half: float = float(cfg[1]) * 0.5
		for i in 20000:
			spots.append(Vector2(rng.randf_range(-half, half), rng.randf_range(-half, half)))
		# Where the inlined pads and bridges really bite: on and round each one.
		for pad in L.pads:
			for k in 12:
				spots.append((pad.c as Vector2) + Vector2.from_angle(k * 0.52) * float(pad.r + pad.blend) * float(k % 4) / 3.0)
		var bridges: Array = L.get("bridges", [])
		for br in bridges:
			for k in 21:
				var t := float(k) / 20.0
				var on: Vector2 = (br.a as Vector2).lerp(br.b, t)
				var across := ((br.b as Vector2) - (br.a as Vector2)).orthogonal().normalized()
				spots.append(on)
				spots.append(on + across * (IslandGen.BRIDGE_HALF - 0.1))
				spots.append(on - across * (IslandGen.BRIDGE_HALF + 0.2))
		if cfg[2] == WorldGen.ISLAND_FINDS and cfg[0] == 1126:
			check(bridges.size() > 0, "%s: the island has bridges to check" % label)
		var differ := 0
		var first := ""
		for q in spots:
			var want := _old_height(L, q.x, q.y)
			var got := Terrain.height(q.x, q.y)
			if got != want or IslandGen.ground(L, q.x, q.y) != want:
				differ += 1
				if first == "":
					first = "(%.2f, %.2f): %f not %f" % [q.x, q.y, got, want]
		check_eq(differ, 0, "%s: the ground is bit-for-bit the old ground at %d spots %s" % [label, spots.size(), first])
		var coasts := 0
		for i in 720:
			var a := TAU * float(i) / 720.0
			if WorldGen.coast_at(a) != _old_coast_at(L, a):
				coasts += 1
		check_eq(coasts, 0, "%s: the coast walk finds the same coast points" % label)
	WorldGen.reset()


func test_ground_is_quicker() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	WorldGen._ensure()
	var L: Dictionary = WorldGen._L
	var run_old := func() -> void:
		for i in 20000:
			_old_height(L, float(i % 200) * 13.0 - 1300.0, float(i / 200) * 17.0 - 850.0)
	var run_new := func() -> void:
		for i in 20000:
			Terrain.height(float(i % 200) * 13.0 - 1300.0, float(i / 200) * 17.0 - 850.0)
	var old_us := time_us(run_old)
	var new_us := time_us(run_new)
	check_quicker(new_us, old_us, run_new, run_old, "20 000 island heights read quicker")
	WorldGen.reset()


## Terrain.height on an island before the chain was inlined (frozen, do not change):
## Terrain.height -> WorldGen.height -> IslandGen.land -> _land3, then WorldGen._pads.
static func _old_height(L: Dictionary, x: float, z: float) -> float:
	var h := _old_land3(L, x, z) if int(L.get("v", 2)) >= 3 else IslandGen.land(L, x, z)
	return WorldGen._pads(x, z, h)


## WorldGen.coast_at before its walk was inlined (frozen, do not change).
static func _old_coast_at(L: Dictionary, a: float) -> Dictionary:
	var c: Vector2 = L.center
	var dir := Vector2.from_angle(a)
	var r: float = L.radius * 0.6
	while r < float(L.half) * 1.4:
		var p := c + dir * r
		if IslandGen.shape(L, p.x, p.y) >= 0.96:
			return {"pos": p, "sea": dir}
		r += 4.0
	return {}


## IslandGen._land3 before _ang, _sample and bridge_at were inlined (2026-12-19; frozen, do not
## change).
static func _old_land3(L: Dictionary, x: float, z: float) -> float:
	# surely_dry() works from a floor under this sum: keep it true when this changes.
	# shape(), cliff(), _mount(), hill_weight() and WorldGen._uplift() inline, shape and cliff
	# sharing the one angle from the centre: the same sums in the same order, so the same land
	# to the last bit (test_world_land_speed holds it), only fewer calls.
	var p := Vector2(x, z) - (L.center as Vector2)
	var a := p.angle()
	var half: float = L.half
	var radius: float = L.radius
	var r: float = radius * (1.0 + 0.26 * IslandGen._ang(L.coast_n, a)) + half * 0.08 * (L.bays as FastNoiseLite).get_noise_2d(x, z)
	var s := maxf(p.length() / maxf(r, 1.0), maxf(absf(x), absf(z)) / half / 0.95)
	var inl := clampf(1.0 - s, 0.0, 1.0)
	var u := clampf((L.uplift as FastNoiseLite).get_noise_2d(x, z) * 0.85 + 0.5, 0.0, 1.0) # WorldGen._uplift
	var road_k := 1.0 - smoothstep(WorldGen.ROAD_HALF_WIDTH, WorldGen.ROAD_SOFT, WorldGen._sample(L.road_d, x, z))
	var soft := 1.0 - 0.85 * road_k # only the small bumps go: the roads climb the hills, never cut trenches
	var detail: float = (L.detail as FastNoiseLite).get_noise_2d(x, z) * (1.0 + 3.0 * u * inl)
	var swell: float = (L.swell as FastNoiseLite).get_noise_2d(x, z) * lerpf(IslandGen.V3_SWELL.x, IslandGen.V3_SWELL.y, smoothstep(0.05, 0.6, inl))
	var dh: float = Vector2(x, z).distance_to(L.heart) / (radius * IslandGen.HEART_REACH) # _mount
	var mount := smoothstep(0.0, 1.0, 1.0 - dh)
	var rr := 1.0 - absf((L.ridge as FastNoiseLite).get_noise_2d(x, z))
	var crags := mount * (IslandGen.V3_MOUNT.x + IslandGen.V3_MOUNT.y * rr * rr * rr * (0.5 + 0.7 * u))
	var hill: float = smoothstep(0.02, 0.24, (L.hills as FastNoiseLite).get_noise_2d(x, z)) * smoothstep(0.10, 0.30, inl) * (1.0 - mount) # hill_weight
	var hills := 0.0
	if hill > 0.0:
		var b := 1.0 - absf((L.knolls as FastNoiseLite).get_noise_2d(x, z)) # rounded crests
		hills = hill * (IslandGen.V3_HILL_FLOOR + IslandGen.V3_HILL_PEAK * b * b)
	var h := 2.0 + IslandGen.V3_BASE_RISE * inl + swell + hills + crags + detail * soft
	# marsh_weight, asked only where the fen noise could make one (most of an island is no fen).
	var wet := 0.0 if (L.fen as FastNoiseLite).get_noise_2d(x, z) <= 0.08 else IslandGen.marsh_weight(L, x, z, inl, hill, mount)
	if wet > 0.0:
		var pool: float = (L.pool as FastNoiseLite).get_noise_2d(x, z)
		h = lerpf(h, IslandGen.V3_MARSH_H + pool * IslandGen.V3_POOL, smoothstep(0.0, 0.7, wet))
	# The coast, the lakes and the rivers, as version 2.
	var c := smoothstep(0.18, 0.45, IslandGen._ang(L.cliff_n, a))
	var beach := smoothstep(0.93, 0.99, s) * (1.0 - c)
	h = lerpf(h, IslandGen.BEACH_H, beach)
	if L.has("dunes"):
		var ridge := 1.0 - absf(s - IslandGen.V4_DUNE_AT) / IslandGen.V4_DUNE_HALF
		if ridge > 0.0:
			var tall := clampf((L.dunes as FastNoiseLite).get_noise_2d(x, z) * 1.6 + 0.55, 0.0, 1.0)
			h += IslandGen.V4_DUNE_H * smoothstep(0.0, 1.0, ridge) * tall * (1.0 - c) * soft
	var sea := smoothstep(0.995, 1.08 - 0.05 * c, s)
	h = lerpf(h, IslandGen.SEA_DEPTH, sea)
	var wobble := INF # read once, and only when a lake is in reach
	for l in L.lakes:
		var d: float = Vector2(x, z).distance_to(l.center)
		if d >= float(l.radius) * IslandGen.LAKE_REACH + 6.0:
			continue # past the widest a lake's wobble can take its shore: no change here
		if wobble == INF:
			wobble = (L.wobble as FastNoiseLite).get_noise_2d(x * 2.0, z * 2.0)
		var lr: float = l.radius * (1.0 + wobble * 0.15)
		var k := 1.0 - smoothstep(lr * 0.55, lr * 1.15 + 6.0, d)
		if k > 0.0:
			h = lerpf(h, WorldGen.LAKE_BED, k)
	var rd := WorldGen._sample(L.river_d, x, z)
	if rd < WorldGen.RIVER_CAP:
		var bank := clampf(10.0 + 0.5 * maxf(h - WorldGen.KINGDOM_WATER, 0.0), 10.0, 40.0)
		var k := 1.0 - smoothstep(WorldGen.RIVER_HALF_WIDTH, WorldGen.RIVER_HALF_WIDTH + bank, rd)
		h = lerpf(h, minf(h, WorldGen.RIVER_BED), k)
	if L.has("bridges") and not (L.bridges as Array).is_empty():
		var br := IslandGen.bridge_at(L, x, z)
		if br.y > 0.0:
			h = lerpf(h, maxf(h, br.x), br.y)
	return h
