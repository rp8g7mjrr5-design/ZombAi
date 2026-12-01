extends TestCase
## Basics 3, washing ashore fast: a big world's rolled data (node spots, beaches, forest,
## flora, coast dressing) is kept on disk per world and client build (WorldCache), so the
## second join reads it back instead of rolling it again. The file must give back exactly what
## the roll gives, and anything wrong with it must fall back to rolling.

const DIR := "user://test_world_cache"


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


func test_second_visit_reads_the_same_world_back() -> void:
	_begin()
	WorldGen.configure(5, 1500.0, WorldGen.ISLAND)
	_forget()
	check_eq(WorldCache.warm(), "rolled", "first visit rolls the island")
	check(FileAccess.file_exists(WorldCache.path()), "and keeps it on disk")
	var rolled := WorldCache.snapshot()
	var nodes := ResourceNodes.all().duplicate(true)
	check(not (rolled.props as Array).is_empty() and not (rolled.flora as Array).is_empty(), "there is a forest and flora to keep")
	check(not (rolled.coast as Array).is_empty() and not (rolled.beaches as Array).is_empty(), "and beaches and a coast")
	_forget()
	check_eq(WorldCache.warm(), "file", "second visit reads the file")
	var read := WorldCache.snapshot()
	for k in ["node_spots", "beaches", "props", "flora", "coast"]:
		check(read[k] == rolled[k], "%s come back exactly as rolled" % k)
	check(ResourceNodes.all() == nodes, "the resource nodes stand where they did")
	_end()


func test_a_different_world_never_reads_another_ones_file() -> void:
	_begin()
	WorldGen.configure(5, 1500.0, WorldGen.ISLAND)
	_forget()
	WorldCache.warm()
	var first := WorldCache.path()
	WorldGen.configure(6, 1500.0, WorldGen.ISLAND)
	check(WorldCache.path() != first, "another seed has its own file")
	WorldGen.configure(5, 1500.0, WorldGen.ISLAND)
	var f := FileAccess.open_compressed(first, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	var data: Dictionary = f.get_var(false)
	f.close()
	WorldGen.configure(6, 1500.0, WorldGen.ISLAND)
	check(not WorldCache.install(data), "seed 5's data is refused on seed 6")
	_end()


func test_a_broken_file_is_ignored_and_rolled_again() -> void:
	_begin()
	WorldGen.configure(5, 1500.0, WorldGen.ISLAND)
	_forget()
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open(WorldCache.path(), FileAccess.WRITE)
	f.store_string("not a world")
	f.close()
	check_eq(WorldCache.warm(), "rolled", "garbage on disk: rolled as before")
	check(not (WorldCache.snapshot().props as Array).is_empty(), "and the forest is there")
	_forget()
	check_eq(WorldCache.warm(), "file", "the good file written over it reads back")
	check(not WorldCache.install({"format": WorldCache.FORMAT, "config": WorldGen.config()}), "a file missing its pieces is refused")
	check(not WorldCache.install([1, 2]), "so is one that isn't a snapshot")
	_end()


func test_off_without_a_build_number_and_small_worlds_skip_it() -> void:
	_begin()
	WorldCache.force_enabled = false
	check(not WorldCache.enabled(), "local and CI builds (no build number) never use a file")
	WorldGen.configure(5, 1500.0, WorldGen.ISLAND)
	_forget()
	check_eq(WorldCache.warm(), "rolled", "rolled")
	check(not DirAccess.dir_exists_absolute(DIR), "and nothing written")
	WorldGen.reset()
	check_eq(WorldCache.warm(), "small", "Ashgrove builds as it always has")
	_end()


func test_only_the_newest_files_are_kept() -> void:
	_begin()
	DirAccess.make_dir_recursive_absolute(DIR)
	for i in WorldCache.KEEP + 2:
		var f := FileAccess.open("%s/old%d.bin" % [DIR, i], FileAccess.WRITE)
		f.store_string("x")
		f.close()
	WorldGen.configure(5, 1500.0, WorldGen.ISLAND)
	_forget()
	WorldCache.warm()
	var left := Array(DirAccess.get_files_at(DIR)).filter(func(n): return n.ends_with(".bin"))
	check_eq(left.size(), WorldCache.KEEP, "old worlds' files are cleared away")
	check(FileAccess.file_exists(WorldCache.path()), "the world just saved is one of them")
	_end()


func test_flora_draws_the_same_instances_without_the_flowers_plain_layout() -> void:
	_begin()
	WorldGen.configure(5, 1500.0, WorldGen.ISLAND)
	var all := Flora.layout(Flora.spots())
	var trimmed := Flora.layout(Flora.spots().filter(func(sp): return sp.kind != "flowers"))
	for l in Flora.LAYERS:
		if Flora.THINNED.has(l):
			check((trimmed[l] as Array).is_empty(), "%s: only flowers draw here (ranked_layout has them)" % l)
		else:
			check(trimmed[l] == all[l], "%s: the same instances as before" % l)
	_end()


## Drops every cache WorldCache fills, so the next warm() has to roll or read.
func _forget() -> void:
	BeachGen.reset()
	ResourceNodes.reset()
	Props._cache_key = []
	Flora._built_for = {}
	CoastDress._built_for = {}
	var cfg := WorldGen.config()
	WorldGen.configure(int(cfg.seed), float(cfg.size_m), int(cfg.gen_version)) # the layout and its node spots


func _wipe_dir() -> void:
	if not DirAccess.dir_exists_absolute(DIR):
		return
	for n in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute("%s/%s" % [DIR, n])
	DirAccess.remove_absolute(DIR)
