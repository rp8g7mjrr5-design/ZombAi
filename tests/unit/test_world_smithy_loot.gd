extends TestCase
## World stream: a wayside smithy's loot (Loot.PLACES.wayside_smithy): the smith's stock of
## tools and arms, on top of a grade-2 ruin's own. Tools first: the owner's "progress through
## tools and gear first".


func test_the_smithy_keeps_tools_and_arms() -> void:
	check(Ruins.LABELS.has("wayside_smithy"), "a wayside smithy is a ruin kind")
	var items: Array = (Loot.PLACES.get("wayside_smithy", []) as Array).map(func(e): return str(e[0]))
	for item in ["stone_pickaxe", "stone_axe", "stone_maul"]:
		check(item in items, "the smithy adds a %s" % item)


func test_its_crate_turns_up_a_tool() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	var got := {}
	for i in 300:
		for item in Loot.roll(2, "crate", rng, "wayside_smithy"):
			got[str(item)] = true
	check(got.has("stone_pickaxe") or got.has("stone_axe"), "the crate gives a tool (%s)" % str(got.keys()))
