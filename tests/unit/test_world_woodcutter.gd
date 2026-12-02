extends TestCase
## World stream: the woodcutter's hut (Basics 4, grade 1). A log hut in a forest clearing with
## a stone chimney, a tool crate inside, the woodcutter by his chopping block and a sack behind
## the log pile: three loot spots laid out by RuinLayout.woodcutter and drawn by RuinKit on the
## very same spots. Puts the world back to Ashgrove, because the config is global.

const SEEDS := [1126, 7]


func _huts() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "woodcutters_hut")


func test_every_hut_has_a_crate_a_woodcutter_and_a_sack() -> void:
	var seen := 0
	for s in SEEDS:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND)
		check(RuinLayout.has_plan("woodcutters_hut"), "the hut has a set piece")
		for r in _huts():
			seen += 1
			var spots := RuinLayout.loot_spots(r)
			var kinds := spots.map(func(l): return l.kind)
			kinds.sort()
			check_eq(kinds, ["body", "crate", "sack"], "a tool crate, the woodcutter and a sack")
			for l in spots:
				var flat := Vector2(l.pos.x - r.pos.x, l.pos.z - r.pos.z).length()
				check(flat < RuinLayout.HUT_YARD, "%s is in the clearing (%.1f m)" % [l.kind, flat])
				check(absf(l.pos.y - Terrain.height(l.pos.x, l.pos.z)) < 0.001, "%s sits on the ground" % l.kind)
			for i in spots.size():
				for j in range(i + 1, spots.size()):
					check(spots[i].pos.distance_to(spots[j].pos) > 1.5, "loot spots are apart")
		var all := RuinLayout.all_loot_spots()
		for r in _huts():
			check(all.filter(func(l): return l.get("ruin_id", -1) == r.id).size() == 3, "the server's loot list holds the hut's spots")
	check(seen >= 1, "the islands have woodcutter's huts (%d)" % seen)
	WorldGen.reset()


func test_same_seed_same_hut_new_seed_new_hut() -> void:
	var a := RuinLayout.woodcutter(42)
	check_eq(RuinLayout.woodcutter(42), a, "deterministic")
	check(str(a) != str(RuinLayout.woodcutter(43)), "another seed lays it out differently")
	check(str(RuinLayout.woodcutter(0, Vector3(10, 0, 20))) != str(RuinLayout.woodcutter(0, Vector3(300, 0, -50))), "a version 1 kingdom falls back to the site")


func test_crate_inside_the_rest_outside_and_clear_of_each_other() -> void:
	var caved := 0
	for seed in range(1, 60):
		var p := RuinLayout.woodcutter(seed)
		var by := {}
		for piece in p.pieces:
			by[piece.piece] = piece
		for k in ["hut", "block", "logpile", "stumps"]:
			check(by.has(k), "seed %d has a %s" % [seed, k])
		var hut: Dictionary = by.hut
		var inside := func(at: Vector2, margin: float) -> bool:
			var l := (at - (hut.pos as Vector2)).rotated(float(hut.rot)) # back to the hut's frame
			return absf(l.x) < hut.size.x * 0.5 - margin and absf(l.y) < hut.size.y * 0.5 - margin
		for l in p.loot:
			check((l.pos as Vector2).length() < RuinLayout.HUT_YARD, "%s inside the clearing (seed %d)" % [l.kind, seed])
			if l.kind == "crate":
				check(inside.call(l.pos, 0.3), "the crate is inside the hut, off the walls (seed %d)" % seed)
			else:
				check(not inside.call(l.pos, -0.6), "%s is outside the hut (seed %d)" % [l.kind, seed])
				check((l.pos as Vector2).distance_to(by.block.pos) > 1.0, "%s off the block (seed %d)" % [l.kind, seed])
				check((l.pos as Vector2).distance_to(by.logpile.pos) > 1.0, "%s off the log pile (seed %d)" % [l.kind, seed])
		check(not inside.call(by.block.pos, -1.5), "the block stands out front (seed %d)" % seed)
		for s in by.stumps.stumps:
			check((s.pos as Vector2).length() < RuinLayout.HUT_YARD, "stump in the clearing (seed %d)" % seed)
			check(not inside.call(s.pos, -1.0), "no stump in the hut (seed %d)" % seed)
			for l in p.loot:
				check((s.pos as Vector2).distance_to(l.pos) > 1.5, "stump clear of %s (seed %d)" % [l.kind, seed])
		check((by.stumps.felled.pos as Vector2).length() + by.stumps.felled.length * 0.5 < 11.5, "the felled trunk stays on the pad (seed %d)" % seed)
		if hut.caved:
			caved += 1
	check(caved > 5 and caved < 40, "some huts lost the back of the roof, most kept it (%d of 59)" % caved)


func test_kit_parts_are_grounded_muted_and_the_chimney_is_the_landmark() -> void:
	var huts: Array = []
	for s in SEEDS:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND)
		huts = _huts()
		if huts.size() > 0:
			break
	check(huts.size() >= 1, "an island has a hut")
	for r in huts:
		var ps := RuinKit.parts(r)
		check(ps.size() > 40 and ps.size() < 160, "a small set piece inside a small budget (%d parts)" % ps.size())
		var tallest := 0.0
		for p in ps:
			check(p.layer in RuinKit.LAYERS, "%s is on a known layer" % p.name)
			var o: Vector3 = p.xform.origin
			check(Vector2(o.x - r.pos.x, o.z - r.pos.z).length() < r.radius, "%s stays on the pad" % p.name)
			check(o.y > Terrain.height(o.x, o.z) - 0.2, "%s is not under the ground" % p.name)
			check(p.color.s < 0.45, "%s is a muted natural (%.2f)" % [p.name, p.color.s])
			check(p.color.v > 0.12, "%s is never black" % p.name)
			tallest = maxf(tallest, o.y - Terrain.height(o.x, o.z) + absf(p.xform.basis.y.y) * 0.5)
		check(tallest > 4.2 and tallest < 5.2, "the chimney stands about 4.6 m (%.1f)" % tallest)
		check(ps.filter(func(p): return p.name == "hut_chimney" and p.far).size() == 1, "the chimney is drawn far")
		check(ps.filter(func(p): return p.name == "roof" and p.far).size() >= 1, "the roof is drawn far")
		for l in RuinLayout.loot_spots(r):
			var near := ps.filter(func(p): return p.name == l.kind or p.name == "body_cloak" and l.kind == "body")
			var on := near.filter(func(p): return Vector2(p.xform.origin.x - l.pos.x, p.xform.origin.z - l.pos.z).length() < 0.05)
			check(on.size() == 1, "%s drawn on its spot" % l.kind)
	var root := RuinKit.build()
	var nodes := 0
	for n in root.get_children():
		if str(n.get_meta("kind", "")) == "woodcutters_hut":
			nodes += 1
	check_eq(nodes, huts.size(), "a node per hut")
	root.free()
	WorldGen.reset()
