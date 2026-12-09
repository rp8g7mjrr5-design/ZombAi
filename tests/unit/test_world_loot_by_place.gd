extends TestCase
## World stream: what a place adds to its grade's loot (Loot.PLACES), so a hunter's blind has
## hides, the old mine stone and a pickaxe, the abbey bandages; Loot.place_of finds a spot's
## place. Places not listed keep their grade's table.


func test_every_place_is_a_ruin_kind_and_every_item_exists() -> void:
	for place in Loot.PLACES:
		check(Ruins.LABELS.has(place), "%s is a ruin kind" % place)
		for e in Loot.PLACES[place]:
			check(Inventory.ITEMS.has(str(e[0])), "%s: %s is an item" % [place, e[0]])
			check(int(e[1]) >= 1 and int(e[2]) >= int(e[1]), "%s: %s has a sane count" % [place, e[0]])
			check(int(e[3]) > 0, "%s: %s has a weight" % [place, e[0]])


func test_a_place_adds_to_its_grade_and_others_keep_theirs() -> void:
	for g in [1, 2, 3, 4]:
		check_eq(Loot.table_for(g), Loot.TABLES[g], "grade %d alone" % g)
		check_eq(Loot.table_for(g, "no_such_place"), Loot.TABLES[g], "an unlisted place keeps grade %d's" % g)
		check_eq(Loot.table_for(g, "old_mine").size(), Loot.TABLES[g].size() + Loot.PLACES.old_mine.size(), "the mine adds its own")


func _count(place: String, grade: int, kind: String, item: String, n: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var got := 0
	for i in n:
		if Loot.roll(grade, kind, rng, place).has(item):
			got += 1
	return got


func test_the_place_tells_you_what_you_find() -> void:
	var mine := _count("old_mine", 3, "crate", "stone", 300)
	check(mine > 45, "the old mine's crates often hold stone (%d of 300)" % mine)
	check_eq(_count("walled_abbey", 3, "crate", "stone", 300), 0, "the abbey's never do")
	var blind := _count("hunters_blind", 1, "sack", "hide", 300)
	var farm := _count("burned_farmstead", 1, "sack", "hide", 300)
	check(blind > farm * 2, "a hunter's blind has far more hides than a farmstead (%d to %d)" % [blind, farm])
	var surgeon := _count("barber_surgeon", 2, "body", "cloth_bandage", 300)
	check(surgeon > 30, "the barber-surgeon's house has cloth bandages (%d of 300)" % surgeon)


func test_place_of_finds_the_spots_ruin() -> void:
	var ruins := [{"id": 3, "kind": "old_mine", "grade": 3}, {"id": 7, "kind": "walled_abbey", "grade": 3}]
	check_eq(Loot.place_of({"ruin_id": 7, "index": 0}, ruins), "walled_abbey", "the abbey's spot")
	check_eq(Loot.place_of({"ruin_id": 3, "index": 2}, ruins), "old_mine", "the mine's spot")
	check_eq(Loot.place_of({"ruin_id": 99, "index": 0}, ruins), "", "a spot outside any ruin")


func test_the_orchard_keeps_apples_and_the_battlefield_arms() -> void:
	var names := func(place: String) -> Array:
		var out: Array = []
		for e in Loot.PLACES.get(place, []):
			out.append(str(e[0]))
		return out
	check("apples" in names.call("old_orchard"), "an orchard's sacks hold apples")
	var field: Array = names.call("old_battlefield")
	check("stone_spear" in field and "bandage" in field, "the battlefield's dead left their spears and dressings")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var got := {}
	for i in 300:
		for item in Loot.roll(2, "body", rng, "old_battlefield"):
			got[str(item)] = true
	check(got.has("stone_spear") or got.has("wooden_spear"), "and you find them there")


func test_the_manor_and_the_fishing_village_have_their_own() -> void:
	for place in ["manor_house", "fishing_village"]:
		check(Loot.PLACES.has(place), "%s adds its own loot" % place)
	var items := func(place: String) -> Array:
		return (Loot.PLACES[place] as Array).map(func(e): return str(e[0]))
	check("cloth" in items.call("manor_house"), "the manor keeps the lord's cloth")
	check("cooked_meat" in items.call("fishing_village"), "the fishers' smoked catch")


func test_a_barrow_keeps_its_grave_goods() -> void:
	var items: Array = (Loot.PLACES.get("barrow_tomb", []) as Array).map(func(e): return str(e[0]))
	check("stone_maul" in items and "cloth" in items, "a war-leader's maul and burial cloth")
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var got := {}
	for i in 300:
		for item in Loot.roll(1, "chest", rng, "barrow_tomb"):
			got[str(item)] = true
	check(got.has("stone_maul") or got.has("cloth"), "and the chest turns them up")


func test_an_inn_keeps_food_drink_and_light() -> void:
	var items: Array = (Loot.PLACES.get("coaching_inn", []) as Array).map(func(e): return str(e[0]))
	check("cooked_meat" in items and "waterskin" in items and "torch" in items, "the inn's kitchen, cellar and lamps")
