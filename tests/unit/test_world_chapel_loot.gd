extends TestCase
## World stream: a drowned chapel's loot (Loot.PLACES.drowned_chapel): the parish kept its
## bandages and altar cloth, and the candles' torches, on top of a grade-2 ruin's own.


func _items() -> Array:
	return (Loot.PLACES.get("drowned_chapel", []) as Array).map(func(e): return str(e[0]))


func test_the_chapel_keeps_the_parish_stores() -> void:
	check(Ruins.LABELS.has("drowned_chapel"), "a drowned chapel is a ruin kind")
	for item in ["bandage", "cloth", "torch"]:
		check(item in _items(), "the chapel adds %s" % item)


func test_its_chest_turns_them_up() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var got := {}
	for i in 300:
		for item in Loot.roll(2, "chest", rng, "drowned_chapel"):
			got[str(item)] = true
	check(got.has("bandage") and got.has("torch"), "the chest gives bandages and torches (%s)" % str(got.keys()))
