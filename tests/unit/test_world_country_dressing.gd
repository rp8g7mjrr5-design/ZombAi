extends TestCase
## World stream: generator v4's countryside dressing (CountryDressing): haycocks, scarecrows,
## ploughs, skeps, standing stones, barrows, stone circles, dead trees and fallen logs scattered
## between the sites, so the open land between towns has things in it. Kept off roads, rivers,
## sites, field walls, the spawn plot and resource nodes; muted; deterministic. Version 3 has
## none. Puts the world back to Ashgrove.


func _island(s: int, v: int) -> void:
	WorldGen.configure(s, 3000.0, v)
	ResourceNodes.reset()


func test_version_three_has_no_dressing() -> void:
	_island(1126, WorldGen.ISLAND_HILLS)
	check(CountryDressing.spots().is_empty(), "the live island is left as it is")
	check_eq(CountryDressing.build().get_child_count(), 0, "and builds nothing")
	WorldGen.reset()


func test_version_four_dresses_the_land() -> void:
	var seen := {}
	for s in [1126, 7, 99]:
		_island(s, WorldGen.ISLAND_FINDS)
		var spots := CountryDressing.spots()
		check(spots.size() > 80 and spots.size() < 900, "seed %d: a few hundred things to find, not clutter (%d)" % [s, spots.size()])
		for sp in spots:
			seen[sp.kind] = true
	for k in CountryDressing.KINDS:
		check(seen.has(k), "some island has a %s" % k)
	WorldGen.reset()


func test_spots_keep_clear() -> void:
	_island(1126, WorldGen.ISLAND_FINDS)
	var sites := WorldGen.ruin_sites()
	var spawn := WorldGen.spawn_point()
	var walls := FieldWalls.runs()
	for sp in CountryDressing.spots():
		var p: Vector2 = sp.pos
		var reach := float(CountryDressing.REACH[sp.kind])
		check(WorldGen.road_distance(p.x, p.y) > WorldGen.ROAD_HALF_WIDTH + reach, "%s off the road" % sp.kind)
		check(WorldGen.river_distance(p.x, p.y) > WorldGen.RIVER_HALF_WIDTH + reach, "%s out of the river" % sp.kind)
		check(Vector2(p.x - spawn.x, p.y - spawn.z).length() >= CountryDressing.SPAWN_CLEAR, "%s off the spawn plot" % sp.kind)
		for site in sites:
			check(Vector2(p.x - site.pos.x, p.y - site.pos.z).length() > float(site.radius) + reach, "%s outside %s" % [sp.kind, site.kind])
		for w in walls:
			check(CountryDressing._seg_dist(p, w.a, w.b) > reach, "%s not on a field wall" % sp.kind)
		var h := WorldGen.height(p.x, p.y)
		check(ResourceNodes.near(Vector3(p.x, h, p.y), reach).is_empty(), "%s not on a resource node" % sp.kind)
	WorldGen.reset()


func test_parts_are_muted_and_grounded() -> void:
	_island(1126, WorldGen.ISLAND_FINDS)
	var parts := CountryDressing.parts()
	check(parts.size() > 500, "real geometry (%d parts)" % parts.size())
	for p in parts:
		var c: Color = p.color
		check(c.s < 0.45, "%s is muted (s %.2f)" % [p.name, c.s])
		check(c.v > 0.12, "%s is not black (v %.2f)" % [p.name, c.v])
		check(str(p.layer) in ["RuinStone", "RuinWood", "RuinThatch", "RuinRound", "RuinCone"], "%s on a known layer" % p.name)
	var node := CountryDressing.build()
	check(node.get_child_count() >= 3, "chunked into layers")
	for c in node.get_children():
		check(str(c.name).begins_with("Country"), "%s is a Country layer" % c.name)
		check(Chunks.RANGES.has(str(c.name)), "%s has a draw range" % c.name)
	node.free()
	WorldGen.reset()


func test_dressing_is_deterministic() -> void:
	_island(7, WorldGen.ISLAND_FINDS)
	var a := CountryDressing.spots().duplicate(true)
	_island(1126, WorldGen.ISLAND_FINDS)
	CountryDressing.spots()
	_island(7, WorldGen.ISLAND_FINDS)
	var b := CountryDressing.spots()
	check_eq(a.size(), b.size(), "same count for the same seed")
	for i in mini(a.size(), b.size()):
		check(a[i].kind == b[i].kind and a[i].pos.is_equal_approx(b[i].pos), "spot %d is the same" % i)
	WorldGen.reset()
