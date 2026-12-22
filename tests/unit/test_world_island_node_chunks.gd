extends TestCase
## The gatherable trees on a generated island are drawn in chunks (render budget, 2026-12-21).
## Left whole, every tree on a 3 km island was in every frame: 1.4M triangles against the art
## bible's 600k. They still reach the horizon, and Ashgrove's stay whole.

const TREE_LAYERS := ["NodeTrunks", "NodeAshCrowns", "NodePineTiers"]
const HALF_VIEW := 0.9 ## radians: half the width of a 16:9 frame at 70 degrees, and a bit


func _island() -> void:
	WorldGen.configure(1126, 1500.0, WorldGen.ISLAND_FINDS)


func test_ashgrove_trees_stay_whole() -> void:
	WorldGen.reset()
	for l in TREE_LAYERS:
		check_eq(NodeProps.chunk_size(l), 0.0, l + ": one chunk on Ashgrove")
		check_eq(NodeProps.cut_of(l), 0.0, l + ": never cut on Ashgrove")


func test_island_trees_are_split_and_reach_the_far_plane() -> void:
	_island()
	for l in TREE_LAYERS + [NodeProps.GLOW_LAYER]:
		check(NodeProps.chunk_size(l) > 0.0, l + ": chunked on an island")
		for q in [Quality.LOW, Quality.MEDIUM, Quality.HIGH]:
			var far := float(Quality.preset(q).draw_distance)
			var padding := NodeProps.chunk_size(l) * 0.7071
			# Seen from the farthest corner of its chunk, a tree still shows out to the far plane.
			check(NodeProps.cut_of(l, Chunks.range_scale(q)) - (padding if q != Quality.LOW else 0.0) >= far, "%s: no tree leaves the horizon at level %d" % [l, q])
	WorldGen.reset()


func test_every_island_part_is_in_one_slot_of_its_nodes_chunk() -> void:
	_island()
	var lay := NodeParts.layout(ResourceNodes.all())
	var plan := NodeProps.chunk_plan(lay)
	check(NodeProps.plan_fits(plan, lay), "the plan fits its layout")
	var index := NodeProps.part_index(lay)
	for l in TREE_LAYERS:
		var p: Dictionary = plan.layers[l]
		check(p.keys.size() >= 4, "%s: split (%d chunks)" % [l, p.keys.size()])
		var seen := {}
		var wrong := 0
		for i in (p.chunk as PackedInt32Array).size():
			seen[Vector2i(p.chunk[i], p.slot[i])] = true
			if p.keys[p.chunk[i]] != NodeProps.chunk_key(l, index.pos[l][i]):
				wrong += 1
		check_eq(wrong, 0, l + ": every part in its node's chunk")
		check_eq(seen.size(), (lay.layers[l] as Array).size(), l + ": a slot of its own for every part")
	WorldGen.reset()


func test_a_view_skips_the_trees_behind_it() -> void:
	_island()
	var plan := NodeProps.chunk_plan(NodeParts.layout(ResourceNodes.all()))
	var p: Dictionary = plan.layers["NodeTrunks"]
	var half := NodeProps.chunk_size("NodeTrunks") * 0.7071
	var landing: Vector2 = WorldGen.landings()[0]
	var inland := -BeachGen.seaward(landing).normalized()
	var ahead := 0
	var all := 0
	for c in p.keys.size():
		all += p.shown[c]
		var at := NodeProps.chunk_centre("NodeTrunks", p.keys[c])
		var to := Vector2(at.x, at.z) - (landing + inland * 100.0)
		if to.length() < half or absf(inland.angle_to(-to)) < HALF_VIEW:
			ahead += p.shown[c]
	check(all > 0 and ahead < all / 2, "looking out to sea draws under half the island's trees (%d of %d)" % [ahead, all])
	WorldGen.reset()


func test_felling_and_regrowing_an_island_tree() -> void:
	_island()
	var ash := {}
	for n in ResourceNodes.all():
		if n.kind == "ash" and (n.pos as Vector3).length() > 400.0:
			ash = n
			break
	check(not ash.is_empty(), "an ash far from the middle of the island")
	var root := NodeProps.build()
	var e: Array = NodeLayoutPack.slot(root.get_meta("layout"), ash.id).live[0]
	# Where its buffer draws it (the headless renderer keeps no instances to read back).
	var p: Dictionary = NodeProps.world_plan().layers[e[0]]
	var buf: PackedFloat32Array = p.bufs[p.chunk[e[1]]]
	var o: int = p.slot[e[1]] * 16
	var at := NodeProps.part_chunk(root, e[0], e[1]).position + Vector3(buf[o + 3], buf[o + 7], buf[o + 11])
	check(at.distance_to(NodeLayoutPack.xform(root.get_meta("layout"), e[0], e[1]).origin) < 0.01, "drawn where it stands")
	check(NodeProps.set_depleted(root, ash.id, true), "felled")
	check(not NodeProps.part_shown(root, e[0], e[1]), "its trunk is gone")
	check(NodeProps.set_depleted(root, ash.id, false), "regrown")
	check(NodeProps.part_shown(root, e[0], e[1]), "and back")
	root.free()
	WorldGen.reset()
