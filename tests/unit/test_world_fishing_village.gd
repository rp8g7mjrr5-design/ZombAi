extends TestCase
## World stream: generator v4's fishing village (IslandGen.FISHING_VILLAGE,
## RuinLayout.fishing_village): the coast's town, huts and a cottage facing the sea, racks and
## boats in front, on the map, with its loot. Version 3 has none. Puts the world back to Ashgrove.


func _villages() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "fishing_village")


func test_version_three_has_no_fishing_village() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	check(_villages().is_empty(), "the live island has none")
	WorldGen.reset()


func test_version_four_has_one_on_the_shore_facing_the_sea() -> void:
	for s in [1126, 7, 99]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		var vs := _villages()
		check_eq(vs.size(), 1, "seed %d has a fishing village" % s)
		for v in vs:
			check_eq(int(v.grade), 2, "grade 2")
			check(not Ruins.is_find(v.kind), "it is on the map")
			check_eq(Ruins.label(v.kind), "Fishing Village", "it has a name on the map")
			# The sea lies in front (+z) of it: lower land ahead than behind.
			var ahead := RuinLayout.to_world(v, Vector2(0.0, 60.0))
			var behind := RuinLayout.to_world(v, Vector2(0.0, -60.0))
			check(ahead.y < behind.y, "seed %d: it faces the sea (%.1f ahead, %.1f behind)" % [s, ahead.y, behind.y])
			check(ahead.y < WorldGen.water_level() + 2.0, "seed %d: the water is close in front (%.1f)" % [s, ahead.y])
	WorldGen.reset()


func test_a_village_is_huts_boats_and_racks_with_loot() -> void:
	for s in [1126, 7]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		var v: Dictionary = _villages()[0]
		var plan := RuinLayout.plan(v)
		var count := {}
		for p in plan.pieces:
			count[p.piece] = count.get(p.piece, 0) + 1
			check((p.pos as Vector2).length() < RuinLayout.FISHING_YARD, "%s inside the yard" % p.piece)
		check(int(count.get("hut", 0)) >= 4 and int(count.get("cottage", 0)) == 1, "huts and a cottage (%s)" % str(count))
		check_eq(int(count.get("boat", 0)), 3, "three boats")
		check_eq(int(count.get("rack", 0)), 3, "three racks")
		var spots := RuinLayout.loot_spots(v)
		check(spots.size() == 7, "seven loot spots (%d)" % spots.size())
		var kinds := {}
		for l in spots:
			kinds[l.kind] = kinds.get(l.kind, 0) + 1
			check(Vector2(l.pos.x - v.pos.x, l.pos.z - v.pos.z).length() < RuinLayout.FISHING_YARD + 2.0, "%s inside the village" % l.kind)
		check_eq(int(kinds.get("body", 0)), 2, "two fishers by their boats")
		check_eq(int(kinds.get("sack", 0)), 2, "two sacks under the racks")
		for p in RuinKit.parts(v):
			check(p.color.s < 0.45 and p.color.v > 0.12, "the village's %s is a muted natural" % p.name)
	WorldGen.reset()


func test_same_seed_same_village() -> void:
	check_eq(RuinLayout.fishing_village(42), RuinLayout.fishing_village(42), "deterministic")
	check(str(RuinLayout.fishing_village(42)) != str(RuinLayout.fishing_village(43)), "another seed lays it out differently")
