extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (gameplay, the crouch; Crouch, protocol v28): one bot per run (the one named
## *_2), once in its first login, when nothing else has borrowed it (bot meta
## "wildlife_stalking"), takes itself and:
##   1. holds C: c2s_crouch(true), and walks straight ahead at full stick;
##   2. the server must answer s2c_crouch(us, true) within ANSWER_TIMEOUT;
##   3. over WATCH seconds of snapshots after that it must creep: no faster than
##      Crouch.SPEED of GameConfig.WALK_SPEED (plus SLACK), though the stick says run;
##   4. lets C go: c2s_crouch(false), and s2c_crouch(us, false) must come back.
## Every bot also counts the s2c_crouch it hears about others (they see you go low).
## A login too short to finish is counted, not failed.

const MY_SUFFIX := "_2"
const START_AFTER := 15.0 ## s into the first login: the opening behaviours go first
const QUIET_BEFORE := 12.0 ## s left in the login, at least, to start
const ANSWER_TIMEOUT := 4.0
const SETTLE := 0.3 ## s after the answer before we time the creep (the move already slowed)
const WATCH := 2.0 ## s of snapshots timed
const SLACK := 1.2 ## share over the creep allowed (a tick of the old move, the wire's jitter)

enum Step { WAIT, DOWN, CREEP, UP, DONE }

var _me := false
var _step := Step.WAIT
var _sent_at := -1.0
var _answered_at := -1.0
var _face := 0.0
var _from := Vector3.INF
var _from_tick := -1
var _last := Vector3.INF
var _last_tick := -1
var crouched := 0
var stood := 0
var creep_speed := -1.0
var others_seen := 0
var skipped := 0


func setup(net: Node) -> void:
	net.crouch_changed.connect(_on_crouch)


func on_login(reconnect: bool, _character: Dictionary) -> void:
	if _step in [Step.DOWN, Step.CREEP, Step.UP]:
		skipped += 1 # the server stands everyone up on a new login anyway
		_release(Step.DONE)
	if not reconnect:
		_me = str(bot.bot_name).ends_with(MY_SUFFIX)
		_step = Step.WAIT if _me else Step.DONE


func _release(next: Step) -> void:
	_step = next
	_sent_at = -1.0
	bot.move = Vector2.ZERO
	bot.set_meta("wildlife_stalking", false)


func on_play(_delta: float) -> void:
	match _step:
		Step.WAIT:
			if bot.elapsed < START_AFTER or bot.get_meta("wildlife_stalking", false) or not vitals_done():
				return
			if float(bot.duration) - bot.elapsed < QUIET_BEFORE:
				skipped += 1
				_release(Step.DONE)
				return
			bot.set_meta("wildlife_stalking", true)
			# Head back toward the meadow so the walk stays on open ground.
			var home := -Vector2(bot.my_pos.x, bot.my_pos.z)
			_face = atan2(home.x, home.y) if home.length() > 1.0 else bot.yaw
			bot.send_play("c2s_crouch", [true])
			_sent_at = bot.elapsed
			_step = Step.DOWN
		Step.DOWN:
			_walk()
			if bot.elapsed - _sent_at > ANSWER_TIMEOUT:
				fail("no s2c_crouch(true) within %.0f s of holding C" % ANSWER_TIMEOUT)
				bot.send_play("c2s_crouch", [false])
				_release(Step.DONE)
		Step.CREEP:
			_walk()
			if _from_tick >= 0 and _last_tick > _from_tick and float(_last_tick - _from_tick) * GameConfig.TICK_DT >= WATCH:
				var secs := float(_last_tick - _from_tick) * GameConfig.TICK_DT
				creep_speed = Vector2(_last.x - _from.x, _last.z - _from.z).length() / secs
				var cap := Crouch.SPEED * GameConfig.WALK_SPEED * SLACK
				if creep_speed > cap:
					fail("crouched but moved %.2f m/s (a creep is %.2f)" % [creep_speed, Crouch.SPEED * GameConfig.WALK_SPEED])
				bot.move = Vector2.ZERO
				bot.send_play("c2s_crouch", [false])
				_sent_at = bot.elapsed
				_step = Step.UP
			elif bot.elapsed - _answered_at > WATCH + ANSWER_TIMEOUT:
				skipped += 1 # no snapshots naming us (a stalled server): counted, not failed
				bot.send_play("c2s_crouch", [false])
				_sent_at = bot.elapsed
				_step = Step.UP
		Step.UP:
			bot.move = Vector2.ZERO
			if bot.elapsed - _sent_at > ANSWER_TIMEOUT:
				fail("no s2c_crouch(false) within %.0f s of letting C go" % ANSWER_TIMEOUT)
				_release(Step.DONE)


func _walk() -> void:
	bot.yaw = _face
	bot.move = Vector2(sin(_face), cos(_face)) # full stick ahead: the server must hold it to a creep


func on_snapshot(tick: int, entries: Array) -> void:
	if _step != Step.CREEP or bot.elapsed - _answered_at < SETTLE:
		return
	var i := 0
	while i + 4 < entries.size():
		if int(entries[i]) == int(bot.my_id):
			var p := Vector3(entries[i + 1], entries[i + 2], entries[i + 3])
			if _from_tick < 0:
				_from = p
				_from_tick = tick
			_last = p
			_last_tick = tick
			return
		i += 5


func _on_crouch(peer_id: int, down: bool) -> void:
	if peer_id != int(bot.my_id):
		if down:
			others_seen += 1
		return
	if down and _step == Step.DOWN:
		crouched += 1
		_answered_at = bot.elapsed
		_from_tick = -1
		_step = Step.CREEP
	elif not down and _step == Step.UP:
		stood += 1
		_release(Step.DONE)
	elif not down and _step in [Step.DOWN, Step.CREEP]:
		skipped += 1 # a knock-down stands you up (Crouch): counted, not failed
		_release(Step.DONE)


func on_finish() -> void:
	stat("crouched", crouched)
	stat("stood", stood)
	stat("creep_speed", snappedf(creep_speed, 0.01))
	stat("others_seen", others_seen)
	stat("skipped", skipped)
	if _me and _step != Step.DONE:
		skipped += 1
		stat("skipped", skipped)
