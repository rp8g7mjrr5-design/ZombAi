extends TestCase
## World stream: generator v4's drowned chapel (IslandGen.DROWNED, RuinLayout.drowned_chapel,
## RuinKit's boardwalk): a marsh parish's church the water came up round, on the map, with its
## loot. Version 3 has none. Puts the world back to Ashgrove.


func _chapels() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "drowned_chapel")


func test_version_three_has_none() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	check(_chapels().is_empty(), "the live island has none")
	WorldGen.reset()


func test_version_four_has_one_in_the_marsh() -> void:
	var in_marsh := 0
	for s in [1126, 7, 99]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		var cs := _chapels()
		check_eq(cs.size(), 1, "seed %d has a drowned chapel" % s)
		for c in cs:
			check_eq(int(c.grade), 2, "grade 2")
			check(not Ruins.is_find(c.kind), "it is on the map")
			check_eq(Ruins.label(c.kind), "Drowned Chapel", "it has a name on the map")
			var near_marsh := false
			for k in 8:
				var q := Vector2(c.pos.x, c.pos.z) + Vector2.from_angle(TAU * k / 8.0) * 22.0
				if WorldGen.biome_at(q.x, q.y) == "marsh":
					near_marsh = true
			if near_marsh:
				in_marsh += 1
	check(in_marsh >= 2, "most stand in the marsh (%d of 3)" % in_marsh)
	WorldGen.reset()


func test_a_chapel_a_churchyard_and_a_boardwalk_with_loot() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var c: Dictionary = _chapels()[0]
	var plan := RuinLayout.plan(c)
	var count := {}
	for p in plan.pieces:
		count[p.piece] = count.get(p.piece, 0) + 1
		check((p.pos as Vector2).length() < RuinLayout.DROWNED_YARD, "%s inside the yard" % p.piece)
	check_eq(count, {"chapel": 1, "graves": 1, "boardwalk": 1, "marsh_pools": 1}, "its pieces")
	var kinds := {}
	for l in RuinLayout.loot_spots(c):
		kinds[l.kind] = kinds.get(l.kind, 0) + 1
		check(Vector2(l.pos.x - c.pos.x, l.pos.z - c.pos.z).length() < RuinLayout.DROWNED_YARD + 1.0, "%s inside" % l.kind)
	check_eq(kinds, {"body": 2, "chest": 1, "crate": 1, "sack": 1}, "its loot")
	var planks := 0
	for p in RuinKit.parts(c):
		check(p.color.s < 0.45 and p.color.v > 0.12, "the chapel's %s is a muted natural" % p.name)
		if p.name == "boardwalk_plank":
			planks += 1
	check(planks > 10, "a boardwalk of planks (%d)" % planks)
	WorldGen.reset()


func test_same_seed_same_chapel() -> void:
	check_eq(RuinLayout.drowned_chapel(42), RuinLayout.drowned_chapel(42), "deterministic")
	check(str(RuinLayout.drowned_chapel(42)) != str(RuinLayout.drowned_chapel(43)), "another seed lays it out differently")
