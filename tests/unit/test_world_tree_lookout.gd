extends TestCase
## World stream: generator v4's tree lookout (IslandGen.TREE_LOOKOUT, RuinLayout.tree_lookout,
## RuinKit._lookout_tree): a sentry's platform up a dead tree in the woods, rungs up the trunk,
## a cold camp at its foot. On the map with its loot. Version 3 has none. Puts the world back to
## Ashgrove.


func _lookouts() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "tree_lookout")


func test_version_three_has_none() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	check(_lookouts().is_empty(), "the live island has none")
	WorldGen.reset()


func test_version_four_builds_one_in_the_woods() -> void:
	var woods := 0
	var total := 0
	for s in [1126, 7, 99]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		Terrain.height(0.0, 0.0)
		var ls := _lookouts()
		check(ls.size() >= 1, "seed %d has a tree lookout (%d)" % [s, ls.size()])
		var L: Dictionary = WorldGen._L
		for l in ls:
			total += 1
			check_eq(int(l.grade), 1, "grade 1")
			check_eq(Ruins.label(l.kind), "Tree lookout", "it has a name on the map")
			if ["forest", "pine_hills"].has(IslandGen.biome_for(L, l.pos.x, l.pos.z, IslandGen.land(L, l.pos.x, l.pos.z))):
				woods += 1
	check(woods * 2 >= total, "most are in the woods (%d of %d)" % [woods, total])
	WorldGen.reset()


func test_a_platform_up_a_tree_with_a_ladder() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var l: Dictionary = _lookouts()[0]
	var plan := RuinLayout.plan(l)
	var count := {}
	var h := 0.0
	for q in plan.pieces:
		count[q.piece] = count.get(q.piece, 0) + 1
		check((q.pos as Vector2).length() + 1.0 < float(l.radius), "%s stands on the pad" % q.piece)
		if q.piece == "lookout_tree":
			h = float(q.height)
	check_eq(count, {"lookout_tree": 1, "firering": 1, "bedroll": 1}, "its pieces")
	var kinds := {}
	for s in RuinLayout.loot_spots(l):
		kinds[s.kind] = kinds.get(s.kind, 0) + 1
		check(Vector2(s.pos.x - l.pos.x, s.pos.z - l.pos.z).length() < float(l.radius), "%s on the pad" % s.kind)
	check_eq(kinds, {"body": 1, "sack": 1, "crate": 1}, "the lookout, a sack, a crate")
	var ground := RuinLayout.to_world(l, Vector2.ZERO).y
	var trunk_top := 0.0
	var deck := 0
	var top_rung := 0.0
	for part in RuinKit.parts(l):
		check(part.color.s < 0.45 and part.color.v > 0.12, "the lookout's %s is a muted natural" % part.name)
		var x: Transform3D = part.xform
		if part.name == "lookout_trunk":
			trunk_top = x.origin.y + x.basis.get_scale().y * 0.5 - ground
		elif part.name == "lookout_deck":
			deck += 1
			check(absf(x.origin.y - ground - h) < 0.01, "the deck is level at its height")
		elif part.name == "lookout_rung":
			top_rung = maxf(top_rung, x.origin.y - ground)
	check(h >= 4.0, "the platform is well up (%.1f m)" % h)
	check(trunk_top > h + 2.0, "the trunk stands above the platform")
	check(deck >= 5, "a deck of planks (%d)" % deck)
	check(top_rung > h - 0.6 and top_rung < h, "the rungs climb to the platform (%.1f of %.1f)" % [top_rung, h])
	WorldGen.reset()


func test_a_lookout_keeps_arrows() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 263
	var got := {}
	for i in 300:
		for item in Loot.roll(1, "crate", rng, "tree_lookout"):
			got[str(item)] = true
	check(got.has("arrow") and got.has("torch"), "arrows and torches (%s)" % str(got.keys()))


func test_same_seed_same_lookout() -> void:
	check_eq(RuinLayout.tree_lookout(42), RuinLayout.tree_lookout(42), "deterministic")
	check(str(RuinLayout.tree_lookout(42)) != str(RuinLayout.tree_lookout(43)), "another seed lays it out differently")
