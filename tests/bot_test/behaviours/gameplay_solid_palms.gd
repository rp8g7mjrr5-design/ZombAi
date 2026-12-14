extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (gameplay): beach palms are solid (MoveSolids.palm_box: a box round the foot of
## the shared trunk, FloraSpots.palm_trunk), on the islands players really wash up on.
##
## Only active with `--island` (run_bot_test.py's island phase: every bot washes up on a landing
## beach and picks it over, with palm groves along the sand either side). Every bot, on every
## snapshot: no player the server sends stands inside a palm's foot for more than INSIDE_GRACE
## snapshots in a row. Stats: positions_checked, by_palms (positions within NEAR of a palm, so
## the check met some), palms (the island's palm solids, which must not be none on an island).

const INSIDE_GRACE := 2
const SLACK := 0.06 ## metres: snapshot rounding and the server's 1 tick behind
const NEAR := 2.0 ## metres: a position this close to a palm counts as by it

var active := false
var _inside := {} ## peer id -> snapshots in a row inside a palm
var checked := 0
var by_palms := 0


func setup(_net: Node) -> void:
	active = bot.args.has("island")


## A palm's solid (MoveSolids.palm_box marks it).
static func is_palm(s: Dictionary) -> bool:
	return bool(s.get("palm", false))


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
			if not is_palm(s):
				continue
			if MoveSolids.overlaps(s, p, MoveSolids.BODY_RADIUS - SLACK):
				hit = true
				break
			if MoveSolids.overlaps(s, p, NEAR):
				near = true
		if near:
			by_palms += 1
		if hit:
			_inside[id] = int(_inside.get(id, 0)) + 1
			if int(_inside[id]) == INSIDE_GRACE + 1:
				fail("player %d stood inside a beach palm for %d snapshots at %s" % [id, INSIDE_GRACE + 1, str(p)])
		else:
			_inside.erase(id)


func on_finish() -> void:
	var palms := 0
	if active and WorldGen.is_island():
		for s in MoveSolids.flora_solids():
			if is_palm(s):
				palms += 1
	stat("positions_checked", checked)
	stat("by_palms", by_palms)
	stat("palms", palms)
