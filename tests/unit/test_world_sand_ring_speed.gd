extends TestCase
## World stream, basics 3 (fast to load): the beach ring that keeps trees off the sand
## (WorldGen.near_sand_at) proves most of its 16 points dry on version 3+ islands from a floor
## under the land (IslandGen.surely_dry), without reading their height. That may never change an
## answer (every tree, flower and reed spot hangs on it): this holds near_sand_at to a frozen copy
## of the old ring on the live island (v3), a v4 island, a v2 island and a kingdom, and checks
## every point surely_dry calls dry really is above the sand. Puts the world back to Ashgrove.

const SPOTS := 6000


func test_same_answers_on_the_live_island() -> void:
	_check_same(1126, 3000.0, WorldGen.ISLAND_HILLS)


func test_same_answers_on_a_version_four_island() -> void:
	_check_same(7, 1500.0, WorldGen.ISLAND_FINDS)


func test_same_answers_on_a_version_two_island() -> void:
	_check_same(5, 1500.0, WorldGen.ISLAND)


func test_same_answers_on_a_kingdom() -> void:
	_check_same(77, 800.0, WorldGen.KINGDOM)


func test_surely_dry_is_never_sand() -> void:
	for gv in [WorldGen.ISLAND_HILLS, WorldGen.ISLAND_FINDS]:
		WorldGen.configure(1126, 3000.0, gv)
		WorldGen._ensure()
		var rng := RandomNumberGenerator.new()
		rng.seed = 41
		var half: float = WorldGen._L.half
		# Anywhere on the island, and on the rings round low spots by the coast and in the marshes.
		var pts: Array = []
		for i in 30000:
			pts.append(Vector2(rng.randf_range(-half, half), rng.randf_range(-half, half)))
		for s: Array in _low_spots(1500):
			for i in 16:
				pts.append(Vector2(s[0], s[1]) + Vector2.from_angle(TAU * float(i) / 16.0) * WorldGen.SAND_CLEAR * (0.5 if i % 2 == 0 else 1.0))
		var dry := 0
		var wrong := 0
		var first := ""
		for q: Vector2 in pts:
			var x := q.x
			var z := q.y
			if not IslandGen.surely_dry(WorldGen._L, x, z):
				continue
			dry += 1
			var h := WorldGen.height(x, z)
			var b := WorldGen.biome_for(x, z, h)
			if WorldGen.open_sea(x, z) or b == "shore" or b == "water":
				wrong += 1
				if first == "":
					first = "(%.1f, %.1f) h %.3f is %s" % [x, z, h, b]
		check(dry > 10000, "v%d: most of the land is proved dry (%d of %d)" % [gv, dry, pts.size()])
		check_eq(wrong, 0, "v%d: nothing proved dry is sand or water %s" % [gv, first])
		WorldGen.reset()


func test_never_on_a_version_two_island() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND)
	WorldGen._ensure()
	check(not IslandGen.surely_dry(WorldGen._L, 0.0, 0.0), "v2 has no floor to prove dry ground by")
	WorldGen.reset()


func test_quicker_than_the_old_ring() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	WorldGen._ensure()
	var spots := _low_spots(SPOTS)
	var t0 := Time.get_ticks_usec()
	for s: Array in spots:
		_old_near_sand_at(s[0], s[1], s[2], s[3], s[4])
	var old_us := Time.get_ticks_usec() - t0
	t0 = Time.get_ticks_usec()
	for s: Array in spots:
		WorldGen.near_sand_at(s[0], s[1], s[2], s[3], s[4])
	var new_us := Time.get_ticks_usec() - t0
	# Asked only to be quicker, so a busy CI box can't flake it.
	check(new_us < old_us, "the beach ring is quicker (%d ms, was %d ms)" % [new_us / 1000, old_us / 1000])
	WorldGen.reset()


func _check_same(seed: int, size: float, gv: int) -> void:
	WorldGen.configure(seed, size, gv)
	WorldGen._ensure()
	var label := "v%d seed %d" % [gv, seed]
	var spots := _low_spots(SPOTS)
	var yes := 0
	var differ := 0
	var first := ""
	for s: Array in spots:
		var want := _old_near_sand_at(s[0], s[1], s[2], s[3], s[4])
		var got := WorldGen.near_sand_at(s[0], s[1], s[2], s[3], s[4])
		if want:
			yes += 1
		if got != want:
			differ += 1
			if first == "":
				first = "at (%.1f, %.1f): %s, was %s" % [s[0], s[1], got, want]
	check(yes > 50, "%s: some spots are by the sand (%d)" % [label, yes])
	check(spots.size() - yes > 50, "%s: some spots are not (%d)" % [label, spots.size() - yes])
	check_eq(differ, 0, "%s: every answer as before %s" % [label, first])
	WorldGen.reset()


## Spots low enough that the ring runs (as the scatters ask: the height and the two slope reads).
func _low_spots(want: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var half: float = WorldGen._L.half
	var out: Array = []
	var tries := 0
	while out.size() < want and tries < want * 60:
		tries += 1
		var x := rng.randf_range(-half, half)
		var z := rng.randf_range(-half, half)
		var h := WorldGen.height(x, z)
		if h > WorldGen.SAND_HIGH or h < WorldGen.SAND_TOP:
			continue
		out.append([x, z, h, WorldGen.height(x + 1.0, z), WorldGen.height(x, z + 1.0)])
	return out


## Frozen copy of WorldGen.near_sand_at before the ring used IslandGen.surely_dry (2026-12-14).
func _old_near_sand_at(x: float, z: float, h: float, hx: float, hz: float, r: float = WorldGen.SAND_CLEAR) -> bool:
	if WorldGen._gen == WorldGen.ASHGROVE:
		return false
	WorldGen._ensure()
	if h > WorldGen.SAND_HIGH:
		return false
	var g := Vector2(hx - h, hz - h).length()
	if h - (g * 1.5 + 0.3) * r > WorldGen.SAND_TOP:
		return false
	if WorldGen._sandy(x, z, h):
		return true
	for ring: float in [0.5, 1.0]:
		var n: int = 6 if ring < 1.0 else 10
		for i in n:
			var q: Vector2 = Vector2(x, z) + Vector2.from_angle(TAU * (float(i) + 0.5 * ring) / n) * r * ring
			if WorldGen.open_sea(q.x, q.y) or WorldGen._sandy(q.x, q.y, WorldGen.height(q.x, q.y)):
				return true
	return false
