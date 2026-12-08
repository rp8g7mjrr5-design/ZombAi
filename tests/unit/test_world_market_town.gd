extends TestCase
## World stream: the market town (grade 3), the island's one town. A market place with a well,
## a market hall and stalls, three or four streets of townhouses and cottages, burned plots,
## a barricade, and the church whose tower is the far landmark: laid out by RuinLayout.town and
## drawn by RuinKit on the very same loot spots. Puts the world back to Ashgrove, because the
## config is global.

const SEEDS := [1126, 7]
const BUILDINGS := ["townhouse", "cottage", "hall", "plot"]


func _towns() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "market_town")


func _by_piece(p: Dictionary, kind: String) -> Array:
	return p.pieces.filter(func(x): return x.piece == kind)


## A building's footprint {pos, rot, half}; the church's runs from its door to the tower's back.
func _rect(b: Dictionary) -> Dictionary:
	if b.piece == "chapel":
		var size: Vector2 = b.size
		var length := size.y + float(b.tower) - RuinLayout.CHAPEL_WALL
		return {"pos": (b.pos as Vector2) + Vector2(0.0, size.y * 0.5 - length * 0.5).rotated(-float(b.rot)), "rot": float(b.rot),
			"half": Vector2(size.x * 0.5, length * 0.5)}
	return {"pos": b.pos, "rot": float(b.rot), "half": (b.size as Vector2) * 0.5}


func _inside(b: Dictionary, at: Vector2, margin: float) -> bool:
	var fp := _rect(b)
	var l := (at - (fp.pos as Vector2)).rotated(float(fp.rot))
	return absf(l.x) < fp.half.x + margin and absf(l.y) < fp.half.y + margin


func test_every_island_has_one_market_town_with_the_biggest_haul() -> void:
	for s in SEEDS:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_HILLS)
		check(RuinLayout.has_plan("market_town"), "the market town has a set piece")
		var towns := _towns()
		check(towns.size() >= 1, "seed %d has a market town" % s)
		var all := RuinLayout.all_loot_spots()
		for r in towns:
			check_eq(int(r.grade), 3, "the town is grade 3")
			var spots := RuinLayout.loot_spots(r)
			check(spots.size() >= 18 and spots.size() <= 45, "the biggest haul on the island (%d spots)" % spots.size())
			var kinds := spots.map(func(l): return l.kind)
			check(kinds.count("chest") >= 3, "the strongbox, the church's chest and the roofed houses' chests")
			check(kinds.count("body") >= 4, "bodies in the streets, at the barricade and in the church")
			check(kinds.count("crate") >= 5, "crates in the houses and at the barricade")
			check_eq(spots[0].kind, "chest", "the town's strongbox comes first")
			check_eq(spots[-2].kind, "chest", "the church's chest second to last")
			check_eq(spots[-1].kind, "body", "the church's body last")
			for l in spots:
				var flat := Vector2(l.pos.x - r.pos.x, l.pos.z - r.pos.z).length()
				check(flat < RuinLayout.TOWN_YARD, "%s is in the town (%.1f m)" % [l.kind, flat])
				check(absf(l.pos.y - Terrain.height(l.pos.x, l.pos.z)) < 0.001, "%s sits on the ground" % l.kind)
			for i in spots.size():
				for j in range(i + 1, spots.size()):
					check(spots[i].pos.distance_to(spots[j].pos) > 1.5, "loot spots %d and %d are apart" % [i, j])
			check_eq(all.filter(func(l): return l.get("ruin_id", -1) == r.id).size(), spots.size(), "the server's loot list holds the town's spots")
	WorldGen.reset()


func test_same_seed_same_town_new_seed_new_town() -> void:
	var a := RuinLayout.town(42)
	check_eq(RuinLayout.town(42), a, "deterministic")
	check(str(a) != str(RuinLayout.town(43)), "another seed lays it out differently")
	check(str(RuinLayout.town(0, Vector3(10, 0, 20))) != str(RuinLayout.town(0, Vector3(300, 0, -50))), "no layout seed falls back to the site")


func test_streets_of_houses_stand_apart_inside_the_town() -> void:
	var wholes := 0
	var halves := 0
	var gones := 0
	var townhouses := 0
	for seed in range(1, 60):
		var p := RuinLayout.town(seed)
		check(p.streets.size() >= 3 and p.streets.size() <= 4, "three or four streets (seed %d)" % seed)
		var houses := _by_piece(p, "townhouse") + _by_piece(p, "cottage")
		check(houses.size() >= 16, "a town, not a hamlet: %d houses (seed %d)" % [houses.size(), seed])
		check(houses.any(func(h): return h.roof == "whole"), "at least one house still has its roof (seed %d)" % seed)
		check_eq(_by_piece(p, "hall").size(), 1, "one market hall (seed %d)" % seed)
		check_eq(_by_piece(p, "chapel").size(), 1, "one church (seed %d)" % seed)
		check_eq(_by_piece(p, "barricade").size(), 1, "one barricade (seed %d)" % seed)
		check(_by_piece(p, "stall").size() >= 1, "a stall or more (seed %d)" % seed)
		townhouses += _by_piece(p, "townhouse").size()
		for h in houses:
			match str(h.roof):
				"whole": wholes += 1
				"half": halves += 1
				_: gones += 1
		var buildings: Array = p.pieces.filter(func(x): return x.piece in BUILDINGS or x.piece == "chapel")
		for i in buildings.size():
			var a := _rect(buildings[i])
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					var corner: Vector2 = (a.pos as Vector2) + Vector2(sx * a.half.x, sz * a.half.y).rotated(-float(a.rot))
					check(corner.length() < RuinLayout.TOWN_YARD + 0.01, "%s inside the town (seed %d)" % [buildings[i].piece, seed])
			for j in range(i + 1, buildings.size()):
				var b := _rect(buildings[j])
				check(not RuinLayout.rects_overlap(a.pos, a.rot, a.half, b.pos, b.rot, b.half, RuinLayout.TOWN_HOUSE_GAP - 0.01),
					"%s and %s stand apart (seed %d)" % [buildings[i].piece, buildings[j].piece, seed])
		# Every house's front faces its street: the door side looks at the street's middle line.
		var sq: Vector2 = p.square
		for h in houses:
			var front := Vector2(0.0, 1.0).rotated(-float(h.rot))
			var rel := (h.pos as Vector2) - sq
			var best := INF
			var want := Vector2.ZERO
			for st in p.streets:
				var d := Vector2.from_angle(float(st.a))
				var across := rel.dot(d.orthogonal())
				if rel.dot(d) > 0.0 and absf(across) < best:
					best = absf(across)
					want = -d.orthogonal() * signf(across)
			check(front.dot(want) > 0.99, "a house's door faces its street (seed %d)" % seed)
		# Loot: chests and crates inside a building and off its walls; bodies and sacks in the open.
		for l in p.loot:
			var inside: Array = buildings.filter(func(b): return _inside(b, l.pos, 0.0))
			if l.kind == "body" or l.kind == "sack":
				check(inside.is_empty() or inside[0].piece == "chapel" or inside[0].piece == "hall", "the %s lies in the open (seed %d)" % [l.kind, seed])
			if inside.size() == 1 and inside[0].piece != "hall":
				check(_inside(inside[0], l.pos, -0.8), "the %s is off the walls (seed %d)" % [l.kind, seed])
	check(wholes > 60 and halves > 150 and gones > 150, "every kind of ruin turns up (%d whole, %d half, %d gone)" % [wholes, halves, gones])
	check(townhouses > 600, "most houses are townhouses (%d)" % townhouses)


func test_kit_draws_the_town_grounded_muted_with_its_tower_far() -> void:
	var towns: Array = []
	for s in SEEDS:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_HILLS)
		towns = _towns()
		if towns.size() > 0:
			break
	check(towns.size() >= 1, "an island has a town")
	for r in towns:
		var ps := RuinKit.parts(r)
		check(ps.size() > 500 and ps.size() < 2600, "a town inside its budget (%d parts)" % ps.size())
		var roofline := 0.0
		var tower_top := 0.0
		for p in ps:
			check(p.layer in RuinKit.LAYERS, "%s is on a known layer" % p.name)
			var o: Vector3 = p.xform.origin
			check(Vector2(o.x - r.pos.x, o.z - r.pos.z).length() < RuinLayout.TOWN_YARD + 2.0, "%s stays in the town" % p.name)
			check(o.y > Terrain.height(o.x, o.z) - 0.2, "%s is not under the ground" % p.name)
			check(absf(p.xform.basis.determinant()) > 0.000001, "%s has a real size" % p.name)
			check(p.color.s < 0.45, "%s is a muted natural (%.2f)" % [p.name, p.color.s])
			check(p.color.v > 0.12, "%s is never black" % p.name)
			var top := o.y - Terrain.height(o.x, o.z) + absf(p.xform.basis.y.y) * 0.5
			if str(p.name) == "townhouse_ridge":
				roofline = maxf(roofline, top)
				check(p.far, "a standing house's ridge is drawn far")
			if str(p.name).begins_with("tower"):
				tower_top = maxf(tower_top, top)
				check(p.far, "%s is drawn far" % p.name)
		check(roofline > 7.0 and roofline < 10.0, "two storeys and a steep roof: the roofline stands about 8-9 m (%.1f)" % roofline)
		check(tower_top > 14.0 and tower_top < 17.5, "the church tower stands 15-17 m, over the roofs (%.1f)" % tower_top)
		for l in RuinLayout.loot_spots(r):
			var near := ps.filter(func(p): return p.name == l.kind or p.name == "body_cloak" and l.kind == "body")
			var on := near.filter(func(p): return Vector2(p.xform.origin.x - l.pos.x, p.xform.origin.z - l.pos.z).length() < 0.05)
			check(on.size() == 1, "%s drawn on its spot" % l.kind)
	var root := RuinKit.build()
	var nodes := 0
	for n in root.get_children():
		if str(n.get_meta("kind", "")) == "market_town":
			nodes += 1
	check_eq(nodes, towns.size(), "a node per town")
	root.free()
	WorldGen.reset()


## The town lands on islands that are already live: every other ruin's loot must stay put.
func test_the_town_moved_no_other_ruins_spots() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	var others := RuinLayout.all_loot_spots().filter(func(l): return not Ruins.all().any(func(r): return r.id == l.get("ruin_id", -2) and r.kind == "market_town"))
	var keys := others.map(func(l): return Loot.key(l))
	for k in keys:
		check(keys.count(k) == 1, "loot key %s is unique" % k)
	check(others.size() >= 50, "the island's other ruins and beaches keep their spots (%d)" % others.size())
	WorldGen.reset()
