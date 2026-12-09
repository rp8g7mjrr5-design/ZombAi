extends TestCase
## World stream: generator v4's shipwreck (IslandGen.WRECK, RuinLayout.shipwreck, RuinKit's
## wreck hull and mast): a merchantman ashore on the sea's beach, its keel along the sand, on
## the map with its loot. Version 3 has none. Puts the world back to Ashgrove.


func _wrecks() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "shipwreck")


func test_version_three_has_none() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	check(_wrecks().is_empty(), "the live island has none")
	WorldGen.reset()


func test_version_four_has_one_on_the_beach() -> void:
	for s in [1126, 7, 99]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		var ws := _wrecks()
		check(ws.size() >= 1, "seed %d has a shipwreck (%d)" % [s, ws.size()])
		for w in ws:
			check_eq(int(w.grade), 2, "grade 2")
			check(not Ruins.is_find(w.kind), "it is on the map")
			check_eq(Ruins.label(w.kind), "Shipwreck", "it has a name on the map")
			check(w.pos.y > Terrain.water_level(), "seed %d: it lies above the water" % s)
			# Its seaward side (+z) reaches the sea sooner than its landward side.
			var sea := RuinLayout.to_world(w, Vector2(0.0, 40.0))
			var land := RuinLayout.to_world(w, Vector2(0.0, -40.0))
			check(sea.y < land.y, "seed %d: the sea is in front of it (%.1f < %.1f)" % [s, sea.y, land.y])
	WorldGen.reset()


func test_a_hull_a_mast_and_cargo() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var w: Dictionary = _wrecks()[0]
	var plan := RuinLayout.plan(w)
	var count := {}
	for p in plan.pieces:
		count[p.piece] = count.get(p.piece, 0) + 1
		check((p.pos as Vector2).length() < RuinLayout.WRECK_YARD, "%s inside the yard" % p.piece)
	check_eq(count, {"wreck_hull": 1, "wreck_mast": 1, "fallen_sail": 1}, "its pieces")
	var kinds := {}
	for l in RuinLayout.loot_spots(w):
		kinds[l.kind] = kinds.get(l.kind, 0) + 1
		check(Vector2(l.pos.x - w.pos.x, l.pos.z - w.pos.z).length() < RuinLayout.WRECK_YARD + 1.0, "%s inside" % l.kind)
	check_eq(kinds, {"chest": 1, "crate": 2, "sack": 1, "body": 1}, "its loot")
	var names := {}
	var top := 0.0
	var parts := RuinKit.parts(w)
	for p in parts:
		check(p.color.s < 0.45 and p.color.v > 0.12, "the wreck's %s is a muted natural" % p.name)
		names[p.name] = true
		if p.far:
			top = maxf(top, p.xform.origin.y - w.pos.y)
	for n in ["wreck_keel", "wreck_rib", "wreck_strake", "wreck_stem", "wreck_mast", "wreck_yard"]:
		check(names.has(n), "it has a %s" % n)
	check(top > 1.5, "its ribs and posts stand up off the beach (%.1f m)" % top)
	check(parts.size() < 220, "cheap enough to draw (%d parts)" % parts.size())
	WorldGen.reset()


func test_same_seed_same_wreck() -> void:
	check_eq(RuinLayout.shipwreck(42), RuinLayout.shipwreck(42), "deterministic")
	check(str(RuinLayout.shipwreck(42)) != str(RuinLayout.shipwreck(43)), "another seed lays it out differently")


func test_no_marram_under_the_hull() -> void:
	WorldGen.configure(99, 3000.0, WorldGen.ISLAND_FINDS)
	for w in _wrecks():
		var hull: Dictionary = RuinLayout.plan(w).pieces[0]
		var at := RuinLayout.to_world(w, hull.pos)
		check(RuinLayout.is_bare(at.x, at.z), "the sand under the hull is bare")
		check_eq(Grass.growth(at.x, at.z, at.y, 0.0), 0.0, "no grass grows through the wreck")
	WorldGen.reset()
