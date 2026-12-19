extends TestCase
## Basics 3, a quicker return landing: the resource nodes' layout rides in the island file as
## flat packed arrays (NodeLayoutPack), not about 4,000 slot Dictionaries and about 79,000
## [Transform3D, Color] pairs, the slowest piece of the file to read (about 130 ms of a 3 km v4
## island's 200 ms decode on a 4-core box). It must come back part for part, the draw must be
## the same from either shape, a slot is made only when asked, and a broken one is never taken.


func _lay() -> Dictionary:
	return NodeParts.layout(ResourceNodes.all())


func test_packing_gives_back_the_very_layout() -> void:
	var lay := _lay()
	check(lay.slots.size() > 20, "the world has nodes to pack (%d)" % lay.slots.size())
	var packed := NodeLayoutPack.pack(lay)
	check(not packed.has("slots") and not packed.has("layers"), "no plain keys: reading it as plain fails loudly")
	check(packed.xf[NodeProps.LAYERS[0]] is PackedFloat32Array and packed.part_index is PackedInt32Array, "flat packed arrays")
	var bytes := var_to_bytes(packed) # what the island file does with it
	var back: Dictionary = bytes_to_var(bytes)
	check(NodeLayoutPack.packed_ok(back), "a whole packed layout is taken")
	check(NodeLayoutPack.unpack(back) == lay, "and unpacks to the very layout, part for part")
	check(var_to_bytes(NodeLayoutPack.pack(back)) == bytes, "packing it again gives the same bytes")
	check(NodeLayoutPack.unpack(lay) == lay and NodeLayoutPack.pack(packed) == packed, "each shape passes through its own way")


func test_both_shapes_read_the_same() -> void:
	var lay := _lay()
	var packed := NodeLayoutPack.pack(lay)
	check_eq(NodeLayoutPack.layer_names(packed), NodeLayoutPack.layer_names(lay), "the same layers, in order")
	check_eq(NodeLayoutPack.ids(packed), NodeLayoutPack.ids(lay), "the same nodes, in order")
	for l in NodeProps.LAYERS:
		check_eq(NodeLayoutPack.part_count(packed, l), NodeLayoutPack.part_count(lay, l), "%s: as many parts" % l)
		var n := NodeLayoutPack.part_count(lay, l)
		for i in range(0, n, maxi(1, n / 40)):
			check(NodeLayoutPack.xform(packed, l, i) == NodeLayoutPack.xform(lay, l, i), "%s %d: the very transform" % [l, i])
			check(NodeLayoutPack.color(packed, l, i) == NodeLayoutPack.color(lay, l, i), "%s %d: the very colour" % [l, i])
	for id in NodeLayoutPack.ids(lay):
		check(NodeLayoutPack.has(packed, id), "node %d is there" % id)
		check(NodeLayoutPack.slot(packed, id) == lay.slots[id], "node %d's slot is the very one" % id)
	check(not NodeLayoutPack.has(packed, -7) and NodeLayoutPack.slot(packed, -7).is_empty(), "an unknown node isn't")
	check_eq(NodeLayoutPack.part_count(packed, "NoSuchLayer"), 0, "nor an unknown layer")


func test_only_the_slots_asked_for_are_made_and_never_written() -> void:
	var lay := _lay()
	var packed := NodeLayoutPack.pack(lay)
	var bytes := var_to_bytes(packed)
	var ids := NodeLayoutPack.ids(lay)
	check(not packed.has("_made"), "nothing made up front")
	var first := NodeLayoutPack.slot(packed, ids[0])
	check_eq((packed._made as Dictionary).size(), 1, "one slot asked, one made")
	check(is_same(NodeLayoutPack.slot(packed, ids[0]), first), "asking again gives the same one, made once")
	check(var_to_bytes(NodeLayoutPack.pack(packed)) == bytes, "what was made never reaches the file")


func test_the_draw_is_the_same_from_a_packed_layout() -> void:
	var lay := _lay()
	var plan := NodeProps.chunk_plan(lay)
	check(NodeProps.chunk_plan(NodeLayoutPack.pack(lay)) == plan, "the same chunks from either shape")
	check(NodeProps.plan_fits(plan, NodeLayoutPack.pack(lay)), "a plan fits the packed layout of its parts")
	# The world's draw with the packed layout in place, as a return landing has it.
	var cfg := WorldGen.config()
	NodeParts.set_world_layout(NodeLayoutPack.pack(lay))
	NodeProps.reset_world_plan()
	var root := NodeProps.build()
	var id: int = NodeLayoutPack.ids(lay)[0]
	var slot: Dictionary = lay.slots[id]
	var e: Array = slot.live[0]
	check(NodeLayoutPack.is_packed(root.get_meta("layout")), "the draw keeps the packed layout")
	check(NodeProps.set_depleted(root, id, true), "a packed node can be felled")
	check(not NodeProps.part_shown(root, e[0], e[1]), "its live part hides")
	check(NodeProps.part_shown(root, slot.depleted[0][0], slot.depleted[0][1]), "its stump shows")
	check(NodeProps.set_depleted(root, id, false), "and grow back")
	check(NodeProps.part_shown(root, e[0], e[1]) and not NodeProps.part_shown(root, slot.depleted[0][0], slot.depleted[0][1]), "live again, the stump hidden")
	check(NodeProps.play_hit(root, id) and NodeProps.set_highlight(root, id, true), "hit and lit from the packed layout")
	check(not NodeProps.set_depleted(root, -7, true), "an unknown node is refused")
	root.free()
	NodeParts._world_for = {} # the next ask lays it out plainly again
	NodeProps.reset_world_plan()
	check(WorldGen.config() == cfg, "the world is untouched")


func test_a_broken_packed_layout_is_never_taken() -> void:
	var good := NodeLayoutPack.pack(_lay())
	check(NodeLayoutPack.packed_ok(good), "a whole one is")
	# Packed arrays are values: each break takes the array, changes it and puts it back.
	var breaks: Array[Callable] = [
		func(d: Dictionary) -> void: d.pack = 99,
		func(d: Dictionary) -> void: d.erase("starts"),
		func(d: Dictionary) -> void: d.ids = PackedInt32Array(Array(d.ids)),
		func(d: Dictionary) -> void: var a: PackedVector3Array = d.pos; a.resize(a.size() - 1); d.pos = a,
		func(d: Dictionary) -> void: var a: PackedInt32Array = d.kind; a[0] = 999; d.kind = a,
		func(d: Dictionary) -> void: var a: PackedByteArray = d.part_layer; a[0] = 200; d.part_layer = a,
		func(d: Dictionary) -> void: var a: PackedInt32Array = d.starts; a[1] = a[2] + 1; d.starts = a,
		func(d: Dictionary) -> void: var a: PackedByteArray = d.part_layer; a.resize(a.size() - 1); d.part_layer = a,
		func(d: Dictionary) -> void: var a: PackedFloat32Array = d.xf[NodeProps.LAYERS[0]]; a.resize(5); d.xf[NodeProps.LAYERS[0]] = a,
		func(d: Dictionary) -> void: d.colors.erase(NodeProps.LAYERS[1]),
	]
	for i in breaks.size():
		var d: Dictionary = bytes_to_var(var_to_bytes(good)) # a deep copy, as read from the file
		breaks[i].call(d)
		check(not NodeLayoutPack.packed_ok(d), "broken layout %d is not taken" % i)
	check(not NodeLayoutPack.packed_ok(null) and not NodeLayoutPack.packed_ok([]), "nor something that isn't one")


## packed_ok no longer sorts a copy of every part index (4 of its 5 ms on a 3 km island's return
## landing): a part past its own layer is caught where its slot is made, left out, and never read
## or drawn; the rest of the node and every other node are as they were.
func test_a_part_past_its_layer_is_left_out_of_its_slot() -> void:
	var lay := _lay()
	var good := NodeLayoutPack.pack(lay)
	var ids: PackedInt64Array = good.ids
	var starts: PackedInt32Array = good.starts
	var r := 0
	while starts[2 * r + 1] - starts[2 * r] < 2:
		r += 1 # a node with two live parts or more, so one is left
	var id: int = ids[r]
	var p: int = starts[2 * r] # its first live part
	var want: Dictionary = lay.slots[id]
	for bad in [-1, 1 << 30, NodeLayoutPack.part_count(good, good.names[good.part_layer[p]])]:
		var d: Dictionary = bytes_to_var(var_to_bytes(good)) # a deep copy, as read from the file
		var a: PackedInt32Array = d.part_index
		a[p] = bad
		d.part_index = a
		check(NodeLayoutPack.packed_ok(d), "index %d: the file is still taken (checked per slot)" % bad)
		var s := NodeLayoutPack.slot(d, id)
		check_eq(s.live, (want.live as Array).slice(1), "index %d: the broken part is left out, the others kept" % bad)
		check_eq(s.depleted, want.depleted, "index %d: the stump is whole" % bad)
		for e in s.live + s.depleted:
			check(e[1] >= 0 and e[1] < NodeLayoutPack.part_count(d, e[0]), "index %d: every part handed out is in range" % bad)
		var other: int = ids[r + 1]
		check(NodeLayoutPack.slot(d, other) == lay.slots[other], "index %d: the next node is untouched" % bad)
		# The plan from it (only when the file's plan didn't fit) still draws every part.
		var plan := NodeProps.chunk_plan(d)
		for l in NodeProps.LAYERS:
			check_eq((plan.layers[l].chunk as PackedInt32Array).size(), NodeLayoutPack.part_count(d, l), "index %d: %s planned whole" % [bad, l])


## The check stays cheap: no pass over every part index in packed_ok.
func test_packed_ok_is_quick() -> void:
	var good := NodeLayoutPack.pack(_lay())
	var t := Time.get_ticks_usec()
	for i in 20:
		NodeLayoutPack.packed_ok(good)
	var each := (Time.get_ticks_usec() - t) / 20.0
	check(each < 5000.0, "packed_ok %.0f us on the test island" % each)
