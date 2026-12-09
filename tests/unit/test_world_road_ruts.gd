extends TestCase
## World stream: cart ruts down the king's roads (RoadRuts): two thin dark strips a gauge apart,
## following the road, broken here and there, kept off bridges and water. Looks only; every
## island with roads, none on Ashgrove. Puts the world back to Ashgrove.


func test_ruts_follow_the_roads() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	var all := RoadRuts.instances()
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
