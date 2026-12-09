extends TestCase
## World stream: a wrecked ship's hold (Loot.PLACES.shipwreck): torn sailcloth, rope you can
## pick apart for fibre, a sailor's waterskin, now and then a ship's maul.


func test_the_wreck_has_loot_of_its_own() -> void:
	check(Loot.PLACES.has("shipwreck"), "a shipwreck adds loot of its own")


func test_a_wrecks_hold_gives_sailcloth_and_rope() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 53
	var got := {}
	for i in 300:
		for item in Loot.roll(2, "crate", rng, "shipwreck"):
			got[str(item)] = true
	check(got.has("cloth") and got.has("plant_fibre"), "sailcloth and rope (%s)" % str(got.keys()))
	check(got.has("waterskin"), "a sailor's waterskin turns up (%s)" % str(got.keys()))
