extends TestCase
## World stream: generator v4's old orchards (IslandGen.ORCHARD, RuinLayout.orchard,
## RuinKit._fruit_tree): rows of fruit trees in the farmland round a press shed, on the map,
## with their loot; version 3 has none. Puts the world back to Ashgrove.


func _orchards() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "old_orchard")


func test_version_three_has_no_orchards() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	check(_orchards().is_empty(), "the live island has no orchards")
	WorldGen.reset()


func test_version_four_plants_orchards_in_the_farmland() -> void:
	for s in [1126, 7, 99]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		var os := _orchards()
		check(os.size() >= 1 and os.size() <= 2, "seed %d has an orchard or two (%d)" % [s, os.size()])
		for o in os:
			check_eq(int(o.grade), 1, "an orchard is grade 1")
			check(not Ruins.is_find(o.kind), "an orchard is on the map")
	WorldGen.reset()


func test_an_orchard_has_rows_of_trees_and_its_loot() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var o: Dictionary = _orchards()[0]
	var plan: Dictionary = RuinLayout.plan(o)
	var trees: Array = (plan.pieces as Array).filter(func(p): return p.piece == "fruit_tree")
	check_eq(trees.size(), 30, "six rows of five")
	check(trees.filter(func(p): return p.state == "live").size() >= 18, "most still stand in leaf")
	var ps := RuinKit.parts(o)
	for p in ps:
		var at: Vector3 = p.xform.origin
		check(p.color.s < 0.45 and p.color.v > 0.12, "the orchard's %s is a muted natural" % p.name)
		check(Vector2(at.x - o.pos.x, at.z - o.pos.z).length() < float(o.radius), "the orchard's %s stays on its pad" % p.name)
	check(ps.filter(func(p): return p.name == "tree_crown" and p.far).size() > 40, "the crowns are drawn far off")
	var loot := RuinLayout.loot_spots(o)
	var kinds := loot.map(func(l): return l.kind)
	kinds.sort()
	check_eq(kinds, ["body", "crate", "sack"], "an orchard's loot")
	for l in loot:
		check(absf(l.pos.y - Terrain.height(l.pos.x, l.pos.z)) < 0.001, "the %s sits on the ground" % l.kind)
	WorldGen.reset()


func test_same_seed_same_orchard() -> void:
	check_eq(str(RuinLayout.orchard(9, Vector3(1.0, 0.0, 2.0))), str(RuinLayout.orchard(9, Vector3(1.0, 0.0, 2.0))), "the same seed plants the same orchard")
