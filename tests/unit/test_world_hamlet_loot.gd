extends TestCase
## World stream: a plague hamlet's loot (Loot.PLACES.plague_hamlet): the sick-room stores,
## bandages and cloth, on top of a grade-3 ruin's own.


func test_the_hamlet_keeps_the_sick_room_stores() -> void:
	check(Ruins.LABELS.has("plague_hamlet"), "a plague hamlet is a ruin kind")
	var items: Array = (Loot.PLACES.get("plague_hamlet", []) as Array).map(func(e): return str(e[0]))
	for item in ["bandage", "cloth_bandage", "cloth"]:
		check(item in items, "the hamlet adds %s" % item)


func test_its_chests_turn_them_up() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	var got := {}
	for i in 300:
		for item in Loot.roll(3, "chest", rng, "plague_hamlet"):
			got[str(item)] = true
	check(got.has("bandage") and got.has("cloth_bandage"), "the chests give bandages (%s)" % str(got.keys()))
