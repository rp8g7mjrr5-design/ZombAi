extends TestCase
## World stream, generator v4 still lands fast: v4's forty-odd places took an island's layout
## from about 0.17 s to about 1.3 s of every landing on a 3 km island, so the client's island
## file keeps it (WorldGen.layout_snapshot / set_layout, read by WorldCache). A layout read
## back must be the very layout the roll makes: the same ground, biomes, places, roads and
## noises, to the last bit, through the file's plain-data encoding. Puts the world back to
## Ashgrove.


func test_a_v4_layout_comes_back_from_its_snapshot_exactly() -> void:
	for cfg in [[5, 1500.0, WorldGen.ISLAND_FINDS], [1126, 1500.0, WorldGen.ISLAND_HILLS], [77, 800.0, WorldGen.KINGDOM]]:
		var what := "seed %d v%d" % [cfg[0], cfg[2]]
		_fresh(cfg)
		var snap := WorldGen.layout_snapshot()
		check(not snap.is_empty(), "%s: a layout to keep" % what)
		var bytes := var_to_bytes(snap)
		check(bytes_to_var(bytes) == snap, "%s: the snapshot is plain data that reads back as written" % what)
		var want := _probe()
		var sites := WorldGen.ruin_sites().duplicate(true)
		var roads := WorldGen.roads().duplicate(true)
		var spawn := WorldGen.spawn_point()
		var landings := WorldGen.landings().duplicate(true)
		var bridges := WorldGen.bridges().duplicate(true)
		_fresh(cfg, false)
		check(not WorldGen.has_layout(), "%s: forgotten" % what)
		check(WorldGen.set_layout(bytes_to_var(bytes)), "%s: the layout is read back" % what)
		check(WorldGen.has_layout(), "%s: and is in force" % what)
		var got := _probe()
		var differ := 0
		var first := ""
		for i in want.size():
			if got[i] != want[i]:
				differ += 1
				if first == "":
					first = "%s, not %s" % [str(got[i]), str(want[i])]
		check_eq(differ, 0, "%s: the same ground, biome, sand and inland everywhere %s" % [what, first])
		check(WorldGen.ruin_sites() == sites, "%s: the same places" % what)
		check(WorldGen.roads() == roads, "%s: the same roads" % what)
		check_eq(WorldGen.spawn_point(), spawn, "%s: the same spawn" % what)
		check(WorldGen.landings() == landings and WorldGen.bridges() == bridges, "%s: the same landings and bridges" % what)
		check(WorldGen.layout_snapshot() == snap, "%s: and it snapshots as it was written" % what)
	WorldKeep.clear()
	WorldGen.reset()


func test_every_noise_reads_back_with_all_its_settings() -> void:
	_fresh([5, 1500.0, WorldGen.ISLAND_FINDS])
	var built: Dictionary = WorldGen._L
	var snap := WorldGen.layout_snapshot()
	var noises := 0
	for k in built:
		if not built[k] is FastNoiseLite:
			continue
		noises += 1
		var a: FastNoiseLite = built[k]
		var b := WorldGen._noise_from(snap[k][WorldGen.NOISE_TAG])
		check(b != null, "%s: a noise again" % k)
		if b == null:
			continue
		for p in ["seed", "noise_type", "frequency", "fractal_type", "fractal_octaves", "fractal_gain", "fractal_lacunarity", "offset"]:
			check_eq(b.get(p), a.get(p), "%s: the same %s" % [k, p])
		var same := true
		for i in 200:
			var x := float(i) * 37.3 - 3000.0
			var z := float(i % 17) * 211.7 - 1700.0
			if a.get_noise_2d(x, z) != b.get_noise_2d(x, z) or a.get_noise_3d(x, z, 3.0) != b.get_noise_3d(x, z, 3.0):
				same = false
		check(same, "%s: the same values" % k)
	check(noises >= 10, "a v4 layout has its noises (%d)" % noises)
	WorldKeep.clear()
	WorldGen.reset()


func test_a_snapshot_for_another_world_or_a_built_one_is_refused() -> void:
	_fresh([5, 1500.0, WorldGen.ISLAND_FINDS])
	var snap := WorldGen.layout_snapshot()
	check(not WorldGen.set_layout(snap), "never over a layout already built")
	check(not snap.has("nodes"), "the node spots ride in the file on their own, not in the layout")
	_fresh([5, 1500.0, WorldGen.ISLAND_HILLS], false)
	check(not WorldGen.set_layout(snap), "another generator version's layout is refused")
	_fresh([5, 2000.0, WorldGen.ISLAND_FINDS], false)
	check(not WorldGen.set_layout(snap), "another size's layout is refused")
	_fresh([5, 1500.0, WorldGen.ISLAND_FINDS], false)
	for bad in [null, {}, [], "layout", {"v": WorldGen.ISLAND_FINDS}]:
		check(not WorldGen.set_layout(bad), "junk is refused: %s" % str(bad))
	var with_nodes := snap.duplicate()
	with_nodes.nodes = []
	check(not WorldGen.set_layout(with_nodes), "a layout carrying node spots is refused")
	var broken := snap.duplicate()
	broken.detail = {WorldGen.NOISE_TAG: "not settings"}
	check(not WorldGen.set_layout(broken), "a noise that can't be read back is refused")
	check(not WorldGen.has_layout(), "and nothing was put in force")
	check(WorldGen.set_layout(snap), "the right one still reads")
	WorldKeep.clear()
	WorldGen.reset()


## Configures `cfg` with nothing kept, and (build) rolls its layout.
func _fresh(cfg: Array, build: bool = true) -> void:
	WorldKeep.clear()
	WorldGen.configure(int(cfg[0]), float(cfg[1]), int(cfg[2]))
	if build:
		WorldGen.height(0.0, 0.0)


func _probe() -> Array:
	var out := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var h := WorldGen.half_size()
	for i in 3000:
		var x := rng.randf_range(-h, h)
		var z := rng.randf_range(-h, h)
		out.append([WorldGen.height(x, z), WorldGen.biome_at(x, z), WorldGen.near_sand(x, z), WorldGen.inland(x, z)])
	return out
