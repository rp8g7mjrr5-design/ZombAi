extends TestCase
## World stream: generator v4's wayside smithy (IslandGen.SMITHY, RuinLayout.smithy,
## RuinKit's forge): the smith who shod the road's horses, his forge open to the road, on the
## map with its loot. Version 3 has none. Puts the world back to Ashgrove.


func _smithies() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "wayside_smithy")


func test_version_three_has_none() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	check(_smithies().is_empty(), "the live island has none")
	WorldGen.reset()


func test_version_four_has_them_beside_a_road() -> void:
	for s in [1126, 7, 99]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		var ss := _smithies()
		check(ss.size() >= 1, "seed %d has a wayside smithy (%d)" % [s, ss.size()])
		for m in ss:
			check_eq(int(m.grade), 2, "grade 2")
			check(not Ruins.is_find(m.kind), "it is on the map")
			check_eq(Ruins.label(m.kind), "Wayside Smithy", "it has a name on the map")
			var front := RuinLayout.to_world(m, Vector2(0.0, IslandGen.SMITHY_ROAD))
			check(WorldGen.road_distance(front.x, front.z) < WorldGen.ROAD_HALF_WIDTH + 1.5,
				"seed %d: the road runs past the forge" % s)
			for q in [Vector2.ZERO, Vector2(6.5, -4.0), Vector2(-6.5, -4.0)]:
				var w := RuinLayout.to_world(m, q)
				check(WorldGen.road_distance(w.x, w.z) > WorldGen.ROAD_HALF_WIDTH + 2.0,
					"seed %d: no road runs through the yard at %s" % [s, q])
	WorldGen.reset()


func test_a_forge_a_cottage_and_a_woodpile_with_loot() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var m: Dictionary = _smithies()[0]
	var plan := RuinLayout.plan(m)
	var count := {}
	for p in plan.pieces:
		count[p.piece] = count.get(p.piece, 0) + 1
		check((p.pos as Vector2).length() < RuinLayout.SMITHY_YARD, "%s inside the yard" % p.piece)
	check_eq(count, {"forge": 1, "cottage": 1, "logpile": 1}, "its pieces")
	var kinds := {}
	for l in RuinLayout.loot_spots(m):
		kinds[l.kind] = kinds.get(l.kind, 0) + 1
		check(Vector2(l.pos.x - m.pos.x, l.pos.z - m.pos.z).length() < RuinLayout.SMITHY_YARD + 1.0, "%s inside" % l.kind)
	check_eq(kinds, {"body": 1, "chest": 1, "crate": 1, "sack": 1}, "its loot")
	var names := {}
	var top := 0.0
	for p in RuinKit.parts(m):
		check(p.color.s < 0.45 and p.color.v > 0.12, "the smithy's %s is a muted natural" % p.name)
		names[p.name] = true
		if p.far:
			top = maxf(top, p.xform.origin.y - m.pos.y)
	for n in ["anvil", "forge_hearth", "forge_stack", "bellows", "trough"]:
		check(names.has(n), "it has a %s" % n)
	check(top > 4.0, "the stack stands over the roof (%.1f m)" % top)
	WorldGen.reset()


func test_same_seed_same_smithy() -> void:
	check_eq(RuinLayout.smithy(42), RuinLayout.smithy(42), "deterministic")
	check(str(RuinLayout.smithy(42)) != str(RuinLayout.smithy(43)), "another seed lays it out differently")
