extends TestCase
## World stream: generator v4's manor house (IslandGen.MANOR, RuinLayout.manor, RuinKit's
## dovecote): a lord's walled house with its kitchen, stable and dovecote round a yard, on the
## map, with rich loot. Version 3 has none. Puts the world back to Ashgrove.


func _manors() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "manor_house")


func test_version_three_has_no_manor() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	check(_manors().is_empty(), "the live island has no manor")
	WorldGen.reset()


func test_version_four_has_a_manor_in_the_settled_land() -> void:
	for s in [1126, 7, 99]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		var ms := _manors()
		check_eq(ms.size(), 1, "seed %d has one manor" % s)
		for m in ms:
			check_eq(int(m.grade), 3, "a manor is grade 3")
			check(not Ruins.is_find(m.kind), "it is on the map")
			check_eq(Ruins.label(m.kind), "Manor House", "it has a name on the map")
			var sp := WorldGen.spawn_point()
			check(Vector2(m.pos.x - sp.x, m.pos.z - sp.z).length() >= 250.0, "seed %d: a walk from the landing" % s)
	WorldGen.reset()


func test_a_manor_is_walled_with_a_house_a_dovecote_and_rich_loot() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var m: Dictionary = _manors()[0]
	var pieces: Array = RuinLayout.plan(m).pieces.map(func(p): return str(p.piece))
	for want in ["curtain", "townhouse", "cottage", "barn", "dovecote", "well", "cart"]:
		check(want in pieces, "it has its %s" % want)
	var ps := RuinKit.parts(m)
	var names := {}
	var far := 0
	var top := -INF
	for p in ps:
		var o: Vector3 = p.xform.origin
		names[p.name] = true
		top = maxf(top, o.y - m.pos.y)
		check(p.color.s < 0.45 and p.color.v > 0.12, "the manor's %s is a muted natural" % p.name)
		check(Vector2(o.x - m.pos.x, o.z - m.pos.z).length() < float(m.radius), "the manor's %s stays on its pad" % p.name)
		if p.far:
			far += 1
	for n in ["dove_body", "dove_hole", "dove_roof", "dove_door"]:
		check(names.has(n), "the dovecote has its %s" % n)
	check(top > 7.0, "the house's roofline stands tall (%.1f m)" % top)
	check(far >= 30, "drawn far off (%d parts)" % far)
	check(ps.size() < 1400, "and it is not too many parts (%d)" % ps.size())
	var loot := RuinLayout.loot_spots(m).map(func(l): return l.kind)
	loot.sort()
	check_eq(loot, ["body", "body", "chest", "chest", "crate", "crate", "sack", "sack"], "a manor's loot")
	WorldGen.reset()


func test_the_pieces_do_not_stand_in_each_other() -> void:
	# Each building's footprint centre keeps clear of the others' (a rough check across seeds).
	for s in [1, 2, 3, 4, 5, 6, 7, 8]:
		var p := RuinLayout.manor(s * 7919, Vector3(0.0, 0.0, 0.0))
		var spots: Array = []
		for piece in p.pieces:
			if str(piece.piece) in ["townhouse", "cottage", "barn", "dovecote", "well"]:
				spots.append(piece.pos)
		for i in spots.size():
			for j in range(i + 1, spots.size()):
				check((spots[i] as Vector2).distance_to(spots[j]) > 5.0, "seed %d: pieces %d and %d keep apart" % [s, i, j])


func test_same_seed_same_manor() -> void:
	var a := RuinLayout.manor(42, Vector3(10.0, 0.0, 20.0))
	var b := RuinLayout.manor(42, Vector3(10.0, 0.0, 20.0))
	check_eq(str(a), str(b), "the same seed builds the same manor")
