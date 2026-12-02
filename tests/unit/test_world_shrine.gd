extends TestCase
## World stream: the roadside shrine (Basics 4, grade 1). A small stone wayside shrine with an
## alms box, a pilgrim by the kneeling bench and a handcart's lost sack: three loot spots laid
## out by RuinLayout.shrine and drawn by RuinKit on the very same spots. Puts the world back to
## Ashgrove, because the config is global.

const SEEDS := [1126, 7]


func _shrines() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "roadside_shrine")


func test_every_shrine_has_an_alms_box_a_pilgrim_and_a_sack() -> void:
	var seen := 0
	for s in SEEDS:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND)
		check(RuinLayout.has_plan("roadside_shrine"), "the shrine has a set piece")
		for r in _shrines():
			seen += 1
			var spots := RuinLayout.loot_spots(r)
			var kinds := spots.map(func(l): return l.kind)
			kinds.sort()
			check_eq(kinds, ["body", "chest", "sack"], "an alms box, a pilgrim and a sack")
			for l in spots:
				var flat := Vector2(l.pos.x - r.pos.x, l.pos.z - r.pos.z).length()
				check(flat < RuinLayout.SHRINE_YARD, "%s is by the shrine (%.1f m)" % [l.kind, flat])
				check(absf(l.pos.y - Terrain.height(l.pos.x, l.pos.z)) < 0.001, "%s sits on the ground" % l.kind)
			for i in spots.size():
				for j in range(i + 1, spots.size()):
					check(spots[i].pos.distance_to(spots[j].pos) > 1.5, "loot spots are apart")
		var all := RuinLayout.all_loot_spots()
		for r in _shrines():
			check(all.filter(func(l): return l.get("ruin_id", -1) == r.id).size() == 3, "the server's loot list holds the shrine's spots")
	check(seen >= 1, "the islands have roadside shrines (%d)" % seen)
	WorldGen.reset()


func test_same_seed_same_shrine_new_seed_new_shrine() -> void:
	var a := RuinLayout.shrine(42)
	check_eq(RuinLayout.shrine(42), a, "deterministic")
	check(str(a) != str(RuinLayout.shrine(43)), "another seed lays it out differently")
	check(str(RuinLayout.shrine(0, Vector3(10, 0, 20))) != str(RuinLayout.shrine(0, Vector3(300, 0, -50))), "a version 1 kingdom falls back to the site")


func test_pieces_stand_apart_and_inside_the_yard() -> void:
	var fallen := 0
	for seed in range(1, 60):
		var p := RuinLayout.shrine(seed)
		var by := {}
		for piece in p.pieces:
			by[piece.piece] = piece
		for k in ["shrine", "bench", "cart", "rubble"]:
			check(by.has(k), "seed %d has a %s" % [seed, k])
		var c: Vector2 = by.shrine.pos
		check((by.bench.pos as Vector2).distance_to(c) > 2.4, "bench clear of the plinth (seed %d)" % seed)
		check((by.cart.pos as Vector2).distance_to(c) > 4.0, "cart clear of the shrine (seed %d)" % seed)
		check(absf(float(by.shrine.lean)) < 0.1, "the shrine leans, it doesn't fall (seed %d)" % seed)
		for l in p.loot:
			check((l.pos as Vector2).length() < RuinLayout.SHRINE_YARD, "%s inside the yard (seed %d)" % [l.kind, seed])
			if l.kind != "chest":
				check((l.pos as Vector2).distance_to(c) > 1.6, "%s off the plinth (seed %d)" % [l.kind, seed])
			check((l.pos as Vector2).distance_to(by.bench.pos) > 1.0, "%s off the bench (seed %d)" % [l.kind, seed])
		if by.shrine.roof_fallen:
			fallen += 1
	check(fallen > 3 and fallen < 40, "some shrines lost their roof, most kept it (%d of 59)" % fallen)


func test_kit_parts_are_grounded_muted_and_the_pillar_is_the_landmark() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND)
	var shrines := _shrines()
	check(shrines.size() >= 1, "seed 1126 has a shrine")
	for r in shrines:
		var ps := RuinKit.parts(r)
		check(ps.size() > 20 and ps.size() < 120, "a small set piece inside a small budget (%d parts)" % ps.size())
		var tallest := 0.0
		for p in ps:
			check(p.layer in RuinKit.LAYERS, "%s is on a known layer" % p.name)
			var o: Vector3 = p.xform.origin
			check(Vector2(o.x - r.pos.x, o.z - r.pos.z).length() < r.radius, "%s stays on the pad" % p.name)
			check(o.y > Terrain.height(o.x, o.z) - 0.2, "%s is not under the ground" % p.name)
			check(p.color.s < 0.45, "%s is a muted natural (%.2f)" % [p.name, p.color.s])
			check(p.color.v > 0.12, "%s is never black" % p.name)
			tallest = maxf(tallest, o.y - Terrain.height(o.x, o.z) + absf(p.xform.basis.y.y) * 0.5)
		check(tallest > 3.2 and tallest < 4.2, "the shrine stands about 3.6 m (%.1f)" % tallest)
		check(ps.filter(func(p): return p.name == "shrine_pillar" and p.far).size() == 1, "the pillar is drawn far")
		for l in RuinLayout.loot_spots(r):
			var near := ps.filter(func(p): return p.name == l.kind or p.name == "body_cloak" and l.kind == "body")
			var on := near.filter(func(p): return Vector2(p.xform.origin.x - l.pos.x, p.xform.origin.z - l.pos.z).length() < 0.05)
			check(on.size() == 1, "%s drawn on its spot" % l.kind)
	var root := RuinKit.build()
	var nodes := 0
	for n in root.get_children():
		if str(n.get_meta("kind", "")) == "roadside_shrine":
			nodes += 1
	check_eq(nodes, shrines.size(), "a node per shrine")
	root.free()
	WorldGen.reset()
