extends TestCase
## World stream: generator v4's hermitage (IslandGen.HERMITAGE, RuinLayout.hermitage): a hermit's
## stone cell, cross, graves and garden up in the hills, away from the roads, on the map with
## its loot. Version 3 has none. Puts the world back to Ashgrove.


func _hermitages() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "hermitage")


func test_version_three_has_none() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	check(_hermitages().is_empty(), "the live island has none")
	WorldGen.reset()


func test_version_four_has_them_up_and_away() -> void:
	var far := 0
	var total := 0
	for s in [1126, 7, 99]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		var hs := _hermitages()
		check(hs.size() >= 1, "seed %d has a hermitage (%d)" % [s, hs.size()])
		for h in hs:
			total += 1
			check_eq(int(h.grade), 1, "grade 1")
			check(not Ruins.is_find(h.kind), "it is on the map")
			check_eq(Ruins.label(h.kind), "Hermitage", "it has a name on the map")
			check(WorldGen.road_distance(h.pos.x, h.pos.z) > WorldGen.ROAD_HALF_WIDTH + float(h.radius), "seed %d: no road runs through it" % s)
			if WorldGen.road_distance(h.pos.x, h.pos.z) >= IslandGen.HERMITAGE_ROAD - 1.0:
				far += 1
	check(far * 2 >= total, "most stand well away from the roads (%d of %d)" % [far, total])
	WorldGen.reset()


func test_a_cell_a_cross_and_graves_with_loot() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var h: Dictionary = _hermitages()[0]
	var plan := RuinLayout.plan(h)
	var count := {}
	for p in plan.pieces:
		count[p.piece] = count.get(p.piece, 0) + 1
		check((p.pos as Vector2).length() < RuinLayout.HERMIT_YARD, "%s inside the yard" % p.piece)
	check_eq(count, {"cottage": 1, "shrine": 1, "bench": 1, "graves": 1, "fence": 1, "rubble": 1}, "its pieces")
	var kinds := {}
	for l in RuinLayout.loot_spots(h):
		kinds[l.kind] = kinds.get(l.kind, 0) + 1
		check(Vector2(l.pos.x - h.pos.x, l.pos.z - h.pos.z).length() < RuinLayout.HERMIT_YARD + 1.0, "%s inside" % l.kind)
	check_eq(kinds.get("body", 0), 1, "the hermit")
	check_eq(kinds.get("sack", 0), 1, "the garden sack")
	check_eq(int(kinds.get("chest", 0)) + int(kinds.get("crate", 0)), 1, "the cell's chest or crate")
	for p in RuinKit.parts(h):
		check(p.color.s < 0.45 and p.color.v > 0.12, "the hermitage's %s is a muted natural" % p.name)
	WorldGen.reset()


func test_the_cross_faces_away_from_the_cell() -> void:
	for sd in [1, 2, 3, 4, 5]:
		var plan := RuinLayout.hermitage(sd)
		var cell: Vector2 = plan.pieces[0].pos
		var cross: Dictionary = plan.pieces[1]
		var front := Vector2(0.0, 1.0).rotated(-float(cross.rot))
		check(front.dot((cross.pos as Vector2) - cell) > 0.0, "seed %d: the cross's face is to the visitor" % sd)


func test_same_seed_same_hermitage() -> void:
	check_eq(RuinLayout.hermitage(42), RuinLayout.hermitage(42), "deterministic")
	check(str(RuinLayout.hermitage(42)) != str(RuinLayout.hermitage(43)), "another seed lays it out differently")
