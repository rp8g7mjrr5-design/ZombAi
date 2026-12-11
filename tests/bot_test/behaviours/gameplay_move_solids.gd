extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (gameplay): Building 1, movement solids (MoveSolids). Workbenches, built pieces
## and (on an island) the ruins' walls are solid for everyone on foot.
##
## Every bot, on every snapshot: no player the server sends stands inside a solid (a workbench,
## the spawn one or any set down, Benches.placed as the bots keep it from s2c_benches, a built
## piece, or a ruin wall) for more than INSIDE_GRACE snapshots in a row (one bench set down on
## someone is stepped out of next tick).
##
## One bot per run (the one named *_3), once, FIRST_DELAY seconds into its first login, borrows
## itself (bot meta "wildlife_stalking", as gameplay_benches does) and walks at the spawn bench,
## aimed a little off its middle, from wherever it is, to a point as far past it. Its own
## position on every snapshot stays outside the bench; reaching the far side counts as
## walked_round. A walk that runs out of time is counted, not failed (a long way off).

const MY_SUFFIX := "_3"
const FIRST_DELAY := 15.0
const QUIET_BEFORE := 30.0
const WALK_LIMIT := 30.0
const PAST := 3.0 ## metres past the bench's far side the walk aims at
const AIM_OFF := 0.3 ## metres along its length off the middle, so a head-on walk slides round
const INSIDE_GRACE := 2
const SLACK := 0.06 ## metres: snapshot rounding and the server's 1 tick behind

var _me := false
var _done := false
var _holding := false
var _start_at := 0.0
var _walk_until := 0.0
var _goal := Vector2.ZERO
var _inside := {} ## peer id -> snapshots in a row inside a bench
var checked := 0
var walked_round := 0
var walks := 0
var timed_out := 0
var skipped := 0


func on_login(reconnect: bool, _character: Dictionary) -> void:
	_inside.clear()
	if _holding:
		skipped += 1
		_release()
	if not reconnect:
		_me = str(bot.bot_name).ends_with(MY_SUFFIX)
		_start_at = bot.elapsed + FIRST_DELAY


func on_snapshot(_tick: int, entries: Array) -> void:
	var i := 0
	while i + 4 < entries.size():
		var id := int(entries[i])
		var p := Vector3(entries[i + 1], entries[i + 2], entries[i + 3])
		i += 5
		if not p.is_finite():
			continue
		checked += 1
		var hit := false
		for s in MoveSolids.near(p): # its own grid cells: an island's ruins stand thousands of walls
			if MoveSolids.overlaps(s, p, MoveSolids.BODY_RADIUS - SLACK):
				hit = true
				break
		if hit:
			_inside[id] = int(_inside.get(id, 0)) + 1
			if int(_inside[id]) == INSIDE_GRACE + 1:
				fail("player %d stood inside a solid (a workbench, a built piece or a ruin wall) for %d snapshots at %s" % [id, INSIDE_GRACE + 1, str(p)])
		else:
			_inside.erase(id)


func on_play(_delta: float) -> void:
	if not _me or _done or bot.elapsed < _start_at:
		return
	if not _holding:
		if float(bot.duration) - bot.elapsed < QUIET_BEFORE:
			skipped += 1
			_done = true
			return
		if bot.get_meta("wildlife_stalking", false):
			_start_at = bot.elapsed + 0.5
			return
		bot.set_meta("wildlife_stalking", true)
		_holding = true
		walks += 1
		_walk_until = bot.elapsed + WALK_LIMIT
		var s: Dictionary = MoveSolids.all()[0] # the spawn bench
		var c: Vector2 = s.c
		var ax: Vector2 = s.ax
		var here := Vector2(bot.my_pos.x, bot.my_pos.z)
		var aim := c + ax * AIM_OFF
		var through := (aim - here).normalized() if aim.distance_to(here) > 0.5 else Vector2(-ax.y, ax.x)
		_goal = aim + through * ((s.half as Vector2).length() + PAST)
	var to := _goal - Vector2(bot.my_pos.x, bot.my_pos.z)
	if to.length() < 0.6:
		walked_round += 1
		_release()
		return
	if bot.elapsed >= _walk_until:
		timed_out += 1
		_release()
		return
	bot.move = to.normalized()
	bot.yaw = atan2(bot.move.x, bot.move.y)


func _release() -> void:
	_done = true
	if _holding:
		bot.set_meta("wildlife_stalking", false)
		bot.move = Vector2.ZERO
	_holding = false


func on_finish() -> void:
	stat("positions_checked", checked)
	stat("walks", walks)
	stat("walked_round", walked_round)
	stat("timed_out", timed_out)
	stat("skipped", skipped)
