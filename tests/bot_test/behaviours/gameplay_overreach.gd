extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (gameplay, the overreach): one bot per run (the one named *_7, in long runs
## only), once, after gameplay_rescue is done with it, between two of gameplay_gather_v3's
## gathers and when nothing else has borrowed it (bot meta "wildlife_stalking"), stands still and:
##   1. "/gloam": a walker bound to us rises and comes for us;
##   2. each time s2c_gloam shows its arms up with the grab about to close (windup_left inside
##      Dodge.CLOSE_CALL, less a margin for the wire), dodges straight back: a close call;
##   3. after a dodge in that window that the grab closed on air (no health lost), s2c_gloam
##      must show the walker lurching (state "stumble") within LURCH_WITHIN: it overreached;
##   4. "/gloam rest" lays it to rest.
## Up to TRIES grabs. A dodge the wire put too early or too late is counted, not failed; two
## clean close calls with no lurch after either fails.

const MY_SUFFIX := "_7"
const LONG_RUN := 120.0
const QUIET_BEFORE := 30.0
const ANSWER_TIMEOUT := 4.0
const LATEST := 0.12 ## windup_left under this: too late to send a dodge and be sure it lands first
const EARLIEST := Dodge.CLOSE_CALL - 0.03
const LURCH_WITHIN := 1.0
const TRIES := 5
const GRABS_WITHIN := 15.0 ## from the rise to the last try: it walks in and winds up again and again

enum Step { WAIT, SUMMON, DODGE, REST, DONE }

var _me := false
var _step := Step.WAIT
var _next_at := 0.0
var _sent_at := -1.0
var _walker := -1
var _face := 0.0
var _hp := -1
var _risen_at := -1.0
var _in_windup := false ## the wire shows its arms up now
var _dodged_this := false ## we dodged this windup
var _clean_at := -1.0 ## a dodge in the window: watch for the lurch since
var _hp_at_dodge := -1
var summoned := 0
var windups := 0
var in_window := 0 ## dodges sent with the grab inside the close-call window on the wire
var off_window := 0 ## windups we let pass or dodged out of the window (counted, not failed)
var grabbed := 0
var clean := 0 ## in-window dodges the grab closed on air
var overreached := 0
var rested := 0
var skipped := 0


func setup(net: Node) -> void:
	net.system_message.connect(_on_system)
	net.gloam_changed.connect(_on_gloam)
	net.vitals_changed.connect(_on_vitals)


func on_login(reconnect: bool, _character: Dictionary) -> void:
	_me = str(bot.bot_name).ends_with(MY_SUFFIX) and float(bot.duration) >= LONG_RUN
	_hp = -1
	if _step != Step.WAIT and _step != Step.DONE:
		skipped += 1
		_release(Step.DONE)
	if not reconnect:
		_step = Step.WAIT if _me else Step.DONE
	elif _me and _step == Step.WAIT:
		_step = Step.SUMMON
		_sent_at = -1.0
		_next_at = bot.elapsed + 2.0


func _ready_to_go() -> bool:
	for b in bot.behaviours:
		if b.name == "gameplay_rescue" and int(b._step) != int(b.Step.DONE):
			return false
		if b.name == "gameplay_gather_v3" and not b.ready_to_lend():
			return false
	return not bot.get_meta("wildlife_stalking", false) and vitals_done() and clear_of_fires()


func _release(next: Step) -> void:
	_step = next
	_sent_at = -1.0
	bot.set_meta("wildlife_stalking", false)


func on_play(_delta: float) -> void:
	if _step == Step.WAIT or _step == Step.DONE:
		return
	if _step != Step.SUMMON or _sent_at >= 0.0:
		bot.move = Vector2.ZERO
		bot.yaw = _face
	match _step:
		Step.SUMMON:
			if bot.elapsed < _next_at:
				return
			if _sent_at < 0.0:
				if float(bot.duration) - bot.elapsed < QUIET_BEFORE:
					skipped += 1
					_release(Step.DONE)
					return
				if not _ready_to_go():
					_next_at = bot.elapsed + 0.5
					return
				bot.set_meta("wildlife_stalking", true)
				bot.move = Vector2.ZERO
				_face = bot.yaw
				heal_for_fight()
				_send("/gloam")
			elif _sent_at <= bot.elapsed and bot.elapsed - _sent_at > ANSWER_TIMEOUT:
				fail("no answer to /gloam")
				_release(Step.DONE)
		Step.DODGE:
			if _clean_at >= 0.0 and bot.elapsed - _clean_at > LURCH_WITHIN:
				_clean_at = -1.0 # no lurch after this one: judged at the end over every try
			if overreached > 0 or windups >= TRIES or bot.elapsed - _risen_at > GRABS_WITHIN:
				_rest()
		Step.REST:
			if _sent_at >= 0.0 and _sent_at <= bot.elapsed and bot.elapsed - _sent_at > ANSWER_TIMEOUT:
				fail("no answer to /gloam rest")
				_release(Step.DONE)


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
				_step = Step.DODGE
		Step.REST:
			if text.contains("%d crumbles" % _walker) or text.begins_with("Your walker") or text.begins_with("No walker"):
				rested += 1
				_release(Step.DONE)


func _on_vitals(hp: int, _max_hp: int, _stamina: int, _max_stamina: int) -> void:
	if _step == Step.DODGE and _hp >= 0 and hp < _hp:
		grabbed += 1
		if _clean_at >= 0.0:
			_clean_at = -1.0 # it caught us after all: not a clean close call
			clean -= 1
	_hp = hp


func _on_gloam(entries: PackedFloat32Array) -> void:
	if _walker < 0 or _step != Step.DODGE:
		return
	for w in Gloam.from_wire(entries):
		if int(w.id) != _walker:
			continue
		var at := Vector2(float(w.x), float(w.z))
		var d := at - Vector2(bot.my_pos.x, bot.my_pos.z)
		if d.length() > 0.2:
			_face = atan2(d.x, d.y)
		var state := str(w.state)
		if state == "grab" and not _in_windup:
			_in_windup = true
			_dodged_this = false
			windups += 1
		elif state != "grab" and _in_windup:
			_in_windup = false
			if not _dodged_this:
				off_window += 1
		if state == "grab" and not _dodged_this:
			var left := float(w.windup_left)
			if left > LATEST and left <= EARLIEST:
				_dodged_this = true
				in_window += 1
				clean += 1
				_clean_at = bot.elapsed
				bot.send_play("c2s_dodge", [Dodge.heading(Vector2.ZERO, _face)])
		if state == "stumble" and _clean_at >= 0.0:
			overreached += 1
			_clean_at = -1.0


func on_finish() -> void:
	stat("summoned", summoned)
	stat("windups", windups)
	stat("in_window", in_window)
	stat("off_window", off_window)
	stat("grabbed", grabbed)
	stat("clean", clean)
	stat("overreached", overreached)
	stat("rested", rested)
	stat("skipped", skipped)
	if summoned > 0 and skipped == 0 and clean >= 2 and overreached == 0:
		fail("%d close-call dodges left walker %d's grab closing on air, but it never lurched" % [clean, _walker])
