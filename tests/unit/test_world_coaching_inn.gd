extends TestCase
## World stream: generator v4's coaching inns (IslandGen.INN, RuinLayout.coaching_inn): a hamlet
## on the king's road, the inn and stable on one side, the smithy and a cottage on the other, the
## road straight through, on the map, with its loot. Version 3 has none. Puts the world back to
## Ashgrove.


func _inns() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "coaching_inn")


func test_version_three_has_no_inn() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	check(_inns().is_empty(), "the live island has none")
	WorldGen.reset()


func test_version_four_has_inns_astride_the_road() -> void:
	for s in [1126, 7, 99]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		var inns := _inns()
		check(inns.size() >= 1 and inns.size() <= 2, "seed %d has an inn or two (%d)" % [s, inns.size()])
		for v in inns:
			check_eq(int(v.grade), 2, "grade 2")
			check(not Ruins.is_find(v.kind), "it is on the map")
			check_eq(Ruins.label(v.kind), "Coaching Inn", "it has a name on the map")
			# The road runs along local x right through it, and the buildings stand off it.
			for x in [-16.0, 0.0, 16.0]:
				var q := RuinLayout.to_world(v, Vector2(x, 0.0))
				check(WorldGen.road_distance(q.x, q.z) <= WorldGen.ROAD_HALF_WIDTH + 0.5, "seed %d: the road runs through (%.1f)" % [s, WorldGen.road_distance(q.x, q.z)])
			for p in RuinLayout.plan(v).pieces:
				if p.piece in ["townhouse", "barn", "hut", "cottage"]:
					var w := RuinLayout.to_world(v, p.pos)
					check(WorldGen.road_distance(w.x, w.z) > WorldGen.ROAD_HALF_WIDTH + 3.0, "seed %d: the %s stands off the road" % [s, p.piece])
	WorldGen.reset()


func test_an_inn_is_a_hamlet_with_loot() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var v: Dictionary = _inns()[0]
	var plan := RuinLayout.plan(v)
	var count := {}
	for p in plan.pieces:
		count[p.piece] = count.get(p.piece, 0) + 1
		check((p.pos as Vector2).length() < RuinLayout.INN_YARD, "%s inside the yard" % p.piece)
	for k in ["townhouse", "barn", "hut", "cottage", "well", "cart", "trestle"]:
		check_eq(int(count.get(k, 0)), 1, "one %s" % k)
	var spots := RuinLayout.loot_spots(v)
	check_eq(spots.size(), 7, "seven loot spots")
	var kinds := {}
	for l in spots:
		kinds[l.kind] = kinds.get(l.kind, 0) + 1
	check_eq(int(kinds.get("chest", 0)), 1, "the innkeeper's chest")
	check_eq(int(kinds.get("body", 0)), 2, "two of the dead")
	for p in RuinKit.parts(v):
		check(p.color.s < 0.45 and p.color.v > 0.12, "the inn's %s is a muted natural" % p.name)
	WorldGen.reset()


func test_same_seed_same_inn() -> void:
	check_eq(RuinLayout.coaching_inn(42), RuinLayout.coaching_inn(42), "deterministic")
	check(str(RuinLayout.coaching_inn(42)) != str(RuinLayout.coaching_inn(43)), "another seed lays it out differently")
