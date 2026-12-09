extends TestCase
## World stream: the king's roads show on the ground (Palette.road_wear, ROAD_TRACK): a worn track
## of packed earth on the road, fading out over the verge, muted; nothing on Ashgrove or off the
## roads. Before this they were flattened but never painted, so you couldn't see one underfoot.
## Puts the world back to Ashgrove.


func _on_road() -> Vector2:
	var r: PackedVector2Array = WorldGen.roads()[0]
	return r[r.size() / 2]


func test_a_road_is_worn_into_the_turf() -> void:
	for v in [WorldGen.ISLAND_HILLS, WorldGen.ISLAND_FINDS]:
		WorldGen.configure(1126, 3000.0, v)
		var p := _on_road()
		check_near(Palette.road_wear(p.x, p.y), Palette.ROAD_WEAR, 0.001, "gen %d: the track itself is worn" % v)
		var r: PackedVector2Array = WorldGen.roads()[0]
		var i := r.size() / 2
		var side := (r[i + 1] - r[i]).normalized().orthogonal()
		var off := p + side * (WorldGen.ROAD_HALF_WIDTH + Palette.ROAD_VERGE + 1.0)
		if WorldGen.road_distance(off.x, off.y) >= WorldGen.ROAD_HALF_WIDTH + Palette.ROAD_VERGE:
			check_eq(Palette.road_wear(off.x, off.y), 0.0, "gen %d: past the verge the turf is untouched" % v)
		var h := Terrain.height(p.x, p.y)
		var on := Palette.ground_at(p.x, p.y, h, 0.0, 0.0)
		check(on.s < 0.45 and on.v > 0.12, "the track is a muted earth")
		check(absf(on.r - Palette.ROAD_TRACK.r) < 0.08, "and reads as the track's colour (%s)" % on)
	WorldGen.reset()


func test_the_verge_fades() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	var r: PackedVector2Array = WorldGen.roads()[0]
	var i := r.size() / 2
	var side := (r[i + 1] - r[i]).normalized().orthogonal()
	var last := INF
	for k in 8:
		var q := r[i] + side * float(k)
		var w := Palette.road_wear(q.x, q.y)
		check(w <= last + 0.001, "the wear only fades going out (%d m: %.2f)" % [k, w])
		last = w
	WorldGen.reset()


func test_ashgrove_has_no_roads_painted() -> void:
	WorldGen.reset()
	check_eq(Palette.road_wear(0.0, 0.0), 0.0, "Ashgrove has no king's roads")
