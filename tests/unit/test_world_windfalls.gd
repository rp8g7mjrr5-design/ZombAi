extends TestCase
## World stream: generator v4's orchard windfalls (ResourceNodes ORCHARD_KINDS / windfall_spots,
## NodeProps' windfall look, the apples item): apples lying under a few live trees of every old
## orchard, picked up by hand for food. Version 3 has none. Puts the world back to Ashgrove.


func _orchards() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "old_orchard")


func _windfalls() -> Array:
	return ResourceNodes.all().filter(func(n): return n.kind == "windfall")


func _reset() -> void:
	WorldGen.reset()
	ResourceNodes.reset()
	BeachGen.reset()


func test_version_three_has_no_windfalls() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	ResourceNodes.reset()
	check(ResourceNodes.windfall_spots().is_empty(), "the live island has no windfall spots")
	check(_windfalls().is_empty(), "and no windfall nodes")
	_reset()


func test_every_orchard_has_windfalls_under_its_live_trees() -> void:
	for s in [1126, 7, 99]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		ResourceNodes.reset()
		var orchards := _orchards()
		check(not orchards.is_empty(), "seed %d has an orchard" % s)
		var wf := _windfalls()
		check_eq(wf.size(), ResourceNodes.windfall_spots().size(), "seed %d: one node per spot" % s)
		for o in orchards:
			var trees: Array = []
			for piece in RuinLayout.plan(o).pieces:
				if str(piece.piece) == "fruit_tree" and str(piece.state) == "live":
					trees.append(RuinLayout.to_world(o, piece.pos))
			var mine := wf.filter(func(n): return Vector2(n.pos.x - o.pos.x, n.pos.z - o.pos.z).length() < float(o.radius))
			check(mine.size() >= 2 and mine.size() <= ResourceNodes.WINDFALLS_PER_ORCHARD, "seed %d: a few windfalls in the orchard (%d)" % [s, mine.size()])
			for n in mine:
				var best := INF
				for t in trees:
					best = minf(best, Vector2(n.pos.x - t.x, n.pos.z - t.z).length())
				check(best > 0.8 and best < 2.0, "seed %d: a windfall lies under a live tree's crown, off its trunk (%.2f m)" % [s, best])
				check_near(float(n.pos.y), Terrain.height(n.pos.x, n.pos.z), 0.01, "on the ground")
	_reset()


func test_windfalls_are_appended_last_and_the_beach_range_still_holds() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	ResourceNodes.reset()
	BeachGen.reset()
	var list := ResourceNodes.all()
	var wf := _windfalls()
	check(not wf.is_empty(), "there are windfalls")
	for n in wf:
		check(int(n.id) >= list.size() - wf.size(), "a windfall is appended after every older node (id %d)" % n.id)
	var beach := ResourceNodes.beach_range()
	check_eq(beach.y - beach.x, BeachGen.nodes().size(), "every beach picking in the range")
	for i in range(beach.x, beach.y):
		check(ResourceNodes.BEACH_KINDS.has(list[i].kind), "node %d is a beach picking, not %s" % [i, list[i].kind])
	_reset()


func test_a_windfall_is_food_by_hand_and_quick() -> void:
	var info := ResourceNodes.kind_info("windfall")
	check_eq(str(info.item), "apples", "windfalls give apples")
	check(not info.get("needs_tool", false), "picked up by hand")
	check(Inventory.ITEMS.has("apples"), "apples are an item")
	check_eq(Inventory.ITEM_ORDER.find("apples"), Inventory.ITEM_ORDER.find("workbench") + 1, "appended to the item order, so no index moves")
	check(Needs.FOODS.has("apples"), "apples are food")
	check(float(Needs.FOODS.apples.hunger) > float(Needs.FOODS.berries.hunger), "a little better than berries")
	check(Needs.EAT_ORDER.find("apples") < Needs.EAT_ORDER.find("berries"), "eaten before berries")
	check(float(GatherChannel.SECONDS.windfall) <= 1.4, "a quick stoop to pick up")
	check_eq(Gathering.parse_kind("apples"), "windfall", "/gather apples finds them")
	check_eq(GatherPrompt.doing_text("windfall"), "Picking up Windfall Apples", "the bar says what you're doing")
	check(PackGrid.SHAPES.has("apples"), "apples have a pack shape")
	check_eq(PackGrid.stack_size("apples"), 20, "and stack like berries")


func test_a_windfall_looks_like_apples_in_the_grass() -> void:
	var node := {"id": 9, "kind": "windfall", "pos": Vector3(3.0, 1.0, -2.0), "rot": 0.4, "scale": 1.0, "tier": 1}
	var live := NodeProps.parts(node, false)
	var spent := NodeProps.parts(node, true)
	check(live.size() >= 8, "a scatter of apples and leaves (%d parts)" % live.size())
	check(spent.size() < live.size(), "picked over, only a couple of cores are left")
	for p in live + spent:
		check(p.color.s < 0.45 and p.color.v > 0.12, "a windfall part is a muted natural")
		check(float(p.xform.origin.y) - 1.0 < 0.2, "it lies low in the grass")
	check(Palette.APPLE.s < 0.45 and Palette.APPLE_GREEN.s < 0.45, "the apples are dull, never shiny red")
	check_eq(NodeFx.spawn_bits(node, 0).size(), NodeFx.BITS.windfall, "a pick flicks up its leaves")
