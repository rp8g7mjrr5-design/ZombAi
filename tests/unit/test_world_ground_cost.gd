extends TestCase
## World stream, basics 3 (fast to load): the ground's own cost. With the calls round it gone,
## IslandGen.ground (`_land3`) was most of what the forest and flora pay a try. Most of its time
## is GDScript, not noise, so it now skips the terms whose weight is surely 0 where it stands:
## the crags' ridge noise past the heart's reach, the hills' noise on the coast's first band, the
## whole marsh (fen noise, lakes and all) outside its inland band, the cliff noise and coast
## sums inland of COAST_FROM, and the bridges loop past BRIDGE_RIVER from a river. None of that
## may move the ground by one bit: this holds IslandGen.ground to a frozen copy of the old one on
## version 4, 3 islands at random spots and right on every skip's edge, checks the bridges' bound
## with room to spare, and asks the ground to be quicker. Puts the world back to Ashgrove.

const CONFIGS := [[1126, 3000.0, WorldGen.ISLAND_FINDS], [7, 1500.0, WorldGen.ISLAND_FINDS],
		[42, 2000.0, WorldGen.ISLAND_FINDS], [1126, 3000.0, WorldGen.ISLAND_HILLS], [5, 2000.0, WorldGen.ISLAND_HILLS]]


func test_same_ground_at_random_spots_and_on_every_edge() -> void:
	for cfg in CONFIGS:
		WorldGen.configure(cfg[0], cfg[1], cfg[2])
		WorldGen._ensure()
		var L: Dictionary = WorldGen._L
		var label := "seed %d v%d" % [cfg[0], cfg[2]]
		var spots := _spots(L, float(cfg[1]) * 0.5, 41 + int(cfg[0]))
		var edges := _edge_spots(L, float(cfg[1]) * 0.5, 7 + int(cfg[0]))
		check(edges.size() > 3000, "%s: found spots on the skips' edges (%d)" % [label, edges.size()])
		spots.append_array(edges)
		var differ := 0
		var first := ""
		for q in spots:
			var want := _frozen_ground(L, q.x, q.y)
			var got := IslandGen.ground(L, q.x, q.y)
			if var_to_bytes(got) != var_to_bytes(want):
				differ += 1
				if first == "":
					first = "(%.3f, %.3f): %.9f not %.9f" % [q.x, q.y, got, want]
		check_eq(differ, 0, "%s: the ground is bit-for-bit the old ground at %d spots %s" % [label, spots.size(), first])
	WorldGen.reset()


## BRIDGE_RIVER's proof, checked: every spot a bridge reaches is well inside it by the raster.
func test_no_bridge_reaches_past_bridge_river() -> void:
	var seen := 0
	var most := 0.0
	for cfg in CONFIGS:
		WorldGen.configure(cfg[0], cfg[1], cfg[2])
		WorldGen._ensure()
		var L: Dictionary = WorldGen._L
		for br in L.get("bridges", []):
			var a: Vector2 = br.a
			var ab: Vector2 = (br.b as Vector2) - a
			var across := ab.orthogonal().normalized()
			for k in 41:
				for j in 9:
					var q := a + ab * (float(k) / 40.0) + across * (float(j) - 4.0) / 4.0 * (IslandGen.BRIDGE_HALF + 0.4)
					most = maxf(most, WorldGen._sample(L.river_d, q.x, q.y))
					seen += 1
	check(seen > 0, "some island has bridges to check")
	check(most < IslandGen.BRIDGE_RIVER * 0.5, "a bridge's spots stay far inside BRIDGE_RIVER (at most %.1f m of %.0f)" % [most, IslandGen.BRIDGE_RIVER])
	WorldGen.reset()


func test_ground_is_quicker() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	WorldGen._ensure()
	var L: Dictionary = WorldGen._L
	var spots := _spots(L, 1500.0, 3)
	var run_old := func() -> void:
		for q in spots:
			_frozen_ground(L, q.x, q.y)
	var run_new := func() -> void:
		for q in spots:
			IslandGen.ground(L, q.x, q.y)
	var old_us := time_us(run_old)
	var new_us := time_us(run_new)
	check_quicker(new_us, old_us, run_new, run_old, "%d island heights read quicker" % spots.size())
	WorldGen.reset()


func _spots(L: Dictionary, half: float, seed: int) -> PackedVector2Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var out := PackedVector2Array()
	for i in 20000:
		out.append(Vector2(rng.randf_range(-half, half), rng.randf_range(-half, half)))
	for pad in L.pads:
		for k in 8:
			out.append((pad.c as Vector2) + Vector2.from_angle(k * 0.79) * float(pad.r + pad.blend) * float(k % 4) / 3.0)
	return out


## Spots right on each skip's edge, found by walking rays out from the centre and the heart in
## small steps and keeping those next to where a bound flips.
func _edge_spots(L: Dictionary, half: float, seed: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var reach: float = float(L.radius) * IslandGen.HEART_REACH
	for i in 120:
		var a := rng.randf() * TAU
		var from: Vector2 = L.center if i % 2 == 0 else L.heart
		var last := {}
		var step := 1.0
		var r := 0.0
		while r < half * 1.4:
			var q := from + Vector2.from_angle(a) * r
			var now := _bounds(L, q, reach)
			if not last.is_empty() and now != last:
				for k in 5:
					out.append(q - Vector2.from_angle(a) * step * float(k) * 0.25)
			last = now
			r += step
	return out


func _bounds(L: Dictionary, q: Vector2, reach: float) -> Dictionary:
	var s := IslandGen.shape(L, q.x, q.y)
	var inl := clampf(1.0 - s, 0.0, 1.0)
	var mount := smoothstep(0.0, 1.0, 1.0 - q.distance_to(L.heart) / reach)
	return {"coast": s >= IslandGen.COAST_FROM, "beach": s > 0.93, "mount": mount > 0.0, "crag": mount < 1.0,
		"hill": inl > 0.10, "marsh_lo": inl > 0.07, "marsh_hi": inl < 0.62,
		"bridge": WorldGen._sample(L.river_d, q.x, q.y) < IslandGen.BRIDGE_RIVER}


## IslandGen.ground on version 3 and up before the ground's own cost (2026-12-20; frozen, do not
## change): `_land3` with the pads, reading every term everywhere.
static func _frozen_ground(L: Dictionary, x: float, z: float) -> float:
	var pads := true
	var p := Vector2(x, z) - (L.center as Vector2)
	var a := p.angle()
	var ca := cos(a) * 1.4 # _ang's spot on the coast's noises, shared by the coast and the cliffs
	var sa := sin(a) * 1.4
	var half: float = L.half
	var radius: float = L.radius
	var r: float = radius * (1.0 + 0.26 * (L.coast_n as FastNoiseLite).get_noise_2d(ca, sa)) + half * 0.08 * (L.bays as FastNoiseLite).get_noise_2d(x, z)
	var s := maxf(p.length() / maxf(r, 1.0), maxf(absf(x), absf(z)) / half / 0.95)
	var inl := clampf(1.0 - s, 0.0, 1.0)
	var u := clampf((L.uplift as FastNoiseLite).get_noise_2d(x, z) * 0.85 + 0.5, 0.0, 1.0) # WorldGen._uplift
	# WorldGen._sample's cell and weights, the same for the roads' and the river's rasters.
	var dim: int = L.dim
	var fx := clampf((x + half) / WorldGen.RASTER_CELL, 0.0, dim - 1.001)
	var fz := clampf((z + half) / WorldGen.RASTER_CELL, 0.0, dim - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var ri := iz * dim + ix
	var road_d: PackedFloat32Array = L.road_d
	var road := lerpf(lerpf(road_d[ri], road_d[ri + 1], tx), lerpf(road_d[ri + dim], road_d[ri + dim + 1], tx), tz)
	var road_k := 1.0 - smoothstep(WorldGen.ROAD_HALF_WIDTH, WorldGen.ROAD_SOFT, road)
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
	var c := smoothstep(0.18, 0.45, (L.cliff_n as FastNoiseLite).get_noise_2d(ca, sa))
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
	var river_d: PackedFloat32Array = L.river_d
	var rd := lerpf(lerpf(river_d[ri], river_d[ri + 1], tx), lerpf(river_d[ri + dim], river_d[ri + dim + 1], tx), tz)
	if rd < WorldGen.RIVER_CAP:
		var bank := clampf(10.0 + 0.5 * maxf(h - WorldGen.KINGDOM_WATER, 0.0), 10.0, 40.0)
		var k := 1.0 - smoothstep(WorldGen.RIVER_HALF_WIDTH, WorldGen.RIVER_HALF_WIDTH + bank, rd)
		h = lerpf(h, minf(h, WorldGen.RIVER_BED), k)
	if L.has("bridges"):
		for br in L.bridges: # bridge_at: the first bridge that reaches (x, z)
			var ba: Vector2 = br.a
			var ab: Vector2 = (br.b as Vector2) - ba
			var len2 := ab.length_squared()
			var t := (Vector2(x, z) - ba).dot(ab) / len2
			if t < 0.0 or t > 1.0:
				continue
			var side := absf((Vector2(x, z) - ba).cross(ab)) / sqrt(len2)
			if side > IslandGen.BRIDGE_HALF + 0.4:
				continue
			var low := minf(float(br.ha), float(br.hb))
			var top := maxf(WorldGen.KINGDOM_WATER + IslandGen.BRIDGE_CLEAR, low)
			var deck := maxf(lerpf(float(br.ha), float(br.hb), t), lerpf(low, top, smoothstep(0.0, 0.3, minf(t, 1.0 - t))))
			# Through a Vector2 as bridge_at returns it, so the deck and its weight round the same.
			var bv := Vector2(deck, 1.0 - smoothstep(IslandGen.BRIDGE_HALF - 0.3, IslandGen.BRIDGE_HALF + 0.4, side))
			if bv.y > 0.0:
				h = lerpf(h, maxf(h, bv.x), bv.y)
			break
	if not pads:
		return h
	# WorldGen._pads: only the pads that reach this cell, in the same order.
	var pad_list: Array = L.pads
	if L.has("pad_grid"):
		for pi in L.pad_grid.get(Vector2i(int(floor(x / WorldGen.PAD_CELL)), int(floor(z / WorldGen.PAD_CELL))), []):
			var pad: Dictionary = pad_list[pi]
			var k := 1.0 - smoothstep(pad.r, pad.r + pad.blend, Vector2(x, z).distance_to(pad.c))
			if k > 0.0:
				h = lerpf(h, pad.h, k)
		return h
	for pad in pad_list:
		var k := 1.0 - smoothstep(pad.r, pad.r + pad.blend, Vector2(x, z).distance_to(pad.c))
		if k > 0.0:
			h = lerpf(h, pad.h, k)
	return h
