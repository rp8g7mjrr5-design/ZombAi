extends TestCase
## World stream: generator v4's holy well (IslandGen.HOLY_WELL, RuinLayout.holy_well,
## RuinKit._wellhead and _rag_tree): a roofed spring just off a road, a rag tree hung with
## faded strips, a shrine, a pilgrim, on the map with its loot. Version 3 has none. Puts the
## world back to Ashgrove.


func _wells() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "holy_well")


func test_version_three_has_none() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	check(_wells().is_empty(), "the live island has none")
	WorldGen.reset()


func test_version_four_puts_them_by_the_roads() -> void:
	var near := 0
	var total := 0
	for s in [1126, 7, 99]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		var ws := _wells()
		check(ws.size() >= 1, "seed %d has a holy well (%d)" % [s, ws.size()])
		for w in ws:
			total += 1
			check_eq(int(w.grade), 1, "grade 1")
			check(not Ruins.is_find(w.kind), "it is on the map")
			check_eq(Ruins.label(w.kind), "Holy Well", "it has a name on the map")
			var road := WorldGen.road_distance(w.pos.x, w.pos.z)
			check(road > WorldGen.ROAD_HALF_WIDTH + 2.0, "seed %d: no road runs through the wellhead (%.1f m)" % [s, road])
			if road <= IslandGen.HOLY_WELL_ROAD + 1.0:
				near += 1
	check(near * 2 >= total, "most stand just off a road (%d of %d)" % [near, total])
	WorldGen.reset()


func test_a_wellhead_a_rag_tree_and_a_pilgrim() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var w: Dictionary = _wells()[0]
	var plan := RuinLayout.plan(w)
	var count := {}
	for p in plan.pieces:
		count[p.piece] = count.get(p.piece, 0) + 1
		check((p.pos as Vector2).length() < float(w.radius), "%s on the pad" % p.piece)
	check_eq(count, {"wellhead": 1, "rag_tree": 1, "shrine": 1, "bench": 1, "rubble": 1}, "its pieces")
	var kinds := []
	for l in RuinLayout.loot_spots(w):
		kinds.append(l.kind)
		check(Vector2(l.pos.x - w.pos.x, l.pos.z - w.pos.z).length() < float(w.radius), "%s on the pad" % l.kind)
	kinds.sort()
	check_eq(kinds, ["body", "crate", "sack"], "the pilgrim, the alms box, a bundle by the tree")
	var parts := RuinKit.parts(w)
	var rags := 0
	for p in parts:
		check(p.color.s < 0.45 and p.color.v > 0.12, "the holy well's %s is a muted natural" % p.name)
		if p.name == "rag":
			rags += 1
	check(rags >= 12, "the tree is hung with rags (%d)" % rags)
	check(parts.any(func(p): return p.far and p.name.begins_with("well_")), "the wellhead is drawn far off")
	WorldGen.reset()


func test_the_apron_stays_bare() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var w: Dictionary = _wells()[0]
	var well: Vector2 = RuinLayout.plan(w).pieces[0].pos
	var at := RuinLayout.to_world(w, well + Vector2(1.5, 0.0))
	check(RuinLayout.is_bare(at.x, at.z), "no grass on the flags")
	var off := RuinLayout.to_world(w, well + Vector2(0.0, RuinLayout.HOLY_WELL_APRON + 3.0))
	check(not RuinLayout.is_bare(off.x, off.z), "grass past the apron")
	WorldGen.reset()


func test_every_roof_state_stands_on_its_posts() -> void:
	for roof in ["whole", "slumped", "gone"]:
		var r := {"id": 0, "kind": "holy_well", "pos": Vector3.ZERO, "rot": 0.0, "radius": 9.0}
		var out: Array = []
		RuinKit._wellhead(out, r, {"pos": Vector2.ZERO, "rot": 0.0, "roof": roof, "seed": 5})
		var low := INF
		var high := -INF
		for p in out:
			var o: Vector3 = p.xform.origin
			low = minf(low, o.y)
			high = maxf(high, o.y)
		check(low > -0.3, "%s: nothing sinks under the ground (%.2f)" % [roof, low])
		if roof == "whole":
			check(high > 2.4, "a whole roof stands over a man's head (%.1f)" % high)
		if roof == "slumped":
			check(high < 3.0 and high > 1.2, "a slumped roof leans down (%.1f)" % high)


func test_same_seed_same_well() -> void:
	check_eq(RuinLayout.holy_well(42), RuinLayout.holy_well(42), "deterministic")
	check(str(RuinLayout.holy_well(42)) != str(RuinLayout.holy_well(43)), "another seed lays it out differently")
