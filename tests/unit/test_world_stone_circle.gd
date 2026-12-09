extends TestCase
## World stream: generator v4's stone circle (IslandGen.CIRCLE, RuinLayout.stone_circle,
## RuinKit's stone ring and altar): a ring of standing stones on a rise, on the map, with its
## loot. Version 3 has none. Puts the world back to Ashgrove.


func _circles() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "stone_circle")


func test_version_three_has_none() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	check(_circles().is_empty(), "the live island has none")
	WorldGen.reset()


func test_version_four_has_one_on_a_rise() -> void:
	for s in [1126, 7, 99]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		var cs := _circles()
		check(cs.size() >= 1, "seed %d has a stone circle (%d)" % [s, cs.size()])
		for c in cs:
			check_eq(int(c.grade), 1, "grade 1")
			check(not Ruins.is_find(c.kind), "it is on the map")
			check_eq(Ruins.label(c.kind), "Stone Circle", "it has a name on the map")
			check(WorldGen.road_distance(c.pos.x, c.pos.z) > float(c.radius), "seed %d: no road runs through it" % s)
	WorldGen.reset()


func test_a_ring_an_altar_and_loot() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var c: Dictionary = _circles()[0]
	var plan := RuinLayout.plan(c)
	var count := {}
	for p in plan.pieces:
		count[p.piece] = count.get(p.piece, 0) + 1
	check_eq(count, {"stone_ring": 1, "altar_stone": 1}, "its pieces")
	var ring: Array = plan.pieces[0].stones
	check(ring.size() >= 11, "a full ring (%d stones)" % ring.size())
	var portals := ring.filter(func(s): return bool(s.portal))
	check_eq(portals.size(), 2, "two portal stones")
	for p in portals:
		check((p.pos as Vector2).y > 0.0, "the portals stand on the entrance (+z) side")
	for s in ring:
		check((s.pos as Vector2).length() < RuinLayout.CIRCLE_YARD, "stones inside the yard")
	var kinds := {}
	for l in RuinLayout.loot_spots(c):
		kinds[l.kind] = kinds.get(l.kind, 0) + 1
		check(Vector2(l.pos.x - c.pos.x, l.pos.z - c.pos.z).length() < RuinLayout.CIRCLE_YARD + 1.0, "%s inside" % l.kind)
	check_eq(kinds, {"body": 1, "crate": 1, "sack": 1}, "its loot")
	var top := 0.0
	for p in RuinKit.parts(c):
		check(p.color.s < 0.45 and p.color.v > 0.12, "the circle's %s is a muted natural" % p.name)
		if p.far:
			top = maxf(top, p.xform.origin.y - c.pos.y)
	check(top > 2.0, "the stones stand tall enough to see across the moor (%.1f m)" % top)
	WorldGen.reset()


func test_same_seed_same_circle() -> void:
	check_eq(RuinLayout.stone_circle(42), RuinLayout.stone_circle(42), "deterministic")
	check(str(RuinLayout.stone_circle(42)) != str(RuinLayout.stone_circle(43)), "another seed lays it out differently")
