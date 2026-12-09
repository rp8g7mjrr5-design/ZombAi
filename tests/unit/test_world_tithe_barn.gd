extends TestCase
## World stream: generator v4's tithe barn (IslandGen.TITHE_BARN, RuinLayout.tithe_barn,
## RuinKit's great barn): the abbey's great stone barn in the fields, on the map with its
## loot. Version 3 has none. Puts the world back to Ashgrove.


func _barns() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "tithe_barn")


func test_version_three_has_none() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	check(_barns().is_empty(), "the live island has none")
	WorldGen.reset()


func test_version_four_has_them_in_the_fields() -> void:
	var farmland := 0
	var total := 0
	for s in [1126, 7, 99]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		var bs := _barns()
		check(bs.size() >= 1, "seed %d has a tithe barn (%d)" % [s, bs.size()])
		for b in bs:
			total += 1
			check_eq(int(b.grade), 2, "grade 2")
			check_eq(Ruins.label(b.kind), "Tithe Barn", "it has a name on the map")
			if WorldGen.biome_at(b.pos.x, b.pos.z) == "farmland":
				farmland += 1
	check(farmland * 2 >= total, "most stand in farmland (%d of %d)" % [farmland, total])
	WorldGen.reset()


func test_a_great_barn_and_a_wagon_with_loot() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var b: Dictionary = _barns()[0]
	var plan := RuinLayout.plan(b)
	var count := {}
	for p in plan.pieces:
		count[p.piece] = count.get(p.piece, 0) + 1
		check((p.pos as Vector2).length() < RuinLayout.TITHE_YARD, "%s inside the yard" % p.piece)
	check_eq(count, {"great_barn": 1, "cart": 1}, "its pieces")
	var kinds := {}
	for l in RuinLayout.loot_spots(b):
		kinds[l.kind] = kinds.get(l.kind, 0) + 1
		check(Vector2(l.pos.x - b.pos.x, l.pos.z - b.pos.z).length() < RuinLayout.TITHE_YARD + 1.0, "%s inside" % l.kind)
	check_eq(kinds, {"sack": 2, "crate": 1, "chest": 1, "body": 1}, "its loot")
	var names := {}
	var top := 0.0
	for p in RuinKit.parts(b):
		check(p.color.s < 0.45 and p.color.v > 0.12, "the barn's %s is a muted natural" % p.name)
		names[p.name] = names.get(p.name, 0) + 1
		if p.far:
			top = maxf(top, p.xform.origin.y - b.pos.y)
	for n in ["barn_wall", "buttress", "barn_gable", "barn_rafter", "barn_thatch", "tithe_heap"]:
		check(names.has(n), "it has a %s" % n)
	check(top > 7.0, "the gables stand tall over the fields (%.1f m)" % top)
	WorldGen.reset()


func test_same_seed_same_barn() -> void:
	check_eq(RuinLayout.tithe_barn(42), RuinLayout.tithe_barn(42), "deterministic")
	check(str(RuinLayout.tithe_barn(42)) != str(RuinLayout.tithe_barn(43)), "another seed lays it out differently")


func test_a_tithe_barns_crates_hold_the_harvest() -> void:
	check(Loot.PLACES.has("tithe_barn"), "a tithe barn adds loot of its own")
	var rng := RandomNumberGenerator.new()
	rng.seed = 59
	var got := {}
	for i in 300:
		for item in Loot.roll(1, "sack", rng, "tithe_barn"):
			got[str(item)] = true
	check(got.has("plant_fibre") and got.has("apples"), "straw and the tithe's apples (%s)" % str(got.keys()))
