extends TestCase
## Basics 3, a quicker return landing: every solid a body walks round (the ruins' walls, the
## forest's trunks, the flora's boulders, birches and palms, the beach landmarks and the
## resource nodes) rides in the island file as flat packed arrays with the grids queries read
## them by (MoveSolids.world_plan), not as Dictionaries worked out and filed on every landing
## (about 0.12 s of a 3 km v4 island's). Shared code the server and the client's prediction run
## every step, so a packed plan must give back the very solids, every grid cell the same solids
## in the same order, the same push-outs, and make a solid only when a body comes near it.
## Puts the world back to Ashgrove.

const SEED := 1126
const GEN := 4


func _island() -> void:
	WorldGen.configure(SEED, 3000.0, GEN)


## Every list of the world as worked out (not from a plan), and its two grids.
func _fresh() -> Dictionary:
	MoveSolids.reset_world()
	MoveSolids.ensure()
	return {
		"lists": [MoveSolids.ruin_solids(), MoveSolids.tree_solids(), MoveSolids.flora_solids(),
			MoveSolids.beach_solids(), MoveSolids.node_solids()],
		"ruin_grid": MoveSolids._ruin_grid.duplicate(),
		"node_grid": MoveSolids._node_grid.duplicate(),
	}


## A few spots by walls, trunks, rocks and nodes (every list), and one out at sea.
func _probes(lists: Array) -> Array:
	var out: Array = []
	for list in lists:
		for i in range(0, list.size(), maxi(1, list.size() / 8)):
			var c: Vector2 = list[i].c
			out.append(Vector3(c.x + 0.2, float(list[i].y0) + 0.1, c.y - 0.15))
	out.append(Vector3(-1400.0, 0.0, -1400.0))
	return out


func _asked(probes: Array) -> Array:
	var out: Array = []
	for p in probes:
		out.append([MoveSolids.push_out(p), MoveSolids.near(p).duplicate(true),
			MoveSolids.along(Vector2(p.x - 3.0, p.z), Vector2(1, 0), 6.0).duplicate(true)])
	return out


func test_a_packed_plan_gives_back_the_very_solids() -> void:
	_island()
	var fresh := _fresh()
	var probes := _probes(fresh.lists)
	var answers := _asked(probes)
	var plan := MoveSolids.world_plan()
	check(MoveSolids.is_packed(plan), "the plan is packed")
	for k in MoveSolids.PK_KINDS.size():
		check_eq(int(plan.counts[k]), (fresh.lists[k] as Array).size(), "one entry a solid: %s" % MoveSolids.PK_KINDS[k])
	check(int(plan.counts[0]) > 1000 and int(plan.counts[1]) > 1000 and int(plan.counts[4]) > 1000,
		"a big island has walls, trunks and nodes to pack")
	check_eq(plan.ruin_cells.size(), fresh.ruin_grid.size(), "the walls' grid has every cell")
	check_eq(plan.node_cells.size(), fresh.node_grid.size(), "and the nodes' grid")
	var bytes := var_to_bytes(plan) # what the island file does with it
	MoveSolids.reset_world()
	check(MoveSolids.set_world_plan(bytes_to_var(bytes)), "a whole plan is taken")
	# Every cell gives the same solids in the same order (push-outs run in that order).
	var cells_same := true
	for k in fresh.ruin_grid:
		if MoveSolids._ruin_cell(k) != fresh.ruin_grid[k]:
			cells_same = false
	check(cells_same, "every wall cell gives the very solids, in filing order")
	cells_same = true
	for k in fresh.node_grid:
		if MoveSolids._node_cell(k) != fresh.node_grid[k]:
			cells_same = false
	check(cells_same, "and every node cell")
	check(_asked(probes) == answers, "a body is pushed out, finds and is shot past the same solids")
	for k in MoveSolids.PK_KINDS.size():
		var list: Array = [MoveSolids.ruin_solids(), MoveSolids.tree_solids(), MoveSolids.flora_solids(),
			MoveSolids.beach_solids(), MoveSolids.node_solids()][k]
		check(var_to_bytes(list) == var_to_bytes(fresh.lists[k]), "%s come back exactly, key for key and type for type" % MoveSolids.PK_KINDS[k])
	check(var_to_bytes(MoveSolids.world_plan()) == bytes, "packing them again gives the same bytes")
	MoveSolids.reset_world()
	WorldGen.reset()


func test_only_the_solids_a_body_comes_near_are_made() -> void:
	_island()
	var fresh := _fresh()
	var plan := MoveSolids.world_plan().duplicate(true)
	var n := 0
	for c in plan.counts:
		n += c
	MoveSolids.reset_world()
	check(MoveSolids.set_world_plan(plan), "taken")
	MoveSolids.ensure() # what the landing does
	check_eq(MoveSolids._pk_made.count(null), n, "the landing makes none of them")
	var wall: Dictionary = fresh.lists[0][0]
	var at := Vector3((wall.c as Vector2).x, float(wall.y0) + 0.1, (wall.c as Vector2).y)
	var near := MoveSolids.near(at)
	check(near.has(wall), "a body by a wall finds it")
	var made := n - MoveSolids._pk_made.count(null)
	check(made > 0 and made <= near.size(), "and only what it found is made (%d)" % made)
	check(is_same(MoveSolids.near(at)[0], near[0]), "a solid is made once and kept")
	check(MoveSolids.world_plan() == plan, "the plan it was given is written back as is")
	MoveSolids.all()
	check_eq(MoveSolids._pk_made.count(null), 0, "all() makes the rest")
	check(is_same(MoveSolids.ruin_solids()[0], MoveSolids._pk_made[0]), "the lists hold the very solids the cells do")
	MoveSolids.reset_world()
	WorldGen.reset()


func test_another_world_drops_the_plan() -> void:
	_island()
	var fresh := _fresh()
	var plan := MoveSolids.world_plan()
	MoveSolids.reset_world()
	check(MoveSolids.set_world_plan(plan), "taken")
	WorldGen.reset() # Ashgrove
	check(MoveSolids.ruin_solids().is_empty(), "Ashgrove has no ruin walls")
	check(MoveSolids.near(Vector3(-1400.0, 0.0, -1400.0)).is_empty(), "and nothing of the island stands out there")
	check(MoveSolids._pk.is_empty(), "the island's plan is dropped")
	_island()
	check(MoveSolids.ruin_solids() == fresh.lists[0], "back on the island its walls are worked out again")
	MoveSolids.reset_world()
	WorldGen.reset()


func test_a_broken_plan_is_never_taken() -> void:
	_island()
	_fresh()
	var good := MoveSolids.world_plan().duplicate(true)
	var walls: int = good.counts[0] + good.counts[1] + good.counts[2] + good.counts[3]
	var cases := {
		"not a Dictionary": [],
		"empty": {},
		"an older plan of Arrays": {"ruins": MoveSolids.ruin_solids(), "nodes": MoveSolids.node_solids()},
		"no centres": _without(good, "c"),
		"centres as a plain Array": _with(good, "c", Array(good.c)),
		"a centre short": _with(good, "c", (good.c as PackedVector2Array).slice(0, good.c.size() - 1)),
		"a height short": _with(good, "y", (good.y as PackedFloat64Array).slice(0, good.y.size() - 1)),
		"a node id short": _with(good, "node", (good.node as PackedInt64Array).slice(1)),
		"a count below zero": _with(good, "counts", _bump(good.counts, 0, -1 - int(good.counts[0]))),
		"a count too many": _with(good, "counts", _bump(good.counts, 4, 1)),
		"a wall cell id past the walls": _with(good, "ruin_ids", _bump(good.ruin_ids, 0, walls)),
		"a node cell id among the walls": _with(good, "node_ids", _bump(good.node_ids, 0, -walls - 1)),
		"a cell's start short": _with(good, "ruin_starts", (good.ruin_starts as PackedInt32Array).slice(0, good.ruin_starts.size() - 1)),
		"cells out of order": _with(good, "node_cells", _swap(good.node_cells)),
		"starts out of order": _with(good, "ruin_starts", _swap_starts(good.ruin_starts)),
	}
	for c in cases:
		MoveSolids.reset_world()
		check(not MoveSolids.set_world_plan(cases[c]), "%s: not taken" % c)
		check(MoveSolids._pk.is_empty(), "%s: and nothing half taken" % c)
	MoveSolids.reset_world()
	WorldGen.reset()


func _without(d: Dictionary, k: String) -> Dictionary:
	var out := d.duplicate(true)
	out.erase(k)
	return out


func _with(d: Dictionary, k: String, v: Variant) -> Dictionary:
	var out := d.duplicate(true)
	out[k] = v
	return out


func _bump(a: Variant, i: int, by: int) -> Variant:
	var out: Variant = a.duplicate()
	out[i] = out[i] + by
	return out


func _swap(a: PackedInt64Array) -> PackedInt64Array:
	var out := a.duplicate()
	var t := out[0]
	out[0] = out[1]
	out[1] = t
	return out


## Two neighbouring cells' starts swapped (the first two that differ).
func _swap_starts(a: PackedInt32Array) -> PackedInt32Array:
	var out := a.duplicate()
	for i in range(1, out.size() - 2):
		if out[i] != out[i + 1]:
			var t := out[i]
			out[i] = out[i + 1]
			out[i + 1] = t
			break
	return out
