extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (gameplay): the beach landmarks are solid (MoveSolids.beach_solids, from the
## very parts the client draws, BeachLandmarks), on the islands players really wash up on.
##
## Only active with `--island` (run_bot_test.py's island phase: every bot washes up on a landing
## beach, beside its wreck, boat, pier, whale bones or fishing shack, and picks the beach over).
## Every bot, on every snapshot: no player the server sends stands inside a hull, rib, pile, bone
## or shack wall for more than INSIDE_GRACE snapshots in a row. Stats: positions_checked,
## by_landmarks (positions within NEAR of a landmark solid, so the check met some), solids (the
## island's beach solids, which must not be none on an island with landmarks).

const INSIDE_GRACE := 2
const SLACK := 0.06 ## metres: snapshot rounding and the server's 1 tick behind
const NEAR := 1.5 ## metres: a position this close to a landmark solid counts as by it

var active := false
var _inside := {} ## peer id -> snapshots in a row inside a beach solid
var checked := 0
var by_landmarks := 0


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
		for s in MoveSolids.near(p, false): # landmarks only: never rolls the island's resource nodes
			if not s.has("beach"):
				continue
			if MoveSolids.overlaps(s, p, MoveSolids.BODY_RADIUS - SLACK):
				hit = true
				break
			if MoveSolids.overlaps(s, p, NEAR):
				near = true
		if near:
			by_landmarks += 1
		if hit:
			_inside[id] = int(_inside.get(id, 0)) + 1
			if int(_inside[id]) == INSIDE_GRACE + 1:
				fail("player %d stood inside a beach landmark for %d snapshots at %s" % [id, INSIDE_GRACE + 1, str(p)])
		else:
			_inside.erase(id)


func on_finish() -> void:
	stat("positions_checked", checked)
	stat("by_landmarks", by_landmarks)
	stat("solids", MoveSolids.beach_solids().size() if active and WorldGen.is_island() else 0)
