extends TestCase
## World stream: generator v4's old motte (IslandGen.MOTTE, RuinLayout.motte): an earth mound
## lifted over the land, a ring of stakes round its top and a stone keep, on the map with its
## loot. Version 3 has none. Puts the world back to Ashgrove.


func _mottes() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "old_motte")


func test_version_three_has_none() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	check(_mottes().is_empty(), "the live island has none")
	WorldGen.reset()


func test_version_four_raises_a_mound() -> void:
	for s in [1126, 7, 99]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		Terrain.height(0.0, 0.0)
		var ms := _mottes()
		check(ms.size() >= 1, "seed %d has an old motte (%d)" % [s, ms.size()])
		for m in ms:
			check_eq(int(m.grade), 2, "grade 2")
			check(not Ruins.is_find(m.kind), "it is on the map")
			check_eq(Ruins.label(m.kind), "Old Motte", "it has a name on the map")
			check(absf(Terrain.height(m.pos.x, m.pos.z) - float(m.pos.y)) < 0.3, "seed %d: the site stands on the mound's top" % s)
			# Over its foot all round: by MOTTE_LIFT on average, and still a clear rise on the uphill side.
			var sum := 0.0
			var least := INF
			for k in 8:
				var q := Vector2(m.pos.x, m.pos.z) + Vector2.from_angle(TAU * k / 8.0) * (float(m.radius) + IslandGen.MOTTE_BLEND + 2.0)
				var rise := float(m.pos.y) - Terrain.height(q.x, q.y)
				sum += rise
				least = minf(least, rise)
			check(sum / 8.0 > IslandGen.MOTTE_LIFT * 0.75, "seed %d: the mound stands over its foot (%.1f m on average)" % [s, sum / 8.0])
			check(least > 2.5, "seed %d: even uphill it rises (%.1f m)" % [s, least])
			check(WorldGen.road_distance(m.pos.x, m.pos.z) > float(m.radius) + IslandGen.MOTTE_BLEND, "seed %d: no road runs over it" % s)
	WorldGen.reset()


func test_stakes_a_keep_and_its_loot() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var m: Dictionary = _mottes()[0]
	var plan := RuinLayout.plan(m)
	var count := {}
	for p in plan.pieces:
		count[p.piece] = count.get(p.piece, 0) + 1
	check_eq(count, {"palisade": 1, "watchtower": 1, "firering": 1}, "its pieces")
	var kinds := []
	for l in RuinLayout.loot_spots(m):
		kinds.append(l.kind)
		check(Vector2(l.pos.x - m.pos.x, l.pos.z - m.pos.z).length() < RuinLayout.MOTTE_RING, "%s inside the stakes" % l.kind)
	kinds.sort()
	check_eq(kinds, ["body", "chest", "crate", "sack"], "the keep's chest, the garrison, the stores")
	var parts := RuinKit.parts(m)
	var top := -INF
	for p in parts:
		check(p.color.s < 0.45 and p.color.v > 0.12, "the motte's %s is a muted natural" % p.name)
		top = maxf(top, (p.xform.origin as Vector3).y - float(m.pos.y))
	check(top > 6.0, "the keep stands tall on the mound (%.1f m)" % top)
	WorldGen.reset()


func test_same_seed_same_motte() -> void:
	check_eq(RuinLayout.motte(42), RuinLayout.motte(42), "deterministic")
	check(str(RuinLayout.motte(42)) != str(RuinLayout.motte(43)), "another seed lays it out differently")
