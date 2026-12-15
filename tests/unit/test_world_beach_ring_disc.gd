extends TestCase
## World stream, basics 3 (fast to load): the forest's beach ring (WorldGen._sand_within) bounds
## the coast, bays, rivers, lakes and pads once for its whole disc (IslandGen.ring_bounds), then
## proves the whole disc dry from its centre's noises (surely_dry_disc) or each point from its
## own swell, detail and fen (surely_dry_in), and reads its 16 points seaward first. None of that
## may change an answer: every tree, rock, flower and node spot by the beach hangs on it. This
## holds the ring to the point-by-point ring (IslandGen.DISC_SKIP off; that one is held to the
## frozen ring of 2026-12-14 by test_world_sand_ring_speed) on v3 and v4 islands, checks every
## disc and point it calls dry really is above the sand by reading the ground, and that it takes
## real work off the ring. Puts the world back to Ashgrove.

const SPOTS := 5000


func test_same_answers_on_the_live_island() -> void:
	_check_same(1126, 3000.0, WorldGen.ISLAND_HILLS)


func test_same_answers_on_a_version_four_island() -> void:
	_check_same(7, 1500.0, WorldGen.ISLAND_FINDS)


func test_same_answers_on_the_next_wipes_island() -> void:
	_check_same(1126, 3000.0, WorldGen.ISLAND_FINDS)


func test_a_dry_disc_has_no_sand_in_it() -> void:
	for gv in [WorldGen.ISLAND_HILLS, WorldGen.ISLAND_FINDS]:
		WorldGen.configure(1126, 3000.0, gv)
		WorldGen._ensure()
		var L: Dictionary = WorldGen._L
		var proved := 0
		var wrong := 0
		var first := ""
		for s: Array in _low_spots(1500, 5):
			var b := IslandGen.ring_bounds(L, s[0], s[1], WorldGen.SAND_CLEAR)
			if not IslandGen.surely_dry_disc(L, s[0], s[1], WorldGen.SAND_CLEAR, b):
				continue
			proved += 1
			# The ground on a 1 m grid over the disc, and its edge every 10 degrees.
			var pts: Array = []
			for gx in range(-5, 6):
				for gz in range(-5, 6):
					if gx * gx + gz * gz <= 25:
						pts.append(Vector2(s[0] + gx, s[1] + gz))
			for i in 36:
				pts.append(Vector2(s[0], s[1]) + Vector2.from_angle(TAU * i / 36.0) * WorldGen.SAND_CLEAR)
			for q: Vector2 in pts:
				var why := _wet(q)
				if why != "":
					wrong += 1
					if first == "":
						first = "disc at (%.1f, %.1f): %s" % [s[0], s[1], why]
		check(proved > 150, "v%d: many low discs are proved dry at once (%d)" % [gv, proved])
		check_eq(wrong, 0, "v%d: no sand or water in a disc proved dry %s" % [gv, first])
		WorldGen.reset()


func test_a_dry_point_is_not_sand() -> void:
	for gv in [WorldGen.ISLAND_HILLS, WorldGen.ISLAND_FINDS]:
		WorldGen.configure(1126, 3000.0, gv)
		WorldGen._ensure()
		var L: Dictionary = WorldGen._L
		var asked := 0
		var proved := 0
		var wrong := 0
		var first := ""
		for s: Array in _low_spots(2500, 9):
			for r: float in [WorldGen.SAND_CLEAR, 2.0]:
				var b := IslandGen.ring_bounds(L, s[0], s[1], r)
				if b.is_empty():
					continue
				for i in 16:
					var q := Vector2(s[0], s[1]) + Vector2.from_angle(TAU * i / 16.0 + 0.1) * r * (0.5 if i % 2 == 0 else 1.0)
					asked += 1
					if not IslandGen.surely_dry_in(L, b, q.x, q.y):
						continue
					proved += 1
					var why := _wet(q)
					if why != "":
						wrong += 1
						if first == "":
							first = why
		check(proved > asked / 3, "v%d: most points of a bounded disc are proved dry alone (%d of %d)" % [gv, proved, asked])
		check_eq(wrong, 0, "v%d: no point proved dry is sand or water %s" % [gv, first])
		WorldGen.reset()


func test_takes_work_off_the_ring() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	WorldGen._ensure()
	var L: Dictionary = WorldGen._L
	var discs := 0
	var spots := _low_spots(2000, 13)
	for s: Array in spots:
		if IslandGen.surely_dry_disc(L, s[0], s[1], WorldGen.SAND_CLEAR, IslandGen.ring_bounds(L, s[0], s[1], WorldGen.SAND_CLEAR)):
			discs += 1
	check(discs > spots.size() / 5, "a fifth or more of the low rings are proved dry whole (%d of %d)" % [discs, spots.size()])
	WorldGen.reset()


func test_no_bounds_off_the_hills_islands() -> void:
	WorldGen.configure(5, 1500.0, WorldGen.ISLAND)
	WorldGen._ensure()
	check(IslandGen.ring_bounds(WorldGen._L, 300.0, 0.0, 5.0).is_empty(), "v2 has no floor to bound a disc by")
	WorldGen.reset()
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	WorldGen._ensure()
	var c: Vector2 = WorldGen._L.center
	check(IslandGen.ring_bounds(WorldGen._L, c.x + 3.0, c.y, 5.0).is_empty(), "no bounds at the island's very heart")
	check(not IslandGen.surely_dry_in(WorldGen._L, PackedFloat64Array(), c.x, c.y), "no bounds, no proof")
	WorldGen.reset()


func test_the_coast_table_follows_the_island() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	WorldGen._ensure()
	var a := IslandGen._coast_floor_of(WorldGen._L)
	check_eq(a, IslandGen._coast_floor(WorldGen._L), "the kept table is this island's")
	WorldGen.reset()
	WorldGen.configure(7, 1500.0, WorldGen.ISLAND_FINDS)
	WorldGen._ensure()
	var b := IslandGen._coast_floor_of(WorldGen._L)
	check_eq(b, IslandGen._coast_floor(WorldGen._L), "a new island makes its own table")
	check(a != b, "two islands, two coasts")
	WorldGen.reset()


func _check_same(seed: int, size: float, gv: int) -> void:
	WorldGen.configure(seed, size, gv)
	WorldGen._ensure()
	var label := "v%d seed %d" % [gv, seed]
	var spots := _low_spots(SPOTS, 2026)
	var yes := 0
	var differ := 0
	var first := ""
	for r: float in [WorldGen.SAND_CLEAR, 2.0]:
		for s: Array in spots:
			IslandGen.DISC_SKIP = false
			var want := WorldGen.near_sand_at(s[0], s[1], s[2], s[3], s[4], r)
			IslandGen.DISC_SKIP = true
			var got := WorldGen.near_sand_at(s[0], s[1], s[2], s[3], s[4], r)
			if want:
				yes += 1
			if got != want:
				differ += 1
				if first == "":
					first = "at (%.1f, %.1f) r %.0f: %s, was %s" % [s[0], s[1], r, got, want]
	IslandGen.DISC_SKIP = true
	check(yes > 100, "%s: some spots are by the sand (%d)" % [label, yes])
	check(spots.size() * 2 - yes > 100, "%s: some spots are not (%d)" % [label, spots.size() * 2 - yes])
	check_eq(differ, 0, "%s: every answer as the ring point by point %s" % [label, first])
	WorldGen.reset()


## Sand, water or open sea at q, read from the ground itself; "" where it is dry.
func _wet(q: Vector2) -> String:
	if WorldGen.open_sea(q.x, q.y):
		return "(%.1f, %.1f) is open sea" % [q.x, q.y]
	var h := WorldGen.height(q.x, q.y)
	if WorldGen._sandy(q.x, q.y, h):
		return "(%.1f, %.1f) h %.3f is %s" % [q.x, q.y, h, WorldGen.biome_for(q.x, q.y, h)]
	return ""


## Low land spots, as the scatters ask the ring (the height and the two slope reads).
func _low_spots(want: int, seed: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var half: float = WorldGen._L.half
	var out: Array = []
	var tries := 0
	while out.size() < want and tries < want * 80:
		tries += 1
		var x := rng.randf_range(-half, half)
		var z := rng.randf_range(-half, half)
		var h := WorldGen.height(x, z)
		if h > WorldGen.SAND_HIGH or h < 0.0:
			continue
		out.append([x, z, h, WorldGen.height(x + 1.0, z), WorldGen.height(x, z + 1.0)])
	return out
