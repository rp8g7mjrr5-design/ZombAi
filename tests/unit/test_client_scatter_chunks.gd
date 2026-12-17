extends TestCase
## Basics 3, the last second off the landing: WorldBuilder spent about 0.22 s of every landing
## on a 3 km island laying out the scatter forest's trunks, crowns and rocks and filling their
## chunks' buffers. Now it draws from a chunk plan (`WorldBuilder.scatter_world_plan`) that
## WorldCache keeps in the island's file, so a return landing draws the forest in about 35 ms.
## The plan must draw exactly what the old build drew, and a file without a whole plan must
## fall back to planning.


func test_the_plan_draws_what_the_old_build_drew() -> void:
	WorldGen.reset()
	WorldBuilder.reset_scatter_world_plan()
	var lay := WorldBuilder.scatter_layout()
	var drawn := 0
	for n in WorldBuilder._props():
		var l: String = n.name
		var old := Chunks.split(lay[l], Chunks.size_of(l)) # what the old build drew, chunk by chunk
		check_eq(n.get_child_count(), old.size(), "%s: one node a chunk, as before" % l)
		for k in old:
			var c := n.get_node_or_null("c%d_%d" % [k.x, k.y]) as MultiMeshInstance3D
			if c == null:
				check(false, "%s: chunk %s is drawn" % [l, k])
				continue
			var size := Chunks.size_of(l)
			check(c.position == Chunks.centre(k, size), "%s/%s: where it was" % [l, c.name])
			check(c.multimesh.buffer == Chunks.instance_buffer(old[k], Chunks.centre(k, size)), "%s/%s: the same parts in the same slots" % [l, c.name])
			drawn += c.multimesh.instance_count
		n.free()
	check(drawn > 100, "there is a forest to draw (%d parts)" % drawn)
	check(is_same(WorldBuilder.scatter_world_plan(), WorldBuilder.scatter_world_plan()), "planned once a world")


func test_the_counts_match_the_layout() -> void:
	WorldGen.reset()
	var lay := WorldBuilder.scatter_layout()
	var want := WorldBuilder.scatter_counts(Props.scatter())
	for l in WorldBuilder.SCATTER_LAYERS:
		check_eq(int(want[l]), (lay[l] as Array).size(), "%s: counted as laid out" % l)



func test_every_kind_is_counted() -> void:
	# Basics 3 (install's biggest steps, 2026-12-17): counted into plain ints, each kind still
	# adds its own parts (an ash a trunk and two lobes, a pine a trunk and three tiers, a snag a
	# trunk and a limb, anything else one rock).
	var items := [{"kind": "ash"}, {"kind": "pine"}, {"kind": "pine"}, {"kind": "snag"}, {"kind": "rock"}, {"kind": "boulder"}]
	var n := WorldBuilder.scatter_counts(items)
	check_eq(int(n.Trunks), 5, "one trunk each for the ash and pines, two for the snag")
	check_eq(int(n.AshCrowns), 2, "two lobes for the ash")
	check_eq(int(n.PineTiers), 6, "three tiers a pine")
	check_eq(int(n.Rocks), 2, "anything else is one rock")
	check(WorldBuilder.scatter_counts([]) == {"Trunks": 0, "AshCrowns": 0, "PineTiers": 0, "Rocks": 0}, "nothing counts nothing")

func test_a_new_roll_is_planned_again() -> void:
	WorldGen.reset()
	var a := WorldBuilder.scatter_world_plan()
	ForestScatter._cache_key = [] # the forest rolled (or read) anew
	check(not is_same(WorldBuilder.scatter_world_plan(), a), "a plan never outlives the forest it was made from")
	check(WorldBuilder.scatter_world_plan() == a, "(the same world plans the same)")


func test_a_plan_cut_short_is_never_drawn_from() -> void:
	WorldGen.reset()
	var good := WorldBuilder.scatter_world_plan()
	check(WorldBuilder.scatter_plan_fits(good), "a fresh plan fits")
	var l: String = "Trunks"
	for case in ["no layer", "a chunk short", "a part short", "not a plan"]:
		var bad: Variant = good.duplicate(true)
		match case:
			"no layer":
				(bad.layers as Dictionary).erase("Rocks")
			"a chunk short":
				(bad.layers[l].bufs as Array).pop_back()
				(bad.layers[l].keys as Array).pop_back()
			"a part short":
				var b: PackedFloat32Array = bad.layers[l].bufs[0]
				b.resize(b.size() - 16)
				bad.layers[l].bufs[0] = b
			"not a plan":
				bad = [1, 2, 3]
		check(not WorldBuilder.set_scatter_world_plan(bad), "%s: not taken" % case)
		check(is_same(WorldBuilder.scatter_world_plan(), good), "%s: the good plan stays" % case)


## The file round trip (rolled, read back, an older file without the forest) is checked with
## the flora's in test_client_flora_chunks, so the 1050 m island is rolled once, not twice.
