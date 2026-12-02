class_name GuardInput
extends RefCounted
## The block on the client (protocol v18, Guard): right click held raises your guard, let go
## lowers it. Pure rules over one frame, unit tested (test_client_guard_input.gd).
##
## - It answers on the press: `up` goes true at once (the arms come up, the walk slows) and
##   c2s_block(true) goes out; s2c_block confirms it or takes it back.
## - Held while you can't guard yet (your own swing or dash still playing, or the server said
##   "busy"), it asks again every RETRY seconds, so the arms come up the moment you are free.
## - Let go and c2s_block(false) goes out once; lowering never waits.
## - The server can drop the guard on its own (a knock-down, a dodge): s2c_block(you, false)
##   puts `up` back to false and, if you still hold the button, the retry raises it again.
##
## update() returns "raise", "lower" or "" (nothing to send this frame).

const RETRY := 0.2 ## seconds between raises while the button is held and the guard is down

var up := false ## what the body shows: raised (predicted on the press, then the server's word)
var _sent := false ## the last c2s_block sent: true raise, false lower
var _sent_at := -1000.0


func update(held: bool, can: bool, now: float) -> String:
	if held:
		if up or not can:
			return ""
		if _sent and now - _sent_at < RETRY - 0.0001:
			return ""
		up = true
		_sent = true
		_sent_at = now
		return "raise"
	if up or _sent:
		up = false
		_sent = false
		_sent_at = now
		return "lower"
	return ""


## s2c_block for you: the server's word on the guard. A blow on it (blocked > 0) changes nothing.
func on_server(raised: bool, now: float) -> void:
	if raised:
		up = _sent # a late "raised" after you let go stays down (the lower is on its way)
		return
	up = false
	if _sent:
		_sent_at = now # refused or dropped while held: ask again after RETRY


## Login, a knock-down or a lost connection: start from arms down, nothing sent.
func reset() -> void:
	up = false
	_sent = false
	_sent_at = -1000.0
