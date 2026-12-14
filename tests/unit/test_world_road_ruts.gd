extends TestCase
## World stream: cart ruts down the king's roads (RoadRuts): two thin dark strips a gauge apart,
## following the road, broken here and there, kept off bridges and water. Looks only; every
## island with roads, none on Ashgrove. Puts the world back to Ashgrove.


func test_ruts_follow_the_roads() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	var all := RoadRuts.ruts()
	check(all.size() > 500, "the roads are rutted (%d strips)" % all.size())
	var on_road := 0
	for i in range(0, all.size(), 25):
		var t: Transform3D = all[i][0]
		var d := WorldGen.road_distance(t.origin.x, t.origin.z)
		if d < WorldGen.ROAD_HALF_WIDTH:
			on_road += 1
		var c: Color = all[i][1]
		check(c.s < 0.45 and c.v > 0.12, "a rut is a muted earth")
		check(t.origin.y > WorldGen.water_level(), "no rut in the water")
		check(absf(t.origin.y - WorldGen.height(t.origin.x, t.origin.z) - RoadRuts.LIFT) < 0.1, "a rut lies on the ground")
	check(on_road * 10 >= (all.size() / 25) * 9, "the ruts lie on the track (%d of %d sampled)" % [on_road, all.size() / 25])
	WorldGen.reset()


func test_same_world_same_ruts_and_none_on_ashgrove() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var a := RoadRuts.instances()
	var b := RoadRuts.instances()
	check_eq(a.size(), b.size(), "deterministic")
	WorldGen.reset()
	check(RoadRuts.instances().is_empty(), "Ashgrove has no roads, so no ruts")
	check_eq(RoadRuts.build().get_child_count(), 0, "and builds nothing")


func test_a_rut_is_clearly_darker_than_the_track() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 50:
		var c := RoadRuts.colour(rng)
		check(c.v < Palette.ROAD_TRACK.v * 0.8, "a rut reads as a groove, darker than the track (%.2f vs %.2f)" % [c.v, Palette.ROAD_TRACK.v])
		check(c.s < 0.45 and c.v > 0.12, "and still a muted earth")


func test_a_worn_verge_frays_both_edges_of_the_track() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	var ruts := RoadRuts.ruts()
	var verges := RoadRuts.verges()
	check(verges.size() > 500, "the roads have a worn verge (%d patches)" % verges.size())
	check_eq(RoadRuts.instances().size(), ruts.size() + verges.size(), "one layer draws ruts and verge")
	var half := WorldGen.ROAD_HALF_WIDTH
	var on_edge := 0
	var sampled := 0
	for i in range(0, verges.size(), 20):
		var t: Transform3D = verges[i][0]
		var d := WorldGen.road_distance(t.origin.x, t.origin.z)
		sampled += 1
		if d > half - 1.0 and d < half + RoadRuts.VERGE_OFF.y + 0.5:
			on_edge += 1
		check(t.basis.x.length() >= RoadRuts.VERGE_WIDE.x - 0.01, "a verge patch is wider than a rut")
		check(t.origin.y > WorldGen.water_level(), "no verge in the water")
		var y := t.origin.y - WorldGen.height(t.origin.x, t.origin.z)
		check(absf(y) < RoadRuts.BEND_MAX + 0.03, "a verge patch lies on the ground (%.3f)" % y)
		var c: Color = verges[i][1]
		check(c.s < 0.45 and c.v > 0.12, "a verge is muted turf and earth")
	check(on_edge * 10 >= sampled * 9, "the verge lies along the track's edge (%d of %d)" % [on_edge, sampled])
	WorldGen.reset()


func test_the_verge_is_turf_gone_toward_the_track() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	var road: PackedVector2Array = WorldGen.roads()[0]
	var a := road[road.size() / 2]
	var p := a + (road[road.size() / 2 + 1] - a).normalized().orthogonal() * (WorldGen.ROAD_HALF_WIDTH + 6.0) # turf off the road
	var h := WorldGen.height(p.x, p.y)
	var turf := Palette.ground_at(p.x, p.y, h, 0.1, 0.0)
	var c := RoadRuts.verge_colour(p.x, p.y, h, 0.6)
	var to_track := Vector3(c.r - Palette.ROAD_TRACK.r, c.g - Palette.ROAD_TRACK.g, c.b - Palette.ROAD_TRACK.b).length()
	var turf_to_track := Vector3(turf.r - Palette.ROAD_TRACK.r, turf.g - Palette.ROAD_TRACK.g, turf.b - Palette.ROAD_TRACK.b).length()
	check(to_track < turf_to_track, "the verge sits between the turf and the track")
	WorldGen.reset()


func test_the_ruts_stay_put_with_the_verge() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	var a := RoadRuts.ruts()
	var b := RoadRuts.verges()
	var a2 := RoadRuts.ruts()
	check_eq(a.size(), a2.size(), "the verge's own rng leaves the ruts alone")
	check(b.size() > 0, "and it has patches")
	WorldGen.reset()


func test_the_grass_thins_toward_the_road() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	var half := WorldGen.ROAD_HALF_WIDTH
	var full := 0
	var near_sum := 0.0
	var far_sum := 0.0
	for road in WorldGen.roads():
		var line: PackedVector2Array = road
		for i in range(1, line.size(), 3):
			var a := line[i - 1]
			var b := line[i]
			if a.distance_to(b) < 1.0:
				continue
			var side := (b - a).normalized().orthogonal()
			var m := (a + b) * 0.5
			var near := m + side * (half + Grass.ROAD_CLEAR + 0.6)
			var far := m + side * (half + Grass.ROAD_CLEAR + Grass.ROAD_THIN + 2.0)
			if WorldGen.road_distance(near.x, near.y) < half + Grass.ROAD_CLEAR + 0.3:
				continue
			var gn := Grass.growth(near.x, near.y, WorldGen.height(near.x, near.y), 0.0)
			var gf := Grass.growth(far.x, far.y, WorldGen.height(far.x, far.y), 0.0)
			if gf <= 0.0:
				continue
			near_sum += gn
			far_sum += gf
			full += 1
	check(full > 50, "sampled the verge (%d spots)" % full)
	check(near_sum < far_sum * 0.6, "the verge's grass is thin (%.1f vs %.1f)" % [near_sum, far_sum])
	WorldGen.reset()
