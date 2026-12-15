extends TestCase
## World stream, basics 3 (fast to load): generator v4 has about four times v3's locations (123
## on the live seed), and placing the node spots looked at every one of them for each candidate
## spot and for every probe that walks a tree off the sand, about 0.45 s more than v3 on a first
## landing. Now `WorldGen._on_site` reads only the locations listed for the spot's 64 m cell
## while the spots are placed, and the walk off the sand reads the ground only where the cheap
## lookups pass. Neither may move, add or drop a node (node ids are positions in this list): this
## holds the list to a frozen copy of the pass before (2026-12-15), spot for spot, on the live
## island (v3), on v4 islands and on a kingdom. Puts the world back to Ashgrove.


func test_same_nodes_on_the_live_island() -> void:
	_check_same(1126, 3000.0, WorldGen.ISLAND_HILLS)


func test_same_nodes_on_a_version_four_island() -> void:
	_check_same(7, 1500.0, WorldGen.ISLAND_FINDS)


func test_same_nodes_on_a_big_version_four_island() -> void:
	_check_same(42, 2000.0, WorldGen.ISLAND_FINDS)


func test_same_nodes_on_a_kingdom() -> void:
	_check_same(77, 800.0, WorldGen.KINGDOM)


func test_the_site_grid_answers_like_every_site() -> void:
	WorldGen.configure(7, 1500.0, WorldGen.ISLAND_FINDS)
	WorldGen._ensure()
	var sites: Array = WorldGen._L.ruins
	check(sites.size() > 40, "a v4 island has its many places (%d)" % sites.size())
	WorldGen._site_cells = WorldGen._index_sites()
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var points: Array = []
	var half := WorldGen.half_size()
	for i in 4000:
		points.append(Vector2(rng.randf_range(-half, half), rng.randf_range(-half, half)))
	# Points right on and around every site's cleared edge, and on cell edges, where a grid slips.
	for s in sites:
		var c := Vector2(s.pos.x, s.pos.z)
		var r: float = s.radius + WorldGen.SITE_CLEAR
		for k in 24:
			var d := Vector2.from_angle(TAU * k / 24.0)
			points.append(c + d * (r - 0.001))
			points.append(c + d * (r + 0.001))
		var e := Vector2(floor(c.x / WorldGen.SITE_CELL), floor(c.y / WorldGen.SITE_CELL)) * WorldGen.SITE_CELL
		points.append(e)
		points.append(e - Vector2(0.0001, 0.0001))
	var differ := 0
	var inside := 0
	for p: Vector2 in points:
		var want := false
		for s in sites:
			if p.distance_to(Vector2(s.pos.x, s.pos.z)) < s.radius + 6.0:
				want = true
		if want:
			inside += 1
		if WorldGen._on_site(p) != want:
			differ += 1
	WorldGen._site_cells = {}
	check(inside > 1000, "the edge points test both sides (%d inside)" % inside)
	check_eq(differ, 0, "the grid says on a site exactly where every site does")
	WorldGen.reset()


func test_the_grid_is_gone_after_placing_and_never_in_the_layout() -> void:
	WorldGen.configure(7, 1500.0, WorldGen.ISLAND_FINDS)
	WorldGen.node_spots()
	check(WorldGen._site_cells.is_empty(), "the site grid is let go once the spots are placed")
	var snap := WorldGen.layout_snapshot()
	check(not snap.is_empty(), "the layout still snapshots")
	check(not snap.has("site_cells") and not snap.has("nodes"), "nothing new rides in the island's file")
	WorldGen.reset()


func test_quicker_than_the_old_pass_on_version_four() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	WorldGen._ensure()
	var t0 := Time.get_ticks_usec()
	_old_place_nodes()
	var old_us := Time.get_ticks_usec() - t0
	WorldGen._L.erase("nodes")
	t0 = Time.get_ticks_usec()
	WorldGen.node_spots()
	var new_us := Time.get_ticks_usec() - t0
	# About 1.03 s to 0.78 s here; asked only to be quicker, so a busy CI box can't flake it.
	check(new_us < old_us, "the v4 node pass is quicker (%d ms, was %d ms)" % [new_us / 1000, old_us / 1000])
	WorldGen.reset()


func _check_same(seed: int, size: float, gv: int) -> void:
	WorldGen.configure(seed, size, gv)
	var got: Array = WorldGen.node_spots()
	var want: Array = _old_place_nodes()
	var label := "v%d seed %d" % [gv, seed]
	check(want.size() > 100, "%s: the world has its nodes (%d)" % [label, want.size()])
	check_eq(got.size(), want.size(), "%s: as many nodes as before" % label)
	var differ := 0
	var first := ""
	for i in mini(got.size(), want.size()):
		var a: Dictionary = got[i]
		var b: Dictionary = want[i]
		if a.kind != b.kind or a.pos != b.pos or a.rot != b.rot or a.scale != b.scale or a.starter != b.starter:
			differ += 1
			if first == "":
				first = "#%d: %s at %s, was %s at %s" % [i, a.kind, a.pos, b.kind, b.pos]
	check_eq(differ, 0, "%s: every node where it was, in the same order %s" % [label, first])
	WorldGen.reset()


# ---------------------------------------------------------------------------------------
# Frozen copy of WorldGen._place_nodes before the site grid (2026-12-15): every location looked
# at for each spot, and the walk off the sand reading the ground first. Only these differed;
# the helpers they call are unchanged.

func _old_place_nodes() -> Array:
	WorldGen._ensure()
	var rng := RandomNumberGenerator.new()
	rng.seed = WorldGen._seed * 31 + 101
	var out: Array = []
	var grid := {}
	var sp: Vector2 = WorldGen._L.spawn
	if WorldGen._gen >= WorldGen.ISLAND:
		WorldGen._place_landing_rings(out, grid, rng)
	else:
		for i in WorldGen.STARTER_KINDS.size():
			for attempt in 30:
				var a := TAU * float(i) / WorldGen.STARTER_KINDS.size() + rng.randf_range(-0.25, 0.25)
				var p := sp + Vector2.from_angle(a) * rng.randf_range(WorldGen.STARTER_MIN, WorldGen.STARTER_MAX)
				if WorldGen._crowded(grid, p):
					continue
				WorldGen._add_spot(out, grid, WorldGen.STARTER_KINDS[i], p, rng, true)
				break
	var half := WorldGen.half_size()
	var step := 12.0
	var cells := int(WorldGen._size / step)
	var most := 0.0
	for b in WorldGen.BIOME_DENSITY:
		most = maxf(most, WorldGen.BIOME_DENSITY[b] * step * step / 1000000.0)
	for gz in cells:
		for gx in cells:
			var p := Vector2(-half + (gx + rng.randf()) * step, -half + (gz + rng.randf()) * step)
			var roll := rng.randf()
			var pick := rng.randf()
			if roll > most or WorldGen.open_sea(p.x, p.y):
				continue
			var h := WorldGen.height(p.x, p.y)
			var biome := WorldGen.biome_for(p.x, p.y, h)
			if not WorldGen.BIOME_DENSITY.has(biome):
				continue
			if roll > WorldGen.BIOME_DENSITY[biome] * step * step / 1000000.0:
				continue
			if not _old_spot_ok(p, sp, h):
				continue
			var kind := WorldGen._pick_kind(WorldGen.BIOME_NODES[biome], pick)
			if kind == "" or WorldGen._crowded(grid, p):
				continue
			WorldGen._add_spot(out, grid, kind, p, rng, false)
	if WorldGen._gen >= WorldGen.ISLAND:
		_old_trees_off_sand(out, grid)
	return out


func _old_spot_ok(p: Vector2, sp: Vector2, h: float) -> bool:
	var half := WorldGen.half_size()
	if maxf(absf(p.x), absf(p.y)) > half - 8.0:
		return false
	if WorldGen._gen >= WorldGen.ISLAND:
		for q in WorldGen._L.landings:
			if p.distance_to(q) < WorldGen.SPAWN_CLEAR + WorldGen.STARTER_MAX:
				return false
	elif p.distance_to(sp) < WorldGen.SPAWN_CLEAR + WorldGen.STARTER_MAX:
		return false
	if WorldGen._sample(WorldGen._L.road_d, p.x, p.y) < WorldGen.ROAD_HALF_WIDTH + 2.5:
		return false
	if WorldGen._sample(WorldGen._L.river_d, p.x, p.y) < WorldGen.RIVER_HALF_WIDTH + 4.0:
		return false
	for s in WorldGen._L.ruins:
		if p.distance_to(Vector2(s.pos.x, s.pos.z)) < s.radius + 6.0:
			return false
	return h > WorldGen.KINGDOM_WATER + 1.0 and h < WorldGen.SNOW_LINE


func _old_trees_off_sand(out: Array, grid: Dictionary) -> void:
	for s in out:
		if s.kind != "ash" and s.kind != "pine":
			continue
		var p := Vector2(s.pos.x, s.pos.z)
		if not WorldGen.near_sand(p.x, p.y):
			continue
		var to := _old_off_sand_spot(p, grid)
		if to == Vector2.INF:
			continue
		WorldGen._ungrid(grid, p)
		var c := Vector2i(int(floor(to.x / WorldGen.NODE_SPACING)), int(floor(to.y / WorldGen.NODE_SPACING)))
		if not grid.has(c):
			grid[c] = []
		grid[c].append(to)
		s.pos = Vector3(to.x, WorldGen.height(to.x, to.y), to.y)


func _old_off_sand_spot(p: Vector2, grid: Dictionary) -> Vector2:
	var half := WorldGen.half_size() - 8.0
	for step in range(1, WorldGen.OFF_SAND_REACH + 1):
		for i in 16:
			var q := p + Vector2.from_angle(TAU * float(i) / 16.0) * WorldGen.OFF_SAND_STEP * step
			if maxf(absf(q.x), absf(q.y)) > half:
				continue
			var h := WorldGen.height(q.x, q.y)
			if h < WorldGen.KINGDOM_WATER + 1.0 or h > WorldGen.SNOW_LINE or WorldGen.near_sand(q.x, q.y):
				continue
			if WorldGen._crowded_but(grid, q, p):
				continue
			if WorldGen._sample(WorldGen._L.road_d, q.x, q.y) < WorldGen.ROAD_HALF_WIDTH + 2.5 or WorldGen._sample(WorldGen._L.river_d, q.x, q.y) < WorldGen.RIVER_HALF_WIDTH + 4.0:
				continue
			var on_site := false
			for site in WorldGen._L.ruins:
				if q.distance_to(Vector2(site.pos.x, site.pos.z)) < site.radius + 6.0:
					on_site = true
			if not on_site:
				return q
	return Vector2.INF
