extends TestCase
## World stream, basics 3 (fast to load): placing the node spots asks "is this tree by the sand?"
## for every ash and pine (about 2,700 on the live seed) and for every probe of a tree's walk off
## the beach. Two reads were spent for nothing: each spot's own height was read up to three
## times (the placement, `_add_spot`, the first look for sand), and the two slope heights were
## read even on ground at or under the sand's top, where near_sand_at's slope skip can never let
## the spot off. Now `_add_spot` keeps the height it was given (`_spot_h`, full precision) and
## `_near_sand_lazy` reads the slope only above the sand's top. Neither may change an answer:
## `test_world_node_sites_speed` holds the whole node list to a frozen copy spot for spot; this
## holds `_near_sand_lazy` to near_sand_at with every read, and checks the kept heights. Puts the
## world back to Ashgrove.

const SPOTS := 5000


func test_lazy_answers_like_the_full_read_on_the_live_island() -> void:
	_check_lazy(1126, 3000.0, WorldGen.ISLAND_HILLS)


func test_lazy_answers_like_the_full_read_on_a_version_four_island() -> void:
	_check_lazy(7, 1500.0, WorldGen.ISLAND_FINDS)


func test_lazy_answers_like_the_full_read_on_a_version_two_island() -> void:
	_check_lazy(5, 1500.0, WorldGen.ISLAND)


func test_kept_heights_are_the_spots_own_and_let_go_after() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	WorldGen._ensure()
	# Fill the scratch as _place_nodes does, but keep it to look at.
	WorldGen._spot_h = PackedFloat64Array()
	WorldGen._keep_spot_h = true
	var out: Array = WorldGen._place_nodes_in()
	WorldGen._keep_spot_h = false
	var kept := WorldGen._spot_h
	WorldGen._spot_h = PackedFloat64Array()
	check_eq(kept.size(), out.size(), "one kept height per spot, in list order")
	# Only trees walked off the sand stand somewhere new; every other spot is where its kept
	# height was read, to the last bit.
	var same := 0
	var odd := ""
	for i in mini(kept.size(), out.size()):
		var s: Dictionary = out[i]
		if WorldGen.height(s.pos.x, s.pos.z) == kept[i]:
			same += 1
		elif s.kind != "ash" and s.kind != "pine" and odd == "":
			odd = "#%d %s at %s" % [i, s.kind, s.pos]
	check_eq(odd, "", "a spot that was never walked keeps its own height")
	check(same > out.size() - 200, "nearly every spot stands where its height was read (%d of %d)" % [same, out.size()])
	WorldGen.reset()
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	WorldGen.node_spots()
	check(WorldGen._spot_h.is_empty() and not WorldGen._keep_spot_h, "the kept heights are let go once the spots are placed")
	var snap := WorldGen.layout_snapshot()
	check(not snap.has("spot_h"), "nothing new rides in the island's file")
	WorldGen.reset()


func test_add_spot_outside_the_pass_keeps_nothing() -> void:
	WorldGen.configure(7, 1500.0, WorldGen.ISLAND_FINDS)
	WorldGen._ensure()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var out: Array = []
	var grid := {}
	var p := Vector2(10.0, 20.0)
	WorldGen._add_spot(out, grid, "ash", p, rng, false)
	check(WorldGen._spot_h.is_empty(), "a spot added outside _place_nodes keeps no height")
	check_eq(out[0].pos.y, float(Vector3(0, WorldGen.height(p.x, p.y), 0).y), "and reads its own ground")
	WorldGen.reset()


func _check_lazy(seed: int, size: float, gv: int) -> void:
	WorldGen.configure(seed, size, gv)
	WorldGen._ensure()
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	var half: float = WorldGen._L.half
	var label := "v%d seed %d" % [gv, seed]
	var low := 0
	var under_top := 0
	var near := 0
	var differ := 0
	var first := ""
	var tries := 0
	# Low ground by the coast is where the answers differ, so keep drawing until enough are low.
	while low < SPOTS and tries < SPOTS * 40:
		tries += 1
		var x := rng.randf_range(-half, half)
		var z := rng.randf_range(-half, half)
		var h := WorldGen.height(x, z)
		if h > WorldGen.SAND_HIGH:
			continue
		low += 1
		if h <= WorldGen.SAND_TOP:
			under_top += 1
		for r: float in [WorldGen.SAND_CLEAR, 2.0]:
			var want := WorldGen.near_sand_at(x, z, h, WorldGen.height(x + 1.0, z), WorldGen.height(x, z + 1.0), r)
			if want:
				near += 1
			if WorldGen._near_sand_lazy(x, z, h, r) != want:
				differ += 1
				if first == "":
					first = "(%.2f, %.2f) h %.3f r %.1f" % [x, z, h, r]
	check(under_top > 200 and near > 200, "%s: the test reaches the sand (%d under its top, %d near)" % [label, under_top, near])
	check_eq(differ, 0, "%s: the lazy read answers like near_sand_at every time %s" % [label, first])
	WorldGen.reset()
