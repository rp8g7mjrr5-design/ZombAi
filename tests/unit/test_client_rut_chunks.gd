extends TestCase
## Basics 3, the last second off the landing: laying the roads' cart ruts on the ground (about
## 5,000 strips on a 3 km island, a height lookup or three each) and filling their chunks'
## buffers was about 0.13 s of every landing. Now RoadRuts draws from a chunk plan
## (`RoadRuts.world_plan`) that WorldCache keeps in the island's file. The plan must draw exactly
## what the old build drew, and a plan that doesn't fit must never be drawn from. (The file round
## trip is checked with the flora's in test_client_flora_chunks, so the island is rolled once.)


func test_the_plan_draws_what_the_old_build_drew() -> void:
	WorldGen.configure(7, 1050.0, WorldGen.ISLAND)
	RoadRuts.reset_world_plan()
	var old := Chunks.split(RoadRuts.instances(), Chunks.size_of(RoadRuts.LAYER)) # the old build, chunk by chunk
	var n := RoadRuts.build()
	check_eq(String(n.name), RoadRuts.LAYER, "the same layer node")
	check_eq(n.get_child_count(), old.size(), "one node a chunk, as before")
	var drawn := 0
	var size := Chunks.size_of(RoadRuts.LAYER)
	for k in old:
		var c := n.get_node_or_null("c%d_%d" % [k.x, k.y]) as MultiMeshInstance3D
		if c == null:
			check(false, "chunk %s is drawn" % k)
			continue
		check(c.position == Chunks.centre(k, size), "%s: where it was" % c.name)
		check(c.multimesh.buffer == Chunks.instance_buffer(old[k], Chunks.centre(k, size)), "%s: the same strips in the same slots" % c.name)
		check(c.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "%s: still no shadow" % c.name)
		drawn += c.multimesh.instance_count
	n.free()
	check(drawn > 500, "there are ruts to draw (%d strips)" % drawn)
	check(is_same(RoadRuts.world_plan(), RoadRuts.world_plan()), "planned once a world")
	_end()


func test_a_new_world_is_planned_again() -> void:
	WorldGen.configure(7, 1050.0, WorldGen.ISLAND)
	var a := RoadRuts.world_plan()
	WorldGen.configure(8, 1050.0, WorldGen.ISLAND)
	var b := RoadRuts.world_plan()
	check(not is_same(a, b) and a != b, "a plan never outlives the world it was made for")
	WorldGen.reset()
	check_eq(Chunks.plan_count(RoadRuts.world_plan()), 0, "Ashgrove has no roads, so nothing to draw")
	check_eq(RoadRuts.build().get_child_count(), 0, "and builds nothing")
	_end()


func test_a_plan_that_does_not_fit_is_never_drawn_from() -> void:
	WorldGen.configure(7, 1050.0, WorldGen.ISLAND)
	var good := RoadRuts.world_plan()
	check(RoadRuts.plan_fits(good), "a fresh plan fits")
	for case in ["a chunk short", "a part short", "empty on an island with roads", "not a plan"]:
		var bad: Variant = good.duplicate(true)
		match case:
			"a chunk short":
				(bad.bufs as Array).pop_back()
			"a part short":
				var buf: PackedFloat32Array = bad.bufs[0]
				buf.resize(buf.size() - 3)
				bad.bufs[0] = buf
			"empty on an island with roads":
				bad = {"keys": [], "bufs": []}
			"not a plan":
				bad = [1, 2, 3]
		check(not RoadRuts.set_world_plan(bad), "%s: not taken" % case)
		check(is_same(RoadRuts.world_plan(), good), "%s: the good plan stays" % case)
	WorldGen.reset()
	check(not RoadRuts.set_world_plan(good), "an island's ruts are never drawn on Ashgrove")
	check(RoadRuts.set_world_plan({"keys": [], "bufs": []}), "but Ashgrove's empty plan fits")
	_end()


func _end() -> void:
	RoadRuts.reset_world_plan()
	WorldGen.reset()
