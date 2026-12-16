extends TestCase
## Basics 3, the terrain's first chunks on a return landing: `TerrainStream.make` worked out the
## 19 chunks round the spawn point on every landing (200 to 340 ms on seed 1126's 3 km island:
## half `Terrain.height`, half `Palette.ground_at`). Now their finished surfaces ride in the
## island file (`TerrainStream.world_plan`), so a return landing only wraps them in meshes. Not
## one vertex, normal or colour may move. Puts the world back to Ashgrove.


func _same(got: Array, want: Array, where: String) -> void:
	for slot in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR]:
		check(got[slot] == want[slot], "%s: array %d is bit for bit the chunk's own build" % [where, slot])


func test_the_plan_is_the_very_ground_make_builds() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	TerrainStream.reset_world_plan()
	var plan := TerrainStream.world_plan()
	var t := TerrainStream.make(WorldGen.spawn_point()) # worked out, as before (a start given never reads the plan)
	var cells: Array = plan.cells
	check_eq(cells.size(), t.built().size(), "the plan holds every chunk make builds first (%d)" % cells.size())
	check(cells.size() >= 12, "a landing's worth of chunks round the spawn (%d)" % cells.size())
	check(cells == t.cells_within(WorldGen.spawn_point(), TerrainStream.NEAR), "the same chunks, nearest first")
	for i in cells.size():
		if i % 4 != 0:
			continue # a spread of them: each one's own build is about 10 ms
		var k := t.corner(cells[i])
		_same(plan.arrays[i], TerrainMesh.chunk_arrays(k.x, k.y), "chunk %s" % cells[i])
	expect_error("Parameter \"m\" is null") # freeing meshes on the headless dummy renderer
	t.free()
	TerrainStream.reset_world_plan()
	WorldGen.reset()


func test_make_draws_the_plan_instead_of_working_it_out() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	TerrainStream.reset_world_plan()
	WorldGen.spawn_point()
	var t0 := Time.get_ticks_usec()
	var fresh := TerrainStream.make()
	var fresh_ms := (Time.get_ticks_usec() - t0) / 1000.0
	TerrainStream.world_plan()
	t0 = Time.get_ticks_usec()
	var planned := TerrainStream.make()
	var planned_ms := (Time.get_ticks_usec() - t0) / 1000.0
	check(planned.built() == fresh.built(), "the same chunks, in the same order")
	check(planned.streaming, "and it streams the rest as before")
	for c in planned.built():
		var n := planned.chunk_node(c)
		check(n != null and n.mesh is ArrayMesh and n.material_override == planned.material, "chunk %s: a mesh on the ground's material" % c)
		check_eq(n.get_meta("chunk"), c, "chunk %s: knows its cell" % c)
	check(planned_ms < fresh_ms * 0.25, "a return landing's ground is quick (%.1f ms from the plan, %.1f ms worked out)" % [planned_ms, fresh_ms])
	expect_error("Parameter \"m\" is null")
	fresh.free()
	planned.free()
	TerrainStream.reset_world_plan()
	WorldGen.reset()


func test_a_plan_that_does_not_fit_is_refused() -> void:
	WorldGen.configure(5, 1500.0, WorldGen.ISLAND)
	TerrainStream.reset_world_plan()
	var good: Dictionary = TerrainStream.world_plan().duplicate(true)
	check(TerrainStream.plan_fits(good), "this world's own plan fits")
	var cases := {}
	cases["not a plan"] = 7
	var other := good.duplicate(true)
	other.config = {"seed": 6, "size_m": 1500.0, "gen_version": WorldGen.ISLAND}
	cases["another world"] = other
	var short := good.duplicate(true)
	(short.arrays as Array).pop_back()
	cases["a chunk missing"] = short
	var moved := good.duplicate(true)
	(moved.cells as Array)[0] = Vector2i(0, 0)
	cases["other chunks"] = moved
	var broken := good.duplicate(true)
	(broken.arrays[0] as Array)[Mesh.ARRAY_COLOR] = PackedColorArray([Color.RED])
	cases["a chunk cut short"] = broken
	var nulled := good.duplicate(true)
	(nulled.arrays[1] as Array)[Mesh.ARRAY_NORMAL] = null
	cases["a chunk without normals"] = nulled
	TerrainStream.reset_world_plan()
	for k in cases:
		check(not TerrainStream.set_world_plan(cases[k]), "%s: refused" % k)
	check(TerrainStream._start_plan.is_empty(), "and nothing was taken")
	check(TerrainStream.set_world_plan(good), "the good one is taken")
	TerrainStream.reset_world_plan()
	WorldGen.reset()


func test_a_world_built_whole_plans_nothing() -> void:
	WorldGen.reset() # Ashgrove: 64 chunks, built whole as always
	TerrainStream.reset_world_plan()
	var plan := TerrainStream.world_plan()
	check((plan.cells as Array).is_empty() and (plan.arrays as Array).is_empty(), "no start chunks to keep")
	var t := TerrainStream.make()
	check(not t.streaming and t.built().size() == 64, "and Ashgrove still builds whole (%d)" % t.built().size())
	expect_error("Parameter \"m\" is null")
	t.free()
	TerrainStream.reset_world_plan()
