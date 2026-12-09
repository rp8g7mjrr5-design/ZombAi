extends TestCase
## World stream: generator v4's field walls and hedgerows (FieldWalls): runs of dry-stone wall
## and hedge along old field edges in the farmland, kept off the roads, rivers, sites, spawn
## plot and resource nodes; muted, chunked, cheap to build. Version 3 has none. Puts the world
## back to Ashgrove.


func _island(s: int, v: int) -> void:
	WorldGen.configure(s, 3000.0, v)
	ResourceNodes.reset()


func test_version_three_has_no_field_walls() -> void:
	_island(1126, WorldGen.ISLAND_HILLS)
	check(FieldWalls.runs().is_empty(), "the live island has no field walls")
	check_eq(FieldWalls.build().get_child_count(), 0, "and builds none")
	WorldGen.reset()


func test_version_four_walls_the_farmland() -> void:
	for s in [1126, 7, 99]:
		_island(s, WorldGen.ISLAND_FINDS)
		var walls := 0.0
		var hedges := 0.0
		var sp := WorldGen.spawn_point()
		for run in FieldWalls.runs():
			var a: Vector2 = run.a
			var b: Vector2 = run.b
			check(a.distance_to(b) >= 4.0, "no stub runs")
			if run.kind == "wall":
				walls += a.distance_to(b)
			else:
				hedges += a.distance_to(b)
			for t in [0.0, 0.5, 1.0]:
				var p: Vector2 = a.lerp(b, t)
				check(Vector2(p.x - sp.x, p.y - sp.z).length() > FieldWalls.SPAWN_CLEAR - 4.0, "seed %d: not on the spawn plot" % s)
				check(WorldGen.road_distance(p.x, p.y) > WorldGen.ROAD_HALF_WIDTH, "seed %d: not across a road" % s)
				check(WorldGen.river_distance(p.x, p.y) > WorldGen.RIVER_HALF_WIDTH, "seed %d: not in a river" % s)
		check(walls > 2000.0 and walls < 12000.0, "seed %d: kilometres of wall, not a maze (%.0f m)" % [s, walls])
		check(hedges > 800.0 and hedges < 8000.0, "seed %d: and of hedge (%.0f m)" % [s, hedges])
	WorldGen.reset()


func test_walls_keep_off_sites_and_nodes() -> void:
	_island(1126, WorldGen.ISLAND_FINDS)
	var lay := FieldWalls.layout()
	var sites := WorldGen.ruin_sites()
	var checked := 0
	for layer in lay:
		for inst in lay[layer]:
			var o: Vector3 = inst[0].origin
			checked += 1
			if checked % 7 != 0:
				continue # a sample is enough, and keeps the test quick
			for s in sites:
				check(Vector2(o.x - s.pos.x, o.z - s.pos.z).length() > float(s.radius), "a %s stone inside %s" % [layer, s.kind])
	# Nothing stands on a resource node, so every node can still be reached.
	for layer in lay:
		for inst in lay[layer]:
			var o: Vector3 = inst[0].origin
			if ResourceNodes.near(o, 0.8).size() > 0:
				check(false, "a %s stone on a resource node at %s" % [layer, o])
				break
	check(checked > 3000, "plenty of stones and clumps (%d)" % checked)
	for layer in lay:
		for inst in lay[layer]:
			var o: Vector3 = inst[0].origin
			if WorldGen.road_distance(o.x, o.z) < WorldGen.ROAD_HALF_WIDTH + 0.5:
				check(false, "a %s stone on a road at %s" % [layer, o])
				break
	WorldGen.reset()


func test_stones_and_hedges_are_muted_and_low() -> void:
	_island(7, WorldGen.ISLAND_FINDS)
	var lay := FieldWalls.layout()
	for layer in lay:
		var tallest := 0.0
		for inst in lay[layer]:
			var c: Color = inst[1]
			check(c.s < 0.45 and c.v > 0.12, "%s colour is a muted natural" % layer)
			var xf: Transform3D = inst[0]
			tallest = maxf(tallest, xf.origin.y + xf.basis.y.length() * 0.5 - Terrain.height(xf.origin.x, xf.origin.z))
		check(tallest < (1.3 if layer == "FieldWalls" else 4.0), "%s stay low (%.2f m)" % [layer, tallest])
	check(lay.FieldWalls.size() + lay.Hedges.size() < 16000, "a budget of instances (%d)" % (lay.FieldWalls.size() + lay.Hedges.size()))
	WorldGen.reset()


func test_they_are_chunked_with_a_draw_distance() -> void:
	_island(1126, WorldGen.ISLAND_FINDS)
	var root := FieldWalls.build()
	check_eq(root.get_child_count(), 2, "walls and hedges")
	for layer in root.get_children():
		check(layer.get_child_count() > 20, "%s split into chunks (%d)" % [layer.name, layer.get_child_count()])
		var c: GeometryInstance3D = layer.get_child(0)
		check(c.visibility_range_end > 0.0 and c.visibility_range_end < 450.0, "%s fades out with distance" % layer.name)
	root.free()
	WorldGen.reset()


func test_same_world_same_walls() -> void:
	_island(99, WorldGen.ISLAND_FINDS)
	var a := str(FieldWalls.runs())
	WorldGen.reset()
	_island(99, WorldGen.ISLAND_FINDS)
	check_eq(str(FieldWalls.runs()), a, "the same island draws the same walls")
	WorldGen.reset()
