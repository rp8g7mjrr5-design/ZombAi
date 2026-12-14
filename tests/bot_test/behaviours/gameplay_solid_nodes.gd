extends "res://tests/bot_test/behaviours/gameplay_solid_trees.gd"
## Bot behaviour (gameplay): the resource nodes you gather are solid while they are live
## (MoveSolids.node_solids: the ash and pine you chop, the stone outcrop you mine, the washed-up
## crate). The same walk as gameplay_solid_trees, by another bot (the one named *_2), at the
## nearest live tree node, outcrop or crate within REACH: it walks at its middle to a point
## past it and must never stand inside it. An emptied node is out of the way, and the bot keeps
## which are empty from s2c_nodes and s2c_node_state as the client does (bot.gd), so
## gameplay_move_solids judges everyone by the server's own list.


func _my_suffix() -> String:
	return "_2"


## The live solid node nearest `p` within REACH, or {}.
func _nearest_trunk(p: Vector3) -> Dictionary:
	var best := {}
	var best_d := REACH
	for n in ResourceNodes.near(p, REACH):
		var q: Vector3 = n.pos
		var d := Vector2(q.x - p.x, q.z - p.z).length()
		if d < best_d:
			var box := MoveSolids.node_box(n)
			if not box.is_empty() and not MoveSolids.is_down(box):
				best = box
				best_d = d
	return best
