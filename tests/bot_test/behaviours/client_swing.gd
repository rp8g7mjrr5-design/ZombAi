extends "res://tests/bot_test/bot_behaviour.gd"
## Client: your own swing on the press (SwingPrediction). Each bot keeps a SwingPrediction fed
## from the same events client.gd uses (its pack from s2c_inventory, its bars from s2c_vitals)
## and, whenever this bot sends c2s_attack (gameplay_first_swing, gameplay_gloam, gameplay_hunt
## and others do), predicts the swing as a click does. It sends nothing itself.
##
## Fails if a predicted swing never hears back, if the server swings a different weapon than
## the one shown on the press, or if more than MAX_TAKEN_BACK_SHARE of the swings shown on
## the press are then refused for stamina ("winded" or "tired": the bars said it was sure).
## The weapon on the press is the one in hand, read off this bot's copy of its hand bar the way
## client.gd keeps it (s2c_hands, and a c2s_hand press applied at once); before any s2c_hands,
## the best weapon in the pack, as client.gd falls back to.
## Presses a real client would never send (mid-swing, or mid-gather without the cancel) are
## not predicted, as client.gd's AttackInput drops or cancels them.
##
## The stamina bar on the press (VitalsBar.spend): each predicted swing holds its whole-point
## cost off the bar, as client.gd does, and the server's answering s2c_vitals must land within
## SPEND_SLACK points of what the bar drew, so the bar neither jumps back up nor dips twice.
## Fails if more than MAX_TAKEN_BACK_SHARE of the answered spends are further off than that.

const ANSWER_TIMEOUT := 4.0
const MAX_TAKEN_BACK_SHARE := 0.25
const SPEND_SLACK := 2 ## whole points: rounding of a fractional cost, plus a regen tick

var _pred := SwingPrediction.new()
var _pack := {}
var _hands = null ## HandBar dict once s2c_hands is heard, as client.gd's `hands`
var _known := false
var _hp := 0
var _stamina := 0
var _winded_until := -INF
var _gathering := false
var _shown_until := -INF
var _sent_at := -1.0
var predicted := 0
var confirmed := 0
var wrong_weapon := 0
var taken_back_stamina := 0
var taken_back_other := 0
var unpredicted := 0
var _held := 0
var spend_matched := 0
var spend_off := 0
var spend_worst := 0


func setup(net: Node) -> void:
	net.inventory_changed.connect(func(items: Dictionary) -> void: _pack = items)
	net.hands_changed.connect(func(slots: PackedStringArray, held: int) -> void:
		_hands = HandBar.normalize({"slots": Array(slots), "held": held}))
	net.vitals_changed.connect(_on_vitals)
	net.swing_begun.connect(_on_swing)
	net.attack_refused.connect(_on_refused)
	net.gather_begun.connect(func(peer: int, _node: int, _s: float) -> void:
		if peer == bot.my_id:
			_gathering = true)
	net.gather_ended.connect(func(peer: int, _node: int, _r: String) -> void:
		if peer == bot.my_id:
			_gathering = false)


func on_login(_reconnect: bool, character: Dictionary) -> void:
	_pred.reset()
	_known = false
	_gathering = false
	_shown_until = -INF
	_sent_at = -1.0
	_winded_until = -INF
	_held = 0
	_hands = null
	var inv = character.get("inventory", {})
	_pack = inv if inv is Dictionary else {}
	if not bot.play_sent.is_connected(_on_play_sent):
		bot.play_sent.connect(_on_play_sent)


func _on_vitals(hp: int, _max_hp: int, stamina: int, _max_stamina: int) -> void:
	if stamina <= 0 and _stamina > 0:
		_winded_until = bot.elapsed + Vitals.WINDED_SECONDS
	if VitalsBar.answers_spend(_held, _stamina, stamina):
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


func _on_play_sent(method: String, args: Array) -> void:
	if method == "c2s_hand" and not args.is_empty() and _hands is Dictionary:
		HandBar.select(_hands, int(args[0])) # client.gd changes its copy on the press
		return
	if method != "c2s_attack" or args.is_empty():
		return
	var kind := str(args[0])
	if bot.elapsed < _shown_until or _gathering or not _pred.pending.is_empty():
		unpredicted += 1
		return
	var weapon := SwingPrediction.weapon_for(_pack, _hands)
	if not SwingPrediction.predictable(_known, _hp, _stamina, bot.elapsed, _winded_until, weapon, kind):
		unpredicted += 1
		return
	if _pred.start(weapon, kind, bot.elapsed) > 0.0:
		predicted += 1
		_sent_at = bot.elapsed
		_shown_until = _pred.ends_at()
		_held = int(ceilf(Weapons.stamina_cost(weapon, kind))) # client.gd's vitals_bar.spend


func _on_swing(peer: int, weapon: String, kind: String, _seconds: float) -> void:
	if peer != bot.my_id or _pred.pending.is_empty():
		return
	var guessed := str(_pred.pending.weapon)
	if _pred.on_swing(weapon, kind, bot.elapsed) == "confirm":
		confirmed += 1
	elif guessed != weapon:
		wrong_weapon += 1
		fail("shown with %s on the press, but the server swung %s" % [guessed, weapon])
	_sent_at = -1.0
	_held = 0


func _on_refused(_kind: String, reason: String) -> void:
	if not _pred.on_refused(bot.elapsed):
		return
	_sent_at = -1.0
	_shown_until = -INF
	_held = 0
	if reason == "winded" or reason == "tired":
		taken_back_stamina += 1
	else:
		taken_back_other += 1


func on_play(_delta: float) -> void:
	if _sent_at >= 0.0 and bot.elapsed - _sent_at > ANSWER_TIMEOUT:
		fail("a swing shown on the press got no answer in %.0f s" % ANSWER_TIMEOUT)
		_sent_at = -1.0
		_pred.reset()


func on_finish() -> void:
	stat("predicted", predicted)
	stat("confirmed", confirmed)
	stat("wrong_weapon", wrong_weapon)
	stat("taken_back_stamina", taken_back_stamina)
	stat("taken_back_other", taken_back_other)
	stat("unpredicted", unpredicted)
	stat("spend_matched", spend_matched)
	stat("spend_off", spend_off)
	stat("spend_worst", spend_worst)
	var answered := spend_matched + spend_off
	if answered >= 4 and float(spend_off) / float(answered) > MAX_TAKEN_BACK_SHARE:
		fail("%d of %d stamina spends on the press were off the server's by more than %d points (worst %d)"
			% [spend_off, answered, SPEND_SLACK, spend_worst])
	if predicted >= 4 and float(taken_back_stamina) / float(predicted) > MAX_TAKEN_BACK_SHARE:
		fail("%d of %d swings shown on the press were refused for stamina" % [taken_back_stamina, predicted])
