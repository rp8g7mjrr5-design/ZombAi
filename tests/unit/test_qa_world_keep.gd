extends TestCase
## QA: the unit runner keeps the last few worlds' rolls (WorldKeep) so tests hopping between
## Ashgrove and the islands stop rolling the same island again and again. That is only safe
## because every kept roll is a pure function of the config, so this holds two fresh rolls of
## a version 4 island (it rolls everything the live v3 does, and more) to each other, and a kept one to them: nothing in the
## layout, the nodes or the solids may depend on what was rolled before. The game keeps
## nothing (WorldKeep.worlds 0). Puts the world back to Ashgrove.

const ISLANDS := [[7, 4]] ## v4 rolls everything v3 does and more


## A world's rolls as text, rolled fresh when `fresh` (nothing kept), else as the runner sees them.
func _snapshot(seed: int, gen: int, fresh: bool) -> Dictionary:
	if fresh:
		WorldKeep.clear()
	WorldGen.reset()
	MoveSolids.all() # Ashgrove's solids, so the island's are worked out again below
	WorldGen.configure(seed, 3000.0, gen)
	ResourceNodes.reset()
	MoveSolids.all()
	return {
		"layout": WorldGen._L,
		"trees": MoveSolids.tree_solids(),
		"text": {
			"spawn": var_to_str(WorldGen.spawn_point()),
			"landings": var_to_str(WorldGen.landings()),
			"ruins": var_to_str(Ruins.all()),
			"nodes": var_to_str(ResourceNodes.all()),
			"trees": var_to_str(MoveSolids.tree_solids()),
			"flora": var_to_str(MoveSolids.flora_solids()),
			"walls": var_to_str(MoveSolids.ruin_solids()),
		},
	}


func test_a_kept_island_is_the_island_rolled_fresh() -> void:
	var was := WorldKeep.worlds
	WorldKeep.worlds = 4
	for isl in ISLANDS:
		var a := _snapshot(isl[0], isl[1], true)
		var b := _snapshot(isl[0], isl[1], true)
		var c := _snapshot(isl[0], isl[1], false)
		check(not is_same(a.layout, b.layout), "seed %d v%d: rolled fresh twice" % isl)
		check(is_same(b.layout, c.layout) and is_same(b.trees, c.trees), "seed %d v%d: the third read is the kept roll" % isl)
		for k in a.text:
			check(a.text[k] == b.text[k], "seed %d v%d: %s is the same rolled fresh twice" % [isl[0], isl[1], k])
			check(b.text[k] == c.text[k], "seed %d v%d: %s is the same kept" % [isl[0], isl[1], k])
	WorldKeep.worlds = was
	WorldGen.reset()
	ResourceNodes.reset()


func test_the_game_keeps_nothing() -> void:
	var was := WorldKeep.worlds
	WorldKeep.worlds = 0
	WorldKeep.store("x", {"seed": 1}, [1])
	check(WorldKeep.fetch("x", {"seed": 1}) == null, "with worlds 0 nothing is kept")
	WorldKeep.worlds = was


func test_only_the_newest_worlds_are_kept() -> void:
	var was := WorldKeep.worlds
	WorldKeep.clear()
	WorldKeep.worlds = 2
	for s in [1, 2, 3]:
		WorldKeep.store("x", {"seed": s}, s)
	check(WorldKeep.fetch("x", {"seed": 1}) == null, "the oldest is dropped")
	check_eq(WorldKeep.fetch("x", {"seed": 2}), 2, "the second is kept")
	check_eq(WorldKeep.fetch("x", {"seed": 3}), 3, "the newest is kept")
	check(WorldKeep.fetch("x", {"seed": 3, "gen_version": 4}) == null, "another generator is another world")
	WorldKeep.clear()
	WorldKeep.worlds = was
