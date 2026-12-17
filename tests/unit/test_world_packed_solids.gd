extends TestCase
## Basics 3, a quicker return landing: the camera's decoration solids (WorldSolids) ride in the
## island file as flat packed arrays (WorldSolids.packed), not an Array of 25,000 Dictionaries,
## the slowest piece of the file to read (about 65 ms of a 3 km v4 island's landing). They must
## come back exactly as built, near() must find the same solids in the same order, a solid is
## only made a Dictionary when it is asked for, and a broken list is never taken.


func _probes(all: Array) -> Array:
	var out: Array = []
	for i in range(0, all.size(), maxi(1, all.size() / 25)):
		out.append(Vector3(all[i].pos) + Vector3(1.5, 0.0, -2.0))
	out.append(Crafting.workbench_pos())
	out.append(Vector3(9999.0, 0.0, 9999.0)) # nothing out here
	return out


func test_a_packed_list_gives_back_the_very_solids() -> void:
	WorldSolids.reset()
	var built := WorldSolids.all().duplicate(true)
	check(built.size() > 20, "the world has solids to pack (%d)" % built.size())
	var probes := _probes(built)
	var found: Array = []
	for p in probes:
		found.append(WorldSolids.near(p, 12.0).duplicate(true))
	var packed := WorldSolids.packed()
	check_eq(int(packed.n), built.size(), "one entry a solid")
	check(packed.pos is PackedVector3Array and packed.cols is PackedFloat64Array, "flat packed arrays, not Dictionaries")
	var bytes := var_to_bytes(packed) # what the island file does with it
	WorldSolids.reset()
	check(WorldSolids.set_packed(bytes_to_var(bytes)), "a whole list is taken")
	check(WorldSolids.is_built(), "so nothing is left to build")
	for i in probes.size():
		check(WorldSolids.near(probes[i], 12.0) == found[i], "the camera finds the same solids, in the same order, near %s" % probes[i])
	check(WorldSolids.all() == built, "and every solid comes back exactly as built")
	check(var_to_bytes(WorldSolids.packed()) == bytes, "packing them again gives the same bytes")
	WorldSolids.reset()


func test_only_the_solids_asked_for_are_made() -> void:
	WorldSolids.reset()
	var built := WorldSolids.all().duplicate(true)
	var packed := WorldSolids.packed().duplicate(true)
	WorldSolids.reset()
	check(WorldSolids.set_packed(packed), "taken")
	WorldSolids.ensure() # what the draw's last step does
	check_eq(WorldSolids._unmade, built.size(), "the draw makes none of them")
	var near := WorldSolids.near(Vector3(built[0].pos), 3.0)
	check(not near.is_empty() and near.has(built[0]), "the camera finds the solid it stands by")
	check(WorldSolids._unmade > 0 and WorldSolids._unmade <= built.size() - near.size(), "and only those it found are made")
	check(is_same(WorldSolids.near(Vector3(built[0].pos), 3.0)[0], near[0]), "a solid is made once and kept")
	check(WorldSolids.packed() == packed, "the list it was given is written back as is")
	WorldSolids.all()
	check_eq(WorldSolids._unmade, 0, "all() makes the rest")
	WorldSolids.reset()


func test_a_broken_packed_list_is_never_taken() -> void:
	WorldSolids.reset()
	var good := WorldSolids.packed().duplicate(true)
	var n: int = good.n
	var cases := {
		"not a Dictionary": [],
		"empty": {},
		"no positions": _without(good, "pos"),
		"positions as a plain Array": _with(good, "pos", Array(good.pos)),
		"a position short": _with(good, "pos", (good.pos as PackedVector3Array).slice(0, n - 1)),
		"a reach short": _with(good, "reach", (good.reach as PackedFloat64Array).slice(0, n - 1)),
		"columns cut short": _with(good, "cols", (good.cols as PackedFloat64Array).slice(0, good.cols.size() - 5)),
		"a source past the names": _with(good, "source", _bump(good.source, 0, 999)),
		"a kind below zero": _with(good, "kind", _bump(good.kind, 0, -1)),
		"a grid id past the list": _with(good, "grid_ids", _bump(good.grid_ids, 0, n)),
		"a grid cell short": _with(good, "grid_keys", (good.grid_keys as PackedInt32Array).slice(0, good.grid_keys.size() - 2)),
		"no count": _without(good, "n"),
		"columns out of order": _with(good, "col_at", _bump(good.col_at, 1, good.col_at[2] + 1)),
		"a grid run out of order": _with(good, "grid_at", _bump(good.grid_at, 1, good.grid_at[2] + 1)),
		"a source below zero": _with(good, "source", _bump(good.source, n - 1, -1)),
		"a kind past the names": _with(good, "kind", _bump(good.kind, n - 1, good.kinds.size())),
		"a grid id below zero": _with(good, "grid_ids", _bump(good.grid_ids, n - 1, -1)),
	}
	for c in cases:
		WorldSolids.reset()
		check(not WorldSolids.set_packed(cases[c]), "%s: not taken" % c)
		check(not WorldSolids.is_built(), "%s: and nothing half filled" % c)
	WorldSolids.reset()


func _with(d: Dictionary, k: String, v: Variant) -> Dictionary:
	var out := d.duplicate(true)
	out[k] = v
	return out


func _without(d: Dictionary, k: String) -> Dictionary:
	var out := d.duplicate(true)
	out.erase(k)
	return out


func _bump(a: PackedInt32Array, i: int, v: int) -> PackedInt32Array:
	var out := a.duplicate()
	out[i] = v
	return out


func test_the_quick_checks_read_like_the_loop() -> void:
	# Basics 3 (install's biggest steps, 2026-12-17): _fits reads the index ranges by a sorted
	# copy and the runs through typed locals; it must still say what the old loop said.
	check(WorldSolids._ascending(PackedInt32Array([0, 0, 2, 5, 5])), "level steps are in order")
	check(not WorldSolids._ascending(PackedInt32Array([0, 3, 2])), "one step back is not")
	check(WorldSolids._ascending(PackedInt32Array()), "nothing is in order")
	check(WorldSolids._within(PackedInt32Array([0, 4, 2]), 5), "all inside the count")
	check(not WorldSolids._within(PackedInt32Array([0, 5, 2]), 5), "the count itself is past the end")
	check(not WorldSolids._within(PackedInt32Array([3, -1]), 5), "below zero is out")
	var a := PackedInt32Array([4, 1, 3])
	WorldSolids._within(a, 5)
	check(a == PackedInt32Array([4, 1, 3]), "the list it checks is left as it was")


func test_a_packed_grid_is_not_cut_into_arrays() -> void:
	WorldSolids.reset()
	var packed := WorldSolids.packed().duplicate(true)
	WorldSolids.reset()
	check(WorldSolids.set_packed(packed), "taken")
	var cells := 0
	for k in WorldSolids._grid:
		check(WorldSolids._grid[k] is int, "cell %s keeps its number, not a cut Array" % k)
		cells += 1
		if cells > 20:
			break
	check(cells > 0, "the grid has cells")
	WorldSolids.reset()
	check(WorldSolids._grid_ids.is_empty() and WorldSolids._grid_at.is_empty(), "reset forgets the packed runs")
	WorldSolids.reset()
