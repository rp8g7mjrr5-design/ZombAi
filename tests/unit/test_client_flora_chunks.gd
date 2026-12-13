extends TestCase
## Basics 3, the last second off the landing: Flora.build() spent about 0.3 s of every landing
## on a 3 km island putting 28k birch, palm and reed parts and every wildflower into their
## chunks' buffers. Now it draws from a chunk plan (`Flora.world_plan`) that WorldCache keeps
## in the island's file, so a return landing draws the flora in about 50 ms. The plan must draw
## exactly what the old build drew, and a file without a whole plan must fall back to planning.

const DIR := "user://test_flora_chunks"


func test_the_plan_draws_what_the_parts_lay_out() -> void:
	WorldGen.reset()
	Flora.reset_world_plan()
	var lay := FloraParts.layout(FloraParts.spots().filter(func(sp): return sp.kind != "flowers"))
	var ranked := FloraParts.world_ranked()
	var root := Flora.build()
	var drawn := 0
	for l in FloraParts.LAYERS:
		var insts: Array = ranked[l] if ranked.has(l) else lay[l]
		var old := Chunks.split(insts, Chunks.size_of(l)) # what the old build drew, chunk by chunk
		var layer := root.get_node(l)
		check_eq(layer.get_child_count(), old.size(), "%s: one node a chunk, as before" % l)
		for k in old:
			var c := layer.get_node_or_null("c%d_%d" % [k.x, k.y]) as MultiMeshInstance3D
			if c == null:
				check(false, "%s: chunk %s is drawn" % [l, k])
				continue
			var size := Chunks.size_of(l)
			check(c.position == Chunks.centre(k, size), "%s/%s: where it was" % [l, c.name])
			check(c.multimesh.buffer == Chunks.instance_buffer(old[k], Chunks.centre(k, size)), "%s/%s: the same parts in the same slots" % [l, c.name])
			drawn += c.multimesh.instance_count
			if ranked.has(l):
				var ranks := PackedFloat32Array()
				for inst in old[k]:
					ranks.append(inst[2])
				check(c.get_meta("ranks", PackedFloat32Array()) == ranks, "%s/%s: its flowers keep their ranks, so Low thins them" % [l, c.name])
	check(drawn > 100, "there is flora to draw (%d parts)" % drawn)
	check(is_same(Flora.world_plan(), Flora.world_plan()), "planned once a world")
	root.free()


func test_a_new_roll_is_planned_again() -> void:
	WorldGen.reset()
	var a := Flora.world_plan()
	FloraSpots._built_for = {} # the spots rolled (or read) anew
	FloraParts._ranked_for = {}
	check(not is_same(Flora.world_plan(), a), "a plan never outlives the spots it was made from")
	check(Flora.world_plan() == a, "(the same world plans the same)")


func test_a_plan_cut_short_is_never_drawn_from() -> void:
	WorldGen.reset()
	var good := Flora.world_plan()
	check(Flora.plan_fits(good), "a fresh plan fits")
	var l: String = FloraParts.THINNED[0]
	for case in ["no layer", "a chunk short", "a part short", "a rank short", "not a plan"]:
		var bad: Variant = good.duplicate(true)
		match case:
			"no layer":
				(bad.layers as Dictionary).erase(FloraParts.LAYERS[0])
			"a chunk short":
				(bad.layers[l].bufs as Array).pop_back()
			"a part short":
				var b: PackedFloat32Array = bad.layers[l].bufs[0]
				b.resize(b.size() - 16)
				bad.layers[l].bufs[0] = b
			"a rank short":
				var r: PackedFloat32Array = bad.layers[l].ranks[0]
				r.resize(r.size() - 1)
				bad.layers[l].ranks[0] = r
			"not a plan":
				bad = [1, 2, 3]
		check(not Flora.set_world_plan(bad), "%s: not taken" % case)
		check(is_same(Flora.world_plan(), good), "%s: the good plan stays" % case)


func test_the_flora_chunks_come_back_from_the_file() -> void:
	_begin()
	WorldGen.configure(7, 1050.0, WorldGen.ISLAND) # (just big enough to be kept)
	_forget()
	check_eq(WorldCache.warm(), "rolled", "first landing rolls the island")
	var planned := Flora.world_plan().duplicate(true)
	var forest := WorldBuilder.scatter_world_plan().duplicate(true)
	var ruts := RoadRuts.world_plan().duplicate(true)
	check(Chunks.plan_count(ruts) > 0, "(this island has rutted roads)")
	_forget()
	check_eq(WorldCache.warm(), "file", "second landing reads the file")
	check(WorldCache.flora_read, "and the flora's chunks came with it")
	check(Flora.world_plan() == planned, "exactly as planned")
	check(Flora.chunk_plan() == planned, "and they are the very chunks a fresh plan gives")
	# The scatter forest's chunks ride in the same file (test_client_scatter_chunks).
	check(WorldCache.scatter_read, "and the scatter forest's chunks came with it")
	check(WorldBuilder.scatter_world_plan() == forest, "the forest exactly as planned")
	check(WorldBuilder.scatter_plan() == forest, "and the very chunks a fresh plan gives")
	# The roads' cart ruts too (test_client_rut_chunks).
	check(WorldCache.ruts_read, "and the cart ruts' chunks came with it")
	check(RoadRuts.world_plan() == ruts, "the ruts exactly as planned")
	check(RoadRuts.plan() == ruts, "and the very chunks a fresh plan gives")
	# And v4's field walls (none on this v2 island: an empty plan, read like any other).
	check(WorldCache.walls_read, "and the field walls' (empty) plan came with it")
	check(WorldCache.country_read, "and the country dressing's (empty) plan too")
	# A file from before the flora was kept (every player's file today) still gives the island;
	# the flora is planned fresh and written back once.
	var f := FileAccess.open_compressed(WorldCache.path(), FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	var data: Dictionary = f.get_var(false)
	f.close()
	data.erase("flora_chunks")
	data.erase("scatter_chunks")
	data.erase("rut_chunks")
	f = FileAccess.open_compressed(WorldCache.path(), FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	f.store_var(data, false)
	f.close()
	_forget()
	check_eq(WorldCache.warm(), "file", "an older file: the island is still read from it")
	check(WorldCache.chunks_read, "and the resource nodes' chunks")
	check(not WorldCache.flora_read, "but there was no flora in it")
	check(Flora.world_plan() == planned, "so it is planned fresh")
	check(not WorldCache.scatter_read, "nor any forest")
	check(WorldBuilder.scatter_world_plan() == forest, "so the forest is planned fresh too")
	check(not WorldCache.ruts_read, "nor any ruts")
	check(RoadRuts.world_plan() == ruts, "so the ruts are planned fresh too")
	f = FileAccess.open_compressed(WorldCache.path(), FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	var back: Dictionary = f.get_var(false)
	check(back.get("flora_chunks") == planned, "and written back, so the next landing reads it")
	check(back.get("scatter_chunks") == forest, "the forest too")
	check(back.get("rut_chunks") == ruts, "and the ruts")
	f.close()
	_end()


func _begin() -> void:
	_wipe_dir()
	WorldCache.dir = DIR
	WorldCache.force_enabled = true


func _end() -> void:
	WorldCache.force_enabled = false
	WorldCache.dir = WorldCache.DIR
	_wipe_dir()
	_forget()
	WorldGen.reset()


## Drops every cache WorldCache fills, so the next warm() has to roll or read.
func _forget() -> void:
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
	CountryDressing.reset_world_plan()
	CountryDressing._cache_key = ""
	var cfg := WorldGen.config()
	WorldGen.configure(int(cfg.seed), float(cfg.size_m), int(cfg.gen_version))


func _wipe_dir() -> void:
	if not DirAccess.dir_exists_absolute(DIR):
		return
	for n in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute("%s/%s" % [DIR, n])
	DirAccess.remove_absolute(DIR)
