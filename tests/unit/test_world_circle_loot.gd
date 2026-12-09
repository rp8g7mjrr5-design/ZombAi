extends TestCase
## World stream: a stone circle's loot (Loot.PLACES.stone_circle): the torches and cloth of
## those who came to the altar by night, a stone maul, a few berries left as an offering.


func test_the_circle_keeps_the_night_visitors_things() -> void:
	check(Ruins.LABELS.has("stone_circle"), "a stone circle is a ruin kind")
	var items: Array = (Loot.PLACES.get("stone_circle", []) as Array).map(func(e): return str(e[0]))
	for item in ["torch", "cloth", "stone_maul"]:
		check(item in items, "the stone circle adds %s" % item)


func test_its_crate_turns_up_torches() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var got := {}
	for i in 300:
		for item in Loot.roll(1, "crate", rng, "stone_circle"):
			got[str(item)] = true
	check(got.has("torch") and got.has("cloth"), "the crate gives torches and cloth (%s)" % str(got.keys()))
