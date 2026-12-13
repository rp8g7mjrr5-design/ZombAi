extends TestCase
## Basics 3, the last second off the landing: v4's field walls and hedgerows (every field edge
## walked over the ground, then about 9,000 stones and clumps laid and their chunks' buffers
## filled) were about a third of a second of every v4 landing on a 3 km island. Now FieldWalls
## draws from a plan (`FieldWalls.world_plan`) that WorldCache keeps in the island's file, with
## the runs CountryDressing reads. The plan must draw exactly what the old build drew, a plan that
## doesn't fit must never be drawn from, and the file must give it back whole.

const DIR := "user://test_wall_chunks"


func test_the_plan_draws_what_the_old_build_drew() -> void:
	WorldGen.configure(7, 1050.0, WorldGen.ISLAND_FINDS)
	_forget()
	var lay := FieldWalls.layout() # the old build's instances
	var n := FieldWalls.build()
	check_eq(String(n.name), "FieldWalls", "the same root node")
	var drawn := 0
	for layer in FieldWalls.LAYERS:
		var size := Chunks.size_of(layer)
		var old := Chunks.split(lay[layer], size)
		var node := n.get_node_or_null(layer)
		if old.is_empty():
			check(node == null, "%s: nothing to draw, no node (as before)" % layer)
			continue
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
			check(c.multimesh.buffer == Chunks.instance_buffer(old[k], Chunks.centre(k, size)), "%s %s: the same stones in the same slots" % [layer, c.name])
			drawn += c.multimesh.instance_count
	n.free()
	check(drawn > 300, "there are walls to draw (%d stones and clumps)" % drawn)
	check(is_same(FieldWalls.world_plan(), FieldWalls.world_plan()), "planned once a world")
	check(FieldWalls.world_plan().runs == FieldWalls.runs(), "the plan carries the runs")
	_end()


func test_older_islands_plan_nothing() -> void:
	WorldGen.configure(7, 1050.0, WorldGen.ISLAND)
	_forget()
	var p := FieldWalls.world_plan()
	check((p.runs as Array).is_empty(), "v3 and older have no field walls")
	for layer in FieldWalls.LAYERS:
		check_eq(Chunks.plan_count(p[layer]), 0, "%s: nothing to draw" % layer)
	check_eq(FieldWalls.build().get_child_count(), 0, "and builds nothing")
	WorldGen.configure(7, 1050.0, WorldGen.ISLAND_FINDS)
	check(not is_same(FieldWalls.world_plan(), p), "a new world is planned again")
	_end()


func test_a_plan_that_does_not_fit_is_never_drawn_from() -> void:
	WorldGen.configure(7, 1050.0, WorldGen.ISLAND_FINDS)
	_forget()
	var good := FieldWalls.world_plan()
	check(FieldWalls.plan_fits(good), "a fresh plan fits")
	for case in ["a chunk short", "a part short", "a run gone wrong", "no runs", "stones with no runs", "not a plan"]:
		var bad: Variant = good.duplicate(true)
		match case:
			"a chunk short":
				(bad.FieldWalls.bufs as Array).pop_back()
			"a part short":
				var buf: PackedFloat32Array = bad.Hedges.bufs[0]
				buf.resize(buf.size() - 3)
				bad.Hedges.bufs[0] = buf
			"a run gone wrong":
				bad.runs[0] = {"kind": "fence", "a": Vector2.ZERO, "b": Vector2.ONE}
			"no runs":
				bad.erase("runs")
			"stones with no runs":
				bad.runs = []
			"not a plan":
				bad = [1, 2, 3]
		check(not FieldWalls.set_world_plan(bad), "%s: not taken" % case)
		check(is_same(FieldWalls.world_plan(), good), "%s: the good plan stays" % case)
	WorldGen.configure(7, 1050.0, WorldGen.ISLAND)
	check(not FieldWalls.set_world_plan(good), "v4's walls are never drawn on an older island")
	check(FieldWalls.set_world_plan(FieldWalls.plan()), "but its own empty plan fits")
	_end()


func test_the_walls_come_back_from_the_file() -> void:
	_wipe_dir()
	WorldCache.dir = DIR
	WorldCache.force_enabled = true
	WorldGen.configure(7, 1050.0, WorldGen.ISLAND_FINDS)
	_forget_all()
	check_eq(WorldCache.warm(), "rolled", "first landing rolls the island")
	var walls := FieldWalls.world_plan().duplicate(true)
	check(not (walls.runs as Array).is_empty(), "(this island has field walls)")
	_forget_all()
	FieldWalls._cache = []
	check_eq(WorldCache.warm(), "file", "second landing reads the file")
	check(WorldCache.walls_read, "and the field walls came with it")
	check(FieldWalls.world_plan() == walls, "exactly as planned")
	check(FieldWalls.runs() == walls.runs, "the runs too, so the country dressing needn't walk the fields")
	check(FieldWalls.plan() == walls, "and the very plan a fresh roll gives")
	# A file from before the walls were kept still gives the island; they're planned once and
	# written back.
	var f := FileAccess.open_compressed(WorldCache.path(), FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	var data: Dictionary = f.get_var(false)
	f.close()
	data.erase("wall_chunks")
	f = FileAccess.open_compressed(WorldCache.path(), FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	f.store_var(data, false)
	f.close()
	_forget_all()
	check_eq(WorldCache.warm(), "file", "an older file: the island is still read from it")
	check(not WorldCache.walls_read, "but there were no walls in it")
	check(FieldWalls.world_plan() == walls, "so they are planned fresh")
	f = FileAccess.open_compressed(WorldCache.path(), FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	var back: Dictionary = f.get_var(false)
	f.close()
	check(back.get("wall_chunks") == walls, "and written back, so the next landing reads it")
	WorldCache.force_enabled = false
	WorldCache.dir = WorldCache.DIR
	_wipe_dir()
	_forget_all()
	_end()


func _forget() -> void:
	FieldWalls.reset_world_plan()
	FieldWalls._cache_key = ""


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
	CountryDressing.reset_world_plan()
	CountryDressing._cache_key = ""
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
