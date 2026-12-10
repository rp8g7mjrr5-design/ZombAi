extends TestCase
## World stream: generator v4's tannery (IslandGen.TANNERY, RuinLayout.tannery, RuinKit._tan_pit
## and _hide_frame): a tanner's shed and pits by a river, the yard facing the water, hides on
## frames. On the map with its loot. Version 3 has none. Puts the world back to Ashgrove.


func _tanneries() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "tannery")


func test_version_three_has_none() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	check(_tanneries().is_empty(), "the live island has none")
	WorldGen.reset()


func test_version_four_puts_one_by_a_river_facing_it() -> void:
	for s in [1126, 7, 99]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		var ts := _tanneries()
		check(ts.size() >= 1, "seed %d has a tannery (%d)" % [s, ts.size()])
		var L: Dictionary = WorldGen._L
		for t in ts:
			check_eq(int(t.grade), 1, "grade 1")
			check_eq(Ruins.label(t.kind), "Tannery", "it has a name on the map")
			var p := Vector2(t.pos.x, t.pos.z)
			var rd := WorldGen._sample(L.river_d, p.x, p.y)
			check(rd <= IslandGen.TANNERY_RIVER, "seed %d: by the river (%.1f m)" % [s, rd])
			check(float(t.pos.y) > WorldGen.water_level(), "seed %d: the yard stands dry" % s)
			# The yard (+z) faces the water.
			var ahead := p + Vector2(sin(float(t.rot)), cos(float(t.rot))) * 8.0
			check(WorldGen._sample(L.river_d, ahead.x, ahead.y) < rd, "seed %d: the pits face the river" % s)
	WorldGen.reset()


func test_a_shed_four_pits_and_the_frames() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var t: Dictionary = _tanneries()[0]
	var plan := RuinLayout.plan(t)
	var count := {}
	for p in plan.pieces:
		count[p.piece] = count.get(p.piece, 0) + 1
		check((p.pos as Vector2).length() < float(t.radius), "%s stands on the pad" % p.piece)
	check_eq(count, {"hut": 1, "tan_pit": 4, "hide_frame": 2, "trodden_earth": 1}, "its pieces")
	var kinds := {}
	for l in RuinLayout.loot_spots(t):
		kinds[l.kind] = kinds.get(l.kind, 0) + 1
		check(Vector2(l.pos.x - t.pos.x, l.pos.z - t.pos.z).length() < float(t.radius), "%s on the pad" % l.kind)
	check_eq(kinds, {"crate": 1, "body": 1, "sack": 1}, "the stores, the tanner, the hides")
	var hides := 0
	for p in RuinKit.parts(t):
		check(p.color.s < 0.45 and p.color.v > 0.12, "the tannery's %s is a muted natural" % p.name)
		if p.name == "pit_hide" or p.name == "frame_hide":
			hides += 1
	check(hides >= 1, "a hide left somewhere (%d)" % hides)
	WorldGen.reset()


func test_the_pits_do_not_overlap() -> void:
	for seed in range(20):
		var pits: Array = RuinLayout.tannery(seed).pieces.filter(func(p): return p.piece == "tan_pit")
		for i in pits.size():
			for j in range(i + 1, pits.size()):
				check((pits[i].pos as Vector2).distance_to(pits[j].pos) > 1.8, "layout %d: two pits apart" % seed)


func test_a_tannery_gives_hides() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 73
	var got := {}
	for i in 300:
		for item in Loot.roll(1, "crate", rng, "tannery"):
			got[str(item)] = true
	check(got.has("hide") and got.has("cloth"), "hides and cloth (%s)" % str(got.keys()))


func test_same_seed_same_tannery() -> void:
	check_eq(RuinLayout.tannery(42), RuinLayout.tannery(42), "deterministic")
	check(str(RuinLayout.tannery(42)) != str(RuinLayout.tannery(43)), "another seed lays it out differently")


func test_no_grass_grows_in_the_pits() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var t: Dictionary = _tanneries()[0]
	for p in RuinLayout.plan(t).pieces:
		if p.piece == "tan_pit":
			var w := RuinLayout.to_world(t, p.pos)
			check(RuinLayout.is_bare(w.x, w.z), "a pit's ground is bare")
	WorldGen.reset()


func test_the_pit_yard_is_trodden_earth_and_flat() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var t: Dictionary = _tanneries()[0]
	var earth := 0
	for p in RuinKit.parts(t):
		if p.name == "trodden_earth":
			earth += 1
			check((p.xform as Transform3D).basis.get_scale().y < 0.05, "it lies flat")
	check(earth >= 3, "a worn patch with stains (%d)" % earth)
	for n in ["trodden_earth", "pit_liquor", "bank_floor", "pan_floor"]:
		check(RuinKit.FLAT_PARTS.has(n), "%s is no camera solid" % n)
	WorldGen.reset()
