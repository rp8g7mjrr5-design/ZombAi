extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (gameplay): the scatter forest's trees are solid (MoveSolids.tree_solids, from
## the shared ForestScatter roll). gameplay_move_solids already checks that nobody stands inside
## any solid, trunks included; this one walks into a tree on purpose.
##
## One bot per run (the one named *_6), once, FIRST_DELAY seconds into its first login, borrows
## itself (bot meta "wildlife_stalking", as gameplay_move_solids does) and walks straight at the
## nearest tree trunk within REACH, aimed at its middle, to a point PAST metres beyond it. On
## every snapshot its own position stays outside that trunk (INSIDE_GRACE snapshots of slack);
## reaching the far side counts as walked_round (round the trunk, never through it). A walk that
## runs out of time is counted, not failed (a dead-on walk can hang on the bark a moment).

const MY_SUFFIX := "_6"
const FIRST_DELAY := 20.0
const QUIET_BEFORE := 30.0
const WALK_LIMIT := 25.0
const REACH := 40.0 ## metres: the farthest tree the bot will walk to
const PAST := 3.0
const INSIDE_GRACE := 2
const SLACK := 0.06

var _me := false
var _done := false
var _holding := false
var _start_at := 0.0
var _walk_until := 0.0
var _goal := Vector2.ZERO
var _trunk := {}
var _inside := 0
var walks := 0
var walked_round := 0
var timed_out := 0
var no_tree := 0
var skipped := 0


func on_login(reconnect: bool, _character: Dictionary) -> void:
	if _holding:
		skipped += 1
		_release()
	if not reconnect:
		_me = str(bot.bot_name).ends_with(_my_suffix())
		_start_at = bot.elapsed + FIRST_DELAY


func on_snapshot(_tick: int, _entries: Array) -> void:
	if not _holding or _trunk.is_empty():
		return
	if MoveSolids.overlaps(_trunk, bot.my_pos, MoveSolids.BODY_RADIUS - SLACK):
		_inside += 1
		if _inside == INSIDE_GRACE + 1:
			fail("walked into a tree trunk and stood inside it for %d snapshots at %s" % [INSIDE_GRACE + 1, str(bot.my_pos)])
	else:
		_inside = 0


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
		_trunk = _nearest_trunk(bot.my_pos)
		if _trunk.is_empty():
			no_tree += 1
			_done = true
			return
		bot.set_meta("wildlife_stalking", true)
		_holding = true
		walks += 1
		_walk_until = bot.elapsed + WALK_LIMIT
		var c: Vector2 = _trunk.c
		var here := Vector2(bot.my_pos.x, bot.my_pos.z)
		var through := (c - here).normalized() if c.distance_to(here) > 0.5 else Vector2(1, 0)
		_goal = c + through * ((_trunk.half as Vector2).length() + PAST)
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


## Which bot walks (gameplay_solid_boulders overrides this and `_nearest_trunk`).
func _my_suffix() -> String:
	return MY_SUFFIX


## The trunk nearest `p` within REACH, or {} (only the scatter's trees: ForestScatter is cached).
func _nearest_trunk(p: Vector3) -> Dictionary:
	var best := {}
	var best_d := REACH
	for it in ForestScatter.scatter():
		var q: Vector3 = it.pos
		var d := Vector2(q.x - p.x, q.z - p.z).length()
		if d < best_d:
			var box := MoveSolids.tree_box(it)
			if not box.is_empty():
				best = box
				best_d = d
	return best


func _release() -> void:
	_done = true
	if _holding:
		bot.set_meta("wildlife_stalking", false)
		bot.move = Vector2.ZERO
	_holding = false


func on_finish() -> void:
	stat("walks", walks)
	stat("walked_round", walked_round)
	stat("timed_out", timed_out)
	stat("no_tree", no_tree)
	stat("skipped", skipped)
