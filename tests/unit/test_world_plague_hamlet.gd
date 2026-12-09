extends TestCase
## World stream: generator v4's plague hamlet (IslandGen.PLAGUE, RuinLayout.plague_hamlet,
## RuinKit's cordon, warning post and door boards): the hamlet the kingdom shut in, grade 3,
## on the map with its loot. Version 3 has none. Puts the world back to Ashgrove.


func _hamlets() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "plague_hamlet")


func test_version_three_has_none() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	check(_hamlets().is_empty(), "the live island has none")
	WorldGen.reset()


func test_version_four_has_one_far_from_spawn() -> void:
	for s in [1126, 7, 99]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		var hs := _hamlets()
		check_eq(hs.size(), 1, "seed %d has a plague hamlet" % s)
		for h in hs:
			check_eq(int(h.grade), 3, "grade 3")
			check_eq(Ruins.label(h.kind), "Plague Hamlet", "it has a name on the map")
			var sp := WorldGen.spawn_point()
			check(Vector2(h.pos.x - sp.x, h.pos.z - sp.z).length() >= 400.0, "seed %d: far from spawn" % s)
			check(WorldGen.road_distance(h.pos.x, h.pos.z) > float(h.radius), "seed %d: no road through the cordon" % s)
	WorldGen.reset()


func test_a_cordon_round_boarded_cottages_with_loot() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var h: Dictionary = _hamlets()[0]
	var plan := RuinLayout.plan(h)
	var count := {}
	for p in plan.pieces:
		count[p.piece] = count.get(p.piece, 0) + 1
		check((p.pos as Vector2).length() < RuinLayout.PLAGUE_YARD, "%s inside the yard" % p.piece)
	for k in ["cordon", "barricade", "warning_post", "graves", "well", "cart"]:
		check_eq(count.get(k, 0), 1, "one %s" % k)
	check(count.get("cottage", 0) >= 3, "three or four cottages (%d)" % count.get("cottage", 0))
	check(count.get("door_boards", 0) >= 1, "doors boarded shut")
	var kinds := {}
	for l in RuinLayout.loot_spots(h):
		kinds[l.kind] = kinds.get(l.kind, 0) + 1
		check(Vector2(l.pos.x - h.pos.x, l.pos.z - h.pos.z).length() < RuinLayout.PLAGUE_YARD + 1.0, "%s inside" % l.kind)
	check(kinds.get("chest", 0) >= 1, "at least one chest")
	check(kinds.get("body", 0) >= 2, "the dead")
	var stakes := 0
	for p in RuinKit.parts(h):
		check(p.color.s < 0.45 and p.color.v > 0.12, "the hamlet's %s is a muted natural" % p.name)
		if p.name == "cordon_stake":
			stakes += 1
	check(stakes > 40, "a ring of stakes (%d)" % stakes)
	WorldGen.reset()


func test_same_seed_same_hamlet() -> void:
	check_eq(RuinLayout.plague_hamlet(42), RuinLayout.plague_hamlet(42), "deterministic")
	check(str(RuinLayout.plague_hamlet(42)) != str(RuinLayout.plague_hamlet(43)), "another seed lays it out differently")
