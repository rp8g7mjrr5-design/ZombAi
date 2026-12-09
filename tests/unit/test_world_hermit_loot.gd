extends TestCase
## World stream: a hermitage's loot (Loot.PLACES.hermitage): berries and herbs (plant fibre)
## from the hermit's garden, the bandages they tended travellers with, a little cloth.


func test_the_hermitage_keeps_the_garden_and_the_cures() -> void:
	check(Ruins.LABELS.has("hermitage"), "a hermitage is a ruin kind")
	var items: Array = (Loot.PLACES.get("hermitage", []) as Array).map(func(e): return str(e[0]))
	for item in ["berries", "plant_fibre", "bandage"]:
		check(item in items, "the hermitage adds %s" % item)


func test_the_garden_sack_turns_up_berries() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var got := {}
	for i in 300:
		for item in Loot.roll(1, "sack", rng, "hermitage"):
			got[str(item)] = true
	check(got.has("berries") and got.has("plant_fibre"), "the sack gives berries and herbs (%s)" % str(got.keys()))
