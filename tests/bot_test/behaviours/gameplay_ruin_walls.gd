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
var checked := 0
var by_walls := 0
var _solids_checked := false


func setup(_net: Node) -> void:
	active = bot.args.has("island")


func on_snapshot(_tick: int, entries: Array) -> void:
	if not active or not WorldGen.is_island():
		return
	if not _solids_checked:
		_solids_checked = true
		var n := MoveSolids.ruin_solids().size()
		stat("solids", n)
		if n == 0 and not Ruins.all().filter(func(r): return RuinLayout.has_plan(str(r.kind))).is_empty():
			fail("the island has ruins but none of their walls is solid (%s)" % WorldGen.config())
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
		for s in MoveSolids.near(p):
			if not s.has("ruin"):
				continue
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


func on_finish() -> void:
	stat("positions_checked", checked)
	stat("by_walls", by_walls)
