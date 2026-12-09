extends TestCase
## World stream: an old gallows' loot (Loot.PLACES.old_gallows): the hangman's cut rope (plant
## fibre), the hanged men's cloth and a watchman's club, on top of a grade-1 ruin's own.


func test_the_gallows_keeps_rope_and_rags() -> void:
	check(Ruins.LABELS.has("old_gallows"), "an old gallows is a ruin kind")
	var items: Array = (Loot.PLACES.get("old_gallows", []) as Array).map(func(e): return str(e[0]))
	for item in ["plant_fibre", "cloth"]:
		check(item in items, "the gallows adds %s" % item)


func test_its_dead_turn_them_up() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var got := {}
	for i in 300:
		for item in Loot.roll(1, "body", rng, "old_gallows"):
			got[str(item)] = true
	check(got.has("plant_fibre") and got.has("cloth"), "the bodies give rope and cloth (%s)" % str(got.keys()))
