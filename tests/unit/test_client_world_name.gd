extends TestCase
## Client: the HUD, the map and the time dial nm the world you are on (follow-up from #246).
## Ashgrove is Ashgrove; a generated world gets a nm from its seed, the same on every
## machine, so the server sends nothing new.


func test_ashgrove_is_ashgrove() -> void:
	WorldGen.reset()
	check_eq(WorldGen.world_name(), "Ashgrove")
	check_eq(MapWindow.title_text(), "Ashgrove")


func test_an_island_has_a_name_of_its_own() -> void:
	WorldGen.apply(WorldGen.parse("1126:2:3000")) # the live island
	var nm := WorldGen.world_name()
	check(nm != "Ashgrove" and nm.length() >= 4, "the live island is named: " + nm)
	check(nm.is_valid_identifier() and nm.left(1) == nm.left(1).to_upper(), "one plain capitalised word: " + nm)
	check_eq(MapWindow.title_text(), nm, "the map's title is the name")
	var ends := WorldGen.NAME_ISLAND_TAILS.any(func(t): return nm.ends_with(t) or nm.ends_with(t.substr(1)))
	check(ends, "an island gets a sea-side ending: " + nm)
	# The same config always gives the same name, and v3 of the same seed is still an island name.
	WorldGen.reset()
	check_eq(WorldGen.name_for({"seed": 1126, "size_m": 3000.0, "gen_version": 2}), nm, "stable")
	WorldGen.reset()


func test_the_name_follows_the_world() -> void:
	WorldGen.apply(WorldGen.parse("1126:2:3000"))
	var first := WorldGen.world_name()
	var names := {}
	for s in 40:
		names[WorldGen.name_for({"seed": 5000 + s, "size_m": 3000.0, "gen_version": 3})] = true
	check(names.size() >= 20, "40 wipes give many names, not a handful: %d" % names.size())
	WorldGen.reset()
	check_eq(WorldGen.world_name(), "Ashgrove", "a new configure() renames the world")
	WorldGen.apply(WorldGen.parse("1126:2:3000"))
	check_eq(WorldGen.world_name(), first)
	WorldGen.reset()


func test_no_tripled_letters() -> void:
	for s in 400:
		var n := WorldGen.name_for({"seed": s, "size_m": 1200.0, "gen_version": 1 + s % 3})
		for i in n.length() - 2:
			check(not (n[i] == n[i + 1] and n[i + 1] == n[i + 2]), "no triple letter in " + n)
	WorldGen.reset()
