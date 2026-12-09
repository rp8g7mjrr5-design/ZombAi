extends TestCase
## World stream: a burning ground's loot (Loot.PLACES.burning_ground): the cleansers' torches,
## their shrouds (cloth), bandages and a waterskin, on top of a grade-2 ruin's own.


func test_the_burning_ground_keeps_the_cleansers_kit() -> void:
	check(Ruins.LABELS.has("burning_ground"), "a burning ground is a ruin kind")
	var items: Array = (Loot.PLACES.get("burning_ground", []) as Array).map(func(e): return str(e[0]))
	for item in ["torch", "cloth", "bandage"]:
		check(item in items, "the burning ground adds %s" % item)


func test_the_cleansers_chest_turns_up_torches() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var got := {}
	for i in 300:
		for item in Loot.roll(2, "chest", rng, "burning_ground"):
			got[str(item)] = true
	check(got.has("torch") and got.has("cloth"), "the chest gives torches and cloth (%s)" % str(got.keys()))
