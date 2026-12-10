extends TestCase
## World stream: generator v4's lime kiln (IslandGen.LIME_KILN, RuinLayout.lime_kiln,
## RuinKit._lime_kiln): a squat stone kiln with a draw arch, a lime pit, limestone stacks, a
## woodpile and a sledge, in the hills. On the map with its loot. Version 3 has none. Puts the
## world back to Ashgrove.


func _kilns() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "lime_kiln")


func test_version_three_has_none() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	check(_kilns().is_empty(), "the live island has none")
	WorldGen.reset()


func test_version_four_builds_them_in_the_hills() -> void:
	var hills := 0
	var total := 0
	for s in [1126, 7, 99]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		Terrain.height(0.0, 0.0)
		var ks := _kilns()
		check(ks.size() >= 1, "seed %d has a lime kiln (%d)" % [s, ks.size()])
		var L: Dictionary = WorldGen._L
		for k in ks:
			total += 1
			check_eq(int(k.grade), 1, "grade 1")
			check_eq(Ruins.label(k.kind), "Lime Kiln", "it has a name on the map")
			if ["stone_hills", "pine_hills"].has(IslandGen.biome_for(L, k.pos.x, k.pos.z, IslandGen.land(L, k.pos.x, k.pos.z))):
				hills += 1
	check(hills * 2 >= total, "most stand in the hills (%d of %d)" % [hills, total])
	WorldGen.reset()


func test_a_kiln_a_pit_stacks_and_fuel() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var k: Dictionary = _kilns()[0]
	var plan := RuinLayout.plan(k)
	var count := {}
	for p in plan.pieces:
		count[p.piece] = count.get(p.piece, 0) + 1
		check((p.pos as Vector2).length() < float(k.radius), "%s stands on the pad" % p.piece)
	check_eq(count, {"lime_kiln": 1, "lime_pit": 1, "block_stack": 2, "logpile": 1, "stone_sledge": 1}, "its pieces")
	var kinds := {}
	for l in RuinLayout.loot_spots(k):
		kinds[l.kind] = kinds.get(l.kind, 0) + 1
		check(Vector2(l.pos.x - k.pos.x, l.pos.z - k.pos.z).length() < float(k.radius), "%s on the pad" % l.kind)
	check_eq(kinds, {"body": 1, "sack": 1, "crate": 1}, "the burner, a sack, a crate")
	var stones := 0
	for p in RuinKit.parts(k):
		check(p.color.s < 0.45 and p.color.v > 0.12, "the kiln's %s is a muted natural" % p.name)
		if p.name == "kiln_stone":
			stones += 1
	check(stones >= 40, "a kiln of many stones (%d)" % stones)
	WorldGen.reset()


func test_the_arch_is_open() -> void:
	# No stone of the lower two courses stands in front of the arch (+z).
	var r := {"id": 0, "kind": "lime_kiln", "grade": 1, "pos": Vector3.ZERO, "radius": 11.0, "layout_seed": 5, "rot": 0.0}
	var kiln: Dictionary = {}
	for p in RuinLayout.plan(r).pieces:
		if p.piece == "lime_kiln":
			kiln = p
	var c := RuinLayout.to_world(r, kiln.pos)
	var front := Vector2(sin(float(kiln.rot)), cos(float(kiln.rot)))
	for p in RuinKit.parts(r):
		if p.name != "kiln_stone":
			continue
		var o: Vector3 = (p.xform as Transform3D).origin
		if o.y - c.y > RuinKit.KILN_COURSE * 2.0:
			continue
		var d := Vector2(o.x - c.x, o.z - c.z).normalized()
		check(d.dot(front) < 0.93, "no stone blocks the arch")


func test_a_kiln_keeps_tools() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 97
	var got := {}
	for i in 300:
		for item in Loot.roll(1, "crate", rng, "lime_kiln"):
			got[str(item)] = true
	check(got.has("stone_pickaxe") and got.has("torch"), "a pick and torches (%s)" % str(got.keys()))


func test_same_seed_same_kiln() -> void:
	check_eq(RuinLayout.lime_kiln(42), RuinLayout.lime_kiln(42), "deterministic")
	check(str(RuinLayout.lime_kiln(42)) != str(RuinLayout.lime_kiln(43)), "another seed lays it out differently")
