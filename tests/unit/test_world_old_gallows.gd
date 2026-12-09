extends TestCase
## World stream: generator v4's old gallows (IslandGen.GALLOWS, RuinLayout.old_gallows,
## RuinKit's gallows and gibbet): the hundred's hanging place beside a road, on the map, with
## its loot. Version 3 has none. Puts the world back to Ashgrove.


func _gallows() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "old_gallows")


func test_version_three_has_none() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	check(_gallows().is_empty(), "the live island has none")
	WorldGen.reset()


func test_version_four_has_them_beside_a_road() -> void:
	for s in [1126, 7, 99]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		var gs := _gallows()
		check(gs.size() >= 1, "seed %d has an old gallows (%d)" % [s, gs.size()])
		for g in gs:
			check_eq(int(g.grade), 1, "grade 1")
			check(not Ruins.is_find(g.kind), "it is on the map")
			check_eq(Ruins.label(g.kind), "Old Gallows", "it has a name on the map")
			var front := RuinLayout.to_world(g, Vector2(0.0, IslandGen.GALLOWS_ROAD))
			check(WorldGen.road_distance(front.x, front.z) < WorldGen.ROAD_HALF_WIDTH + 1.5,
				"seed %d: the road runs past its front" % s)
			check(WorldGen.road_distance(g.pos.x, g.pos.z) > WorldGen.ROAD_HALF_WIDTH + 3.0,
				"seed %d: no road runs through the gallows" % s)
	WorldGen.reset()


func test_a_gallows_a_gibbet_and_graves_with_loot() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var g: Dictionary = _gallows()[0]
	var plan := RuinLayout.plan(g)
	var count := {}
	for p in plan.pieces:
		count[p.piece] = count.get(p.piece, 0) + 1
		check((p.pos as Vector2).length() < RuinLayout.GALLOWS_YARD, "%s inside the yard" % p.piece)
	check_eq(count, {"gallows": 1, "gibbet": 1, "graves": 1}, "its pieces")
	var kinds := {}
	for l in RuinLayout.loot_spots(g):
		kinds[l.kind] = kinds.get(l.kind, 0) + 1
		check(Vector2(l.pos.x - g.pos.x, l.pos.z - g.pos.z).length() < RuinLayout.GALLOWS_YARD + 1.0, "%s inside" % l.kind)
	check_eq(kinds, {"body": 2, "sack": 1}, "its loot")
	var names := {}
	var top := 0.0
	for p in RuinKit.parts(g):
		check(p.color.s < 0.45 and p.color.v > 0.12, "the gallows' %s is a muted natural" % p.name)
		names[p.name] = true
		if p.far:
			top = maxf(top, p.xform.origin.y - g.pos.y)
	for n in ["gallows_beam", "gallows_rope", "gibbet_post", "gibbet_bar"]:
		check(names.has(n), "it has a %s" % n)
	check(top > 3.5, "the frame stands tall enough to see from the road (%.1f m)" % top)
	WorldGen.reset()


func test_same_seed_same_gallows() -> void:
	check_eq(RuinLayout.old_gallows(42), RuinLayout.old_gallows(42), "deterministic")
	check(str(RuinLayout.old_gallows(42)) != str(RuinLayout.old_gallows(43)), "another seed lays it out differently")
