extends TestCase
## World stream: generator v4's road dressing (RoadDressing): milestones, wayside crosses, fallen
## signposts, cart wheels and dropped bundles set back off the verge of the king's roads, every
## minute or two of walking, never on the road, a site, a resource node or the spawn plot; muted
## and cheap. Version 3 has none. Puts the world back to Ashgrove.


func _island(s: int, v: int) -> void:
	WorldGen.configure(s, 3000.0, v)
	ResourceNodes.reset()


func test_version_three_has_none() -> void:
	_island(1126, WorldGen.ISLAND_HILLS)
	check(RoadDressing.spots().is_empty(), "the live island's roads are bare as before")
	check_eq(RoadDressing.build().get_child_count(), 0, "and nothing is built")
	WorldGen.reset()


func test_version_four_dresses_the_roads() -> void:
	for s in [1126, 7, 99]:
		_island(s, WorldGen.ISLAND_FINDS)
		var spots := RoadDressing.spots()
		var road := 0.0
		for r in WorldGen.roads():
			for i in range(1, r.size()):
				road += r[i - 1].distance_to(r[i])
		check(spots.size() > road / 300.0, "seed %d: something every few hundred metres of road (%d on %.0f m)" % [s, spots.size(), road])
		var kinds := {}
		var sp := WorldGen.spawn_point()
		for d in spots:
			kinds[d.kind] = true
			var p: Vector2 = d.pos
			var rd := WorldGen.road_distance(p.x, p.y)
			check(rd > WorldGen.ROAD_HALF_WIDTH and rd < WorldGen.ROAD_HALF_WIDTH + 4.0, "seed %d: by the road, not on it (%.1f m)" % [s, rd])
			check(Vector2(p.x - sp.x, p.y - sp.z).length() > RoadDressing.SPAWN_CLEAR - 0.01, "not on the spawn plot")
			check(Ruins.at(Vector3(p.x, 0.0, p.y)).is_empty(), "not on a site")
			for o in spots:
				if o != d:
					check((o.pos as Vector2).distance_to(p) >= RoadDressing.MIN_GAP - 0.01, "never two together")
		check(kinds.size() >= 4, "seed %d: a mix of kinds (%d)" % [s, kinds.size()])
	WorldGen.reset()


func test_parts_are_muted_small_and_few() -> void:
	_island(99, WorldGen.ISLAND_FINDS)
	var ps := RoadDressing.parts()
	for p in ps:
		var c: Color = p.color
		check(c.s < 0.45 and c.v > 0.12, "%s is a muted natural" % p.name)
		var o: Vector3 = p.xform.origin
		check(o.y - Terrain.height(o.x, o.z) < 3.0, "%s stands low by the road" % p.name)
	check(ps.size() > 100 and ps.size() < 600, "a few hundred parts in all (%d)" % ps.size())
	var root := RoadDressing.build()
	check(root.get_child_count() >= 3, "chunked by mesh")
	for layer in root.get_children():
		var c: GeometryInstance3D = layer.get_child(0)
		check(c.visibility_range_end > 0.0, "%s fades with distance" % layer.name)
	root.free()
	WorldGen.reset()


func test_same_world_same_dressing() -> void:
	_island(7, WorldGen.ISLAND_FINDS)
	var a := str(RoadDressing.spots())
	WorldGen.reset()
	_island(7, WorldGen.ISLAND_FINDS)
	check_eq(str(RoadDressing.spots()), a, "the same island dresses its roads the same")
	WorldGen.reset()
