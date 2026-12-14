extends TestCase
## Basics 3, the last second off the landing: v4's country dressing (every cell of the open land
## rolled over the ground, kept clear of walls, roads, rivers and nodes, then each haycock,
## standing stone and barrow dressed on the ground and its chunks' buffers filled) was about a
## fifth of a second of every v4 landing on a 3 km island. Now CountryDressing draws from a plan
## (`CountryDressing.world_plan`) that WorldCache keeps in the island's file, with its spots.
## The plan must draw exactly what the old build drew, a plan that doesn't fit must never be
## drawn from, and the file must give it back whole.

const DIR := "user://test_country_chunks"


func test_the_plan_draws_what_the_old_build_drew() -> void:
	WorldGen.configure(7, 1050.0, WorldGen.ISLAND_FINDS)
	_forget()
	var lay := CountryDressing.layout() # the old build's instances, by layer
	var n := CountryDressing.build()
	check_eq(String(n.name), "CountryDressing", "the same root node")
	check_eq(n.get_child_count(), lay.size(), "one node a layer that has parts, as before")
	var drawn := 0
	for layer in lay:
		check(CountryDressing.LAYERS.has(layer), "%s is a known dressing layer" % layer)
		var size := Chunks.size_of(layer)
		var old := Chunks.split(lay[layer], size)
		var node := n.get_node_or_null(NodePath(layer))
		check(node != null, "%s: drawn" % layer)
		if node == null:
			continue
		check_eq(node.get_child_count(), old.size(), "%s: one node a chunk, as before" % layer)
		for k in old:
			var c := node.get_node_or_null("c%d_%d" % [k.x, k.y]) as MultiMeshInstance3D
			if c == null:
				check(false, "%s chunk %s is drawn" % [layer, k])
				continue
			check(c.position == Chunks.centre(k, size), "%s %s: where it was" % [layer, c.name])
			check(c.multimesh.buffer == Chunks.instance_buffer(old[k], Chunks.centre(k, size)), "%s %s: the same parts in the same slots" % [layer, c.name])
			drawn += c.multimesh.instance_count
	n.free()
	check(drawn > 200, "there is dressing to draw (%d parts)" % drawn)
	check(is_same(CountryDressing.world_plan(), CountryDressing.world_plan()), "planned once a world")
	check(CountryDressing.world_plan().spots == CountryDressing.spots(), "the plan carries the spots")
	_end()


func test_older_islands_plan_nothing() -> void:
	WorldGen.configure(7, 1050.0, WorldGen.ISLAND)
	_forget()
	var p := CountryDressing.world_plan()
	check((p.spots as Array).is_empty(), "v3 and older have no country dressing")
	check((p.layers as Dictionary).is_empty(), "nothing to draw")
	check_eq(CountryDressing.build().get_child_count(), 0, "and builds nothing")
	WorldGen.configure(7, 1050.0, WorldGen.ISLAND_FINDS)
	check(not is_same(CountryDressing.world_plan(), p), "a new world is planned again")
	_end()


func test_a_plan_that_does_not_fit_is_never_drawn_from() -> void:
	WorldGen.configure(7, 1050.0, WorldGen.ISLAND_FINDS)
	_forget()
	var good := CountryDressing.world_plan()
	check(CountryDressing.plan_fits(good), "a fresh plan fits")
	var a_layer: String = (good.layers as Dictionary).keys()[0]
	for case in ["a chunk short", "a part short", "a stranger layer", "a spot gone wrong", "no spots", "parts with no spots", "spots with no parts", "not a plan"]:
		var bad: Variant = good.duplicate(true)
		match case:
			"a chunk short":
				(bad.layers[a_layer].bufs as Array).pop_back()
			"a part short":
				var buf: PackedFloat32Array = bad.layers[a_layer].bufs[0]
				buf.resize(buf.size() - 3)
				bad.layers[a_layer].bufs[0] = buf
			"a stranger layer":
				bad.layers["CountryGlass"] = bad.layers[a_layer]
			"a spot gone wrong":
				bad.spots[0] = {"kind": "windmill", "pos": Vector2.ZERO, "yaw": 0.0, "seed": 1}
			"no spots":
				bad.erase("spots")
			"parts with no spots":
				bad.spots = []
			"spots with no parts":
				bad.layers = {}
			"not a plan":
				bad = [1, 2, 3]
		check(not CountryDressing.set_world_plan(bad), "%s: not taken" % case)
		check(is_same(CountryDressing.world_plan(), good), "%s: the good plan stays" % case)
	WorldGen.configure(7, 1050.0, WorldGen.ISLAND)
	check(not CountryDressing.set_world_plan(good), "v4's dressing is never drawn on an older island")
	check(CountryDressing.set_world_plan(CountryDressing.plan()), "but its own empty plan fits")
	_end()


func test_the_dressing_comes_back_from_the_file() -> void:
	_wipe_dir()
	WorldCache.dir = DIR
	WorldCache.force_enabled = true
	WorldGen.configure(7, 1050.0, WorldGen.ISLAND_FINDS)
	_forget_all()
	check_eq(WorldCache.warm(), "rolled", "first landing rolls the island")
	var dressing := CountryDressing.world_plan().duplicate(true)
	check(not (dressing.spots as Array).is_empty(), "(this island has country dressing)")
	_forget_all()
	check_eq(WorldCache.warm(), "file", "second landing reads the file")
	check(WorldCache.country_read, "and the country dressing came with it")
	check(CountryDressing.world_plan() == dressing, "exactly as planned")
	check(CountryDressing.spots() == dressing.spots, "the spots too, so nothing rolls the cells again")
	check(CountryDressing.plan() == dressing, "and the very plan a fresh roll gives")
	# A file from before the dressing was kept still gives the island; it's planned once and
	# written back.
	var f := FileAccess.open_compressed(WorldCache.path(), FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	var data: Dictionary = f.get_var(false)
	f.close()
	data.erase("country_chunks")
	f = FileAccess.open_compressed(WorldCache.path(), FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	f.store_var(data, false)
	f.close()
	_forget_all()
	check_eq(WorldCache.warm(), "file", "an older file: the island is still read from it")
	check(WorldCache.walls_read, "the walls still came from it")
	check(not WorldCache.country_read, "but there was no dressing in it")
	check(CountryDressing.world_plan() == dressing, "so it is planned fresh, the same")
	f = FileAccess.open_compressed(WorldCache.path(), FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	var back: Dictionary = f.get_var(false)
	f.close()
	check(back.get("country_chunks") == dressing, "and written back, so the next landing reads it")
	WorldCache.force_enabled = false
	WorldCache.dir = WorldCache.DIR
	_wipe_dir()
	_forget_all()
	_end()


func _forget() -> void:
	CountryDressing.reset_world_plan()
	CountryDressing._cache_key = ""


## Drops every cache WorldCache fills, so the next warm() has to roll or read.
func _forget_all() -> void:
	BeachGen.reset()
	ResourceNodes.reset()
	ForestScatter._cache_key = []
	FloraSpots._built_for = {}
	CoastDress._built_for = {}
	NodeParts._world_for = {}
	FloraParts._ranked_for = {}
	WorldSolids.reset()
	NodeProps.reset_world_plan()
	Flora.reset_world_plan()
	WorldBuilder.reset_scatter_world_plan()
	RoadRuts.reset_world_plan()
	FieldWalls.reset_world_plan()
	FieldWalls._cache_key = ""
	_forget()
	var cfg := WorldGen.config()
	WorldGen.configure(int(cfg.seed), float(cfg.size_m), int(cfg.gen_version))


func _wipe_dir() -> void:
	if not DirAccess.dir_exists_absolute(DIR):
		return
	for n in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute("%s/%s" % [DIR, n])
	DirAccess.remove_absolute(DIR)


func _end() -> void:
	_forget()
	WorldGen.reset()
