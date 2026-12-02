extends TestCase
## World stream: the abandoned village (Basics 4, grade 2), its houses round the well. Four or
## five cottages face a green, one with its whole roof and a chest inside, a crate in each
## of the others, two bodies on the green and a sack by the cart: laid out by RuinLayout.village
## and drawn by RuinKit on the very same spots. Puts the world back to Ashgrove, because the
## config is global.

const SEEDS := [1126, 7]


func _villages() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "abandoned_village")


func _by_piece(p: Dictionary, kind: String) -> Array:
	return p.pieces.filter(func(x): return x.piece == kind)


## True if `at` (pad metres) is inside a cottage's walls, grown by `margin`.
func _inside(house: Dictionary, at: Vector2, margin: float) -> bool:
	var l := (at - (house.pos as Vector2)).rotated(float(house.rot)) # back to the house's frame
	return absf(l.x) < house.size.x * 0.5 + margin and absf(l.y) < house.size.y * 0.5 + margin


func test_every_island_has_a_village_with_more_loot_than_grade_one() -> void:
	for s in SEEDS:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND)
		check(RuinLayout.has_plan("abandoned_village"), "the village has a set piece")
		var villages := _villages()
		check(villages.size() >= 1, "seed %d has an abandoned village" % s)
		var all := RuinLayout.all_loot_spots()
		for r in villages:
			check_eq(int(r.grade), 2, "the village is grade 2")
			var spots := RuinLayout.loot_spots(r)
			check(spots.size() >= 7, "more spots than any grade 1 ruin (%d)" % spots.size())
			var kinds := spots.map(func(l): return l.kind)
			check_eq(kinds.count("chest"), 1, "one chest, in the house that still has its roof")
			check_eq(kinds.count("body"), 2, "two bodies on the green")
			check_eq(kinds.count("sack"), 1, "a sack by the cart")
			check(kinds.count("crate") >= 3, "a crate in each other house")
			for l in spots:
				var flat := Vector2(l.pos.x - r.pos.x, l.pos.z - r.pos.z).length()
				check(flat < RuinLayout.VILLAGE_YARD, "%s is in the village (%.1f m)" % [l.kind, flat])
				check(absf(l.pos.y - Terrain.height(l.pos.x, l.pos.z)) < 0.001, "%s sits on the ground" % l.kind)
			for i in spots.size():
				for j in range(i + 1, spots.size()):
					check(spots[i].pos.distance_to(spots[j].pos) > 1.5, "loot spots are apart")
			check_eq(all.filter(func(l): return l.get("ruin_id", -1) == r.id).size(), spots.size(), "the server's loot list holds the village's spots")
	WorldGen.reset()


func test_same_seed_same_village_new_seed_new_village() -> void:
	var a := RuinLayout.village(42)
	check_eq(RuinLayout.village(42), a, "deterministic")
	check(str(a) != str(RuinLayout.village(43)), "another seed lays it out differently")
	check(str(RuinLayout.village(0, Vector3(10, 0, 20))) != str(RuinLayout.village(0, Vector3(300, 0, -50))), "a version 1 kingdom falls back to the site")


func test_houses_face_the_well_stand_apart_and_leave_the_gap() -> void:
	var halves := 0
	var gones := 0
	for seed in range(1, 80):
		var p := RuinLayout.village(seed)
		var houses := _by_piece(p, "cottage")
		check(houses.size() >= 4 and houses.size() <= 5, "four or five houses (seed %d)" % seed)
		check_eq(houses.filter(func(h): return h.roof == "whole").size(), 1, "exactly one house keeps its roof (seed %d)" % seed)
		halves += houses.filter(func(h): return h.roof == "half").size()
		gones += houses.filter(func(h): return h.roof == "gone").size()
		var well: Dictionary = _by_piece(p, "well")[0]
		var cart: Dictionary = _by_piece(p, "cart")[0]
		for i in houses.size():
			var h: Dictionary = houses[i]
			var reach: float = (h.size as Vector2).length() * 0.5
			check((h.pos as Vector2).length() + reach < RuinLayout.VILLAGE_YARD, "house inside the village (seed %d)" % seed)
			var front := Vector2(0.0, 1.0).rotated(-float(h.rot))
			var to_well := ((well.pos as Vector2) - (h.pos as Vector2)).normalized()
			check(front.dot(to_well) > 0.95, "house %d faces the well (seed %d)" % [i, seed])
			var off := absf(angle_difference(float(p.gap), ((h.pos as Vector2) - (well.pos as Vector2)).angle()))
			check(off > RuinLayout.VILLAGE_GAP * 0.8, "house %d keeps out of the landmark's side (seed %d)" % [i, seed])
			check(not _inside(h, well.pos, 2.0), "the well is clear of house %d (seed %d)" % [i, seed])
			check(not _inside(h, cart.pos, 1.0), "the cart is clear of house %d (seed %d)" % [i, seed])
			for j in range(i + 1, houses.size()):
				var o: Dictionary = houses[j]
				var gap_m: float = (h.pos as Vector2).distance_to(o.pos) - reach - (o.size as Vector2).length() * 0.5
				check(gap_m > 1.0, "houses %d and %d stand apart (%.1f m, seed %d)" % [i, j, gap_m, seed])
			# The chest or crate inside this house, off the walls; nothing else inside.
			for l in p.loot:
				if l.kind == "chest" or l.kind == "crate":
					if _inside(h, l.pos, 0.0):
						check(_inside(h, l.pos, -0.8), "%s off the walls (seed %d)" % [l.kind, seed])
				else:
					check(not _inside(h, l.pos, 0.8), "%s is outside house %d (seed %d)" % [l.kind, i, seed])
		for l in p.loot:
			if l.kind == "chest" or l.kind == "crate":
				check(houses.any(func(h): return _inside(h, l.pos, -0.8)), "the %s is in a house (seed %d)" % [l.kind, seed])
			if l.kind == "chest":
				check(houses.any(func(h): return h.roof == "whole" and _inside(h, l.pos, 0.0)), "the chest is in the roofed house (seed %d)" % seed)
			if l.kind == "body":
				check((l.pos as Vector2).distance_to(well.pos) > 2.0, "a body is off the well (seed %d)" % seed)
	check(halves > 20 and gones > 40, "both broken kinds turn up (%d half, %d gone)" % [halves, gones])


func test_kit_parts_are_grounded_muted_and_the_roofline_is_drawn_far() -> void:
	var villages: Array = []
	for s in SEEDS:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND)
		villages = _villages()
		if villages.size() > 0:
			break
	check(villages.size() >= 1, "an island has a village")
	for r in villages:
		var ps := RuinKit.parts(r)
		check(ps.size() > 120 and ps.size() < 450, "a village inside a small budget (%d parts)" % ps.size())
		var tallest := 0.0
		for p in ps:
			check(p.layer in RuinKit.LAYERS, "%s is on a known layer" % p.name)
			var o: Vector3 = p.xform.origin
			check(Vector2(o.x - r.pos.x, o.z - r.pos.z).length() < RuinLayout.VILLAGE_YARD + 1.0, "%s stays in the village" % p.name)
			check(o.y > Terrain.height(o.x, o.z) - 0.2, "%s is not under the ground" % p.name)
			check(absf(p.xform.basis.determinant()) > 0.000001, "%s has a real size" % p.name)
			check(p.color.s < 0.45, "%s is a muted natural (%.2f)" % [p.name, p.color.s])
			check(p.color.v > 0.12, "%s is never black" % p.name)
			var top := o.y - Terrain.height(o.x, o.z) + absf(p.xform.basis.y.y) * 0.5
			tallest = maxf(tallest, top)
		check(tallest > 3.8 and tallest < 5.5, "the roofline stands about 4.5 m (%.1f)" % tallest)
		check(ps.filter(func(p): return p.name == "cottage_ridge" and p.far).size() == 1, "the one whole roof's ridge is drawn far")
		check(ps.filter(func(p): return p.name == "cottage_roof" and p.far).size() >= 2, "its roof slopes are drawn far")
		for l in RuinLayout.loot_spots(r):
			var near := ps.filter(func(p): return p.name == l.kind or p.name == "body_cloak" and l.kind == "body")
			var on := near.filter(func(p): return Vector2(p.xform.origin.x - l.pos.x, p.xform.origin.z - l.pos.z).length() < 0.05)
			check(on.size() == 1, "%s drawn on its spot" % l.kind)
	var root := RuinKit.build()
	var nodes := 0
	for n in root.get_children():
		if str(n.get_meta("kind", "")) == "abandoned_village":
			nodes += 1
	check_eq(nodes, villages.size(), "a node per village")
	root.free()
	WorldGen.reset()
