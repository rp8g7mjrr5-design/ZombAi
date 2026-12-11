extends "res://tests/bot_test/behaviours/gameplay_solid_trees.gd"
## Bot behaviour (gameplay): the flora's mossy boulders and lake-shore birches are solid
## (MoveSolids.flora_solids, from the shared FloraSpots roll). The same walk as
## gameplay_solid_trees, by another bot (the one named *_7), at the nearest boulder or birch
## within REACH instead of a tree: it walks at its middle to a point past it and must never
## stand inside it (gameplay_move_solids already fails anyone standing in any solid).


func _my_suffix() -> String:
	return "_7"


## The boulder or birch nearest `p` within REACH, or {} (FloraSpots is cached).
func _nearest_trunk(p: Vector3) -> Dictionary:
	var best := {}
	var best_d := REACH
	for sp in FloraSpots.spots():
		var q: Vector3 = sp.pos
		var d := Vector2(q.x - p.x, q.z - p.z).length()
		if d < best_d:
			var box := MoveSolids.flora_box(sp)
			if not box.is_empty():
				best = box
				best_d = d
	return best
