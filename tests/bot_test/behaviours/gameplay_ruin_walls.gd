extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (gameplay): the ruins' walls are solid (MoveSolids.ruin_solids, from the very
## parts the client draws, RuinParts), on the islands players really join.
##
## Only active with `--island` (run_bot_test.py's island phase: bots wash up just outside a big
## ruin and walk to the beach and the trees past it). Every bot, on every snapshot: no player the
## server sends stands inside a ruin wall, post or chimney for more than INSIDE_GRACE snapshots
## in a row, so nobody walks through a town. Stats: positions_checked, by_walls (positions
## within NEAR of a wall's face, so the check met some), solids (the island's ruin solids, which
## must not be none on an island with ruins).

const INSIDE_GRACE := 2
const SLACK := 0.06 ## metres: snapshot rounding and the server's 1 tick behind
const NEAR := 1.5 ## metres: a position this close to a wall counts as by it

var active := false
var _inside := {} ## peer id -> snapshots in a row inside a ruin solid
var _walls := {} ## ruin id -> Array of its solids
var checked := 0
var in_ruins := 0
var by_walls := 0
var walls := 0


func setup(_net: Node) -> void:
	active = bot.args.has("island")


func on_snapshot(_tick: int, entries: Array) -> void:
	if not active or not WorldGen.is_island():
		return
	var i := 0
	while i + 4 < entries.size():
		var id := int(entries[i])
		var p := Vector3(entries[i + 1], entries[i + 2], entries[i + 3])
		i += 5
		if not p.is_finite():
			continue
		checked += 1
		var hit := false
		var near := false
		for s in _ruin_walls(p):
			if MoveSolids.overlaps(s, p, MoveSolids.BODY_RADIUS - SLACK):
				hit = true
				break
			if MoveSolids.overlaps(s, p, NEAR):
				near = true
		if near:
			by_walls += 1
		if hit:
			_inside[id] = int(_inside.get(id, 0)) + 1
			if int(_inside[id]) == INSIDE_GRACE + 1:
				fail("player %d stood inside a ruin wall for %d snapshots at %s" % [id, INSIDE_GRACE + 1, str(p)])
		else:
			_inside.erase(id)


## The solids of the ruin whose pad `p` is on (none off every pad), worked out once a ruin.
func _ruin_walls(p: Vector3) -> Array:
	var r := Ruins.at(p)
	if r.is_empty() or not RuinLayout.has_plan(str(r.kind)):
		return []
	in_ruins += 1
	var id := int(r.id)
	if not _walls.has(id):
		var out: Array = []
		for part in RuinParts.parts(r):
			var s := MoveSolids.ruin_part_box(part)
			if not s.is_empty():
				out.append(s)
		_walls[id] = out
		walls += out.size()
	return _walls[id]


func on_finish() -> void:
	stat("positions_checked", checked)
	stat("in_ruins", in_ruins)
	stat("ruins_seen", _walls.size())
	stat("walls", walls)
	stat("by_walls", by_walls)
