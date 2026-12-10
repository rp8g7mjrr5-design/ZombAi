extends TestCase
## World stream: generator v4's tar kiln (IslandGen.TAR_KILN, RuinLayout.tar_kiln,
## RuinKit._tar_pit and _tar_barrels): a stone-ringed funnel pit in the pines, black with tar,
## a channel out to a barrel, more barrels and a pile of stumps. On the map with its loot.
## Version 3 has none. Puts the world back to Ashgrove.


func _kilns() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "tar_kiln")


func test_version_three_has_none() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	check(_kilns().is_empty(), "the live island has none")
	WorldGen.reset()


func test_version_four_burns_tar_in_the_pines() -> void:
	var pines := 0
	var total := 0
	for s in [1126, 7, 99]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		Terrain.height(0.0, 0.0)
		var ks := _kilns()
		check(ks.size() >= 1, "seed %d has a tar kiln (%d)" % [s, ks.size()])
		var L: Dictionary = WorldGen._L
		for k in ks:
			total += 1
			check_eq(int(k.grade), 1, "grade 1")
			check_eq(Ruins.label(k.kind), "Tar kiln", "it has a name on the map")
			if ["pine_hills", "forest"].has(IslandGen.biome_for(L, k.pos.x, k.pos.z, IslandGen.land(L, k.pos.x, k.pos.z))):
				pines += 1
	check(pines * 2 >= total, "most are in the woods (%d of %d)" % [pines, total])
	WorldGen.reset()


func test_a_pit_a_channel_and_barrels() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var k: Dictionary = _kilns()[0]
	var plan := RuinLayout.plan(k)
	var count := {}
	for q in plan.pieces:
		count[q.piece] = count.get(q.piece, 0) + 1
		check((q.pos as Vector2).length() < float(k.radius), "%s stands on the pad" % q.piece)
		if q.piece == "stumps":
			for s in q.stumps:
				check((s.pos as Vector2).length() < float(k.radius), "a stump on the pad")
	check_eq(count, {"tar_pit": 1, "tar_barrels": 1, "stumps": 1}, "its pieces")
	var kinds := {}
	for l in RuinLayout.loot_spots(k):
		kinds[l.kind] = kinds.get(l.kind, 0) + 1
		check(Vector2(l.pos.x - k.pos.x, l.pos.z - k.pos.z).length() < float(k.radius), "%s on the pad" % l.kind)
	check_eq(kinds, {"body": 1, "sack": 1, "crate": 1}, "the burner, a sack, a crate")
	var names := {}
	for part in RuinKit.parts(k):
		check(part.color.s < 0.45 and part.color.v > 0.12, "the tar kiln's %s is a muted natural" % part.name)
		names[part.name] = names.get(part.name, 0) + 1
	check(int(names.get("tar_ring", 0)) >= 10, "a ring of stones (%d)" % int(names.get("tar_ring", 0)))
	check_eq(int(names.get("tar_channel", 0)), 2, "a V channel of two planks")
	check_eq(int(names.get("tar_catch", 0)), 1, "a barrel under the channel")
	check(int(names.get("tar_barrel", 0)) >= 3, "barrels of tar")
	check(RuinKit.FLAT_PARTS.has("tar_floor"), "the pit floor is no camera solid")
	for q in plan.pieces:
		if q.piece == "tar_pit":
			var w := RuinLayout.to_world(k, q.pos)
			check(RuinLayout.is_bare(w.x, w.z), "no grass in the pit")
	WorldGen.reset()


func test_a_tar_kiln_keeps_torches() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 229
	var got := {}
	for i in 300:
		for item in Loot.roll(1, "crate", rng, "tar_kiln"):
			got[str(item)] = true
	check(got.has("torch") and got.has("pine_wood"), "torches and pine (%s)" % str(got.keys()))


func test_same_seed_same_tar_kiln() -> void:
	check_eq(RuinLayout.tar_kiln(42), RuinLayout.tar_kiln(42), "deterministic")
	check(str(RuinLayout.tar_kiln(42)) != str(RuinLayout.tar_kiln(43)), "another seed lays it out differently")
