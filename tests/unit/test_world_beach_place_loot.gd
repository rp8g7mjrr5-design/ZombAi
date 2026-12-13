extends TestCase
## World stream: loot by place reaches every spot on the island, the landing beaches too
## (Loot.BEACH_PLACES): the stranded ship's chest and drowned sailor give sailcloth, rope and
## a waterskin, the fishing shack nets, dried catch and a fish spear. Before this, a beach
## spot read as no place at all and drew grade 1's table alone.


func _names(place: String) -> Array:
	return (Loot.BEACH_PLACES.get(place, []) as Array).map(func(e): return str(e[0]))


func test_every_beach_item_exists_and_stays_small() -> void:
	for place in Loot.BEACH_PLACES:
		check(not Loot.PLACES.has(place), "%s never shadows a ruin kind" % place)
		for e in Loot.BEACH_PLACES[place]:
			check(Inventory.ITEMS.has(str(e[0])), "%s: %s is an item" % [place, e[0]])
			check(int(e[1]) >= 1 and int(e[2]) >= int(e[1]), "%s: %s has a sane count" % [place, e[0]])
			check(int(e[3]) > 0, "%s: %s has a weight" % [place, e[0]])
			# The first rung: nothing stone-tier washes up on the beach you wake on.
			check(not str(e[0]).begins_with("stone_"), "%s: no stone tools on the beach (%s)" % [place, e[0]])


func test_each_beach_landmark_with_spots_has_its_own_store() -> void:
	for lm in BeachGen.LOOT:
		check(Loot.BEACH_PLACES.has("beach_" + str(lm)), "the beach %s adds loot of its own" % lm)
	check("cloth" in _names("beach_shipwreck") and "waterskin" in _names("beach_shipwreck"), "sailcloth and a sailor's waterskin")
	check("plant_fibre" in _names("beach_fishing_shack") and "wooden_spear" in _names("beach_fishing_shack"), "nets and a fish spear")


func test_place_of_reads_a_beach_spot_and_keeps_ruins() -> void:
	var ruins := [{"id": 3, "kind": "old_mine", "grade": 3}]
	var beach := {"ruin_id": BeachGen.LOOT_ID_BASE + 12, "index": 0, "kind": "chest", "landmark": "shipwreck"}
	check_eq(Loot.place_of(beach, ruins), "beach_shipwreck", "a beach wreck's chest")
	check_eq(Loot.grade_of(beach, ruins), 1, "still grade 1")
	check_eq(Loot.place_of({"ruin_id": 3, "index": 0}, ruins), "old_mine", "a ruin's spot is unchanged")
	check_eq(Loot.table_for(1, "beach_shipwreck").size(), Loot.TABLES[1].size() + Loot.BEACH_PLACES.beach_shipwreck.size(), "grade 1 plus the wreck's")


func test_a_beach_wrecks_chest_turns_up_sailcloth() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var got := 0
	for i in 300:
		if Loot.roll(1, "chest", rng, "beach_shipwreck").has("cloth"):
			got += 1
	check(got > 40, "the wreck's chest often holds sailcloth (%d of 300)" % got)


func test_every_spot_on_a_v4_island_belongs_to_a_place_with_loot() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var ruins := Ruins.all()
	var spots := RuinLayout.all_loot_spots()
	check(spots.size() > 0, "the island has loot spots")
	var bare := {}
	var beach := 0
	for sp in spots:
		var place := Loot.place_of(sp, ruins)
		if place.begins_with("beach_"):
			beach += 1
		var g := Loot.grade_of(sp, ruins)
		if Loot.table_for(g, place).size() <= (Loot.TABLES[clampi(g, 1, 4)] as Array).size():
			bare[place] = true
	check(beach > 0, "the landing beaches' spots are counted (%d)" % beach)
	check(bare.is_empty(), "every place adds loot of its own (bare: %s)" % str(bare.keys()))
	WorldGen.reset()
	ResourceNodes.reset()
	BeachGen.reset()
