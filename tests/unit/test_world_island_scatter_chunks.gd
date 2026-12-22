extends TestCase
## The scatter forest and flora on a generated island are drawn in bigger chunks than Ashgrove's
## (render budget, 2026-12-22): fewer draw calls, every prop where it was, none cut any sooner.

const LAYERS := ["Trunks", "AshCrowns", "PineTiers", "Rocks", "BirchBark", "MossRocks", "ReedBlades"]


func _island() -> void:
	WorldGen.configure(1126, 1500.0, WorldGen.LATEST)


func test_ashgrove_keeps_its_own_sizes() -> void:
	WorldGen.reset()
	for l in Chunks.ISLAND_CHUNK_SIZES:
		check_eq(Chunks.size_of(l), Chunks.CHUNK_SIZES.get(l, Chunks.SIZE), l + ": Ashgrove's size")
	_island()
	for l in Chunks.ISLAND_CHUNK_SIZES:
		check(Chunks.size_of(l) > Chunks.CHUNK_SIZES.get(l, Chunks.SIZE), l + ": bigger on an island")
	check_eq(Chunks.size_of("FlowerBlooms"), 32.0, "the flowers keep their small chunks")
	WorldGen.reset()


func test_island_props_are_all_there_in_fewer_chunks() -> void:
	_island()
	var lay := WorldBuilder.scatter_layout()
	lay.merge(FloraParts.layout(FloraParts.spots()))
	var plans := {}
	for l in LAYERS:
		var insts: Array = lay[l]
		check(insts.size() > 0, l + ": the island has some")
		var p := Chunks.plan(l, insts)
		plans[l] = p
		check(Chunks.plan_ok(p), l + ": a whole plan")
		check_eq(Chunks.plan_count(p), insts.size(), l + ": every prop kept")
		var old := Chunks.split(insts, Chunks.CHUNK_SIZES.get(l, Chunks.SIZE))
		check((p.keys as Array).size() < old.size(), "%s: fewer chunks (%d, were %d)" % [l, p.keys.size(), old.size()])
		# Where the buffers draw them, back in world space, against the layout.
		var by_chunk := Chunks.split(insts, Chunks.size_of(l))
		var off := 0.0
		for i in (p.keys as Array).size():
			var at := Chunks.centre(p.keys[i], Chunks.size_of(l))
			var buf: PackedFloat32Array = p.bufs[i]
			var want: Array = by_chunk[p.keys[i]]
			for j in want.size():
				var o := j * 16
				var got := at + Vector3(buf[o + 3], buf[o + 7], buf[o + 11])
				off = maxf(off, got.distance_to((want[j][0] as Transform3D).origin))
		check(off < 0.01, "%s: drawn where it stands (%.4f m off)" % [l, off])
	WorldGen.reset()


func test_no_prop_is_cut_sooner() -> void:
	_island()
	for l in Chunks.ISLAND_CHUNK_SIZES:
		for q in [Quality.LOW, Quality.MEDIUM, Quality.HIGH]:
			var s := Chunks.range_scale(q)
			check(Chunks.cut_of(l, s) >= Chunks.range_of(l) * s + Chunks.size_of(l) * 0.7071, "%s: drawn to its range from its chunk's corner at level %d" % [l, q])
	check_eq(Chunks.size_of("BirchCrowns"), Chunks.size_of("BirchBark"), "a crown goes with its trunk")
	check_eq(Chunks.size_of("AshCrowns"), Chunks.size_of("Trunks"), "ash crowns go with their trunks")
	check_eq(Chunks.size_of("PineTiers"), Chunks.size_of("Trunks"), "pine tiers go with their trunks")
	WorldGen.reset()
