extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (gameplay): a workbench you build and set down (Benches, protocol v15).
##
## One bot per run (the one named *_7), once, FIRST_DELAY seconds into its first login, borrows
## itself the way gameplay_campfires does (bot meta "wildlife_stalking"), stands still and:
##   1. /place workbench: bots carry no workbench, so the answer is Benches' "no workbench"
##      refusal and nothing is set down;
##   2. /bench: the server lends it one and sets it down through the real path ("A workbench
##      stands in front of you (workbench N)."). A refusal about the spot sends it walking for a
##      few seconds and it tries again, up to MAX_TRIES;
##   3. the s2c_benches that went out before that line holds bench N, a few metres in front of
##      the bot, and Crafting.near_bench is true where the bot stands (Benches.placed follows
##      the list, so the stone tier opens there);
##   4. after its next reconnect, the login's s2c_benches still holds bench N.
## A login too short to finish is counted, not failed.

const MY_SUFFIX := "_7"
const FIRST_DELAY := 25.0
const QUIET_BEFORE := 20.0
const ANSWER_TIMEOUT := 4.0
const WALK_ON := 3.0
## After "This land is claimed by someone else.": a builder bot's claim is CLAIM_RADIUS (30 m) or
## more round its stone, far past a few seconds' wander, so walk straight for spawn (no claim
## covers it, BuildPieces.CLAIM_SPAWN) this long before the next try. CI 2026-12-14 (PR 635's
## run): eight wandering tries all stayed on the claim and the bench never went down.
const CLAIM_WALK := 4.0
const MAX_TRIES := 8
const PLACED := "A workbench stands in front of you (workbench "
const NO_ITEM_START := "You have no workbench to set down."

enum Step { WAIT, PLACE, BENCH, DONE }

var _me := false
var _step := Step.WAIT
var _next_at := 0.0
var _sent_at := -1.0
var _holding := false
var _tries := 0
var _bench := -1
var _last_list: Array = []
var _await_relogin := false
var _walk_home := false ## the last refusal was a claim: the walk on heads for spawn
var _walk_dir := Vector2.ZERO ## any other spot refusal: the walk on keeps one heading
var claim_walks := 0
var _relogin_at := 0.0
var refused_no_item := 0
var placed := 0
var seen := 0
var near_ok := 0
var back_after_login := 0
var spot_refusals := 0
var skipped := 0


func setup(net: Node) -> void:
	net.system_message.connect(_on_system)
	net.benches_changed.connect(_on_benches)


func on_login(reconnect: bool, _character: Dictionary) -> void:
	_last_list = []
	if _step != Step.WAIT and _step != Step.DONE:
		skipped += 1
		_release(Step.DONE)
	if reconnect and _bench >= 0 and back_after_login == 0:
		_await_relogin = true
		_relogin_at = bot.elapsed
	if not reconnect:
		_me = str(bot.bot_name).ends_with(MY_SUFFIX)
		_step = Step.PLACE if _me else Step.DONE
		_next_at = bot.elapsed + FIRST_DELAY


func _on_benches(entries: PackedFloat32Array) -> void:
	_last_list = Benches.from_wire(entries)
	Benches.publish(_last_list) # what the client's PlacedBenches does, so near_bench sees them
	if _await_relogin and _bench >= 0 and _last_list.any(func(b): return int(b.id) == _bench):
		back_after_login += 1
		_await_relogin = false


func _lend_ok() -> bool:
	if bot.get_meta("wildlife_stalking", false):
		return false
	for b in bot.behaviours:
		if b.name == "gameplay_gather_v3":
			return b.ready_to_lend()
	return true


func _release(next: Step) -> void:
	_step = next
	_sent_at = -1.0
	if _holding:
		bot.set_meta("wildlife_stalking", false)
	_holding = false


func on_play(_delta: float) -> void:
	if _step == Step.WAIT or _step == Step.DONE:
		return
	if _holding and bot.elapsed >= _next_at:
		bot.move = Vector2.ZERO
	elif _holding and _sent_at < 0.0 and _step == Step.BENCH and _tries > 0:
		# Walking on after a spot refusal (the bot's own wander turns only every few seconds, so
		# it often stood still through the whole WALK_ON).
		var home := Vector2(GameConfig.SPAWN_POINT.x - bot.my_pos.x, GameConfig.SPAWN_POINT.z - bot.my_pos.z)
		if _walk_home and home.length() > 2.0:
			bot.move = home.normalized()
		elif _walk_home:
			# At spawn: face a fresh heading each try. A claim's stone keeps CLAIM_SPAWN (32 m) off
			# spawn but its land reaches CLAIM_RADIUS (30 m), so a bench set down past spawn on the
			# line we walked in can still land on it (CI 2026-12-14, PR 651: 7 walks home, 8 refusals).
			bot.move = Vector2.ZERO
			bot.yaw = home_facing(_walk_dir)
		else:
			bot.move = _walk_dir
		if bot.move != Vector2.ZERO:
			bot.yaw = atan2(bot.move.x, bot.move.y)
	if bot.elapsed < _next_at:
		return
	if _sent_at >= 0.0:
		if _sent_at <= bot.elapsed and bot.elapsed - _sent_at > ANSWER_TIMEOUT:
			fail("no answer to the %s line" % Step.keys()[_step].to_lower())
			_release(Step.DONE)
		return
	if not _holding:
		if float(bot.duration) - bot.elapsed < QUIET_BEFORE:
			skipped += 1
			_release(Step.DONE)
			return
		if not _lend_ok():
			_next_at = bot.elapsed + 0.5
			return
		bot.set_meta("wildlife_stalking", true)
		_holding = true
		bot.move = Vector2.ZERO
	match _step:
		Step.PLACE:
			_send("/place workbench")
		Step.BENCH:
			_tries += 1
			_send("/bench")


func _send(line: String) -> void:
	_sent_at = bot.elapsed + 30.0
	bot.send_command(line, func(): _sent_at = bot.elapsed)


func _on_system(text: String) -> void:
	if _sent_at < 0.0 or _sent_at > bot.elapsed:
		return
	match _step:
		Step.PLACE:
			if not text.begins_with(NO_ITEM_START):
				return
			refused_no_item += 1
			_sent_at = -1.0
			_step = Step.BENCH
		Step.BENCH:
			if text.begins_with(PLACED):
				_bench = int(text.substr(PLACED.length()).trim_suffix(")."))
				placed += 1
				_check_seen()
				_release(Step.DONE)
				return
			for key in ["water", "edge", "crowded", "node", "fire", "claimed"]:
				if text == (BuildPieces.refusal_text(key) if key == "claimed" else Benches.refusal_text(key)): # claimed: a builder bot's land
					spot_refusals += 1
					_sent_at = -1.0
					if _tries >= MAX_TRIES:
						fail("no spot for a workbench after %d tries (last: %s)" % [_tries, text])
						_release(Step.DONE)
						return
					_walk_home = key == "claimed"
					if _walk_home:
						claim_walks += 1
					var a: float = bot.rng.randf() * TAU
					_walk_dir = Vector2(cos(a), sin(a))
					_next_at = bot.elapsed + (CLAIM_WALK if _walk_home else WALK_ON)
					return


## The yaw to face at spawn after a claim refusal: the try's random heading (a new one each try).
static func home_facing(walk_dir: Vector2) -> float:
	return atan2(walk_dir.x, walk_dir.y)


func _check_seen() -> void:
	var mine: Array = _last_list.filter(func(b): return int(b.id) == _bench)
	if mine.is_empty():
		fail("set down workbench %d but s2c_benches never held it" % _bench)
		return
	seen += 1
	var d := Vector2(mine[0].pos.x - bot.my_pos.x, mine[0].pos.z - bot.my_pos.z).length()
	if d > Benches.PLACE_DISTANCE + 2.0:
		fail("workbench %d is %.1f m away, not in front of the bot" % [_bench, d])
		return
	if not Crafting.near_bench(bot.my_pos):
		fail("standing at workbench %d, the bot is not at a workbench" % _bench)
		return
	near_ok += 1


func on_finish() -> void:
	stat("refused_no_item", refused_no_item)
	stat("placed", placed)
	stat("seen", seen)
	stat("near_ok", near_ok)
	stat("back_after_login", back_after_login)
	stat("spot_refusals", spot_refusals)
	stat("claim_walks", claim_walks)
	stat("skipped", skipped)
	if _me and skipped == 0 and placed == 0:
		fail("never set a workbench down (step %s)" % Step.keys()[_step])
	if _me and _await_relogin and bot.elapsed - _relogin_at > 8.0:
		fail("logged back in and workbench %d was not in the list" % _bench)
