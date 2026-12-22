extends TestCase
## Basics 3, washing ashore fast: a big world's rolled data (node spots, beaches, forest,
## flora, coast dressing) is kept on disk per world and client build (WorldCache), so the
## second join reads it back instead of rolling it again. The file must give back exactly what
## the roll gives, and anything wrong with it must fall back to rolling.

const DIR := "user://test_world_cache"

## Seed 5's island as its one real roll left it (the file's bytes, what was in memory), so the
## other tests put the same file on disk instead of rolling a 1.5 km island again each (about
## 4.5 s apiece; qa follow-up from the unit-time PR, this file was the slowest at 56 s).
static var _kept := {}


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
	_landed()
	check(FileAccess.file_exists(WorldCache.path()), "the island is kept on disk")
	var rolled: Dictionary = _kept.snapshot
	var nodes: Array = _kept.nodes
	check(not (rolled.props as Array).is_empty() and not (rolled.flora as Array).is_empty(), "there is a forest and flora to keep")
	check(CoastPack.count(rolled.coast) > 0 and not (rolled.beaches as Array).is_empty(), "and beaches and a coast")
	_forget()
	check_eq(WorldCache.warm(), "file", "second visit reads the file")
	var read := WorldCache.snapshot()
	for k in ["node_spots", "beaches", "props", "flora", "coast", "node_layout", "flora_ranked"]:
		check(read[k] == rolled[k], "%s come back exactly as rolled" % k)
	check(ResourceNodes.all() == nodes, "the resource nodes stand where they did")
	check(NodeLayoutPack.is_packed(NodeParts.world_layout()), "the trees' and stones' parts come back packed")
	check(NodeLayoutPack.unpack(NodeParts.world_layout()) == NodeParts.layout(nodes), "and are the ones these nodes lay out")
	check(CoastPack.held() and CoastPack.world_parts() == CoastPack.unpack(rolled.coast), "the coast comes back packed, the one this island dressed")
	check(FloraRankPack.is_packed(FloraParts.world_ranked()), "the wildflowers come back packed")
	check(FloraRankPack.unpack(FloraParts.world_ranked()) == FloraParts.ranked_layout(FloraParts.spots()), "and are the ones these spots lay out")
	_end()


func test_the_islands_layout_comes_back_from_the_file() -> void:
	# World, generator v4 still lands fast: the layout (lakes, rivers, roads, every place) was
	# rolled on every landing before anything could be read, about 1.3 s on a 3 km v4 island.
	_begin()
	_landed()
	var rolled: Dictionary = _kept.snapshot.layout
	check(not rolled.is_empty() and (rolled.ruins as Array).size() > 0, "the file keeps the island's layout")
	WorldKeep.clear() # the unit runner keeps layouts in memory; a game never does
	_forget()
	check(not WorldGen.has_layout(), "forgotten")
	check_eq(WorldCache.warm(), "file", "second visit reads the file")
	check(WorldCache.layout_read, "and the layout came with it")
	check(WorldGen.layout_snapshot() == rolled, "the layout comes back exactly as rolled")
	check(WorldGen.node_spots() == _kept.snapshot.node_spots, "and the node spots with it")
	_end()


func test_the_cameras_solids_come_back_from_the_file() -> void:
	# Basics 3, the rest of the draw in about a second: WorldSolids took about 0.3 s of every
	# landing on a big island; now the second landing reads them back with the island.
	_begin()
	_landed()
	var built: Array = _kept.solids
	check(built.size() > 1000, "a big island has trees, walls and hulls for the camera (%d)" % built.size())
	var probe := Vector3(built[0].pos)
	var near_built := WorldSolids.near(probe, 12.0).size()
	_forget()
	check(not WorldSolids.is_built(), "forgotten")
	check_eq(WorldCache.warm(), "file", "second visit reads the file")
	check(WorldCache.solids_read, "and the solids came with it")
	check(WorldSolids.is_built(), "so nothing is left to build")
	check(WorldSolids.all() == built, "the solids come back exactly as built")
	check_eq(WorldSolids.near(probe, 12.0).size(), near_built, "and the camera finds the same ones near a spot")
	WorldSolids.reset()
	check(WorldSolids.all() == built, "and they are the very solids a fresh build gives")
	_end()


func test_an_update_to_the_solids_keeps_the_island_and_builds_them_once() -> void:
	_begin()
	_landed()
	var built: Array = _kept.solids
	# A file written by a build that made its solids another way (or before they were kept).
	for case in ["other", "none"]:
		var data: Dictionary = WorldCache.read_data(WorldCache.path())
		if case == "other":
			data.solids_id = "an-older-build"
			data.solids = [{"kind": "deco", "source": "stale", "pos": Vector3.ZERO, "reach": 1.0, "columns": []}]
		else:
			data.erase("solids_id")
			data.erase("solids")
		check(WorldCache.write_data(WorldCache.path(), data), "the edited file is written")
		_forget()
		check_eq(WorldCache.warm(), "file", "%s: the island itself is still read from the file" % case)
		check(not WorldCache.solids_read, "%s: but its solids are not taken" % case)
		check(WorldSolids.all() == built, "%s: they are built fresh, never the stale ones" % case)
		_forget()
		WorldCache.warm()
		check(WorldCache.solids_read, "%s: and written back, so the next landing reads them" % case)
	_end()


func test_the_resource_nodes_chunks_come_back_from_the_file() -> void:
	# Basics 3, the last second off the landing: NodeProps.build() spent about 0.2 s of every
	# landing on a 3 km island putting 79k parts into their chunks' buffers. The second landing
	# reads the buffers back with the island and draws exactly what a fresh build draws.
	_begin()
	_landed()
	var planned: Dictionary = _kept.plan
	check(NodeProps.plan_fits(planned, NodeParts.world_layout()), "the plan fits the island's parts")
	_forget()
	check(not NodeProps.plan_fits(NodeProps._world_plan, NodeParts.world_layout()), "forgotten")
	check_eq(WorldCache.warm(), "file", "second visit reads the file")
	check(WorldCache.chunks_read, "and the chunks came with it")
	check(NodeProps.world_plan() == planned, "the chunks come back exactly as planned")
	check(NodeProps.chunk_plan(NodeParts.world_layout()) == planned, "and they are the very chunks a fresh plan gives")
	var root := NodeProps.build()
	var fresh := NodeProps.build(ResourceNodes.all())
	for l in NodeProps.LAYERS:
		var a := root.get_node(l).get_children()
		var b := fresh.get_node(l).get_children()
		check_eq(a.size(), b.size(), "%s: as many chunks as a fresh build" % l)
		for i in mini(a.size(), b.size()):
			var ma := a[i] as MultiMeshInstance3D
			var mb := b[i] as MultiMeshInstance3D
			check(ma.name == mb.name and ma.position == mb.position and ma.visible == mb.visible, "%s/%s: the same chunk" % [l, ma.name])
			check(ma.multimesh.buffer == mb.multimesh.buffer, "%s/%s: the same parts in the same slots" % [l, ma.name])
	root.free()
	fresh.free()
	_end()


func test_a_file_without_the_chunks_keeps_the_island_and_adds_them_once() -> void:
	_begin()
	_landed()
	var planned: Dictionary = _kept.plan
	for case in ["none", "short"]:
		var data: Dictionary = WorldCache.read_data(WorldCache.path())
		if case == "none":
			data.erase("node_chunks") # a file from before the chunks were kept
		else:
			var l: String = NodeProps.LAYERS[0]
			(data.node_chunks.layers[l].bufs as Array).pop_back() # cut short: never drawn from
		check(WorldCache.write_data(WorldCache.path(), data), "the edited file is written")
		_forget()
		check_eq(WorldCache.warm(), "file", "%s: the island itself is still read from the file" % case)
		check(WorldCache.solids_read, "%s: and its solids" % case)
		check(not WorldCache.chunks_read, "%s: but not those chunks" % case)
		check(NodeProps.world_plan() == planned, "%s: they are planned fresh" % case)
		_forget()
		WorldCache.warm()
		check(WorldCache.chunks_read, "%s: and written back, so the next landing reads them" % case)
	_end()


func test_a_different_world_never_reads_another_ones_file() -> void:
	_begin()
	_landed()
	var first := WorldCache.path()
	WorldGen.configure(6, 1500.0, WorldGen.ISLAND)
	check(WorldCache.path() != first, "another seed has its own file")
	WorldGen.configure(5, 1500.0, WorldGen.ISLAND)
	var data: Dictionary = WorldCache.read_data(first)
	WorldGen.configure(6, 1500.0, WorldGen.ISLAND)
	check(not WorldCache.install(data), "seed 5's data is refused on seed 6")
	_end()


func test_a_broken_file_is_ignored_and_rolled_again() -> void:
	_begin()
	_landed()
	# The island stays in memory, so the roll below only re-reads its caches (a cold roll is
	# _landed()'s first visit); what matters here is that the garbage is never taken for a world.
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
	WorldCache.force_enabled = true
	_landed() # in memory without a roll of its own (see the broken file's test)
	_wipe_dir()
	WorldCache.force_enabled = false
	check_eq(WorldCache.warm(), "rolled", "rolled")
	check(not DirAccess.dir_exists_absolute(DIR), "and nothing written")
	WorldGen.reset()
	check_eq(WorldCache.warm(), "small", "Ashgrove builds as it always has")
	_end()


## Landing never waits for the file: warm() hands it to a thread, and the file it writes is the
## one save_file() writes, whatever the game changes in memory meanwhile, for the world that was
## in force then, even when the next one already is.
func test_the_file_is_written_after_you_land() -> void:
	_begin()
	_landed()
	_wipe_dir()
	var p := WorldCache.path()
	var nodes: Array = WorldGen.node_spots()
	var first: Variant = nodes[0]
	check_eq(WorldCache.warm(), "rolled", "no file: rolled")
	check(WorldCache._saving != null, "and its file is still being written, off the landing")
	nodes[0] = null # the game touching its data straight after landing...
	WorldGen.configure(6, 1500.0, WorldGen.ISLAND) # ...and moving on to another island
	WorldCache.finish_save()
	nodes[0] = first
	check(WorldCache._saving == null, "finish_save() waits for it")
	check(FileAccess.get_file_as_bytes(p) == _kept.bytes, "whole, under its own world's name, as it was at the landing")
	check(not FileAccess.file_exists(p + ".part"), "with nothing half-written left beside it")
	# Closing the game waits for it too (the window's own signal; the test run has no window).
	_landed()
	_wipe_dir()
	var root := Node.new()
	WorldCache._finish_on_close(root)
	WorldCache._finish_on_close(root)
	WorldCache.warm()
	root.tree_exiting.emit()
	check(WorldCache._saving == null and FileAccess.file_exists(p), "quitting straight after landing keeps the file")
	root.free()
	_end()


func test_only_the_newest_files_are_kept() -> void:
	_begin()
	DirAccess.make_dir_recursive_absolute(DIR)
	for i in WorldCache.KEEP + 2:
		var f := FileAccess.open("%s/old%d.bin" % [DIR, i], FileAccess.WRITE)
		f.store_string("x")
		f.close()
	# The file mtimes are whole seconds: the world saved next must be newer than the old ones.
	OS.delay_msec(1010 - int(Time.get_unix_time_from_system() * 1000.0) % 1000)
	_landed()
	check(WorldCache.save_file(), "saving the world")
	var left := Array(DirAccess.get_files_at(DIR)).filter(func(n): return n.ends_with(".bin"))
	check_eq(left.size(), WorldCache.KEEP, "old worlds' files are cleared away")
	check(FileAccess.file_exists(WorldCache.path()), "the world just saved is one of them")
	_end()


func test_flora_draws_the_same_instances_without_the_flowers_plain_layout() -> void:
	_begin()
	WorldGen.configure(5, 1500.0, WorldGen.ISLAND)
	var all := FloraParts.layout(FloraParts.spots())
	var trimmed := FloraParts.layout(FloraParts.spots().filter(func(sp): return sp.kind != "flowers"))
	for l in FloraParts.LAYERS:
		if FloraParts.THINNED.has(l):
			check((trimmed[l] as Array).is_empty(), "%s: only flowers draw here (ranked_layout has them)" % l)
		else:
			check(trimmed[l] == all[l], "%s: the same instances as before" % l)
	_end()


func test_an_update_that_leaves_the_rolls_alone_keeps_the_island() -> void:
	# Weekly review 2026-12-04: the key used to hold the build number, so every update threw
	# the island away. Now it holds only the world and the code that rolls it.
	_begin()
	WorldGen.configure(5, 1500.0, WorldGen.ISLAND)
	var id := WorldCache.rolls_id()
	check(not id.is_empty() and not id.begins_with("build-"), "running from source, the rolls id is a hash of the code")
	check_eq(id, WorldCache.sources_hash(), "and it is the sources' hash")
	check_eq(WorldCache.key(), ("%s|%s|%d" % [JSON.stringify(WorldGen.config(), "", true), id, WorldCache.FORMAT]).md5_text(),
		"the key is the world, the rolling code and the format: no build number in it")
	check(not FileAccess.file_exists(WorldCache.ROLLS_FILE), "nothing baked into a source checkout")
	_end()


func test_every_script_the_rolls_reach_is_hashed() -> void:
	var src := WorldCache.sources()
	check(not src.is_empty(), "the sources can be read from a checkout")
	var named := {}
	for c in ProjectSettings.get_global_class_list():
		named[String(c["class"])] = String(c["path"])
	for r in WorldCache.ROOTS:
		check(src.has(named[r]), "%s rolls what goes in the file, so it is hashed" % r)
	# What the roots lean on, by name or by preload, a few steps down.
	for c in ["Terrain", "IslandGen", "Palette", "WorldDefaults", "NodeParts"]:
		check(src.has(named[c]), "%s (reached from the roots) is hashed" % c)
	# GameConfig (the protocol number, tick rate, ports) rolls nothing: a protocol day keeps
	# everyone's island (client follow-up from #326; Ashgrove's numbers are in WorldDefaults).
	check(not src.has(named["GameConfig"]), "GameConfig is not island-rolling code")
	# Nor does the drawing: Flora's build lives apart from its roll (FloraParts), so a shader,
	# chunking, ruin or sound change keeps everyone's island (client follow-up from #326).
	for c in ["Flora", "Chunks", "Emberlight", "SurfaceTex", "RuinKit", "FieldWalls", "CountryDressing", "MillSails", "Sfx", "NodeProps"]:
		check(not src.has(named[c]), "%s draws, it rolls nothing: not hashed" % c)
	# And the closure is closed: every script any hashed one names or preloads is hashed too.
	var loads := RegEx.create_from_string("load\\(\\s*\"(res://[^\"]+\\.gd)\"")
	var words := RegEx.create_from_string("[A-Za-z_][A-Za-z0-9_]*")
	var missing := []
	for p in src:
		var code := WorldCache._no_comments(FileAccess.get_file_as_string(p))
		for m in loads.search_all(code):
			if not src.has(m.get_string(1)):
				missing.append("%s preloads %s" % [p, m.get_string(1)])
		for m in words.search_all(code):
			var w := m.get_string()
			if named.has(w) and not src.has(named[w]):
				missing.append("%s uses %s" % [p, w])
	check(missing.is_empty(), "nothing a hashed script uses is left out: %s" % [missing])
	# It stays narrow enough to be worth it: the server, the UI and the fight don't roll islands.
	for p in src:
		check(not p.begins_with("res://server/") and not p.begins_with("res://client/"), "%s is not island-rolling code" % p)


func test_any_change_to_a_rolling_script_is_a_new_key() -> void:
	var src := WorldCache.sources()
	var base := WorldCache.sources_hash()
	check_eq(base, WorldCache.sources_hash(), "the hash is steady")
	var target := "res://shared/terrain.gd"
	check(src.has(target), "Terrain is one of them")
	var edited := func(p: String) -> String:
		var t := FileAccess.get_file_as_string(p)
		return t + "\n# a comment\n" if p == target else t
	check(WorldCache.sources_hash(edited) != base, "even a comment in a rolling script makes a new key (errs safe)")
	var unrelated := func(p: String) -> String:
		var t := FileAccess.get_file_as_string(p)
		return t + "\n" if p == "res://client/hand_bar_view.gd" else t
	check_eq(WorldCache.sources_hash(unrelated), base, "a change outside the rolling code keeps the key")
	var pulls_in := func(p: String) -> String:
		var t := FileAccess.get_file_as_string(p)
		return t + "\nstatic func _x() -> void:\n\tHandBarView\n" if p == target else t
	check(WorldCache.sources(pulls_in).has("res://client/hand_bar_view.gd"), "a new dependency is followed without listing it")
	var unreadable := func(p: String) -> String:
		return "" if p == target else FileAccess.get_file_as_string(p)
	check_eq(WorldCache.sources_hash(unreadable), "", "a source that can't be read gives no hash")


func test_an_exported_build_reads_the_baked_id() -> void:
	check(WorldCache.bake(), "bake writes the hash")
	var baked := FileAccess.get_file_as_string(WorldCache.ROLLS_FILE).strip_edges().split("\n")
	check_eq(baked[0], WorldCache.sources_hash(), "the baked id is the sources' hash")
	check_eq(baked[1], WorldCache.sources_hash(Callable(), WorldCache.SOLIDS_ROOTS), "and the second line is the solids' hash")
	check_eq(WorldCache.solids_id(), baked[1], "which an exported build reads as the solids' id")
	var f := FileAccess.open(WorldCache.ROLLS_FILE, FileAccess.WRITE)
	f.store_line("baked-in-ci")
	f.close()
	check_eq(WorldCache.rolls_id(), "baked-in-ci", "an exported build reads the baked id (it can't read its sources)")
	check_eq(WorldCache.solids_id(), WorldCache.sources_hash(Callable(), WorldCache.SOLIDS_ROOTS), "a file baked before the solids had a line: their id is worked out, never the rolls' line")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(WorldCache.ROLLS_FILE))
	check(not FileAccess.file_exists(WorldCache.ROLLS_FILE), "the scratch bake is cleaned up")


func test_the_file_is_in_pieces_and_reads_back_quicker() -> void:
	# Basics 3, a return landing: Godot's compressed file decompressed a 3 km island's 40 MB in
	# 4 KB blocks, about 280 ms of every landing; one zstd frame (2026-12-15) was about 100 ms
	# decompressed and decoded on one thread; a frame a piece is read side by side on every core.
	_begin()
	_landed()
	var p := WorldCache.path()
	var head := FileAccess.get_file_as_bytes(p).slice(0, 4)
	check(head == WorldCache.MAGIC.to_ascii_buffer(), "a new file is written piece by piece")
	var rolled: Dictionary = _kept.snapshot
	var read: Dictionary = WorldCache.read_data(p)
	check(not WorldCache.read_old, "and read as one")
	check_eq(read.size(), rolled.size(), "every piece is in it")
	for k in rolled:
		check(read.get(k) == rolled[k], "%s comes back exactly" % k)
	# The same snapshot in both older wrappings, timed against the new one.
	var old_p := "%s/old_wrapping.bin" % DIR
	var f := FileAccess.open_compressed(old_p, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	f.store_var(read, false)
	f.close()
	var frame_p := "%s/one_frame.bin" % DIR
	_write_one_frame(frame_p, read)
	var old_us := 1 << 62
	var frame_us := 1 << 62
	var new_us := 1 << 62
	for i in 3:
		var t := Time.get_ticks_usec()
		WorldCache.read_data(old_p)
		old_us = mini(old_us, Time.get_ticks_usec() - t)
		t = Time.get_ticks_usec()
		WorldCache.read_data(frame_p)
		frame_us = mini(frame_us, Time.get_ticks_usec() - t)
		t = Time.get_ticks_usec()
		WorldCache.read_data(p)
		new_us = mini(new_us, Time.get_ticks_usec() - t)
	# Only printed against one frame: on a one- or two-core runner the pieces can't spread out,
	# and a timing check there would flake. The side-by-side gain is measured in the devlog.
	print("  world file read: old wrapping %.1f ms, one frame %.1f ms, in pieces %.1f ms (%d cores)" % [old_us / 1000.0, frame_us / 1000.0, new_us / 1000.0, OS.get_processor_count()])
	check(new_us < old_us, "the pieces read quicker than the old blocks")
	check(FileAccess.get_file_as_bytes(p).size() <= FileAccess.get_file_as_bytes(old_p).size(), "and the file is no bigger")
	_end()


func test_the_pieces_go_slowest_to_decode_first() -> void:
	# The Arrays of Dictionaries (the forest, flora, node spots and beaches) decode slowest, so
	# they lead the file and start first on the worker threads; the rest follow biggest first.
	_begin()
	_landed()
	var f := FileAccess.open(WorldCache.path(), FileAccess.READ)
	f.get_buffer(4)
	var n := f.get_32()
	var order: Array = []
	var plain_sizes: Array = []
	for i in n:
		order.append(f.get_buffer(f.get_32()).get_string_from_utf8())
		plain_sizes.append(f.get_64())
		f.get_buffer(f.get_64())
	f.close()
	var rolled: Dictionary = _kept.snapshot
	check_eq(order.size(), rolled.size(), "a piece for every part of the snapshot")
	var arrays := 0
	for k in order:
		if rolled[k] is Array:
			arrays += 1
	for i in order.size():
		check((rolled[order[i]] is Array) == (i < arrays), "%s: the Arrays of Dictionaries come first" % order[i])
	for i in range(1, order.size()):
		if (i < arrays) == (i - 1 < arrays):
			check(plain_sizes[i] <= plain_sizes[i - 1], "%s: then biggest first" % order[i])
	_end()


func test_a_file_in_one_frame_keeps_the_island_and_is_rewritten_once() -> void:
	# Every file written from 2026-12-15 to 2026-12-17 is one frame: it must still be read (never
	# rolled again), then written in pieces so the next landing reads side by side.
	_begin()
	_landed()
	var p := WorldCache.path()
	var data: Dictionary = WorldCache.read_data(p)
	_write_one_frame(p, data)
	_forget()
	check_eq(WorldCache.warm(), "file", "a one-frame file is still read, the island not rolled")
	check(WorldCache.solids_read and WorldCache.chunks_read and WorldCache.terrain_read, "every piece in it is taken")
	var rolled: Dictionary = _kept.snapshot
	for k in rolled:
		check(WorldCache.snapshot()[k] == rolled[k], "%s as rolled" % k)
	WorldCache.finish_save()
	check(FileAccess.get_file_as_bytes(p).slice(0, 4) == WorldCache.MAGIC.to_ascii_buffer(), "and the file is rewritten in pieces")
	_forget()
	check_eq(WorldCache.warm(), "file", "the rewritten file reads back")
	check(not WorldCache.read_old, "in the new wrapping")
	_end()


func test_a_file_in_the_old_wrapping_keeps_the_island_and_is_rewritten_once() -> void:
	# Every player's file before 2026-12-15 is Godot's compressed file: it must still be read
	# (never rolled again, about 9 s), then written in the new wrapping so the next landing is
	# the quick one.
	_begin()
	_landed()
	var p := WorldCache.path()
	var data: Dictionary = WorldCache.read_data(p)
	var f := FileAccess.open_compressed(p, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	f.store_var(data, false)
	f.close()
	_forget()
	check_eq(WorldCache.warm(), "file", "an old file is still read, the island not rolled")
	check(WorldCache.solids_read and WorldCache.chunks_read, "every piece in it is taken")
	var rolled: Dictionary = _kept.snapshot
	for k in ["node_spots", "beaches", "props", "flora", "coast", "node_layout", "flora_ranked"]:
		check(WorldCache.snapshot()[k] == rolled[k], "%s as rolled" % k)
	WorldCache.finish_save()
	check(FileAccess.get_file_as_bytes(p).slice(0, 4) == WorldCache.MAGIC.to_ascii_buffer(), "and the file is rewritten in pieces")
	_forget()
	check_eq(WorldCache.warm(), "file", "the rewritten file reads back")
	check(not WorldCache.read_old, "in the new wrapping")
	_end()


func test_a_cut_short_or_broken_file_is_ignored() -> void:
	_begin()
	_landed()
	var p := WorldCache.path()
	var bytes := FileAccess.get_file_as_bytes(p)
	for case in ["cut", "size", "count", "none", "after", "name", "frame"]:
		var f := FileAccess.open(p, FileAccess.WRITE)
		f.store_buffer(bytes.slice(0, 4))
		match case:
			"cut":
				f.store_buffer(bytes.slice(4, bytes.size() / 2)) # a write cut off halfway
			"size":
				f.store_64(1 << 40) # a size no island has, where the count and first name go
				f.store_buffer(bytes.slice(12))
			"count":
				f.store_32(WorldCache.MAX_PIECES + 1)
				f.store_buffer(bytes.slice(8))
			"none":
				f.store_32(0)
			"after":
				f.store_buffer(bytes.slice(4))
				f.store_32(7) # something after the last piece
			"name":
				f.store_32(1)
				f.store_32(WorldCache.MAX_KEY + 1)
				f.store_buffer(bytes.slice(12))
			"frame":
				# the first piece's plain size one bigger than its frame holds
				var name_len := bytes.decode_u32(8)
				var at := 12 + name_len
				var edited := bytes.slice(4)
				edited.encode_u64(at - 4, bytes.decode_u64(at) + 1)
				f.store_buffer(edited)
		f.close()
		check(WorldCache.read_data(p) == null, "%s: nothing is read" % case)
		check(not WorldCache.load_file(), "%s: and no world is taken from it" % case)
	_end()


## `data` in the wrapping of 2026-12-15: MAGIC_ONE_FRAME, its plain size and one zstd frame.
func _write_one_frame(p: String, data: Dictionary) -> void:
	var plain := var_to_bytes(data)
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_buffer(WorldCache.MAGIC_ONE_FRAME.to_ascii_buffer())
	f.store_64(plain.size())
	f.store_buffer(plain.compress(FileAccess.COMPRESSION_ZSTD))
	f.close()


func test_the_walls_you_walk_round_come_back_from_the_file() -> void:
	# Basics 3, the rest of the draw: MoveSolids.all() walked every ruin part on every return
	# landing (about 0.3 s on a 3 km v4 island). Now the ruins' walls and the nodes' trunks come
	# back with the island, and stop a body exactly where freshly worked-out ones do.
	_begin()
	_landed()
	var moves: Dictionary = _kept.moves
	var ruins: Array = _kept.ruins
	check(ruins.size() > 100, "a big island's ruins have walls (%d)" % ruins.size())
	check(_kept.move_nodes.size() > 100, "and its trees and stones have trunks and rocks (%d)" % _kept.move_nodes.size())
	check(MoveSolids.is_packed(moves), "the file keeps them packed")
	_forget()
	check_eq(WorldCache.warm(), "file", "second visit reads the file")
	check(WorldCache.moves_read, "and the movement solids came with it")
	# Pushed out of a wall the same way: probe at a few walls' middles (before anything else
	# asks, so these are made from the file cell by cell).
	var probes := []
	for i in range(0, ruins.size(), maxi(1, ruins.size() / 12)):
		var c: Vector2 = ruins[i].c
		probes.append(Vector3(c.x, float(ruins[i].y0) + 0.1, c.y))
	var read_out := probes.map(func(q): return MoveSolids.push_out(q))
	check(MoveSolids.ruin_solids() == ruins, "the ruins' walls come back exactly as worked out")
	check(MoveSolids.node_solids() == _kept.move_nodes, "and the nodes' trunks and rocks")
	var read_all := MoveSolids.all().duplicate(true)
	# Worked out afresh, with nothing kept: the very same solids, and the same push-outs.
	var keep := WorldKeep.worlds
	WorldKeep.worlds = 0
	MoveSolids.reset_world()
	check(MoveSolids.world_plan() == moves, "a fresh working-out gives the very solids the file held")
	check(MoveSolids.all() == read_all, "and all() joins them the same way")
	check(probes.map(func(q): return MoveSolids.push_out(q)) == read_out, "and a body is stopped at the same spots")
	WorldKeep.worlds = keep
	_end()


func test_a_file_without_the_movement_solids_keeps_the_island_and_adds_them_once() -> void:
	_begin()
	_landed()
	var moves: Dictionary = _kept.moves
	for case in ["none", "broken"]:
		var data: Dictionary = WorldCache.read_data(WorldCache.path())
		if case == "none":
			data.erase("move_solids") # a file from before they were kept
		else:
			data.move_solids = {"ruins": "not a list"}
		check(WorldCache.write_data(WorldCache.path(), data), "the edited file is written")
		_forget()
		check_eq(WorldCache.warm(), "file", "%s: the island itself is still read from the file" % case)
		check(WorldCache.solids_read, "%s: and the camera's solids" % case)
		check(not WorldCache.moves_read, "%s: but not the movement solids" % case)
		check(MoveSolids.world_plan() == moves, "%s: they are worked out fresh" % case)
		_forget()
		WorldCache.warm()
		check(WorldCache.moves_read, "%s: and written back, so the next landing reads them" % case)
	_end()


func test_a_file_with_the_solids_unpacked_keeps_them_and_packs_them_once() -> void:
	# Basics 3, a quicker return landing: the solids are kept as flat packed arrays since
	# 2026-12-15. A file from before holds them as an Array of Dictionaries: still taken (the
	# camera's solids are the same), and written back packed once.
	_begin()
	_landed()
	var built: Array = _kept.solids
	var data: Dictionary = WorldCache.read_data(WorldCache.path())
	check(data.solids is Dictionary and data.solids.pos is PackedVector3Array, "the file keeps the solids packed")
	data.solids = built.duplicate(true)
	check(WorldCache.write_data(WorldCache.path(), data), "a file from before is written")
	_forget()
	check_eq(WorldCache.warm(), "file", "the island is read from it")
	check(WorldCache.solids_read and WorldCache.solids_old, "with its solids, in the older shape")
	check(WorldSolids.all() == built, "the very solids built")
	_forget()
	check_eq(WorldCache.warm(), "file", "the next landing reads it again")
	check(WorldCache.solids_read and not WorldCache.solids_old, "packed now: it was written back once")
	check(WorldSolids.all() == built, "and the solids are still the very ones built")
	_end()

func test_a_file_with_the_nodes_layout_unpacked_keeps_it_and_packs_it_once() -> void:
	# Basics 3, a quicker return landing: the resource nodes' layout is kept as flat packed
	# arrays since 2026-12-16 (NodeLayoutPack). A file from before holds it as {layers, slots}:
	# still taken (the island isn't rolled again), and written back packed once.
	_begin()
	_landed()
	var plain := NodeParts.layout(_kept.nodes)
	var data: Dictionary = WorldCache.read_data(WorldCache.path())
	check(NodeLayoutPack.packed_ok(data.node_layout), "the file keeps the nodes' layout packed")
	data.node_layout = plain.duplicate(true)
	check(WorldCache.write_data(WorldCache.path(), data), "a file from before is written")
	_forget()
	check_eq(WorldCache.warm(), "file", "the island is read from it")
	check(WorldCache.layout_old and not NodeLayoutPack.is_packed(NodeParts.world_layout()), "with the nodes' layout in the older shape")
	check(NodeParts.world_layout() == plain, "the very layout laid out")
	_forget()
	check_eq(WorldCache.warm(), "file", "the next landing reads it again")
	check(not WorldCache.layout_old and NodeLayoutPack.is_packed(NodeParts.world_layout()), "packed now: it was written back once")
	check(NodeLayoutPack.unpack(NodeParts.world_layout()) == plain, "and it is still the very layout")
	# A broken packed layout is never taken: the parts are laid out again from the nodes.
	data = WorldCache.read_data(WorldCache.path())
	(data.node_layout as Dictionary).erase("starts")
	check(WorldCache.write_data(WorldCache.path(), data), "a broken file is written")
	_forget()
	check_eq(WorldCache.warm(), "file", "the island is still read from it")
	check(WorldCache.layout_old, "but its broken layout is not taken")
	check(NodeParts.world_layout() == plain, "the parts are laid out again, the same")
	_end()


func test_a_file_with_the_coast_and_flowers_unpacked_keeps_them_and_packs_them_once() -> void:
	# Basics 3, a quicker return landing: the coast's dressing (CoastPack) and the wildflowers'
	# ranked layout (FloraRankPack) are kept as flat arrays since 2026-12-16. A file from before
	# holds them plain: still taken (the island isn't rolled again), and written back packed once.
	_begin()
	_landed()
	var coast := CoastPack.unpack(_kept.snapshot.coast) # as CoastDress rolled it
	var ranked := FloraParts.ranked_layout(FloraParts.spots())
	var data: Dictionary = WorldCache.read_data(WorldCache.path())
	check(CoastPack.packed_ok(data.coast) and FloraRankPack.packed_ok(data.flora_ranked), "the file keeps both packed")
	data.coast = coast.duplicate(true)
	data.flora_ranked = ranked.duplicate(true)
	check(WorldCache.write_data(WorldCache.path(), data), "a file from before is written")
	_forget()
	check_eq(WorldCache.warm(), "file", "the island is read from it")
	check(WorldCache.coast_old and WorldCache.ranked_old, "with both in the older shape")
	check(WorldCache.flora_read, "the flora's chunk plan still fits the plain wildflowers")
	check(BeachProps.parts().slice(BeachProps.landing_parts().size()) == coast, "the very coast")
	check(FloraParts.world_ranked() == ranked, "and the very wildflowers")
	_forget()
	check_eq(WorldCache.warm(), "file", "the next landing reads it again")
	check(not WorldCache.coast_old and not WorldCache.ranked_old, "packed now: written back once")
	check(CoastPack.held() and CoastPack.world_parts() == coast, "and it is still the very coast")
	check(WorldCache.flora_read, "and the flora's chunk plan fits the packed wildflowers")
	check(FloraRankPack.unpack(FloraParts.world_ranked()) == ranked, "and still the very wildflowers")
	# A broken packed one is never taken: each is rolled again, the same.
	for what in ["coast", "flora_ranked"]:
		data = WorldCache.read_data(WorldCache.path())
		if what == "coast":
			(data.coast as Dictionary).erase("colors")
		else:
			var lays: Dictionary = data.flora_ranked.layers
			(lays[lays.keys()[0]] as Dictionary).ranks = PackedFloat64Array([0.5])
		check(WorldCache.write_data(WorldCache.path(), data), "%s: a broken file is written" % what)
		_forget()
		check_eq(WorldCache.warm(), "file", "%s: the island is still read from it" % what)
		if what == "coast":
			check(WorldCache.coast_old and not CoastPack.held(), "coast: the broken one is not taken")
			check(BeachProps.parts().slice(BeachProps.landing_parts().size()) == coast, "coast: dressed again, the same")
		else:
			check(WorldCache.ranked_old, "flora_ranked: the broken one is not taken")
			check(FloraRankPack.unpack(FloraParts.world_ranked()) == ranked, "flora_ranked: laid out again, the same")
	_end()


func test_the_beaches_draw_the_same_from_a_packed_coast() -> void:
	# BeachProps draws the coast straight from the file's packed arrays: every chunk must hold
	# the very instances, in the very slots, that the plain parts gave.
	_begin()
	_landed()
	check(CoastPack.held(), "the coast came packed from the file")
	var packed_root := BeachProps.build()
	var plain := CoastPack.world_parts()
	CoastPack.reset()
	CoastDress._parts = plain # as CoastDress rolled it (the island's first landing)
	CoastDress._built_for = WorldGen.config()
	var plain_root := BeachProps.build()
	var compared := 0
	for layer in plain_root.get_children():
		var other := packed_root.get_node_or_null(NodePath(layer.name))
		check(other != null and other.get_child_count() == layer.get_child_count(), "%s: as many chunks" % layer.name)
		if other == null:
			continue
		for c in layer.get_children():
			var o := other.get_node_or_null(NodePath(c.name)) as MultiMeshInstance3D
			check(o != null and o.multimesh.buffer == (c as MultiMeshInstance3D).multimesh.buffer, "%s/%s: the same instances" % [layer.name, c.name])
			compared += 1
	check(compared > 10, "there are beach chunks to compare (%d)" % compared)
	packed_root.free()
	plain_root.free()
	_end()


func test_the_beaches_chunks_come_back_from_the_file() -> void:
	# Basics 3, the rest of a return landing: BeachProps.build sorted about 20,000 beach and coast
	# parts into chunks and filled their buffers on every landing (40 to 53 ms on a 3 km island).
	# Now the chunks' buffers come back with the island, the very ones a fresh roll fills.
	_begin()
	_landed()
	_forget()
	check_eq(WorldCache.warm(), "file", "a return landing reads the file")
	check(WorldCache.beach_read and CoastPack.held(), "the beaches' chunks came with the island")
	var read := BeachProps.world_plan()
	BeachProps.reset_world_plan()
	var fresh := BeachProps.chunk_plan() # from the file's packed coast
	check(read == fresh, "the very buffers a fresh plan fills")
	var plain := CoastPack.world_parts()
	CoastPack.reset()
	CoastDress._parts = plain # as CoastDress rolled it (the island's first landing)
	CoastDress._built_for = WorldGen.config()
	check(BeachProps.chunk_plan() == read, "and the very ones the plain coast fills")
	var n := 0
	var layers := 0
	for l in BeachProps.LAYERS:
		var p: Dictionary = read.layers[l]
		n += Chunks.plan_count(p)
		layers += 0 if (p.keys as Array).is_empty() else 1
	check_eq(n, BeachProps.parts().size(), "every beach and coast part, once")
	check(layers >= 6, "on most of the beach layers (%d)" % layers)
	# Drawn from the plan: every chunk holds its buffer, where the plan says.
	_forget()
	check_eq(WorldCache.warm(), "file", "the next landing reads the file")
	var root := BeachProps.build()
	var plan := BeachProps.world_plan()
	var chunks := 0
	for l in BeachProps.LAYERS:
		var p: Dictionary = plan.layers[l]
		var node := root.get_node_or_null(NodePath(l))
		check_eq(node != null, not (p.keys as Array).is_empty(), "%s: a layer exactly when it has parts" % l)
		if node == null:
			continue
		check_eq(node.get_child_count(), (p.keys as Array).size(), "%s: a chunk a key" % l)
		for i in (p.keys as Array).size():
			var k: Vector2i = p.keys[i]
			var c := node.get_node_or_null("c%d_%d" % [k.x, k.y]) as MultiMeshInstance3D
			check(c != null and c.multimesh.instance_count * 16 == (p.bufs[i] as PackedFloat32Array).size(), "%s/%s: its instances" % [l, k])
			if c != null:
				check(c.position == Chunks.centre(k, BeachProps.CHUNK), "%s/%s: at its centre" % [l, k])
				check_eq(c.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, BeachProps.NO_SHADOW.has(l), "%s: shadows as before" % l)
			chunks += 1
	check(chunks > 10, "there are beach chunks (%d)" % chunks)
	root.free()
	_end()


func test_a_file_without_the_beaches_chunks_keeps_the_island_and_adds_them_once() -> void:
	_begin()
	_landed()
	var plan := BeachProps.world_plan().duplicate(true)
	for case in ["none", "broken", "empty"]:
		var data: Dictionary = WorldCache.read_data(WorldCache.path())
		if case == "none":
			data.erase("beach_chunks") # a file from before they were kept
		elif case == "broken":
			var lay: Dictionary = data.beach_chunks.layers
			(lay[BeachProps.LAYERS[0]] as Dictionary).bufs = [PackedFloat32Array([1.0, 2.0])]
		else:
			for l in BeachProps.LAYERS:
				data.beach_chunks.layers[l] = {"keys": [], "bufs": []} # an island with no beaches drawn
		check(WorldCache.write_data(WorldCache.path(), data), "%s: the edited file is written" % case)
		_forget()
		check_eq(WorldCache.warm(), "file", "%s: the island itself is still read from the file" % case)
		check(WorldCache.moves_read, "%s: and the rest of its plans" % case)
		check(not WorldCache.beach_read, "%s: but not the beaches' chunks" % case)
		check(BeachProps.world_plan() == plan, "%s: they are planned fresh, the same" % case)
		_forget()
		WorldCache.warm()
		check(WorldCache.beach_read, "%s: and written back, so the next landing reads them" % case)
	_end()


func test_the_grounds_first_chunks_come_back_from_the_file() -> void:
	# Basics 3, the terrain's first chunks on a return landing: TerrainStream.make worked out the
	# chunks round the spawn on every landing (200 to 340 ms on a 3 km island). Now their finished
	# surfaces come back with the island, the very ones a fresh plan works out.
	_begin()
	_landed()
	_forget()
	check_eq(WorldCache.warm(), "file", "a return landing reads the file")
	check(WorldCache.terrain_read, "the ground's first chunks came with the island")
	var read := TerrainStream.world_plan()
	check((read.cells as Array).size() >= 12, "a landing's worth of them (%d)" % (read.cells as Array).size())
	TerrainStream.reset_world_plan()
	check(TerrainStream.world_plan() == read, "the very surfaces a fresh plan works out")
	_end()


func test_a_file_without_the_grounds_first_chunks_keeps_the_island_and_adds_them_once() -> void:
	_begin()
	_landed()
	var plan := TerrainStream.world_plan().duplicate(true)
	for case in ["none", "broken"]:
		var data: Dictionary = WorldCache.read_data(WorldCache.path())
		if case == "none":
			data.erase("terrain_start") # a file from before they were kept
		else:
			(data.terrain_start.arrays[0] as Array)[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ONE])
		check(WorldCache.write_data(WorldCache.path(), data), "%s: the edited file is written" % case)
		_forget()
		check_eq(WorldCache.warm(), "file", "%s: the island itself is still read from the file" % case)
		check(WorldCache.beach_read, "%s: and the rest of its plans" % case)
		check(not WorldCache.terrain_read, "%s: but not the ground's first chunks" % case)
		check(TerrainStream.world_plan() == plan, "%s: they are worked out fresh, the same" % case)
		_forget()
		WorldCache.warm()
		check(WorldCache.terrain_read, "%s: and written back, so the next landing reads them" % case)
	_end()


## Seed 5's 1.5 km island on disk (this world's file) and in memory. The first call rolls it
## (and checks that a first visit rolls and saves); later calls write the same bytes back and
## read them, which is what a second landing does.
func _landed() -> void:
	WorldGen.configure(5, 1500.0, WorldGen.ISLAND)
	_forget()
	if _kept.is_empty():
		check_eq(WorldCache.warm(), "rolled", "first visit rolls the island")
		WorldCache.finish_save()
		check(FileAccess.file_exists(WorldCache.path()), "and keeps it on disk")
		_kept = {
			"bytes": FileAccess.get_file_as_bytes(WorldCache.path()),
			"snapshot": WorldCache.snapshot().duplicate(true),
			"nodes": ResourceNodes.all().duplicate(true),
			"solids": WorldSolids.all().duplicate(true),
			"plan": NodeProps.world_plan().duplicate(true),
			"moves": MoveSolids.world_plan().duplicate(true),
			"ruins": MoveSolids.ruin_solids().duplicate(true),
			"move_nodes": MoveSolids.node_solids().duplicate(true),
		}
		return
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open(WorldCache.path(), FileAccess.WRITE)
	f.store_buffer(_kept.bytes)
	f.close()
	check_eq(WorldCache.warm(), "file", "the kept island reads back from its file")


## Drops every cache WorldCache fills, so the next warm() has to roll or read.
func _forget() -> void:
	BeachGen.reset()
	ResourceNodes.reset()
	ForestScatter._cache_key = []
	FloraSpots._built_for = {}
	CoastDress._built_for = {}
	CoastPack.reset()
	NodeParts._world_for = {}
	FloraParts._ranked_for = {}
	WorldSolids.reset()
	NodeProps.reset_world_plan()
	MoveSolids.reset_world()
	BeachProps.reset_world_plan()
	TerrainStream.reset_world_plan()
	var cfg := WorldGen.config()
	WorldGen.configure(int(cfg.seed), float(cfg.size_m), int(cfg.gen_version)) # the layout and its node spots


func _wipe_dir() -> void:
	WorldCache.finish_save() # never delete under a file still being written
	if not DirAccess.dir_exists_absolute(DIR):
		return
	for n in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute("%s/%s" % [DIR, n])
	DirAccess.remove_absolute(DIR)
