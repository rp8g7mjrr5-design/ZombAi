class_name SwingPrediction
extends RefCounted
## Your own swing on the press (client, "the fight answers at once"). Until now a click sent
## c2s_attack and nothing moved until s2c_swing came back a round trip later. Now, when the
## server will almost surely allow it, the swing starts on the press: the body winds up, the
## weapon is in hand and the whoosh comes with the blow, the same frame. s2c_swing then only
## confirms it; a refusal ("busy", "winded", "tired", "gathering") cuts it short, the arms
## easing back the way a dodge cuts a swing (AvatarAnimator.cancel_swing), with no words
## (owner direction 10).
##
## The same pattern as the dodge (Prediction.start_dash): start on the press, confirm from the
## server's event, cancel on a refusal. Pure over the clock it is given, so it is unit tested
## (test_client_swing_prediction.gd) and the bot check (client_swing.gd) runs the same code.

## Seconds to wait for s2c_swing or s2c_attack_refused before forgetting a prediction. Both are
## reliable, so this only matters if the session drops mid-swing.
const ANSWER_SECONDS := 2.0
## Whole stamina points kept in hand on top of the swing's cost before predicting: the bar
## shows whole points, rounded, while the server checks the exact value, so a swing that
## needs the very last point is left to the server rather than shown and taken back.
const STAMINA_MARGIN := 1
## After your own swing ends on screen, the next press waits this much longer before it is
## sent: the server's swing started a little later than yours (half a round trip), and a press
## a hair early would only be answered "busy".
const SERVER_LAG_GUARD := 0.05

## The swing shown on the press and not yet answered: {weapon, kind, at, seconds}, or {}.
var pending := {}
var predicted := 0 ## swings shown on the press
var confirmed := 0 ## ... that s2c_swing then confirmed
var taken_back := 0 ## ... that the server refused, cut short on screen


## The weapon the server will swing with (Server.weapon_of): what you hold on your hand bar
## (`hands`, HandBar, once s2c_hands told you), else, before that, the best weapon in your pack.
static func weapon_for(inv: Dictionary, hands = null) -> String:
	if hands is Dictionary:
		return HandBar.weapon_for(hands, inv)
	for i in range(Weapons.ORDER.size() - 1, -1, -1):
		if Inventory.count(inv, Weapons.ORDER[i]) > 0:
			return str(Weapons.ORDER[i])
	return Weapons.FISTS


## Whether a `kind` swing with `weapon` pressed now is shown before the server answers: only
## when Vitals.check would surely allow it, read off the bars (known, alive, not winded, the
## weapon's whole cost plus STAMINA_MARGIN in stamina). Anything less is left to the server.
static func predictable(known: bool, hp: int, stamina: int, now: float, winded_until: float, weapon: String, kind: String) -> bool:
	if not known or hp <= 0 or now < winded_until or not Weapons.is_attack(kind):
		return false
	var cost := Weapons.stamina_cost(weapon, kind)
	return cost > 0.0 and float(stamina) >= ceilf(cost) + STAMINA_MARGIN


## The press: a `kind` swing with `weapon` starts at `now`. Returns the swing's seconds at the
## weapon's own pace (what s2c_swing will say), or 0 for an unknown weapon or attack.
func start(weapon: String, kind: String, now: float) -> float:
	var secs := Weapons.swing_seconds(weapon, kind)
	if secs <= 0.0:
		return 0.0
	pending = {"weapon": weapon, "kind": kind, "at": now, "seconds": secs}
	predicted += 1
	return secs


## When the next press may be sent for the swing shown now (client._swing_until).
func ends_at() -> float:
	if pending.is_empty():
		return 0.0
	return float(pending.at) + float(pending.seconds) + SERVER_LAG_GUARD


## s2c_swing for you at `now`. "confirm" when it answers the swing on screen (nothing to
## show again), "show" when it is a swing you didn't see coming (not predicted, or with a
## different weapon or kind than guessed): play it from the server's numbers as before.
func on_swing(weapon: String, kind: String, now: float) -> String:
	expire(now)
	if pending.is_empty():
		return "show"
	var same := str(pending.weapon) == weapon and str(pending.kind) == kind
	pending = {}
	if same:
		confirmed += 1
		return "confirm"
	taken_back += 1 # the wrong guess is replaced by the server's swing
	return "show"


## s2c_attack_refused at `now`: true when a swing on screen must be cut short.
func on_refused(now: float) -> bool:
	expire(now)
	if pending.is_empty():
		return false
	pending = {}
	taken_back += 1
	return true


## Forget a prediction nobody answered within ANSWER_SECONDS.
func expire(now: float) -> void:
	if not pending.is_empty() and now - float(pending.at) > ANSWER_SECONDS:
		pending = {}


func reset() -> void:
	pending = {}
