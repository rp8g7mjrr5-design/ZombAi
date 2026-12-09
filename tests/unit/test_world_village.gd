extends TestCase
## World stream: the abandoned village (Basics 4, grade 2), its houses round the well. Four or
## five cottages face a green, one with its whole roof and a chest inside, a crate in each
## of the others, two bodies on the green and a sack by the cart, and on the open side the
## broken chapel with its bell tower (the far landmark: a chest by the altar, a body in the
## aisle): laid out by RuinLayout.village and drawn by RuinKit on the very same spots. Puts the
## world back to Ashgrove, because the config is global.

const SEEDS := [1126, 7]


func _villages() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "abandoned_village")


func _by_piece(p: Dictionary, kind: String) -> Array:
	return p.pieces.filter(func(x): return x.piece == kind)


## The plan's spots without the chapel's two, which always come last.
func _house_loot(p: Dictionary) -> Array:
	return p.loot.slice(0, p.loot.size() - 2)


## True if the rectangles (pos, rot, half-size) overlap once each is grown by `margin` (SAT).
func _rects_overlap(a_pos: Vector2, a_rot: float, a_half: Vector2, b_pos: Vector2, b_rot: float, b_half: Vector2, margin: float) -> bool:
	var axes := [Vector2(1, 0).rotated(-a_rot), Vector2(0, 1).rotated(-a_rot), Vector2(1, 0).rotated(-b_rot), Vector2(0, 1).rotated(-b_rot)]
	var d := b_pos - a_pos
	for ax in axes:
		var ra := absf(a_half.x * Vector2(1, 0).rotated(-a_rot).dot(ax)) + absf(a_half.y * Vector2(0, 1).rotated(-a_rot).dot(ax))
		var rb := absf(b_half.x * Vector2(1, 0).rotated(-b_rot).dot(ax)) + absf(b_half.y * Vector2(0, 1).rotated(-b_rot).dot(ax))
		if absf(d.dot(ax)) > ra + rb + margin:
			return false
	return true


## The chapel's footprint with its tower: {pos, rot, half} as one rectangle along its length.
func _chapel_rect(c: Dictionary) -> Dictionary:
	var size: Vector2 = c.size
	var tw: float = c.tower
	var length := size.y + tw - RuinLayout.CHAPEL_WALL
	var mid_z := (size.y * 0.5 - length * 0.5) # local z of the footprint's middle (the tower is at -z)
	return {"pos": (c.pos as Vector2) + Vector2(0.0, mid_z).rotated(-float(c.rot)), "rot": float(c.rot), "half": Vector2(size.x * 0.5, length * 0.5)}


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
			check_eq(kinds.count("chest"), 2, "a chest in the house that still has its roof, one by the chapel's altar")
			check_eq(kinds.count("body"), 3, "two bodies on the green, one in the chapel")
			check_eq(spots[-2].kind, "chest", "the chapel's chest comes second to last")
			check_eq(spots[-1].kind, "body", "the chapel's body comes last")
			check_eq(kinds.count("sack"), 1, "a sack by the cart")
			check(kinds.count("crate") >= 3, "a crate in each other house")
			for l in spots:
				var flat := Vector2(l.pos.x - r.pos.x, l.pos.z - r.pos.z).length()
				var yard := RuinLayout.VILLAGE_CHAPEL_YARD if l.index >= spots.size() - 2 else RuinLayout.VILLAGE_YARD
				check(flat < yard, "%s is in the village (%.1f m)" % [l.kind, flat])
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
			for l in _house_loot(p):
				if l.kind == "chest" or l.kind == "crate":
					if _inside(h, l.pos, 0.0):
						check(_inside(h, l.pos, -0.8), "%s off the walls (seed %d)" % [l.kind, seed])
				else:
					check(not _inside(h, l.pos, 0.8), "%s is outside house %d (seed %d)" % [l.kind, i, seed])
		for l in _house_loot(p):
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
		var tower_top := 0.0
		for p in ps:
			check(p.layer in RuinKit.LAYERS, "%s is on a known layer" % p.name)
			var o: Vector3 = p.xform.origin
			check(Vector2(o.x - r.pos.x, o.z - r.pos.z).length() < RuinLayout.VILLAGE_CHAPEL_YARD, "%s stays in the village" % p.name)
			check(o.y > Terrain.height(o.x, o.z) - 0.2, "%s is not under the ground" % p.name)
			check(absf(p.xform.basis.determinant()) > 0.000001, "%s has a real size" % p.name)
			check(p.color.s < 0.45, "%s is a muted natural (%.2f)" % [p.name, p.color.s])
			check(p.color.v > 0.12, "%s is never black" % p.name)
			var top := o.y - Terrain.height(o.x, o.z) + absf(p.xform.basis.y.y) * 0.5
			if str(p.name).begins_with("cottage"):
				tallest = maxf(tallest, top)
			if str(p.name).begins_with("tower"):
				tower_top = maxf(tower_top, top)
				check(p.far, "%s is drawn far" % p.name)
		check(tallest > 3.8 and tallest < 5.5, "the roofline stands about 4.5 m (%.1f)" % tallest)
		check(tower_top > 11.0 and tower_top < 14.5, "the chapel tower stands about 12-14 m, far over the roofs (%.1f)" % tower_top)
		check(ps.filter(func(p): return p.name == "bell").size() == 1, "its bell lies below it")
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


func test_chapel_stands_on_the_open_side_clear_of_the_village() -> void:
	for seed in range(1, 80):
		var p := RuinLayout.village(seed)
		var chapels := _by_piece(p, "chapel")
		check_eq(chapels.size(), 1, "one chapel (seed %d)" % seed)
		var c: Dictionary = chapels[0]
		var well: Dictionary = _by_piece(p, "well")[0]
		var to_c := (c.pos as Vector2) - (well.pos as Vector2)
		check(absf(angle_difference(float(p.gap), to_c.angle())) < 0.15, "the chapel stands at the gap (seed %d)" % seed)
		check(to_c.length() >= 18.0 and to_c.length() <= 21.0, "18-21 m from the well (seed %d)" % seed)
		var front := Vector2(0.0, 1.0).rotated(-float(c.rot))
		check(front.dot(-to_c.normalized()) > 0.95, "its door faces the green (seed %d)" % seed)
		var rect := _chapel_rect(c)
		var far_corner := 0.0
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var corner: Vector2 = rect.pos + Vector2(sx * rect.half.x, sz * rect.half.y).rotated(-float(rect.rot))
				far_corner = maxf(far_corner, corner.length())
		check(far_corner < RuinLayout.VILLAGE_CHAPEL_YARD, "the chapel and tower stay on the pad (%.1f m, seed %d)" % [far_corner, seed])
		for h in _by_piece(p, "cottage"):
			check(not _rects_overlap(rect.pos, rect.rot, rect.half, h.pos, float(h.rot), (h.size as Vector2) * 0.5, 2.0),
				"the chapel stands clear of every house (seed %d)" % seed)
		check(not _rects_overlap(rect.pos, rect.rot, rect.half, _by_piece(p, "cart")[0].pos, 0.0, Vector2(1.5, 1.5), 1.0), "and of the cart (seed %d)" % seed)
		# Its two spots, last in the plan, inside the nave and off its walls.
		var nave_half := (c.size as Vector2) * 0.5 - Vector2(RuinLayout.CHAPEL_WALL, RuinLayout.CHAPEL_WALL)
		for l in p.loot.slice(p.loot.size() - 2):
			var local := ((l.pos as Vector2) - (c.pos as Vector2)).rotated(float(c.rot))
			check(absf(local.x) < nave_half.x - 0.4 and absf(local.y) < nave_half.y - 0.4, "the %s is inside the nave (seed %d)" % [l.kind, seed])
			for o in _house_loot(p):
				check((l.pos as Vector2).distance_to(o.pos) > 3.0, "the chapel's %s is away from the houses' spots (seed %d)" % [l.kind, seed])


## Searched spots are keyed "<ruin_id>:<index>", so the chapel landing must not move a single
## spot that villages on the live island already had. These are the plans from before it (#293).
func test_the_chapel_moved_no_spot_the_village_had() -> void:
	var before := {
		3: "crate@-16.18,-0.30|chest@-5.85,-13.61|crate@13.72,-7.49|crate@13.01,7.11|body@1.88,-2.73|body@-2.32,5.16|sack@2.91,-9.25",
		11: "chest@3.87,-14.97|crate@15.68,-2.20|crate@7.83,14.54|crate@-10.41,8.08|body@-1.55,-2.95|body@-0.88,3.48|sack@9.01,-6.90",
		1126: "chest@14.22,-5.49|crate@14.82,8.32|crate@2.41,15.45|crate@-13.44,10.30|crate@-12.71,-4.62|body@4.04,4.42|body@-2.04,1.24|sack@7.26,9.92",
	}
	for s in before:
		var now: Array = []
		for l in _house_loot(RuinLayout.village(s)):
			now.append("%s@%.2f,%.2f" % [l.kind, l.pos.x, l.pos.y])
		check_eq("|".join(now), before[s], "village %d's spots before the chapel are unchanged" % s)


## The chapel's front is dressed (plinth, quoins, jambs, lintel, courses) on its own rng, so the
## rest of the chapel is drawn exactly as before, and every dressing stone sits on the front
## face, a hand's width proud, never across the doorway.
func test_the_chapel_front_is_dressed_stone() -> void:
	for seed in SEEDS:
		WorldGen.configure(seed, 3000.0, WorldGen.ISLAND_HILLS)
		var v: Dictionary = _villages()[0]
		var c: Dictionary = _by_piece(RuinLayout.plan(v), "chapel")[0]
		var hz: float = (c.size as Vector2).y * 0.5
		var names := {}
		for p in RuinKit.parts(v):
			if not str(p.name) in ["chapel_plinth", "chapel_quoin", "chapel_jamb", "chapel_door_lintel", "chapel_course"]:
				continue
			names[str(p.name)] = int(names.get(str(p.name), 0)) + 1
			var o: Vector3 = p.xform.origin
			var local := (Vector2(o.x, o.z) - Vector2(v.pos.x, v.pos.z)).rotated(float(v.rot))
			local = (local - (c.pos as Vector2)).rotated(float(c.rot))
			check(local.y > hz - 0.05 and local.y < hz + 0.2, "the %s sits on the front face (%.2f m out)" % [p.name, local.y - hz])
			check(p.color.s < 0.45 and p.color.v > 0.12, "the %s is muted stone" % p.name)
			if str(p.name) == "chapel_course":
				check(absf(local.x) > 0.8, "a course never crosses the doorway")
		for want in ["chapel_plinth", "chapel_quoin", "chapel_jamb", "chapel_door_lintel"]:
			check(names.has(want), "seed %d: the front has its %s" % [seed, want])
		check(int(names.get("chapel_quoin", 0)) >= 10, "quoins up both corners")
	WorldGen.reset()
