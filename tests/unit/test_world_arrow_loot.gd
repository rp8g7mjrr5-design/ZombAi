extends TestCase
## World stream: arrows turn up where archers kept watch or fell (Loot.PLACES: hunter's blinds,
## watchtowers, the deserters' camp and the old battlefield), so a short bow is worth carrying.


func test_the_archers_places_keep_arrows() -> void:
	for place in ["hunters_blind", "watchtower", "deserters_camp", "old_battlefield"]:
		var items: Array = (Loot.PLACES.get(place, []) as Array).map(func(e): return str(e[0]))
		check("arrow" in items, "%s adds arrows" % place)
	for e in Loot.table_for(1, "hunters_blind"):
		if str(e[0]) == "arrow":
			check(int(e[1]) >= 2, "arrows come a few at a time")


func test_a_blinds_crate_turns_up_arrows() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var n := 0
	for i in 200:
		n += int(Loot.roll(1, "crate", rng, "hunters_blind").get("arrow", 0))
	check(n > 0, "a hunter's blind gives arrows (%d in 200 crates)" % n)


func test_more_than_one_reads_as_arrows() -> void:
	check_eq(Loot.list_text({"arrow": 4}), "4 arrows")
	check_eq(Loot.list_text({"arrow": 3, "torch": 1}), "a torch and 3 arrows")
