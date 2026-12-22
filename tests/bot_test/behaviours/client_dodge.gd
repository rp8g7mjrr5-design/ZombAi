extends "res://tests/bot_test/bot_behaviour.gd"
## Client: the dodge on screen. Runs the client's prediction (game/client/prediction.gd) for
## the bot's own character the way client.gd does, and whenever this bot sends c2s_dodge
## (gameplay_gloam dodges its walker's grab in long runs; any behaviour may) it predicts the
## dash on the press, as Space does. Network only, no visuals.
##
## Fails if a predicted dash doesn't move the bot on the frame it was pressed, if the server's
## s2c_dodge never answers it, if prediction snaps during a dash, or if SETTLE seconds after
## the answer the predicted position and the server's still disagree by more than
## MAX_SETTLED_ERROR (the dash was pulled back or overshot), or if a dash that settled would
## land silently (Footsteps.pick_land, the scuff as the feet catch). A login too short to
## finish is counted, not failed.
##
## The settled check reads only a snapshot the server sent after its dash had ended: one at
## least `shown_by_tick` ticks past the last snapshot we had when s2c_dodge answered. A stalled
## server (an autosave to Postgres on a loaded runner) can go quiet past SETTLE, and the last
## snapshot then still shows it part way along the dash: on main (CI run 48481385835) a light
## dash of 4.2 m read "1.79 m off the server" that way, the share of the dash still unseen. A
## late snapshot is waited for (stat "waited_for_snapshot"); none within ANSWER_TIMEOUT of the
## answer fails.
##
## The stamina bar on the press (VitalsBar.spend, kind "dodge"): each predicted dash holds
## VitalsBar.dodge_points off the bar, and the server's answering s2c_vitals must land
## within SPEND_SLACK points of what the bar drew, so the bar neither jumps back up nor dips
## twice. Fails if more than MAX_SPEND_OFF_SHARE of the answered spends are further off.
##
## Weight-based dodging (owner, 2026-12-07): the bot's pack (s2c_inventory) picks its dodge
## (Burden.class_of), as client.gd does, so the prediction dashes that load's distance and the
## bar draws that load's cost. The server's s2c_dodge must name the same kind through its dash
## seconds (Dodge.kind_of_seconds): fails if more than MAX_KIND_MISMATCH of them differ (a pack
## that changed on the very tick of the press can race), which would show the wrong body to
## everyone watching and pull the dodger back.
##
## A dodge pressed with a wall, a bench or a placed piece right where it heads (the build bot
## backing off a walker inside its own hut) rightly goes nowhere: Dodge.advance ends a dash
## against solids (MoveSolids.settle), on the server too. The first-frame check counts such a
## press ("walled", `walled_on_press`) instead of failing it, but only when the dash did run on
## that frame and MoveSolids holds its first step: a dash that never started still fails. On
## main (CI run 50314045370, bot *_7, the hut builder) three such presses failed the run.

const PredictionScript := preload("res://client/prediction.gd")
const SETTLE := 0.8 ## s after s2c_dodge: the dash, two ticks and the snapshot's trip
const MAX_SETTLED_ERROR := 0.6 ## m: a tick of walk and a little more
const ANSWER_TIMEOUT := 4.0
const SPEND_SLACK := 2 ## whole points: a regen tick, or a grab's block drain, in between
const MAX_SPEND_OFF_SHARE := 0.25
const MAX_KIND_MISMATCH := 2
## Ticks past the dash's own, before a snapshot surely shows its end: the press can land a tick
## after the last snapshot we had, and the tick that finishes the dash may be the one after.
const SHOWN_SLACK_TICKS := 2

var _pred: Prediction
var _server := Vector3.INF
var _pressed_at := -1.0
var _press_from := Vector3.INF
var _first_frame_checked := true
var _answered_at := -1.0
var _shown_tick := -1 ## the first snapshot tick that surely shows the answered dash's end
var _server_tick := -1 ## the tick of the snapshot `_server` came from
var waited_for_snapshot := 0 ## settles that waited past SETTLE for a snapshot showing the dash's end
var _waiting := false
var _snap_at := -1.0 ## bot.elapsed when the last snapshot naming us came
var max_snapshot_gap := 0.0 ## longest quiet between two of them: shows a stalled server in the log
var _snaps_at_press := 0
var predicted := 0
var answered := 0
var refused := 0
var settled := 0
var landings_heard := 0
var wet_landings := 0
var _steps := Footsteps.new()
var cut_short := 0
var _settled_error_sum := 0.0
var _max_settled_error := 0.0
var _known := false
var _hp := 0
var _stamina := 0
var _held := 0
var spend_matched := 0
var spend_off := 0
var spend_worst := 0
var _pack := {}
var _kind := "medium" ## the kind predicted on the last press
var kinds := {} ## kind -> dodges the server answered with it
var kind_mismatch := 0
var walled := 0 ## presses whose first frame a solid held (walled_on_press): counted, not failed


func setup(net: Node) -> void:
	_pred = PredictionScript.new()
	net.dodged.connect(_on_dodged)
	net.vitals_changed.connect(_on_vitals)
	net.inventory_changed.connect(func(items: Dictionary) -> void: _pack = items)


func on_login(_reconnect: bool, character: Dictionary) -> void:
	if _pressed_at >= 0.0:
		cut_short += 1
	_pressed_at = -1.0
	_answered_at = -1.0
	_first_frame_checked = true
	_server = Vector3.INF
	_server_tick = -1
	_snap_at = -1.0
	_shown_tick = -1
	_waiting = false
	_known = false
	_held = 0
	_pred.reset()
	if character.has("x"):
		_pred.place(Terrain.clamp_to_world(Vector3(float(character.x), float(character.y), float(character.z))))
	if not bot.play_sent.is_connected(_on_play_sent):
		bot.play_sent.connect(_on_play_sent)


func _on_play_sent(method: String, args: Array) -> void:
	if method != "c2s_dodge" or args.is_empty() or not _pred.has_position:
		return
	_kind = Burden.class_of(_pack)
	# The run it carries (Dodge.carry), from the move the bot last sent, capped as the server caps it.
	var carry := Dodge.carry(Movement.limit_for_facing(bot.move, float(bot.yaw)), float(args[0]))
	if _pred.start_dash(float(args[0]), _kind, carry):
		predicted += 1
		_pressed_at = bot.elapsed
		_answered_at = -1.0
		_press_from = _pred.position
		_first_frame_checked = false
		_snaps_at_press = _pred.snaps
		if _known and _hp > 0 and _stamina > 0:
			_held = VitalsBar.dodge_points(_stamina, _kind) # client.gd's vitals_bar.spend(..., "dodge")


func _on_vitals(hp: int, _max_hp: int, stamina: int, _max_stamina: int) -> void:
	if _known and VitalsBar.answers_spend(_held, _stamina, stamina):
		var off := absi(VitalsBar.drawn_points(_stamina, _held) - stamina)
		spend_worst = maxi(spend_worst, off)
		if off <= SPEND_SLACK:
			spend_matched += 1
		else:
			spend_off += 1
		_held = 0
	_known = true
	_hp = hp
	_stamina = stamina


func _on_dodged(peer: int, _yaw: float, seconds: float, reason: String) -> void:
	if peer != bot.my_id or _pressed_at < 0.0 or _answered_at >= 0.0:
		return
	_held = 0 # vitals_bar.release("dodge")
	if reason != "" or seconds <= 0.0:
		refused += 1
		_pred.cancel_dash()
		_pressed_at = -1.0
		return
	answered += 1
	var told := Dodge.kind_of_seconds(seconds)
	kinds[told] = int(kinds.get(told, 0)) + 1
	if told != _kind:
		kind_mismatch += 1 # a pack that changed on the same tick can race; many can't
	_pred.confirm_dash()
	_answered_at = bot.elapsed
	_shown_tick = shown_by_tick(_server_tick, seconds)
	_waiting = false


## Whether dash `dash`, pressed at `from`, ran on its first frame and a solid held it there:
## its share so far (`done`) taken freely would move you, and MoveSolids settles that step back
## onto `from`. False for a dash that is gone or never advanced (the press itself was lost).
static func walled_on_press(dash: Dictionary, from: Vector3) -> bool:
	if dash.is_empty() or float(dash.get("done", 0.0)) <= 0.0:
		return false
	var d := Dodge.direction(float(dash.yaw)) * Dodge.distance_of(dash) * float(dash.done)
	if d.length() < 0.01:
		return false
	var free := from + Vector3(d.x, 0.0, d.y)
	return MoveSolids.settle(free, from.y).distance_to(from) < 0.01


## The first snapshot tick that surely shows a dash of `dash_seconds` ended, when the last
## snapshot before its answer was `answer_tick`. Ticks, not seconds: a server that stalls
## sends nothing meanwhile, and one that falls behind drops time rather than ticks, so a later
## tick never comes from before the dash ended.
static func shown_by_tick(answer_tick: int, dash_seconds: float) -> int:
	return answer_tick + ceili(dash_seconds / GameConfig.TICK_DT - 0.001) + SHOWN_SLACK_TICKS


func on_play(delta: float) -> void:
	_walk_sent.call_deferred(delta)


func _walk_sent(delta: float) -> void:
	if not _pred.has_position:
		return
	_pred.advance(bot.seq, bot.move, delta)
	if not _pred.position.is_finite():
		fail("prediction went non-finite: %s" % _pred.position)
		return
	if not _first_frame_checked:
		_first_frame_checked = true
		if _pred.position.distance_to(_press_from) < 0.01:
			if walled_on_press(_pred.dash, _press_from):
				walled += 1
			else:
				fail("a predicted dodge didn't move the bot on the frame it was pressed")
	if _pressed_at < 0.0:
		return
	if _pred.snaps != _snaps_at_press:
		fail("prediction snapped during a dodge")
		_pressed_at = -1.0
	elif _answered_at < 0.0 and bot.elapsed - _pressed_at > ANSWER_TIMEOUT:
		fail("s2c_dodge never answered a dodge (%.1f s)" % ANSWER_TIMEOUT)
		_pressed_at = -1.0
	elif _answered_at >= 0.0 and bot.elapsed - _answered_at >= SETTLE and _server_tick < _shown_tick:
		# The server has gone quiet since: its last snapshot may show us part way along.
		if not _waiting:
			_waiting = true
			waited_for_snapshot += 1
		if bot.elapsed - _answered_at > ANSWER_TIMEOUT:
			fail("no snapshot showed a dodge's end within %.1f s of its answer (last tick %d, wanted %d)"
				% [ANSWER_TIMEOUT, _server_tick, _shown_tick])
			_pressed_at = -1.0
	elif _answered_at >= 0.0 and bot.elapsed - _answered_at >= SETTLE and _server.is_finite():
		var err := _pred.position.distance_to(_pred.replay(_server))
		settled += 1
		_settled_error_sum += err
		_max_settled_error = maxf(_max_settled_error, err)
		if err > MAX_SETTLED_ERROR:
			fail("%.2f m off the server after a dodge settled (pulled back or overshot)" % err)
		var land := _steps.pick_land(bot.my_id, _pred.position, bot.my_id, _pred.position)
		if land.is_empty() or not bool(land.own):
			fail("a dodge landed without its scuff")
		else:
			landings_heard += 1
			wet_landings += int(bool(land.wet))
		_pressed_at = -1.0


func on_snapshot(tick: int, entries: Array) -> void:
	var i := 0
	while i + 4 < entries.size():
		if int(entries[i]) == bot.my_id:
			_server = Vector3(entries[i + 1], entries[i + 2], entries[i + 3])
			_server_tick = tick
			if _snap_at >= 0.0:
				max_snapshot_gap = maxf(max_snapshot_gap, bot.elapsed - _snap_at)
			_snap_at = bot.elapsed
			_pred.reconcile(_server, int(bot.net.last_ack_seq))
			return
		i += 5


func on_finish() -> void:
	stat("predicted", predicted)
	stat("answered", answered)
	stat("refused", refused)
	stat("settled", settled)
	stat("waited_for_snapshot", waited_for_snapshot)
	stat("max_snapshot_gap_s", snappedf(max_snapshot_gap, 0.01))
	stat("cut_short", cut_short)
	stat("walled", walled)
	stat("landings_heard", landings_heard)
	stat("wet_landings", wet_landings)
	stat("mean_settled_error_m", snappedf(_settled_error_sum / settled, 0.001) if settled > 0 else 0.0)
	stat("max_settled_error_m", snappedf(_max_settled_error, 0.001))
	stat("spend_matched", spend_matched)
	stat("spend_off", spend_off)
	stat("spend_worst", spend_worst)
	for k in Dodge.KINDS:
		stat("kind_" + k, int(kinds.get(k, 0)))
	stat("kind_mismatch", kind_mismatch)
	if kind_mismatch > MAX_KIND_MISMATCH:
		fail("%d dodges were a different kind on the server than the pack said" % kind_mismatch)
	var spends := spend_matched + spend_off
	if spends >= 4 and float(spend_off) / float(spends) > MAX_SPEND_OFF_SHARE:
		fail("%d of %d dodge stamina spends on the press were off the server's by more than %d points (worst %d)"
			% [spend_off, spends, SPEND_SLACK, spend_worst])
