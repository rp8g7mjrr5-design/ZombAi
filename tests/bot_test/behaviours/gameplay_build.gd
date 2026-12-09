extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (gameplay): Building 3, base building (BuildPieces, protocol v24).
##
## Every bot keeps BuildPieces.placed in step with s2c_pieces (what the client's BuiltPieces
## does), so gameplay_move_solids' "never inside a solid" check covers built walls too, and
## checks that no piece in a list is marked as its own unless it built it.
##
## One bot per run (the one named *_6), once, FIRST_DELAY seconds into its first login, borrows
## itself (bot meta "wildlife_stalking", as gameplay_benches does), stands still and:
##   1. /bench: sets its own workbench down in front of it (a refusal about the spot walks on);
##   2. /raise foundation: a foundation two cells ahead (a refusal about the ground walks on
##      and starts again from 1);
##   3. /raise wall, /raise doorway, /raise floor: a hut's first cell, each answered "You raise";
##   4. the s2c_pieces after the floor holds at least four pieces marked its own;
##   5. after its next reconnect, the login's s2c_pieces still holds them.
## A login too short to finish is counted, not failed.

const MY_SUFFIX := "_6"
const FIRST_DELAY := 35.0
const QUIET_BEFORE := 25.0
const ANSWER_TIMEOUT := 4.0
const WALK_ON := 3.0
const MAX_TRIES := 8
const BENCH_OK := "A workbench stands in front of you"
const RAISED := "You raise a "
const STEPS := ["bench", "foundation", "wall", "doorway", "floor"]
const GROUND := ["water", "steep", "node", "ruin", "bench", "far", "taken", "edge", "crowded", "fire"]

var _me := false
var _step := -1 ## index into STEPS, -1 waiting, STEPS.size() done
var _next_at := 0.0
var _sent_at := -1.0
var _holding := false
var _tries := 0
var _mine := 0
var _built := 0
var _await_relogin := false
var _relogin_at := 0.0
var raised := 0
var hut_seen := 0
var back_after_login := 0
var spot_refusals := 0
var lists := 0
var skipped := 0


func setup(net: Node) -> void:
	net.system_message.connect(_on_system)
	net.pieces_changed.connect(_on_pieces)


func on_login(reconnect: bool, _character: Dictionary) -> void:
	if _step >= 0 and _step < STEPS.size():
		skipped += 1
		_release(STEPS.size())
	if reconnect and _built >= 4 and back_after_login == 0:
		_await_relogin = true
		_relogin_at = bot.elapsed
	if not reconnect:
		_me = str(bot.bot_name).ends_with(MY_SUFFIX)
		_step = 0 if _me else STEPS.size()
		_next_at = bot.elapsed + FIRST_DELAY


func _on_pieces(entries: PackedFloat32Array) -> void:
	var list := BuildPieces.from_wire(entries)
	BuildPieces.publish(list) # what the client's BuiltPieces does, so MoveSolids sees the walls
	lists += 1
	_mine = list.filter(func(p): return bool(p.mine)).size()
	if _mine > 0 and not _me:
		fail("s2c_pieces marked %d pieces as this bot's own; it built none" % _mine)
	if _await_relogin and _mine >= _built:
		back_after_login += 1
		_await_relogin = false


func _lend_ok() -> bool:
	if bot.get_meta("wildlife_stalking", false):
		return false
	for b in bot.behaviours:
		if b.name == "gameplay_gather_v3":
			return b.ready_to_lend()
	return true


func _release(next: int) -> void:
	_step = next
	_sent_at = -1.0
	if _holding:
		bot.set_meta("wildlife_stalking", false)
	_holding = false


func on_play(_delta: float) -> void:
	if _step < 0 or _step >= STEPS.size():
		return
	if _holding and bot.elapsed >= _next_at:
		bot.move = Vector2.ZERO
	if bot.elapsed < _next_at:
		return
	if _sent_at >= 0.0:
		if _sent_at <= bot.elapsed and bot.elapsed - _sent_at > ANSWER_TIMEOUT:
			fail("no answer to /%s" % STEPS[_step])
			_release(STEPS.size())
		return
	if not _holding:
		if float(bot.duration) - bot.elapsed < QUIET_BEFORE:
			skipped += 1
			_release(STEPS.size())
			return
		if not _lend_ok():
			_next_at = bot.elapsed + 0.5
			return
		bot.set_meta("wildlife_stalking", true)
		_holding = true
		bot.move = Vector2.ZERO
	var line := "/bench" if _step == 0 else "/raise %s" % STEPS[_step]
	_sent_at = bot.elapsed + 30.0
	bot.send_command(line, func(): _sent_at = bot.elapsed)


func _on_system(text: String) -> void:
	if _step < 0 or _step >= STEPS.size() or _sent_at < 0.0 or _sent_at > bot.elapsed:
		return
	if _step == 0:
		if text.begins_with(BENCH_OK):
			_sent_at = -1.0
			_step = 1
			return
		for key in GROUND:
			if text == Benches.refusal_text(key):
				_walk_on(text)
				return
		return
	if text.begins_with(RAISED + STEPS[_step]):
		raised += 1
		_sent_at = -1.0
		_step += 1
		if _step == STEPS.size():
			_built = 4
			_release(STEPS.size())
			# The list that went out before this line holds the hut.
			if _mine >= 4:
				hut_seen += 1
			else:
				fail("built a hut's first cell but s2c_pieces holds %d of its pieces" % _mine)
		return
	for key in GROUND:
		if text == BuildPieces.refusal_text(key):
			if _step == 1:
				_walk_on(text)
			else:
				fail("/raise %s refused on its own foundation: %s" % [STEPS[_step], text])
				_release(STEPS.size())
			return


## The spot won't do: walk a few seconds the way the bot was going and start again from the bench.
func _walk_on(text: String) -> void:
	spot_refusals += 1
	_sent_at = -1.0
	_tries += 1
	if _tries >= MAX_TRIES:
		fail("no spot to build after %d tries (last: %s)" % [_tries, text])
		_release(STEPS.size())
		return
	_step = 0
	_next_at = bot.elapsed + WALK_ON
	bot.move = Vector2(cos(_tries * 1.7), sin(_tries * 1.7))


func on_finish() -> void:
	stat("raised", raised)
	stat("hut_seen", hut_seen)
	stat("back_after_login", back_after_login)
	stat("spot_refusals", spot_refusals)
	stat("lists", lists)
	stat("skipped", skipped)
	if _me and skipped == 0 and raised == 0:
		fail("never built anything (step %d)" % _step)
	if _me and _await_relogin and bot.elapsed - _relogin_at > 8.0:
		fail("logged back in and its %d pieces were not in the list" % _built)
