extends TestCase
## World stream, basics 3 (fast to load): WorldGen._place_nodes' wild pass decides most of its
## 12 m cells without reading the ground. A roll over the highest keep chance any biome has is
## skipped in every biome, and a cell that is certainly open sea (WorldGen.open_sea) grows
## nothing; the height it does read is handed on to _spot_ok instead of read twice. None of that
## may move, add or drop one node (node ids are positions in this list, and saves and the live
## island depend on them): this holds the list to a frozen copy of the old pass, spot for spot,
## on version 2, 3 (the live island) and 4 islands and on a kingdom. Puts the world back to
## Ashgrove.


func test_same_nodes_on_the_live_island() -> void:
	_check_same(1126, 3000.0, WorldGen.ISLAND_HILLS)


func test_same_nodes_on_a_version_two_island() -> void:
	_check_same(5, 1500.0, WorldGen.ISLAND)


func test_same_nodes_on_a_version_four_island() -> void:
	_check_same(7, 1500.0, WorldGen.ISLAND_FINDS)


func test_same_nodes_on_a_kingdom() -> void:
	_check_same(77, 800.0, WorldGen.KINGDOM)


func test_quicker_than_the_old_pass() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	WorldGen._ensure()
	var run_old := func() -> void:
		_old_place_nodes()
		WorldGen._L.erase("nodes")
	var run_new := func() -> void:
		WorldGen._L.erase("nodes")
		WorldGen.node_spots()
	var old_us := time_us(run_old)
	var new_us := time_us(run_new)
	# About 1.3 s to 0.5 s here; asked only to be quicker, best of up to three, so a busy CI box
	# can't flake it.
	check_quicker(new_us, old_us, run_new, run_old, "the node pass is quicker")
	WorldGen.reset()


func _check_same(seed: int, size: float, gv: int) -> void:
	WorldGen.configure(seed, size, gv)
	var got: Array = WorldGen.node_spots()
	var want: Array = _old_place_nodes()
	var label := "v%d seed %d" % [gv, seed]
	check(want.size() > 100, "%s: the island has its nodes (%d)" % [label, want.size()])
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


## Frozen copy of WorldGen._place_nodes before the wild pass skipped cells (2026-12-14). Only
## the wild loop differed; the helpers it calls are unchanged.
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
	for gz in cells:
		for gx in cells:
			var p := Vector2(-half + (gx + rng.randf()) * step, -half + (gz + rng.randf()) * step)
			var roll := rng.randf()
			var pick := rng.randf()
			var biome := WorldGen.biome_at(p.x, p.y)
			if not WorldGen.BIOME_DENSITY.has(biome):
				continue
			if roll > WorldGen.BIOME_DENSITY[biome] * step * step / 1000000.0:
				continue
			if not WorldGen._spot_ok(p, sp):
				continue
			var kind := WorldGen._pick_kind(WorldGen.BIOME_NODES[biome], pick)
			if kind == "" or WorldGen._crowded(grid, p):
				continue
			WorldGen._add_spot(out, grid, kind, p, rng, false)
	if WorldGen._gen >= WorldGen.ISLAND:
		WorldGen._trees_off_sand(out, grid)
	return out
