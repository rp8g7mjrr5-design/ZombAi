extends TestCase
## World stream: a ruin is laid out once a landing (RuinKit.parts keeps each ruin's list until
## the world changes), and the kept list matches a fresh roll. Puts the world back to Ashgrove.


func test_a_ruin_is_laid_out_once_per_world() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.LATEST)
	var r: Dictionary = Ruins.all()[0]
	var first := RuinKit.parts(r)
	check(not first.is_empty(), "the first ruin has parts")
	check(is_same(RuinKit.parts(r), first), "asking again hands back the same list, not a new roll")
	check(is_same(RuinKit.parts(r.duplicate()), first), "an equal ruin dictionary finds it too")
	check_eq(RuinKit._roll_parts(r), first, "and the kept list is what a fresh roll gives")
	WorldGen.reset()


func test_a_new_world_lays_ruins_out_again() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.LATEST)
	var r: Dictionary = Ruins.all()[0]
	var before := RuinKit.parts(r)
	WorldGen.configure(1127, 3000.0, WorldGen.LATEST)
	var other := RuinKit.parts(r)
	check(not is_same(other, before), "the same site on another world is rolled for that world")
	check_eq(other, RuinKit._roll_parts(r), "and matches a fresh roll there")
	WorldGen.reset()
	check(RuinKit.parts(r) is Array, "back on Ashgrove a stray ruin still answers")
