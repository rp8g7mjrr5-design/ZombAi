extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (gameplay, walking round): one bot per run (the one named *_1, in long runs
## only), once, after the reconnect, between two of gameplay_gather_v3's gathers and when
## nothing else has borrowed it (bot meta "wildlife_stalking"):
##   1. walks to Spawn Meadow's workbench and stands STAND_OFF across from its long side, facing it;
##   2. "/gloam": a walker bound to us rises SUMMON_DISTANCE away on the far side of the bench,
##      so its straight line runs into the bench (a solid it can't beat down);
##   3. it must come round the bench and raise its arms at us (s2c_gloam "grab") within
##      ROUND_WITHIN: before Gloam._detour it stood against the bench's far face for good;
##   4. "/gloam rest".
## A walk to the bench that times out, or a walker that never even reached the bench (something
## else in its way), is counted, not failed. So is one that left the bench but was held up
## somewhere else (another bot's piece or a crowd near the meadow's bench, in a full run): it is
## only a failure when, at the end, it still stands against the bench.

const MY_SUFFIX := "_1"
const LONG_RUN := 120.0
const QUIET_BEFORE := 35.0
const ANSWER_TIMEOUT := 4.0
const STAND_OFF := 1.7 ## metres from the bench's centre line, on its long side
const ARRIVED := 0.35
const WALK_LIMIT := 20.0
const ROUND_WITHIN := 18.0 ## 7 m at a day walker's pace, the way round, its windup, slack
const AT_BENCH := 2.2 ## metres from the bench's centre: it got as far as the bench

enum Step { WAIT, WALK, SUMMON, WATCH, REST, DONE }

var _me := false
var _step := Step.WAIT
var _next_at := 0.0
var _sent_at := -1.0
var _walker := -1
var _face := 0.0
var _spot := Vector2.INF
var _bench := Vector2.INF
var _walk_from := -1.0
var _risen_at := -1.0
var summoned := 0
var reached_bench := false
var came_round := 0
var walk_timeouts := 0
var stuck_elsewhere := 0
var rested := 0
var skipped := 0
var round_secs := -1.0
var _last := Vector2.INF ## its last position on the wire
var left_bench := 0 ## reached the bench, came off it, held up elsewhere: counted
var fire_held := 0 ## a fire lit near the bench (after we set off) held it at its ring: counted


func setup(net: Node) -> void:
	net.system_message.connect(_on_system)
	net.gloam_changed.connect(_on_gloam)


func on_login(reconnect: bool, _character: Dictionary) -> void:
	_me = str(bot.bot_name).ends_with(MY_SUFFIX) and float(bot.duration) >= LONG_RUN
	if _step != Step.WAIT and _step != Step.DONE:
		skipped += 1
		_release(Step.DONE)
	if not reconnect:
		_step = Step.WAIT if _me else Step.DONE
	elif _me and _step == Step.WAIT:
		_step = Step.WALK
		_next_at = bot.elapsed + 3.0


func _ready_to_go() -> bool:
	for b in bot.behaviours:
		if b.name == "gameplay_gather_v3" and not b.ready_to_lend():
			return false
	return not bot.get_meta("wildlife_stalking", false) and vitals_done() and clear_of_fires() and _bench_clear_of_fires()


## Whether the meadow's bench, where the fight happens, is clear of every lit fire the way
## clear_of_fires wants our own spot: a walker never steps inside a fire's ring (Gloam's ember
## keepaway), so one near the bench stops it there for good. clear_of_fires only looks where the
## bot stands before it walks over, and the campfire bot (*_5) kindles near spawn.
func _bench_clear_of_fires() -> bool:
	return fire_clear(_fire_m(Crafting.workbench_xz()))


## Flat metres from `at` to the nearest lit fire, INF with none.
func _fire_m(at: Vector2) -> float:
	var best := INF
	for f in bot.lit_fires:
		best = minf(best, Vector2(f.x - at.x, f.z - at.y).length())
	return best


func _release(next: Step) -> void:
	_step = next
	_sent_at = -1.0
	bot.move = Vector2.ZERO
	bot.set_meta("wildlife_stalking", false)


func on_play(_delta: float) -> void:
	if _step == Step.WAIT or _step == Step.DONE:
		return
	match _step:
		Step.WALK:
			if bot.elapsed < _next_at:
				return
			if _walk_from < 0.0:
				if float(bot.duration) - bot.elapsed < QUIET_BEFORE:
					skipped += 1
					_release(Step.DONE)
					return
				if not _ready_to_go():
					_next_at = bot.elapsed + 0.5
					return
				bot.set_meta("wildlife_stalking", true)
				heal_for_fight()
				var box := MoveSolids.bench_box(Crafting.workbench_pos(), MoveSolids.spawn_bench_rot())
				_bench = box.c
				var across := Vector2(-(box.ax as Vector2).y, (box.ax as Vector2).x)
				var me := Vector2(bot.my_pos.x, bot.my_pos.z)
				var side := 1.0 if (me - _bench).dot(across) >= 0.0 else -1.0 # the side we are on already
				_spot = _bench + across * side * STAND_OFF
				_face = atan2(-across.x * side, -across.y * side)
				_walk_from = bot.elapsed
			var to := _spot - Vector2(bot.my_pos.x, bot.my_pos.z)
			if to.length() <= ARRIVED:
				bot.move = Vector2.ZERO
				bot.yaw = _face
				_step = Step.SUMMON
				_next_at = bot.elapsed + 0.5 # let the yaw reach the server before /gloam reads it
				return
			if bot.elapsed - _walk_from > WALK_LIMIT:
				walk_timeouts += 1
				skipped += 1
				_release(Step.DONE)
				return
			bot.move = to.normalized()
			bot.yaw = atan2(to.x, to.y)
		Step.SUMMON:
			bot.move = Vector2.ZERO
			bot.yaw = _face
			if bot.elapsed < _next_at:
				return
			if _sent_at < 0.0:
				_send("/gloam")
			elif _timed_out():
				fail("no answer to /gloam")
				_release(Step.DONE)
		Step.WATCH:
			bot.move = Vector2.ZERO
			bot.yaw = _face
			if bot.elapsed - _risen_at > ROUND_WITHIN:
				var at_bench := _last.distance_to(_bench) <= AT_BENCH
				if reached_bench and at_bench and _fire_m(_last) <= Gloam.FIRE_KEEPAWAY + 1.0:
					fire_held += 1 # a fire lit since we set off keeps it out: Gloam's keepaway, not the bench
					skipped += 1
				elif reached_bench and at_bench:
					fail("walker %d reached the bench and never came round it in %.0f s (still at %.1f m from it, at %s)" % [_walker, ROUND_WITHIN, _last.distance_to(_bench), str(_last)])
				elif reached_bench:
					left_bench += 1 # it came off the bench: the detour worked, something else held it
					skipped += 1
				else:
					stuck_elsewhere += 1
					skipped += 1
				_rest()
		Step.REST:
			if _timed_out():
				fail("no answer to /gloam rest")
				_release(Step.DONE)


func _timed_out() -> bool:
	return _sent_at >= 0.0 and _sent_at <= bot.elapsed and bot.elapsed - _sent_at > ANSWER_TIMEOUT


func _rest() -> void:
	_step = Step.REST
	_send("/gloam rest")


func _send(line: String) -> void:
	_sent_at = bot.elapsed + 30.0
	bot.send_command(line, func(): _sent_at = bot.elapsed)


func _on_system(text: String) -> void:
	if _sent_at < 0.0 or _sent_at > bot.elapsed:
		return
	match _step:
		Step.SUMMON:
			if text.begins_with("A Zombai rises"):
				var at := text.rfind("walker ")
				_walker = int(text.substr(at + 7).trim_suffix(")."))
				summoned += 1
				_sent_at = -1.0
				_risen_at = bot.elapsed
				_step = Step.WATCH
		Step.REST:
			if text.contains("%d crumbles" % _walker) or text.begins_with("Your walker") or text.begins_with("No walker"):
				rested += 1
				_release(Step.DONE)


func _on_gloam(entries: PackedFloat32Array) -> void:
	if _walker < 0 or _step != Step.WATCH:
		return
	for w in Gloam.from_wire(entries):
		if int(w.id) != _walker:
			continue
		_last = Vector2(float(w.x), float(w.z))
		if _last.distance_to(_bench) <= AT_BENCH:
			reached_bench = true
		if str(w.state) == "grab":
			came_round += 1
			round_secs = snappedf(bot.elapsed - _risen_at, 0.1)
			_rest()
			return


func on_finish() -> void:
	stat("summoned", summoned)
	stat("reached_bench", reached_bench)
	stat("came_round", came_round)
	stat("round_secs", round_secs)
	stat("walk_timeouts", walk_timeouts)
	stat("stuck_elsewhere", stuck_elsewhere)
	stat("left_bench", left_bench)
	stat("fire_held", fire_held)
	stat("rested", rested)
	stat("skipped", skipped)
